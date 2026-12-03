# Keynap for Windows (Tauri v2 + Rust `WH_KEYBOARD_LL`)

Universal Keyboard & Screen Cleaning Lock + Focus Timer for Windows, matching [Keynap for Mac](https://github.com/AmigaMeow/keynap).

## Architecture
- **Keyboard Lock Engine (`src-tauri/src/blocker/windows_impl.rs`)**: Dedicated Win32 message-pump thread installing `SetWindowsHookExW(WH_KEYBOARD_LL)` — blocks regular keys, `Win` key, `Alt+Tab`, `Alt+F4`, `F1–F12`, Caps Lock, media/volume keys, and external USB/Bluetooth keyboards while keeping the mouse 100% free for the physical **Slide-to-Unlock** bar.
- **Display Wake Lock**: Calls `SetThreadExecutionState(ES_CONTINUOUS | ES_DISPLAY_REQUIRED)` while locked and restores normal power state on unlock or `Drop`.
- **Failsafe Recovery**: Built-in `Ctrl+Alt+Shift+U` evaluated inside the hook so you can never get stuck. (`Ctrl+Alt+Del` remains Windows kernel-reserved.)
- **Multi-Monitor Overlays (`src-tauri/src/overlay.rs`)**: Covers every connected monitor in Pure Black, Pure White, or Deep Gray.
- **System Tray & Global Hotkey (`src-tauri/src/lib.rs`)**: Tray menu + customizable one-key Start Cleaning shortcut (default `Ctrl+Alt+Shift+C`).
- **Frontend (`src/`)**: React + TypeScript Braun-industrial UI with 8-language auto-detection and physical Slide-to-Unlock.

## Local Development
```bash
npm install
npm run tauri dev      # Run desktop app (full Win32 hook on Windows)
npm run build          # Type-check & build frontend
cd src-tauri && cargo test
```
