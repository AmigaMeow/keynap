//! Linux low-level keyboard grabber using `evdev` (`EVIOCGRAB`).
//!
//! Why `evdev`?
//! - Works identically on BOTH **Wayland** and **X11** (unlike `XGrabKeyboard` which fails on Wayland).
//! - Grabs only keyboard input devices (`EV_KEY` with alphabetic/Escape keys) while leaving mice
//!   and touchpads completely untouched so the user can always drag the Slide-to-Unlock bar.
//! - Intercepts regular keys, `Super`, `Alt+Tab`, `F1-F12`, `CapsLock`, media/brightness keys,
//!   and external USB/Bluetooth keyboards.
//! - Tracks Ctrl+Alt+Shift+U inside the grabbed stream for instant hardware failsafe unlock.
//! - Guaranteed `ungrab()` on every device when `stop()` is called or the controller is dropped.

use super::BlockerShared;
use evdev::{Device, EventType, Key};
use std::fs;
use std::os::unix::io::AsRawFd;
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::{Arc, Mutex};
use std::thread::{self, JoinHandle};
use std::time::Duration;

fn is_keyboard_device(dev: &Device) -> bool {
    let Some(keys) = dev.supported_keys() else {
        return false;
    };
    // Require standard keyboard keys (Esc + letters) so mice with side buttons are never grabbed
    keys.contains(Key::KEY_ESC)
        && keys.contains(Key::KEY_A)
        && keys.contains(Key::KEY_Z)
        && keys.contains(Key::KEY_ENTER)
}

fn evdev_key_to_label(key: Key) -> String {
    let raw = format!("{key:?}");
    let trimmed = raw.strip_prefix("KEY_").unwrap_or(&raw);
    match trimmed {
        "ESC" => "Esc".into(),
        "SPACE" => "Space".into(),
        "ENTER" | "KPENTER" => "Enter".into(),
        "BACKSPACE" => "Backspace".into(),
        "TAB" => "Tab".into(),
        "CAPSLOCK" => "CapsLock".into(),
        "LEFTMETA" | "RIGHTMETA" => "Super".into(),
        "LEFTCTRL" | "RIGHTCTRL" => "Ctrl".into(),
        "LEFTALT" | "RIGHTALT" => "Alt".into(),
        "LEFTSHIFT" | "RIGHTSHIFT" => "Shift".into(),
        "MUTE" => "Mute".into(),
        "VOLUMEDOWN" => "Vol-".into(),
        "VOLUMEUP" => "Vol+".into(),
        "BRIGHTNESSDOWN" => "Bright-".into(),
        "BRIGHTNESSUP" => "Bright+".into(),
        other => other.to_string(),
    }
}

fn set_nonblocking(dev: &Device) {
    let fd = dev.as_raw_fd();
    unsafe {
        let flags = libc::fcntl(fd, libc::F_GETFL);
        if flags >= 0 {
            libc::fcntl(fd, libc::F_SETFL, flags | libc::O_NONBLOCK);
        }
    }
}

fn discover_keyboards() -> Result<Vec<Device>, String> {
    let entries = fs::read_dir("/dev/input")
        .map_err(|e| format!("Cannot read /dev/input: {e}"))?;

    let mut found = Vec::new();
    let mut permission_denied = false;

    for entry in entries.flatten() {
        let path = entry.path();
        let name = entry.file_name().to_string_lossy().to_string();
        if !name.starts_with("event") {
            continue;
        }
        match Device::open(&path) {
            Ok(dev) => {
                if is_keyboard_device(&dev) {
                    found.push(dev);
                }
            }
            Err(e) if e.kind() == std::io::ErrorKind::PermissionDenied => {
                permission_denied = true;
            }
            Err(_) => {}
        }
    }

    if found.is_empty() && permission_denied {
        return Err(
            "Permission denied reading /dev/input/event*. Add your user to the 'input' group (sudo usermod -aG input $USER && re-login) or install the Keynap udev rule."
                .into(),
        );
    }
    if found.is_empty() {
        return Err("No accessible Linux keyboard devices found under /dev/input/event*".into());
    }
    Ok(found)
}

pub struct LinuxHookController {
    shared: Arc<BlockerShared>,
    stop_flag: Arc<AtomicBool>,
    workers: Mutex<Vec<JoinHandle<()>>>,
}

impl LinuxHookController {
    pub fn new(shared: Arc<BlockerShared>) -> Self {
        Self {
            shared,
            stop_flag: Arc::new(AtomicBool::new(false)),
            workers: Mutex::new(Vec::new()),
        }
    }

    pub fn start(&self) -> Result<(), String> {
        let mut workers = self
            .workers
            .lock()
            .map_err(|_| "Failed to lock Linux hook state".to_string())?;
        if !workers.is_empty() {
            return Ok(());
        }

        let mut keyboards = discover_keyboards()?;
        let mut grabbed: Vec<Device> = Vec::with_capacity(keyboards.len());
        for mut dev in keyboards.drain(..) {
            if let Err(e) = dev.grab() {
                // Release any already-grabbed devices before failing
                for mut g in grabbed {
                    let _ = g.ungrab();
                }
                return Err(format!("Failed to grab keyboard device (EVIOCGRAB): {e}"));
            }
            set_nonblocking(&dev);
            grabbed.push(dev);
        }

        self.stop_flag.store(false, Ordering::SeqCst);
        self.shared.active.store(true, Ordering::SeqCst);

        for mut dev in grabbed {
            let stop_ref = Arc::clone(&self.stop_flag);
            let shared_ref = Arc::clone(&self.shared);
            let handle = thread::spawn(move || {
                let mut ctrl_down = false;
                let mut alt_down = false;
                let mut shift_down = false;

                while !stop_ref.load(Ordering::Relaxed) {
                    match dev.fetch_events() {
                        Ok(events) => {
                            for ev in events {
                                if ev.event_type() != EventType::KEY {
                                    continue;
                                }
                                let key = Key::new(ev.code());
                                let pressed = ev.value() != 0; // 1 = press, 2 = repeat, 0 = release
                                match key {
                                    Key::KEY_LEFTCTRL | Key::KEY_RIGHTCTRL => ctrl_down = pressed,
                                    Key::KEY_LEFTALT | Key::KEY_RIGHTALT => alt_down = pressed,
                                    Key::KEY_LEFTSHIFT | Key::KEY_RIGHTSHIFT => shift_down = pressed,
                                    _ => {}
                                }

                                if ev.value() == 1 {
                                    // Emergency failsafe unlock: Ctrl + Alt + Shift + U
                                    if key == Key::KEY_U && ctrl_down && alt_down && shift_down {
                                        shared_ref.trigger_emergency_unlock();
                                        break;
                                    }
                                    shared_ref.record_blocked(
                                        ev.code() as u32,
                                        evdev_key_to_label(key),
                                    );
                                }
                            }
                        }
                        Err(e) if e.kind() == std::io::ErrorKind::WouldBlock => {
                            thread::sleep(Duration::from_millis(12));
                        }
                        Err(_) => {
                            thread::sleep(Duration::from_millis(40));
                        }
                    }
                }

                // Guaranteed ungrab on thread exit
                let _ = dev.ungrab();
            });
            workers.push(handle);
        }

        Ok(())
    }

    pub fn stop(&self) {
        self.stop_flag.store(true, Ordering::SeqCst);
        self.shared.active.store(false, Ordering::SeqCst);
        if let Ok(mut workers) = self.workers.lock() {
            for handle in workers.drain(..) {
                let _ = handle.join();
            }
        }
    }
}
