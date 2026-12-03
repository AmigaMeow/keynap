mod blocker;
mod overlay;

use blocker::{validate_custom_shortcut, KeyboardBlocker, PlatformInfo};
use serde::{Deserialize, Serialize};
use std::sync::{Arc, Mutex};
use tauri::menu::{Menu, MenuItem};
use tauri::tray::{MouseButton, MouseButtonState, TrayIconBuilder, TrayIconEvent};
use tauri::{AppHandle, Emitter, Manager, State};
use tauri_plugin_global_shortcut::{GlobalShortcutExt, ShortcutState};

const DEFAULT_CLEAN_HOTKEY: &str = "Ctrl+Alt+Shift+C";

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct LockConfig {
    pub surface: String,      // "black" | "white" | "gray"
    pub mode: String,         // "clean" | "break"
    pub duration_sec: u32,    // 0 = unlimited
    pub show_overlay: bool,
}

impl Default for LockConfig {
    fn default() -> Self {
        Self {
            surface: "black".into(),
            mode: "clean".into(),
            duration_sec: 0,
            show_overlay: true,
        }
    }
}

#[derive(Debug, Clone, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct LockStatus {
    pub active: bool,
    pub blocked_count: u64,
    pub last_key: String,
    pub config: LockConfig,
    pub clean_hotkey: String,
}

pub struct AppState {
    pub blocker: Arc<KeyboardBlocker>,
    pub config: Mutex<LockConfig>,
    pub clean_hotkey: Mutex<String>,
}

impl AppState {
    fn new() -> Self {
        Self {
            blocker: Arc::new(KeyboardBlocker::new()),
            config: Mutex::new(LockConfig::default()),
            clean_hotkey: Mutex::new(DEFAULT_CLEAN_HOTKEY.into()),
        }
    }

    fn snapshot(&self) -> LockStatus {
        LockStatus {
            active: self.blocker.is_active(),
            blocked_count: self.blocker.blocked_count(),
            last_key: self.blocker.last_key(),
            config: self
                .config
                .lock()
                .map(|c| c.clone())
                .unwrap_or_default(),
            clean_hotkey: self
                .clean_hotkey
                .lock()
                .map(|h| h.clone())
                .unwrap_or_else(|_| DEFAULT_CLEAN_HOTKEY.into()),
        }
    }
}

fn do_start_lock(app: &AppHandle, state: &AppState, cfg: LockConfig) -> Result<LockStatus, String> {
    if let Ok(mut guard) = state.config.lock() {
        *guard = cfg.clone();
    }
    state.blocker.start()?;
    if cfg.show_overlay {
        overlay::open_overlays(app, &cfg.surface, &cfg.mode, cfg.duration_sec)?;
    }
    let snap = state.snapshot();
    let _ = app.emit("keynap://lock-state", &snap);
    Ok(snap)
}

fn do_stop_lock(app: &AppHandle, state: &AppState) -> LockStatus {
    state.blocker.stop();
    overlay::close_overlays(app);
    let snap = state.snapshot();
    let _ = app.emit("keynap://lock-state", &snap);
    snap
}

#[tauri::command]
fn start_lock(
    app: AppHandle,
    state: State<'_, AppState>,
    config: LockConfig,
) -> Result<LockStatus, String> {
    do_start_lock(&app, &state, config)
}

#[tauri::command]
fn stop_lock(app: AppHandle, state: State<'_, AppState>) -> LockStatus {
    do_stop_lock(&app, &state)
}

#[tauri::command]
fn get_lock_status(state: State<'_, AppState>) -> LockStatus {
    state.snapshot()
}

#[tauri::command]
fn get_platform_info(state: State<'_, AppState>) -> PlatformInfo {
    state.blocker.platform_info()
}

#[tauri::command]
fn set_clean_hotkey(
    app: AppHandle,
    state: State<'_, AppState>,
    shortcut: String,
) -> Result<String, String> {
    let normalized = validate_custom_shortcut(&shortcut)?;
    let previous = state
        .clean_hotkey
        .lock()
        .map(|h| h.clone())
        .unwrap_or_else(|_| DEFAULT_CLEAN_HOTKEY.into());

    let gs = app.global_shortcut();
    let _ = gs.unregister(previous.as_str());

    let app_for_cb = app.clone();
    gs.on_shortcut(normalized.as_str(), move |_app, _shortcut, event| {
        if event.state == ShortcutState::Pressed {
            if let Some(st) = app_for_cb.try_state::<AppState>() {
                if !st.blocker.is_active() {
                    let cfg = st.config.lock().map(|c| c.clone()).unwrap_or_default();
                    let _ = do_start_lock(&app_for_cb, &st, cfg);
                }
            }
        }
    })
    .map_err(|e| format!("Failed to register global shortcut '{normalized}': {e}"))?;

    if let Ok(mut guard) = state.clean_hotkey.lock() {
        *guard = normalized.clone();
    }
    Ok(normalized)
}

fn setup_tray(app: &AppHandle) -> Result<(), Box<dyn std::error::Error>> {
    let open_item = MenuItem::with_id(app, "open", "Open Keynap", true, None::<&str>)?;
    let start_item = MenuItem::with_id(app, "start_clean", "Start Screen Clean", true, None::<&str>)?;
    let stop_item = MenuItem::with_id(app, "stop_lock", "Unlock Keyboard", true, None::<&str>)?;
    let quit_item = MenuItem::with_id(app, "quit", "Quit Keynap", true, None::<&str>)?;
    let menu = Menu::with_items(app, &[&open_item, &start_item, &stop_item, &quit_item])?;

    let mut tray_builder = TrayIconBuilder::new()
        .menu(&menu)
        .tooltip("Keynap — Keyboard & Screen Clean Lock")
        .on_menu_event(|app, event| match event.id.as_ref() {
            "open" => {
                if let Some(win) = app.get_webview_window("main") {
                    let _ = win.show();
                    let _ = win.set_focus();
                }
            }
            "start_clean" => {
                if let Some(st) = app.try_state::<AppState>() {
                    let cfg = st.config.lock().map(|c| c.clone()).unwrap_or_default();
                    let _ = do_start_lock(app, &st, cfg);
                }
            }
            "stop_lock" => {
                if let Some(st) = app.try_state::<AppState>() {
                    let _ = do_stop_lock(app, &st);
                }
            }
            "quit" => {
                if let Some(st) = app.try_state::<AppState>() {
                    let _ = do_stop_lock(app, &st);
                }
                app.exit(0);
            }
            _ => {}
        })
        .on_tray_icon_event(|tray, event| {
            if let TrayIconEvent::Click {
                button: MouseButton::Left,
                button_state: MouseButtonState::Up,
                ..
            } = event
            {
                let app = tray.app_handle();
                if let Some(win) = app.get_webview_window("main") {
                    if win.is_visible().unwrap_or(false) {
                        let _ = win.hide();
                    } else {
                        let _ = win.show();
                        let _ = win.set_focus();
                    }
                }
            }
        });

    if let Some(icon) = app.default_window_icon() {
        tray_builder = tray_builder.icon(icon.clone());
    }

    tray_builder.build(app)?;
    Ok(())
}

#[cfg_attr(mobile, tauri::mobile_entry_point)]
pub fn run() {
    let app_state = AppState::new();

    tauri::Builder::default()
        .plugin(tauri_plugin_global_shortcut::Builder::new().build())
        .manage(app_state)
        .setup(|app| {
            let handle = app.handle().clone();
            let state = app.state::<AppState>();

            // Wire live blocked-key & emergency-unlock callbacks from hook thread to UI
            let emit_handle = handle.clone();
            let unlock_handle = handle.clone();
            state.blocker.set_callbacks(
                Arc::new(move |evt| {
                    let _ = emit_handle.emit("keynap://blocked-key", &evt);
                }),
                Arc::new(move || {
                    if let Some(st) = unlock_handle.try_state::<AppState>() {
                        let _ = do_stop_lock(&unlock_handle, &st);
                    }
                }),
            );

            // Register default one-key Start Cleaning hotkey (best-effort)
            let shortcut_handle = handle.clone();
            let _ = handle.global_shortcut().on_shortcut(
                DEFAULT_CLEAN_HOTKEY,
                move |_app, _shortcut, event| {
                    if event.state == ShortcutState::Pressed {
                        if let Some(st) = shortcut_handle.try_state::<AppState>() {
                            if !st.blocker.is_active() {
                                let cfg = st.config.lock().map(|c| c.clone()).unwrap_or_default();
                                let _ = do_start_lock(&shortcut_handle, &st, cfg);
                            }
                        }
                    }
                },
            );

            let _ = setup_tray(&handle);
            Ok(())
        })
        .invoke_handler(tauri::generate_handler![
            start_lock,
            stop_lock,
            get_lock_status,
            get_platform_info,
            set_clean_hotkey,
        ])
        .run(tauri::generate_context!())
        .expect("error while running Keynap Desktop");
}
