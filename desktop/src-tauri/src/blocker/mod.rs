//! Platform-agnostic keyboard blocking interface + shared lock telemetry.
//!
//! - On Windows: backed by Win32 `SetWindowsHookExW(WH_KEYBOARD_LL)` + `SetThreadExecutionState`.
//! - On Linux (planned): backed by `evdev` `EVIOCGRAB` (Wayland + X11) with X11 fallback.
//! - On other dev hosts (e.g. macOS during cross-platform development): safe simulation stub so
//!   `cargo check` and `cargo test` succeed cleanly without Windows headers.

use serde::Serialize;
use std::sync::atomic::{AtomicBool, AtomicU64, Ordering};
use std::sync::{Arc, Mutex};

#[cfg(windows)]
mod windows_impl;

#[cfg(target_os = "linux")]
mod linux_impl;

#[cfg(not(any(windows, target_os = "linux")))]
mod stub_impl;

#[derive(Debug, Clone, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct BlockedKeyEvent {
    pub vk_code: u32,
    pub key_label: String,
    pub total_blocked: u64,
}

#[derive(Debug, Clone, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct PlatformInfo {
    pub os: String,
    pub backend: String,
    pub blocks_win_key: bool,
    pub blocks_media_keys: bool,
    pub keeps_mouse_active: bool,
    pub emergency_shortcut: String,
    pub os_reserved_note: String,
}

pub type BlockedKeyCallback = Arc<dyn Fn(BlockedKeyEvent) + Send + Sync + 'static>;
pub type EmergencyUnlockCallback = Arc<dyn Fn() + Send + Sync + 'static>;

/// Shared runtime state accessible from the low-level hook thread and Tauri commands.
pub struct BlockerShared {
    pub active: AtomicBool,
    pub blocked_count: AtomicU64,
    pub last_key: Mutex<String>,
    pub on_blocked: Mutex<Option<BlockedKeyCallback>>,
    pub on_emergency_unlock: Mutex<Option<EmergencyUnlockCallback>>,
}

impl BlockerShared {
    pub fn new() -> Self {
        Self {
            active: AtomicBool::new(false),
            blocked_count: AtomicU64::new(0),
            last_key: Mutex::new(String::new()),
            on_blocked: Mutex::new(None),
            on_emergency_unlock: Mutex::new(None),
        }
    }

    pub fn reset_counters(&self) {
        self.blocked_count.store(0, Ordering::SeqCst);
        if let Ok(mut k) = self.last_key.lock() {
            k.clear();
        }
    }

    #[allow(dead_code)]
    pub fn record_blocked(&self, vk_code: u32, label: String) -> u64 {
        let total = self.blocked_count.fetch_add(1, Ordering::SeqCst) + 1;
        if let Ok(mut k) = self.last_key.lock() {
            *k = label.clone();
        }
        if let Ok(guard) = self.on_blocked.lock() {
            if let Some(cb) = guard.as_ref() {
                cb(BlockedKeyEvent {
                    vk_code,
                    key_label: label,
                    total_blocked: total,
                });
            }
        }
        total
    }

    #[allow(dead_code)]
    pub fn trigger_emergency_unlock(&self) {
        if let Ok(guard) = self.on_emergency_unlock.lock() {
            if let Some(cb) = guard.as_ref() {
                cb();
            }
        }
    }
}

pub struct KeyboardBlocker {
    shared: Arc<BlockerShared>,
    #[cfg(windows)]
    inner: windows_impl::WindowsHookController,
    #[cfg(target_os = "linux")]
    inner: linux_impl::LinuxHookController,
    #[cfg(not(any(windows, target_os = "linux")))]
    inner: stub_impl::StubHookController,
}

impl KeyboardBlocker {
    pub fn new() -> Self {
        let shared = Arc::new(BlockerShared::new());
        Self {
            #[cfg(windows)]
            inner: windows_impl::WindowsHookController::new(Arc::clone(&shared)),
            #[cfg(target_os = "linux")]
            inner: linux_impl::LinuxHookController::new(Arc::clone(&shared)),
            #[cfg(not(any(windows, target_os = "linux")))]
            inner: stub_impl::StubHookController::new(Arc::clone(&shared)),
            shared,
        }
    }

    pub fn set_callbacks(
        &self,
        on_blocked: BlockedKeyCallback,
        on_emergency_unlock: EmergencyUnlockCallback,
    ) {
        if let Ok(mut g) = self.shared.on_blocked.lock() {
            *g = Some(on_blocked);
        }
        if let Ok(mut g) = self.shared.on_emergency_unlock.lock() {
            *g = Some(on_emergency_unlock);
        }
    }

    pub fn start(&self) -> Result<(), String> {
        if self.is_active() {
            return Ok(());
        }
        self.shared.reset_counters();
        self.inner.start()
    }

    pub fn stop(&self) {
        self.inner.stop();
    }

    pub fn is_active(&self) -> bool {
        self.shared.active.load(Ordering::SeqCst)
    }

    pub fn blocked_count(&self) -> u64 {
        self.shared.blocked_count.load(Ordering::SeqCst)
    }

    pub fn last_key(&self) -> String {
        self.shared
            .last_key
            .lock()
            .map(|g| g.clone())
            .unwrap_or_default()
    }

    pub fn platform_info(&self) -> PlatformInfo {
        #[cfg(windows)]
        {
            PlatformInfo {
                os: "windows".into(),
                backend: "Win32 WH_KEYBOARD_LL + SetThreadExecutionState".into(),
                blocks_win_key: true,
                blocks_media_keys: true,
                keeps_mouse_active: true,
                emergency_shortcut: "Ctrl+Alt+Shift+U".into(),
                os_reserved_note:
                    "Blocks all keyboard keys (including Win, Alt+Tab, F1-F12 & media keys). Only Ctrl+Alt+Del (SAS) is reserved by the Windows kernel.".into(),
            }
        }
        #[cfg(target_os = "linux")]
        {
            PlatformInfo {
                os: "linux".into(),
                backend: "Linux evdev EVIOCGRAB (Wayland + X11)".into(),
                blocks_win_key: true,
                blocks_media_keys: true,
                keeps_mouse_active: true,
                emergency_shortcut: "Ctrl+Alt+Shift+U".into(),
                os_reserved_note:
                    "Exclusively grabs keyboard /dev/input/event* devices on both Wayland and X11 while keeping mouse & touchpad active. Requires membership in the 'input' group (or Keynap udev rule).".into(),
            }
        }
        #[cfg(not(any(windows, target_os = "linux")))]
        {
            PlatformInfo {
                os: std::env::consts::OS.into(),
                backend: "Development Stub (Win32 WH_KEYBOARD_LL / Linux evdev)".into(),
                blocks_win_key: false,
                blocks_media_keys: false,
                keeps_mouse_active: true,
                emergency_shortcut: "Ctrl+Alt+Shift+U".into(),
                os_reserved_note:
                    "Running host development stub. Compile on Windows or Linux to activate native keyboard blocking.".into(),
            }
        }
    }
}

impl Drop for KeyboardBlocker {
    fn drop(&mut self) {
        self.stop();
    }
}

/// Maps Win32 Virtual-Key codes to crisp keycap labels for live HUD feedback.
#[allow(dead_code)]
pub fn vk_code_to_label(vk: u32) -> String {
    match vk {
        0x08 => "Backspace".into(),
        0x09 => "Tab".into(),
        0x0D => "Enter".into(),
        0x10 | 0xA0 | 0xA1 => "Shift".into(),
        0x11 | 0xA2 | 0xA3 => "Ctrl".into(),
        0x12 | 0xA4 | 0xA5 => "Alt".into(),
        0x14 => "CapsLock".into(),
        0x1B => "Esc".into(),
        0x20 => "Space".into(),
        0x25 => "Left".into(),
        0x26 => "Up".into(),
        0x27 => "Right".into(),
        0x28 => "Down".into(),
        0x2C => "PrtSc".into(),
        0x2E => "Delete".into(),
        0x5B | 0x5C => "Win".into(),
        0x30..=0x39 => ((vk as u8) as char).to_string(),
        0x41..=0x5A => ((vk as u8) as char).to_string(),
        0x70..=0x7B => format!("F{}", vk - 0x6F),
        0xAD => "Mute".into(),
        0xAE => "Vol-".into(),
        0xAF => "Vol+".into(),
        0xB0 => "Next".into(),
        0xB1 => "Prev".into(),
        0xB3 => "Play/Pause".into(),
        _ => format!("Key 0x{:02X}", vk),
    }
}

/// Validates a user-chosen global shortcut string for starting Screen Clean.
/// Rejects bare single keys and core universal OS shortcuts while remaining flexible.
pub fn validate_custom_shortcut(shortcut: &str) -> Result<String, String> {
    let trimmed = shortcut.trim();
    if trimmed.is_empty() {
        return Err("Shortcut cannot be empty".into());
    }
    let parts: Vec<String> = trimmed
        .split('+')
        .map(|p| p.trim().to_string())
        .filter(|p| !p.is_empty())
        .collect();
    if parts.len() < 2 {
        return Err("Include at least one modifier (Ctrl, Alt, or Shift) plus a key".into());
    }
    let normalized = parts.join("+");
    let lower = normalized.to_ascii_lowercase();
    let forbidden = [
        "ctrl+c",
        "ctrl+v",
        "ctrl+x",
        "ctrl+z",
        "ctrl+a",
        "ctrl+s",
        "ctrl+w",
        "alt+f4",
        "alt+tab",
        "ctrl+alt+delete",
        "ctrl+alt+shift+u", // reserved for emergency unlock
    ];
    if forbidden.contains(&lower.as_str()) {
        return Err(format!("'{}' is reserved by the OS or Keynap emergency unlock", normalized));
    }
    Ok(normalized)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn vk_labels_cover_common_and_media_keys() {
        assert_eq!(vk_code_to_label(0x5B), "Win");
        assert_eq!(vk_code_to_label(0x1B), "Esc");
        assert_eq!(vk_code_to_label(0x70), "F1");
        assert_eq!(vk_code_to_label(0x7B), "F12");
        assert_eq!(vk_code_to_label(0xAF), "Vol+");
        assert_eq!(vk_code_to_label(0x43), "C");
    }

    #[test]
    fn custom_shortcut_validation_is_flexible_yet_safe() {
        assert!(validate_custom_shortcut("Ctrl+Alt+C").is_ok());
        assert!(validate_custom_shortcut("Alt+L").is_ok());
        assert!(validate_custom_shortcut("Ctrl+Shift+L").is_ok());
        assert!(validate_custom_shortcut("C").is_err());
        assert!(validate_custom_shortcut("Ctrl+C").is_err());
        assert!(validate_custom_shortcut("Alt+F4").is_err());
        assert!(validate_custom_shortcut("Ctrl+Alt+Shift+U").is_err());
    }

    #[test]
    fn blocker_lifecycle_and_counters_work() {
        let blocker = KeyboardBlocker::new();
        assert!(!blocker.is_active());
        match blocker.start() {
            Ok(()) => {
                assert!(blocker.is_active());
                let count = blocker.shared.record_blocked(0x5B, "Win".into());
                assert_eq!(count, 1);
                assert_eq!(blocker.blocked_count(), 1);
                assert_eq!(blocker.last_key(), "Win");
                blocker.stop();
                assert!(!blocker.is_active());
            }
            Err(err) => {
                // On headless Linux CI runners without /dev/input keyboard devices,
                // start() must fail gracefully with an informative error instead of panicking.
                #[cfg(target_os = "linux")]
                {
                    assert!(
                        err.contains("/dev/input") || err.contains("keyboard"),
                        "Unexpected Linux error: {err}"
                    );
                    let count = blocker.shared.record_blocked(0x5B, "Super".into());
                    assert_eq!(count, 1);
                    assert_eq!(blocker.blocked_count(), 1);
                }
                #[cfg(not(target_os = "linux"))]
                panic!("start should succeed on this platform: {err}");
            }
        }
    }
}
