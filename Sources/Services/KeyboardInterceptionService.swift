import Foundation
import AppKit
import CoreGraphics
import ApplicationServices
import Carbon

@MainActor
protocol KeyboardInterceptionServing: AnyObject {
    var onKeyBlocked: ((String) -> Void)? { get set }
    var onInterceptionUnexpectedlyLost: (() -> Void)? { get set }
    var onEmergencyEscHoldStateChanged: ((Bool) -> Void)? { get set }
    var onEmergencyEscHoldProgress: ((Double) -> Void)? { get set }
    var onEmergencyEscUnlockTriggered: (() -> Void)? { get set }

    func isAccessibilityTrusted(prompt: Bool) -> Bool
    func hasInputMonitoringAccess() -> Bool
    func openAccessibilitySettings()
    func openInputMonitoringSettings()

    func startInterception() -> Result<TapLayer, CleaningError>
    func stopInterception()
}

/// Temporarily remaps hardware top-row, system, consumer, CapsLock, IME, and Apple-vendor HID usages
/// to NoEvent inside macOS's IOHIDEventSystem via `/usr/bin/hidutil` while locked.
/// - Works without root across Apple, Bluetooth, USB, ANSI/ISO/JIS keyboards on macOS 13–27
/// - Snapshots and restores the user's own pre-existing `UserKeyMapping` (e.g. CapsLock → Esc/Ctrl)
/// - NEVER remaps Esc (0x700000029) so Hold-Esc-3s emergency unlock always functions
/// - Guarantees clean restoration on unlock, sleep, SIGINT/SIGTERM, app termination, and crash recovery
enum HIDSystemKeyBlocker {
    private static let activeFlagKey = "keynap.hidutil.mappingActive"
    private static let savedMappingKey = "keynap.hidutil.savedOriginalMappingJSON"
    private static let noEventDst: UInt64 = 0x700000000

    /// Comprehensive Apple IOHIDUsageTables.h usages for non-text hardware, function, system, media, and vendor keys.
    /// Explicitly EXCLUDES Esc (0x700000029) so Hold-Esc-3s emergency release stays available.
    static let blockedSourceUsages: [UInt64] = [
        // Caps Lock (prevents hardware LED flicker & macOS 中/英 IME switch popup while wiping)
        0x700000039,
        // Standard Keyboard F1..F12 (Page 0x07: 0x3A..0x45)
        0x70000003A, 0x70000003B, 0x70000003C, 0x70000003D,
        0x70000003E, 0x70000003F, 0x700000040, 0x700000041,
        0x700000042, 0x700000043, 0x700000044, 0x700000045,
        // System / PrintScreen / ScrollLock / Pause / ContextMenu / Keyboard Power
        0x700000046, 0x700000047, 0x700000048,
        0x700000065, 0x700000066,
        // Extended F13..F24 (Page 0x07: 0x68..0x73)
        0x700000068, 0x700000069, 0x70000006A, 0x70000006B,
        0x70000006C, 0x70000006D, 0x70000006E, 0x70000006F,
        0x700000070, 0x700000071, 0x700000072, 0x700000073,
        // Keyboard Help / Menu / Mute / Volume Up / Volume Down
        0x700000075, 0x700000076,
        0x70000007F, 0x700000080, 0x700000081,
        // International / Language IME Switch Keys (JIS / Korean / Multi-language keyboards)
        0x700000090, 0x700000091, 0x700000092, 0x700000093, 0x700000094,
        // Generic Desktop (Page 0x01): System Power / Sleep / Wake & Do Not Disturb
        0x100000081, 0x100000082, 0x100000083,
        0x10000009B,
        // Consumer Page (Page 0x0C): Power, Sleep, Brightness, Backlight, Media, Volume, Mission Control, Show Desktop, Launchpad, Spotlight
        0xC00000030, // Consumer Power
        0xC00000032, // Consumer Sleep
        0xC00000040, // Consumer Menu
        0xC0000006F, // Display Brightness Up
        0xC00000070, // Display Brightness Down
        0xC00000079, // Keyboard Backlight Up
        0xC0000007A, // Keyboard Backlight Down
        0xC000000B3, // Fast Forward
        0xC000000B4, // Rewind
        0xC000000B5, // Scan Next Track
        0xC000000B6, // Scan Previous Track
        0xC000000B7, // Stop
        0xC000000B8, // Eject
        0xC000000CC, // Stop / Eject
        0xC000000CD, // Play / Pause
        0xC000000CF, // Voice Command / Dictation / Siri
        0xC000000E2, // Mute
        0xC000000E9, // Volume Up
        0xC000000EA, // Volume Down
        0xC00000183, // AL Consumer Control Config (Music)
        0xC0000018A, // AL Email Reader
        0xC00000192, // AL Calculator
        0xC00000194, // AL Local Machine Browser
        0xC00000196, // AL Internet Browser
        0xC0000019E, // AL Terminal Lock / Screensaver
        0xC0000019F, // AL Control Panel / Settings
        0xC000001A7, // AL Documents
        0xC000001AE, // AL Keyboard Layout / Language
        0xC000001B4, // AL File Browser
        0xC00000201, // AC New
        0xC00000202, // AC Open
        0xC00000203, // AC Close
        0xC00000207, // AC Save
        0xC00000208, // AC Print
        0xC00000221, // AC Search / Spotlight
        0xC00000223, // AC Home
        0xC00000224, // AC Back
        0xC00000225, // AC Forward
        0xC00000226, // AC Stop
        0xC00000227, // AC Refresh
        0xC0000022A, // AC Bookmarks
        0xC00000230, // AC Full Screen View
        0xC00000231, // AC Normal View
        0xC00000232, // AC View Toggle
        0xC00000279, // AC Redo
        0xC0000027A, // AC Undo
        0xC00000289, // AC Reply
        0xC0000028B, // AC Forward Msg
        0xC0000028C, // AC Send
        0xC0000029D, // AC Next Keyboard Layout / Globe
        0xC0000029F, // AC Desktop Show All Windows (Mission Control)
        0xC000002A0, // AC Desktop Show Desktop
        0xC000002A1, // AC Desktop Show All Windows Alt
        0xC000002A2, // AC Desktop Show All Applications (Launchpad)
        0xC000002AC, // AC Soft Key / Emoji
        // Apple Vendor Top Case (Page 0x00FF -> 0xFF << 32)
        0xFF00000003, // Fn / Globe
        0xFF00000004, // Legacy Brightness Up
        0xFF00000005, // Legacy Brightness Down
        0xFF00000008, // Legacy Keyboard Backlight Up
        0xFF00000009, // Legacy Keyboard Backlight Down
        // Apple Vendor Keyboard (Page 0xFF01 -> 0xFF01 << 32)
        0xFF0100000001, // Apple Spotlight
        0xFF0100000002, // Apple Dashboard
        0xFF0100000003, // Apple Function
        0xFF0100000004, // Apple Launchpad
        0xFF010000000B, // Apple Do Not Disturb / Spotlight
        0xFF0100000010, // Apple Expose All / Mission Control
        0xFF0100000011, // Apple Expose Desktop / Show Desktop
        0xFF0100000012, // Apple Expose Application Windows
        0xFF0100000020, // Apple Brightness Up
        0xFF0100000021  // Apple Brightness Down
    ]

    private static let enablePayloadJSON: String = {
        let pairs = blockedSourceUsages.map { src in
            "{\"HIDKeyboardModifierMappingSrc\":\(src),\"HIDKeyboardModifierMappingDst\":\(noEventDst)}"
        }.joined(separator: ",")
        return "{\"UserKeyMapping\":[\(pairs)]}"
    }()

    static func engage() {
        let defaults = UserDefaults.standard
        // Snapshot the user's own pre-existing UserKeyMapping ONLY when transitioning from unlocked → locked
        // so we never clobber personal remaps (e.g. CapsLock → Esc/Control) on unlock!
        if !defaults.bool(forKey: activeFlagKey) {
            let currentJSON = captureCurrentUserMappingPayload()
            defaults.set(currentJSON, forKey: savedMappingKey)
            defaults.set(true, forKey: activeFlagKey)
            defaults.synchronize()
        }
        runHidutil(args: ["property", "--set", enablePayloadJSON])
    }

    static func release() {
        let defaults = UserDefaults.standard
        guard defaults.bool(forKey: activeFlagKey) else { return }
        let restorePayload = defaults.string(forKey: savedMappingKey) ?? "{\"UserKeyMapping\":[]}"
        runHidutil(args: ["property", "--set", restorePayload])
        defaults.set(false, forKey: activeFlagKey)
        defaults.removeObject(forKey: savedMappingKey)
        defaults.synchronize()
    }

    /// Crash recovery on launch: if a prior session was force-killed (SIGKILL) while locked,
    /// immediately restore the user's exact original hardware key mappings on next startup.
    static func recoverIfNeededOnLaunch() {
        if UserDefaults.standard.bool(forKey: activeFlagKey) {
            release()
        }
    }

    /// Parses `hidutil property --get UserKeyMapping` output into a reusable JSON payload string
    /// so user-configured remaps survive Keynap lock/unlock cycles intact.
    static func parseExistingUserMappingPayload(from rawOutput: String) -> String {
        let pattern = #"\{\s*HIDKeyboardModifierMapping(Dst|Src)\s*=\s*(\d+);\s*HIDKeyboardModifierMapping(Dst|Src)\s*=\s*(\d+);\s*\}"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: []) else {
            return "{\"UserKeyMapping\":[]}"
        }
        let nsRange = NSRange(rawOutput.startIndex..., in: rawOutput)
        let matches = regex.matches(in: rawOutput, options: [], range: nsRange)

        var seen = Set<String>()
        var pairs: [String] = []

        for m in matches {
            guard m.numberOfRanges == 5,
                  let k1Range = Range(m.range(at: 1), in: rawOutput),
                  let v1Range = Range(m.range(at: 2), in: rawOutput),
                  let k2Range = Range(m.range(at: 3), in: rawOutput),
                  let v2Range = Range(m.range(at: 4), in: rawOutput),
                  let v1 = UInt64(rawOutput[v1Range]),
                  let v2 = UInt64(rawOutput[v2Range]) else { continue }

            let k1 = String(rawOutput[k1Range])
            let k2 = String(rawOutput[k2Range])
            guard k1 != k2 else { continue }

            let src = (k1 == "Src") ? v1 : v2
            let dst = (k1 == "Dst") ? v1 : v2
            // Never accidentally preserve a stale Keynap NoEvent entry as the "original" user mapping
            if dst == noEventDst { continue }

            let dedupKey = "\(src)->\(dst)"
            if seen.insert(dedupKey).inserted {
                pairs.append("{\"HIDKeyboardModifierMappingSrc\":\(src),\"HIDKeyboardModifierMappingDst\":\(dst)}")
            }
        }
        return "{\"UserKeyMapping\":[\(pairs.joined(separator: ","))]}"
    }

    private static func captureCurrentUserMappingPayload() -> String {
        guard let output = runHidutil(args: ["property", "--get", "UserKeyMapping"]) else {
            return "{\"UserKeyMapping\":[]}"
        }
        return parseExistingUserMappingPayload(from: output)
    }

    @discardableResult
    private static func runHidutil(args: [String]) -> String? {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/hidutil")
        proc.arguments = args
        let stdout = Pipe()
        proc.standardOutput = stdout
        proc.standardError = Pipe()
        do {
            try proc.run()
            let data = stdout.fileHandleForReading.readDataToEndOfFile()
            proc.waitUntilExit()
            return String(data: data, encoding: .utf8)
        } catch {
            return nil
        }
    }
}

/// Production macOS multi-layer keyboard (+ optional safe trackpad-click) interception service:
/// 1. Kernel IOHIDEventSystem UserKeyMapping via `hidutil` for hardware F1–F23, Brightness, Mission Control,
///    Spotlight, Launchpad, Dictation, Do Not Disturb, Media, Volume, and Apple Vendor keys
/// 2. Dual CGEventTap (`.cghidEventTap` + `.cgSessionEventTap`) with clean valid event masks to intercept
///    both hardware HID events and synthetic session events (e.g., from third-party keyboard drivers)
/// 3. Carbon PushSymbolicHotKeyMode(kHIHotKeyModeAllDisabled) + guaranteed PopSymbolicHotKeyMode
/// 4. Genuine Hold-Esc-for-3-seconds emergency unlock detector (swallows Esc while counting, never leaks Esc)
/// 5. Zero keystroke content logging, zero network traffic
@MainActor
final class MacKeyboardInterceptionService: KeyboardInterceptionServing {
    var onKeyBlocked: ((String) -> Void)?
    var onInterceptionUnexpectedlyLost: (() -> Void)?
    var onEmergencyEscHoldStateChanged: ((Bool) -> Void)?
    var onEmergencyEscHoldProgress: ((Double) -> Void)?
    var onEmergencyEscUnlockTriggered: (() -> Void)?

    private var primaryTap: CFMachPort?
    private var primaryRunLoopSource: CFRunLoopSource?
    private var secondaryTap: CFMachPort?
    private var secondaryRunLoopSource: CFRunLoopSource?
    private var hotKeyToken: UnsafeMutableRawPointer?
    private var tapWatchdogTimer: Timer?
    private var isIntercepting: Bool = false

    // Hold Esc (keyCode 53) for 3.0s emergency unlock state
    private var escHoldTimer: Timer?
    private var isHoldingEsc: Bool = false
    private static let escKeyCode: Int64 = 53
    private static let escEmergencyHoldDuration: TimeInterval = 3.0

    func isAccessibilityTrusted(prompt: Bool) -> Bool {
        if prompt {
            let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
            let opts = [key: true] as CFDictionary
            return AXIsProcessTrustedWithOptions(opts)
        }
        return AXIsProcessTrusted()
    }

    func hasInputMonitoringAccess() -> Bool {
        CGPreflightListenEventAccess()
    }

    func openAccessibilitySettings() {
        _ = isAccessibilityTrusted(prompt: true)
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    func openInputMonitoringSettings() {
        _ = CGRequestListenEventAccess()
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent") {
            NSWorkspace.shared.open(url)
        }
    }

    func startInterception() -> Result<TapLayer, CleaningError> {
        guard isAccessibilityTrusted(prompt: false) else {
            return .failure(.permissionRevoked)
        }

        stopInterception()

        // 1. Engage kernel IOHIDEventSystem hardware/top-row/CapsLock/IME block BEFORE attaching CGEventTaps
        //    so the synchronous hidutil call never stalls CFRunLoopGetMain while taps are live.
        HIDSystemKeyBlocker.engage()

        // Strictly keyboard & top-row system events only: mouse/trackpad is NEVER tapped or blocked.
        let mask = Self.buildKeyboardEventMask()

        let refcon = Unmanaged.passUnretained(self).toOpaque()
        let callback: CGEventTapCallBack = { proxy, type, event, userInfo in
            guard let userInfo else { return Unmanaged.passUnretained(event) }
            let service = Unmanaged<MacKeyboardInterceptionService>.fromOpaque(userInfo).takeUnretainedValue()
            return MainActor.assumeIsolated {
                service.handleCGEvent(proxy: proxy, type: type, event: event)
            }
        }

        // 2. Primary tap at HID level (closest to hardware, before WindowServer / Dock / Mission Control)
        let hidTap = CGEvent.tapCreate(
            tap: .cghidEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: callback,
            userInfo: refcon
        )

        // 3. Session-level tap (catches synthetic events posted by user-space utilities and serves as fallback)
        let sessionTap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: callback,
            userInfo: refcon
        )

        let layer: TapLayer
        if let hid = hidTap {
            guard attachTap(hid, isPrimary: true) else {
                if let sess = sessionTap { CFMachPortInvalidate(sess) }
                HIDSystemKeyBlocker.release()
                return .failure(.interceptionStartFailed)
            }
            if let sess = sessionTap {
                _ = attachTap(sess, isPrimary: false)
            }
            layer = .hid
        } else if let sess = sessionTap {
            guard attachTap(sess, isPrimary: true) else {
                HIDSystemKeyBlocker.release()
                return .failure(.interceptionStartFailed)
            }
            layer = .session
        } else {
            HIDSystemKeyBlocker.release()
            return .failure(.interceptionStartFailed)
        }

        isIntercepting = true

        // 4. Suppress macOS symbolic hotkeys while locked (activated by KeyableFloatingPanel foreground focus)
        if hotKeyToken == nil {
            hotKeyToken = PushSymbolicHotKeyMode(OptionBits(kHIHotKeyModeAllDisabled))
        }

        // 5. Watchdog ensures macOS never quietly leaves a tap disabled after timeout or display wakeup
        startTapWatchdog()

        return .success(layer)
    }

    func stopInterception() {
        isIntercepting = false
        tapWatchdogTimer?.invalidate()
        tapWatchdogTimer = nil
        cancelEscHold()

        // Detach event taps first so CFRunLoopGetMain is completely free, then release hotkeys & HID mapping
        detachTap(&primaryTap, &primaryRunLoopSource)
        detachTap(&secondaryTap, &secondaryRunLoopSource)

        if let token = hotKeyToken {
            PopSymbolicHotKeyMode(token)
            hotKeyToken = nil
        }

        HIDSystemKeyBlocker.release()
    }

    private func startTapWatchdog() {
        tapWatchdogTimer?.invalidate()
        tapWatchdogTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.isIntercepting else { return }
                if let tap = self.primaryTap, !CGEvent.tapIsEnabled(tap: tap) {
                    CGEvent.tapEnable(tap: tap, enable: true)
                    if !CGEvent.tapIsEnabled(tap: tap) {
                        self.onInterceptionUnexpectedlyLost?()
                        return
                    }
                }
                if let tap2 = self.secondaryTap, !CGEvent.tapIsEnabled(tap: tap2) {
                    CGEvent.tapEnable(tap: tap2, enable: true)
                }
            }
        }
    }

    private func attachTap(_ tap: CFMachPort, isPrimary: Bool) -> Bool {
        guard let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0) else {
            CFMachPortInvalidate(tap)
            return false
        }
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        guard CGEvent.tapIsEnabled(tap: tap) else {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
            CFRunLoopSourceInvalidate(source)
            CFMachPortInvalidate(tap)
            return false
        }
        if isPrimary {
            primaryTap = tap
            primaryRunLoopSource = source
        } else {
            secondaryTap = tap
            secondaryRunLoopSource = source
        }
        return true
    }

    private func detachTap(_ tapRef: inout CFMachPort?, _ srcRef: inout CFRunLoopSource?) {
        if let tap = tapRef {
            CGEvent.tapEnable(tap: tap, enable: false)
            CFMachPortInvalidate(tap)
            tapRef = nil
        }
        if let src = srcRef {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), src, .commonModes)
            CFRunLoopSourceInvalidate(src)
            srcRef = nil
        }
    }

    // MARK: - Event Masks (Clean, Valid Bitmasks Only)

    private static func buildKeyboardEventMask() -> CGEventMask {
        var mask: CGEventMask = 0
        mask |= (1 << CGEventType.keyDown.rawValue)
        mask |= (1 << CGEventType.keyUp.rawValue)
        mask |= (1 << CGEventType.flagsChanged.rawValue)
        mask |= (1 << 14) // NX_SYSDEFINED (media, brightness, top-row hardware keys)
        return mask
    }

    private func handleCGEvent(proxy: CGEventTapProxy, type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if isIntercepting {
                if let tap = primaryTap {
                    CGEvent.tapEnable(tap: tap, enable: true)
                    if !CGEvent.tapIsEnabled(tap: tap) {
                        onInterceptionUnexpectedlyLost?()
                    }
                }
                if let tap2 = secondaryTap {
                    CGEvent.tapEnable(tap: tap2, enable: true)
                }
            }
            return Unmanaged.passUnretained(event)
        }

        guard isIntercepting else {
            return Unmanaged.passUnretained(event)
        }

        // 1. NX_SYSDEFINED (type 14): swallow all subtypes unconditionally while locked
        if type.rawValue == 14 {
            if let nsEvent = NSEvent(cgEvent: event), nsEvent.subtype.rawValue == 8 {
                let data1 = nsEvent.data1
                let keyCode = (data1 & 0xFFFF0000) >> 16
                let keyFlags = data1 & 0x0000FFFF
                let keyState = (keyFlags & 0xFF00) >> 8
                if keyState == 0x0A {
                    onKeyBlocked?(Self.mediaKeyLabel(keyCode))
                }
            } else {
                onKeyBlocked?(L10n.t("功能键", "Media"))
            }
            return nil
        }

        // 2. Standard keys + Hold-Esc-3s emergency unlock detector (Esc is STILL swallowed!)
        if type == .keyDown {
            let keyCode = event.getIntegerValueField(.keyboardEventKeycode)
            let isRepeat = event.getIntegerValueField(.keyboardEventAutorepeat) != 0
            if keyCode == Self.escKeyCode {
                if !isRepeat {
                    beginEscHold()
                }
                return nil
            }
            if !isRepeat {
                onKeyBlocked?("")
            }
            return nil
        }

        if type == .keyUp {
            let keyCode = event.getIntegerValueField(.keyboardEventKeycode)
            if keyCode == Self.escKeyCode {
                cancelEscHold()
            }
            return nil
        }

        if type == .flagsChanged {
            return nil
        }

        if type.rawValue != 0 {
            onKeyBlocked?("")
            return nil
        }

        return Unmanaged.passUnretained(event)
    }

    private func beginEscHold() {
        cancelEscHold()
        isHoldingEsc = true
        let startedAt = Date()
        onEmergencyEscHoldStateChanged?(true)
        onEmergencyEscHoldProgress?(0.02)

        escHoldTimer = Timer.scheduledTimer(withTimeInterval: 0.03, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.isHoldingEsc, self.isIntercepting else { return }
                let elapsed = Date().timeIntervalSince(startedAt)
                let progress = min(1.0, max(0.0, elapsed / Self.escEmergencyHoldDuration))
                self.onEmergencyEscHoldProgress?(progress)
                if progress >= 1.0 {
                    self.cancelEscHold()
                    self.onEmergencyEscUnlockTriggered?()
                }
            }
        }
    }

    private func cancelEscHold() {
        escHoldTimer?.invalidate()
        escHoldTimer = nil
        if isHoldingEsc {
            isHoldingEsc = false
            onEmergencyEscHoldProgress?(0.0)
            onEmergencyEscHoldStateChanged?(false)
        }
    }

    private static func mediaKeyLabel(_ code: Int) -> String {
        switch code {
        case 0, 1: return L10n.t("音量", "Volume")
        case 2, 3: return L10n.t("亮度", "Brightness")
        case 7: return L10n.t("静音", "Mute")
        case 16, 17, 18, 19, 20: return L10n.t("媒体键", "Media")
        default: return L10n.t("功能键", "Function")
        }
    }
}
