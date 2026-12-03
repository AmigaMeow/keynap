//! Windows low-level keyboard hook (`WH_KEYBOARD_LL`) + display wake lock.
//!
//! Architecture:
//! - Spawns a dedicated Win32 message-pump thread when cleaning lock starts.
//! - Installs `SetWindowsHookExW(WH_KEYBOARD_LL, low_level_keyboard_proc, ...)`.
//! - Intercepts all keyboard input (regular keys, F1-F12, Win keys, Alt+Tab, Alt+F4,
//!   volume/media keys, Caps Lock, external keyboards) by returning `LRESULT(1)`.
//! - Never hooks the mouse (`WH_MOUSE_LL` is intentionally NOT installed) so the user can
//!   always move the cursor and operate the physical Slide-to-Unlock control.
//! - Provides a built-in failsafe combo (`Ctrl + Alt + Shift + U`) evaluated directly inside
//!   the hook callback so the user can always recover immediately.
//! - Holds `SetThreadExecutionState(ES_CONTINUOUS | ES_DISPLAY_REQUIRED)` while locked and
//!   cleanly releases both the hook and execution state on `stop()` or `Drop`.

use super::{vk_code_to_label, BlockerShared};
use std::sync::atomic::{AtomicBool, AtomicU32, Ordering};
use std::sync::{mpsc, Arc, Mutex, OnceLock};
use std::thread::{self, JoinHandle};
use windows::Win32::Foundation::{HINSTANCE, LPARAM, LRESULT, WPARAM};
use windows::Win32::System::LibraryLoader::GetModuleHandleW;
use windows::Win32::System::Power::{
    SetThreadExecutionState, ES_CONTINUOUS, ES_DISPLAY_REQUIRED,
};
use windows::Win32::System::Threading::GetCurrentThreadId;
use windows::Win32::UI::Input::KeyboardAndMouse::{
    GetAsyncKeyState, VK_CONTROL, VK_MENU, VK_SHIFT,
};
use windows::Win32::UI::WindowsAndMessaging::{
    CallNextHookEx, DispatchMessageW, GetMessageW, PostThreadMessageW, SetWindowsHookExW,
    TranslateMessage, UnhookWindowsHookEx, HC_ACTION, HHOOK, KBDLLHOOKSTRUCT, MSG,
    WH_KEYBOARD_LL, WM_KEYDOWN, WM_QUIT, WM_SYSKEYDOWN,
};

static ACTIVE_SHARED: OnceLock<Mutex<Option<Arc<BlockerShared>>>> = OnceLock::new();
static HOOK_RUNNING: AtomicBool = AtomicBool::new(false);

fn shared_slot() -> &'static Mutex<Option<Arc<BlockerShared>>> {
    ACTIVE_SHARED.get_or_init(|| Mutex::new(None))
}

unsafe fn is_key_down(vk: i32) -> bool {
    (GetAsyncKeyState(vk) as u16 & 0x8000) != 0
}

unsafe extern "system" fn low_level_keyboard_proc(
    n_code: i32,
    w_param: WPARAM,
    l_param: LPARAM,
) -> LRESULT {
    if n_code == HC_ACTION as i32 && HOOK_RUNNING.load(Ordering::Relaxed) {
        let kb = *(l_param.0 as *const KBDLLHOOKSTRUCT);
        let msg = w_param.0 as u32;
        let is_keydown = msg == WM_KEYDOWN || msg == WM_SYSKEYDOWN;

        // Failsafe emergency unlock: Ctrl + Alt + Shift + U (0x55)
        if is_keydown
            && kb.vkCode == 0x55
            && is_key_down(VK_CONTROL.0 as i32)
            && is_key_down(VK_MENU.0 as i32)
            && is_key_down(VK_SHIFT.0 as i32)
        {
            if let Ok(slot) = shared_slot().lock() {
                if let Some(shared) = slot.as_ref() {
                    shared.trigger_emergency_unlock();
                }
            }
            return LRESULT(1);
        }

        if is_keydown {
            if let Ok(slot) = shared_slot().lock() {
                if let Some(shared) = slot.as_ref() {
                    shared.record_blocked(kb.vkCode, vk_code_to_label(kb.vkCode));
                }
            }
        }

        // Swallow the key event completely (keydown + keyup + syskeydown + syskeyup)
        return LRESULT(1);
    }

    CallNextHookEx(HHOOK::default(), n_code, w_param, l_param)
}

pub struct WindowsHookController {
    shared: Arc<BlockerShared>,
    thread_id: Arc<AtomicU32>,
    worker: Mutex<Option<JoinHandle<()>>>,
}

impl WindowsHookController {
    pub fn new(shared: Arc<BlockerShared>) -> Self {
        Self {
            shared,
            thread_id: Arc::new(AtomicU32::new(0)),
            worker: Mutex::new(None),
        }
    }

    pub fn start(&self) -> Result<(), String> {
        let mut guard = self
            .worker
            .lock()
            .map_err(|_| "Failed to lock Windows hook state".to_string())?;
        if guard.is_some() {
            return Ok(());
        }

        if let Ok(mut slot) = shared_slot().lock() {
            *slot = Some(Arc::clone(&self.shared));
        }

        let (tx, rx) = mpsc::channel::<Result<(), String>>();
        let thread_id_ref = Arc::clone(&self.thread_id);
        let shared_ref = Arc::clone(&self.shared);

        let handle = thread::Builder::new()
            .name("keynap-win32-kb-hook".into())
            .spawn(move || unsafe {
                let tid = GetCurrentThreadId();
                thread_id_ref.store(tid, Ordering::SeqCst);

                let h_module = match GetModuleHandleW(None) {
                    Ok(m) => HINSTANCE(m.0),
                    Err(e) => {
                        let _ = tx.send(Err(format!("GetModuleHandleW failed: {e}")));
                        return;
                    }
                };

                let hook = match SetWindowsHookExW(
                    WH_KEYBOARD_LL,
                    Some(low_level_keyboard_proc),
                    h_module,
                    0,
                ) {
                    Ok(h) => h,
                    Err(e) => {
                        let _ = tx.send(Err(format!("SetWindowsHookExW failed: {e}")));
                        return;
                    }
                };

                // Prevent display sleep / screensaver while cleaning or focusing
                let _ = SetThreadExecutionState(ES_CONTINUOUS | ES_DISPLAY_REQUIRED);
                HOOK_RUNNING.store(true, Ordering::SeqCst);
                shared_ref.active.store(true, Ordering::SeqCst);
                let _ = tx.send(Ok(()));

                let mut msg = MSG::default();
                while GetMessageW(&mut msg, None, 0, 0).as_bool() {
                    let _ = TranslateMessage(&msg);
                    DispatchMessageW(&msg);
                }

                // Guaranteed cleanup on WM_QUIT
                HOOK_RUNNING.store(false, Ordering::SeqCst);
                shared_ref.active.store(false, Ordering::SeqCst);
                let _ = UnhookWindowsHookEx(hook);
                let _ = SetThreadExecutionState(ES_CONTINUOUS);
                thread_id_ref.store(0, Ordering::SeqCst);
            })
            .map_err(|e| format!("Failed to spawn hook thread: {e}"))?;

        match rx.recv() {
            Ok(Ok(())) => {
                *guard = Some(handle);
                Ok(())
            }
            Ok(Err(err)) => {
                let _ = handle.join();
                Err(err)
            }
            Err(_) => {
                let _ = handle.join();
                Err("Hook thread exited unexpectedly before signaling ready".into())
            }
        }
    }

    pub fn stop(&self) {
        HOOK_RUNNING.store(false, Ordering::SeqCst);
        self.shared.active.store(false, Ordering::SeqCst);

        let tid = self.thread_id.load(Ordering::SeqCst);
        if tid != 0 {
            unsafe {
                let _ = PostThreadMessageW(tid, WM_QUIT, WPARAM(0), LPARAM(0));
            }
        }

        if let Ok(mut guard) = self.worker.lock() {
            if let Some(handle) = guard.take() {
                let _ = handle.join();
            }
        }

        if let Ok(mut slot) = shared_slot().lock() {
            *slot = None;
        }
    }
}
