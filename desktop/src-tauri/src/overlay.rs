//! Multi-monitor fullscreen borderless cleaning/break overlay manager.
//!
//! Creates one always-on-top frameless overlay window per connected display so secondary
//! monitors are also covered cleanly in Pure Black, Pure White, or Deep Gray while keeping
//! mouse interaction free for the physical Slide-to-Unlock bar on the primary monitor.

use tauri::{AppHandle, Manager, WebviewUrl, WebviewWindowBuilder};

const OVERLAY_PREFIX: &str = "overlay-";

pub fn open_overlays(app: &AppHandle, surface: &str, mode: &str, duration_sec: u32) -> Result<(), String> {
    close_overlays(app);

    let monitors = app
        .available_monitors()
        .map_err(|e| format!("Failed to enumerate monitors: {e}"))?;

    if monitors.is_empty() {
        return create_single_overlay(app, 0, surface, mode, duration_sec, true, None);
    }

    let primary_name = app
        .primary_monitor()
        .ok()
        .flatten()
        .and_then(|m| m.name().cloned());

    for (idx, monitor) in monitors.iter().enumerate() {
        let is_primary = primary_name
            .as_ref()
            .map(|pn| monitor.name() == Some(pn))
            .unwrap_or(idx == 0);
        create_single_overlay(
            app,
            idx,
            surface,
            mode,
            duration_sec,
            is_primary,
            Some((
                monitor.position().x as f64 / monitor.scale_factor(),
                monitor.position().y as f64 / monitor.scale_factor(),
                monitor.size().width as f64 / monitor.scale_factor(),
                monitor.size().height as f64 / monitor.scale_factor(),
            )),
        )?;
    }

    Ok(())
}

fn create_single_overlay(
    app: &AppHandle,
    index: usize,
    surface: &str,
    mode: &str,
    duration_sec: u32,
    is_primary: bool,
    bounds: Option<(f64, f64, f64, f64)>,
) -> Result<(), String> {
    let label = format!("{OVERLAY_PREFIX}{index}");
    let url = format!(
        "index.html#overlay?surface={}&mode={}&duration={}&primary={}",
        surface,
        mode,
        duration_sec,
        if is_primary { "1" } else { "0" }
    );

    let mut builder = WebviewWindowBuilder::new(app, label, WebviewUrl::App(url.into()))
        .title("Keynap Lock")
        .decorations(false)
        .always_on_top(true)
        .skip_taskbar(true)
        .resizable(false)
        .focused(is_primary);

    if let Some((x, y, w, h)) = bounds {
        builder = builder.position(x, y).inner_size(w, h);
    } else {
        builder = builder.fullscreen(true);
    }

    let win = builder
        .build()
        .map_err(|e| format!("Failed to create overlay window {index}: {e}"))?;

    let _ = win.set_fullscreen(true);
    let _ = win.set_always_on_top(true);
    Ok(())
}

pub fn close_overlays(app: &AppHandle) {
    let labels: Vec<String> = app
        .webview_windows()
        .keys()
        .filter(|k| k.starts_with(OVERLAY_PREFIX))
        .cloned()
        .collect();

    for label in labels {
        if let Some(win) = app.get_webview_window(&label) {
            let _ = win.close();
        }
    }
}
