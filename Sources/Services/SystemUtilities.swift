import Foundation
import AppKit
import Carbon
import IOKit.pwr_mgt
import ServiceManagement
import UserNotifications

// MARK: - Subtle Tactile Haptic Feedback (Force Touch Trackpad)

@MainActor
enum HapticFeedback {
    static func performLockChange() {
        NSHapticFeedbackManager.defaultPerformer.perform(.generic, performanceTime: .now)
    }
}

// MARK: - Display Sleep Prevention for Screen Cleaning (IOPMAssertion)

@MainActor
final class DisplaySleepAssertion {
    private var assertionID: IOPMAssertionID = 0
    private var isActive: Bool = false

    func acquire(reason: String = "Keynap screen cleaning session") {
        guard !isActive else { return }
        var id: IOPMAssertionID = 0
        let status = IOPMAssertionCreateWithName(
            kIOPMAssertionTypePreventUserIdleDisplaySleep as CFString,
            IOPMAssertionLevel(kIOPMAssertionLevelOn),
            reason as CFString,
            &id
        )
        if status == kIOReturnSuccess {
            assertionID = id
            isActive = true
        }
    }

    func release() {
        guard isActive else { return }
        IOPMAssertionRelease(assertionID)
        assertionID = 0
        isActive = false
    }

    deinit {
        if isActive {
            IOPMAssertionRelease(assertionID)
        }
    }
}

// MARK: - Launch at Login (SMAppService)

enum LaunchAtLoginStatus: Equatable {
    case enabled
    case requiresApproval
    case disabled
}

@MainActor
enum LaunchAtLoginManager {
    static var isBundledApp: Bool {
        Bundle.main.bundleURL.pathExtension == "app" && Bundle.main.bundleIdentifier != nil
    }

    static var currentStatus: LaunchAtLoginStatus {
        guard isBundledApp else { return .disabled }
        if #available(macOS 13.0, *) {
            switch SMAppService.mainApp.status {
            case .enabled:
                return .enabled
            case .requiresApproval:
                return .requiresApproval
            case .notRegistered, .notFound:
                return .disabled
            @unknown default:
                return .disabled
            }
        }
        return .disabled
    }

    static var isEnabled: Bool {
        let s = currentStatus
        return s == .enabled || s == .requiresApproval
    }

    @discardableResult
    static func setEnabled(_ enabled: Bool) -> LaunchAtLoginStatus {
        guard #available(macOS 13.0, *), isBundledApp else {
            return enabled ? .enabled : .disabled
        }
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            // Fall through and inspect live status (macOS may report .requiresApproval)
        }
        return currentStatus
    }

    static func openLoginItemsSettings() {
        if #available(macOS 13.0, *) {
            SMAppService.openSystemSettingsLoginItems()
        }
    }
}

// MARK: - Dock Visibility Policy

@MainActor
enum DockIconManager {
    static func apply(hideDockIcon: Bool) {
        let policy: NSApplication.ActivationPolicy = hideDockIcon ? .accessory : .regular
        if NSApp.activationPolicy() != policy {
            NSApp.setActivationPolicy(policy)
        }
    }
}

// MARK: - macOS Focus / Do Not Disturb via Shortcuts CLI (Optional, non-blocking)

enum ShortcutsFocusModeBridge {
    static let onShortcutName = "Keynap Focus On"
    static let offShortcutName = "Keynap Focus Off"

    static func setFocusMode(active: Bool) {
        let name = active ? onShortcutName : offShortcutName
        DispatchQueue.global(qos: .utility).async {
            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: "/usr/bin/shortcuts")
            proc.arguments = ["run", name]
            proc.standardOutput = Pipe()
            proc.standardError = Pipe()
            try? proc.run()
        }
    }
}

// MARK: - System Idle Time Detector (for optional Focus Idle Auto-Pause)

enum SystemIdleDetector {
    static func secondsSinceLastInput() -> TimeInterval {
        CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: CGEventType(rawValue: ~0) ?? .null)
    }
}

// MARK: - User-Customizable Shortcut + Common Shortcut Conflict Guard

struct CustomShortcut: Equatable, Codable {
    var keyCode: UInt32
    var carbonModifiers: UInt32

    /// Safe, non-conflicting default: ⌃⌥⌘C (Control + Option + Command + C)
    static let defaultClean = CustomShortcut(
        keyCode: UInt32(kVK_ANSI_C),
        carbonModifiers: UInt32(controlKey | optionKey | cmdKey)
    )

    static func carbonModifiers(from flags: NSEvent.ModifierFlags) -> UInt32 {
        var mask: UInt32 = 0
        if flags.contains(.command) { mask |= UInt32(cmdKey) }
        if flags.contains(.option)  { mask |= UInt32(optionKey) }
        if flags.contains(.control) { mask |= UInt32(controlKey) }
        if flags.contains(.shift)   { mask |= UInt32(shiftKey) }
        return mask
    }

    var modifierCount: Int {
        var c = 0
        if (carbonModifiers & UInt32(controlKey)) != 0 { c += 1 }
        if (carbonModifiers & UInt32(optionKey))  != 0 { c += 1 }
        if (carbonModifiers & UInt32(shiftKey))   != 0 { c += 1 }
        if (carbonModifiers & UInt32(cmdKey))     != 0 { c += 1 }
        return c
    }

    var displayString: String {
        var out = ""
        if (carbonModifiers & UInt32(controlKey)) != 0 { out += "⌃" }
        if (carbonModifiers & UInt32(optionKey))  != 0 { out += "⌥" }
        if (carbonModifiers & UInt32(shiftKey))   != 0 { out += "⇧" }
        if (carbonModifiers & UInt32(cmdKey))     != 0 { out += "⌘" }
        out += Self.keyLabel(for: keyCode)
        return out
    }

    static func keyLabel(for keyCode: UInt32) -> String {
        switch Int(keyCode) {
        case kVK_ANSI_A: return "A"
        case kVK_ANSI_B: return "B"
        case kVK_ANSI_C: return "C"
        case kVK_ANSI_D: return "D"
        case kVK_ANSI_E: return "E"
        case kVK_ANSI_F: return "F"
        case kVK_ANSI_G: return "G"
        case kVK_ANSI_H: return "H"
        case kVK_ANSI_I: return "I"
        case kVK_ANSI_J: return "J"
        case kVK_ANSI_K: return "K"
        case kVK_ANSI_L: return "L"
        case kVK_ANSI_M: return "M"
        case kVK_ANSI_N: return "N"
        case kVK_ANSI_O: return "O"
        case kVK_ANSI_P: return "P"
        case kVK_ANSI_Q: return "Q"
        case kVK_ANSI_R: return "R"
        case kVK_ANSI_S: return "S"
        case kVK_ANSI_T: return "T"
        case kVK_ANSI_U: return "U"
        case kVK_ANSI_V: return "V"
        case kVK_ANSI_W: return "W"
        case kVK_ANSI_X: return "X"
        case kVK_ANSI_Y: return "Y"
        case kVK_ANSI_Z: return "Z"
        case kVK_ANSI_0: return "0"
        case kVK_ANSI_1: return "1"
        case kVK_ANSI_2: return "2"
        case kVK_ANSI_3: return "3"
        case kVK_ANSI_4: return "4"
        case kVK_ANSI_5: return "5"
        case kVK_ANSI_6: return "6"
        case kVK_ANSI_7: return "7"
        case kVK_ANSI_8: return "8"
        case kVK_ANSI_9: return "9"
        case kVK_ANSI_Minus: return "-"
        case kVK_ANSI_Equal: return "="
        case kVK_ANSI_LeftBracket: return "["
        case kVK_ANSI_RightBracket: return "]"
        case kVK_ANSI_Semicolon: return ";"
        case kVK_ANSI_Quote: return "'"
        case kVK_ANSI_Comma: return ","
        case kVK_ANSI_Period: return "."
        case kVK_ANSI_Slash: return "/"
        case kVK_ANSI_Backslash: return "\\"
        case kVK_ANSI_Grave: return "`"
        case kVK_F1: return "F1"
        case kVK_F2: return "F2"
        case kVK_F3: return "F3"
        case kVK_F4: return "F4"
        case kVK_F5: return "F5"
        case kVK_F6: return "F6"
        case kVK_F7: return "F7"
        case kVK_F8: return "F8"
        case kVK_F9: return "F9"
        case kVK_F10: return "F10"
        case kVK_F11: return "F11"
        case kVK_F12: return "F12"
        default: return "?"
        }
    }

    static func isFunctionKey(_ keyCode: UInt32) -> Bool {
        let fKeys: Set<Int> = [
            kVK_F1, kVK_F2, kVK_F3, kVK_F4, kVK_F5, kVK_F6,
            kVK_F7, kVK_F8, kVK_F9, kVK_F10, kVK_F11, kVK_F12
        ]
        return fKeys.contains(Int(keyCode))
    }

    enum ValidationResult: Equatable {
        case valid
        case needsSafeModifiers
        case reservedCommonShortcut
        case conflictsWithKeynap
    }

    /// Prevents binding single keys, Shift-only keys, universal macOS/editor shortcuts (⌘C/V/W/Q/Space/Tab, ⌘⇧3/4/5, ⌃⌘Q, etc.),
    /// and Keynap's own built-in shortcuts (⌥⌘K / ⌥⌘P / ⌥⌘E).
    static func validate(_ shortcut: CustomShortcut) -> ValidationResult {
        let kc = Int(shortcut.keyCode)
        let mods = shortcut.carbonModifiers
        let hasCmd = (mods & UInt32(cmdKey)) != 0
        let hasOpt = (mods & UInt32(optionKey)) != 0
        let hasCtrl = (mods & UInt32(controlKey)) != 0
        let hasShift = (mods & UInt32(shiftKey)) != 0

        // Never allow Esc, Space, Tab, Return, Delete, or unknown key codes
        let forbiddenKeys: Set<Int> = [
            kVK_Escape, kVK_Space, kVK_Tab, kVK_Return, kVK_Delete, kVK_ForwardDelete
        ]
        if forbiddenKeys.contains(kc) || keyLabel(for: shortcut.keyCode) == "?" {
            return .reservedCommonShortcut
        }

        // Must have at least 2 modifiers (including ⌘, ⌃, or ⌥) OR (1 modifier + F1-F12)
        // This automatically protects ALL single-modifier common shortcuts like ⌘C/V/X/Z/S/W/Q/T/N/R/F/P/H/M and ⌃C/Z/A/E!
        let hasPrimaryMod = hasCmd || hasCtrl || hasOpt
        if !hasPrimaryMod {
            return .needsSafeModifiers
        }
        if isFunctionKey(shortcut.keyCode) {
            // F-key with at least one primary modifier is safe
        } else if shortcut.modifierCount < 2 {
            return .reservedCommonShortcut
        }

        // Block common 2-modifier macOS system & app shortcuts
        let cmdShift = UInt32(cmdKey | shiftKey)
        let ctrlCmd = UInt32(controlKey | cmdKey)
        let optCmd = UInt32(optionKey | cmdKey)

        // ⌘⇧ + 3/4/5 (Screenshots), Z (Redo), N/T/W/P/C/V/A/S/F/G/H/O (Common app combos)
        let reservedCmdShift: Set<Int> = [
            kVK_ANSI_3, kVK_ANSI_4, kVK_ANSI_5, kVK_ANSI_6,
            kVK_ANSI_Z, kVK_ANSI_N, kVK_ANSI_T, kVK_ANSI_W, kVK_ANSI_P,
            kVK_ANSI_C, kVK_ANSI_V, kVK_ANSI_A, kVK_ANSI_S, kVK_ANSI_F,
            kVK_ANSI_G, kVK_ANSI_H, kVK_ANSI_O, kVK_ANSI_K, kVK_ANSI_L
        ]
        if mods == cmdShift && reservedCmdShift.contains(kc) {
            return .reservedCommonShortcut
        }

        // ⌃⌘Q (Lock Mac), ⌃⌘F (Fullscreen), ⌃⌘D (Dictionary)
        if mods == ctrlCmd && [kVK_ANSI_Q, kVK_ANSI_F, kVK_ANSI_D].contains(kc) {
            return .reservedCommonShortcut
        }

        // ⌥⌘D (Hide Dock), ⌥⌘H (Hide Others), ⌥⌘M (Minimize All), ⌥⌘W (Close All), ⌥⌘I (DevTools), ⌥⌘C (Copy Style)
        if mods == optCmd && [kVK_ANSI_D, kVK_ANSI_H, kVK_ANSI_M, kVK_ANSI_W, kVK_ANSI_I, kVK_ANSI_C].contains(kc) {
            return .reservedCommonShortcut
        }

        // Block Keynap's own built-in hotkeys (⌥⌘K, ⌥⌘P, ⌥⌘E)
        if mods == optCmd && [kVK_ANSI_K, kVK_ANSI_P, kVK_ANSI_E].contains(kc) {
            return .conflictsWithKeynap
        }

        // Shift + Option only on letters often types special characters on macOS (e.g. ⌥⇧A = Å)
        if !hasCmd && !hasCtrl && hasOpt && hasShift && !isFunctionKey(shortcut.keyCode) {
            return .needsSafeModifiers
        }

        return .valid
    }
}

// MARK: - Global HotKeys (⌥⌘K Toggle Panel, ⌥⌘P Start/Pause Focus, ⌥⌘E End Focus, Custom Clean Shortcut)

@MainActor
final class GlobalHotKeyManager {
    static let panelDisplayShortcut = "⌥⌘K"
    static let focusDisplayShortcut = "⌥⌘P"
    static let endFocusDisplayShortcut = "⌥⌘E"

    var onTogglePanel: (() -> Void)?
    var onToggleFocus: (() -> Void)?
    var onEndFocus: (() -> Void)?
    var onStartClean: (() -> Void)?

    private var panelHotKeyRef: EventHotKeyRef?
    private var focusHotKeyRef: EventHotKeyRef?
    private var endFocusHotKeyRef: EventHotKeyRef?
    private var cleanHotKeyRef: EventHotKeyRef?
    private var eventHandlerRef: EventHandlerRef?
    private var isSuspended: Bool = false

    private var lastPanelEnabled = false
    private var lastFocusEnabled = false
    private var lastEndFocusEnabled = false
    private var lastCleanEnabled = false
    private var lastCleanShortcut = CustomShortcut.defaultClean

    private let signature = OSType(0x4B4E4150) // 'KNAP'
    private let panelID: UInt32 = 1
    private let focusID: UInt32 = 2
    private let endFocusID: UInt32 = 3
    private let cleanID: UInt32 = 4

    deinit {
        if let ref = panelHotKeyRef { UnregisterEventHotKey(ref) }
        if let ref = focusHotKeyRef { UnregisterEventHotKey(ref) }
        if let ref = endFocusHotKeyRef { UnregisterEventHotKey(ref) }
        if let ref = cleanHotKeyRef { UnregisterEventHotKey(ref) }
        if let handler = eventHandlerRef { RemoveEventHandler(handler) }
    }

    func setSuspendedForRecording(_ suspended: Bool) {
        isSuspended = suspended
        if suspended {
            unregisterAll()
        } else {
            applyCurrentRegistration()
        }
    }

    func update(
        panelEnabled: Bool,
        focusEnabled: Bool,
        endFocusEnabled: Bool = false,
        cleanEnabled: Bool = false,
        cleanShortcut: CustomShortcut = .defaultClean
    ) {
        lastPanelEnabled = panelEnabled
        lastFocusEnabled = focusEnabled
        lastEndFocusEnabled = endFocusEnabled
        lastCleanEnabled = cleanEnabled
        lastCleanShortcut = cleanShortcut
        if !isSuspended {
            applyCurrentRegistration()
        }
    }

    private func applyCurrentRegistration() {
        unregisterAll()
        guard lastPanelEnabled || lastFocusEnabled || lastEndFocusEnabled || lastCleanEnabled else { return }

        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )
        let refcon = Unmanaged.passUnretained(self).toOpaque()
        let status = InstallEventHandler(
            GetApplicationEventTarget(),
            { _, event, userData in
                guard let userData, let event else { return noErr }
                var hotKeyID = EventHotKeyID()
                let err = GetEventParameter(
                    event,
                    EventParamName(kEventParamDirectObject),
                    EventParamType(typeEventHotKeyID),
                    nil,
                    MemoryLayout<EventHotKeyID>.size,
                    nil,
                    &hotKeyID
                )
                guard err == noErr else { return noErr }
                let manager = Unmanaged<GlobalHotKeyManager>.fromOpaque(userData).takeUnretainedValue()
                let firedID = hotKeyID.id
                DispatchQueue.main.async {
                    if firedID == 1 {
                        manager.onTogglePanel?()
                    } else if firedID == 2 {
                        manager.onToggleFocus?()
                    } else if firedID == 3 {
                        manager.onEndFocus?()
                    } else if firedID == 4 {
                        manager.onStartClean?()
                    }
                }
                return noErr
            },
            1,
            &eventType,
            refcon,
            &eventHandlerRef
        )
        guard status == noErr else { return }

        let modifiers: UInt32 = UInt32(cmdKey | optionKey)

        if lastPanelEnabled {
            let hkID = EventHotKeyID(signature: signature, id: panelID)
            RegisterEventHotKey(UInt32(kVK_ANSI_K), modifiers, hkID, GetApplicationEventTarget(), 0, &panelHotKeyRef)
        }
        if lastFocusEnabled {
            let hkID = EventHotKeyID(signature: signature, id: focusID)
            RegisterEventHotKey(UInt32(kVK_ANSI_P), modifiers, hkID, GetApplicationEventTarget(), 0, &focusHotKeyRef)
        }
        if lastEndFocusEnabled {
            let hkID = EventHotKeyID(signature: signature, id: endFocusID)
            RegisterEventHotKey(UInt32(kVK_ANSI_E), modifiers, hkID, GetApplicationEventTarget(), 0, &endFocusHotKeyRef)
        }
        if lastCleanEnabled && CustomShortcut.validate(lastCleanShortcut) == .valid {
            let hkID = EventHotKeyID(signature: signature, id: cleanID)
            RegisterEventHotKey(lastCleanShortcut.keyCode, lastCleanShortcut.carbonModifiers, hkID, GetApplicationEventTarget(), 0, &cleanHotKeyRef)
        }
    }

    func unregisterAll() {
        if let ref = panelHotKeyRef {
            UnregisterEventHotKey(ref)
            panelHotKeyRef = nil
        }
        if let ref = focusHotKeyRef {
            UnregisterEventHotKey(ref)
            focusHotKeyRef = nil
        }
        if let ref = endFocusHotKeyRef {
            UnregisterEventHotKey(ref)
            endFocusHotKeyRef = nil
        }
        if let ref = cleanHotKeyRef {
            UnregisterEventHotKey(ref)
            cleanHotKeyRef = nil
        }
        if let handler = eventHandlerRef {
            RemoveEventHandler(handler)
            eventHandlerRef = nil
        }
    }
}

// MARK: - URL Scheme Command Parser (keynap://start?mode=focus|clean, pause, resume, stop, unlock)

enum KeynapURLCommand: Equatable {
    case startFocus(task: String?)
    case startClean(mode: CleaningMode?)
    case pauseFocus
    case resumeFocus
    case stopOrUnlock

    static func parse(url: URL) -> KeynapURLCommand? {
        guard url.scheme?.lowercased() == "keynap" else { return nil }
        let host = (url.host ?? "").lowercased()
        let pathAction = url.path.trimmingCharacters(in: CharacterSet(charactersIn: "/")).lowercased()
        let action = host.isEmpty ? pathAction : host

        let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        let queryItems = components?.queryItems ?? []
        func param(_ name: String) -> String? {
            queryItems.first { $0.name.lowercased() == name }?.value
        }

        switch action {
        case "start":
            let mode = (param("mode") ?? "focus").lowercased()
            if mode == "clean" || mode == "cleaning" {
                let screenStr = param("screen")?.lowercased()
                let parsedMode: CleaningMode?
                switch screenStr {
                case "keyboard": parsedMode = .keyboard
                case "black": parsedMode = .black
                case "white": parsedMode = .white
                case "gray", "grey": parsedMode = .gray
                default: parsedMode = nil
                }
                return .startClean(mode: parsedMode)
            } else {
                let task = param("task")?.trimmingCharacters(in: .whitespacesAndNewlines)
                return .startFocus(task: (task?.isEmpty == false) ? task : nil)
            }
        case "pause":
            return .pauseFocus
        case "resume":
            return .resumeFocus
        case "stop", "unlock", "end":
            return .stopOrUnlock
        default:
            return nil
        }
    }
}

// MARK: - Actionable System Notifications

enum FocusNotificationKind {
    case focusComplete
    case breakComplete
}

@MainActor
protocol FocusNotificationServing: AnyObject {
    var onActionStartBreak: (() -> Void)? { get set }
    var onActionAnotherRound: (() -> Void)? { get set }
    func requestAuthorizationIfNeeded()
    func sendNotification(title: String, body: String, kind: FocusNotificationKind)
}

@MainActor
final class MacFocusNotificationService: NSObject, FocusNotificationServing, UNUserNotificationCenterDelegate {
    var onActionStartBreak: (() -> Void)?
    var onActionAnotherRound: (() -> Void)?

    private var hasConfigured = false

    private enum IDs {
        static let focusCategory = "KEYNAP_FOCUS_COMPLETE"
        static let breakCategory = "KEYNAP_BREAK_COMPLETE"
        static let updateCategory = "KEYNAP_UPDATE_AVAILABLE"
        static let startBreakAction = "KEYNAP_ACTION_START_BREAK"
        static let anotherRoundAction = "KEYNAP_ACTION_ANOTHER_ROUND"
        static let downloadUpdateAction = "KEYNAP_ACTION_DOWNLOAD_UPDATE"
        static let updateURLUserInfoKey = "downloadURL"
    }

    private var isBundledApp: Bool {
        Bundle.main.bundleURL.pathExtension == "app" && Bundle.main.bundleIdentifier != nil
    }

    func requestAuthorizationIfNeeded() {
        guard isBundledApp, !hasConfigured else { return }
        hasConfigured = true

        let center = UNUserNotificationCenter.current()
        center.delegate = self

        let startBreak = UNNotificationAction(
            identifier: IDs.startBreakAction,
            title: L10n.notifActionStartBreak,
            options: [.foreground]
        )
        let anotherRound = UNNotificationAction(
            identifier: IDs.anotherRoundAction,
            title: L10n.notifActionAnotherRound,
            options: [.foreground]
        )
        let downloadUpdate = UNNotificationAction(
            identifier: IDs.downloadUpdateAction,
            title: L10n.notifActionDownloadUpdate,
            options: [.foreground]
        )

        let focusCat = UNNotificationCategory(
            identifier: IDs.focusCategory,
            actions: [startBreak, anotherRound],
            intentIdentifiers: [],
            options: []
        )
        let breakCat = UNNotificationCategory(
            identifier: IDs.breakCategory,
            actions: [anotherRound],
            intentIdentifiers: [],
            options: []
        )
        let updateCat = UNNotificationCategory(
            identifier: IDs.updateCategory,
            actions: [downloadUpdate],
            intentIdentifiers: [],
            options: []
        )

        center.setNotificationCategories([focusCat, breakCat, updateCat])
        center.requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    func sendNotification(title: String, body: String, kind: FocusNotificationKind) {
        guard isBundledApp else { return }
        requestAuthorizationIfNeeded()

        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.categoryIdentifier = (kind == .focusComplete) ? IDs.focusCategory : IDs.breakCategory

        let request = UNNotificationRequest(
            identifier: "com.17nas.keynap.focus.\(UUID().uuidString)",
            content: content,
            trigger: nil
        )
        UNUserNotificationCenter.current().add(request) { _ in }
    }

    func sendUpdateNotification(version: String, downloadURL: String) {
        guard isBundledApp else { return }
        requestAuthorizationIfNeeded()

        let content = UNMutableNotificationContent()
        content.title = L10n.notifUpdateTitle
        content.body = L10n.notifUpdateBody(version)
        content.categoryIdentifier = IDs.updateCategory
        content.userInfo = [IDs.updateURLUserInfoKey: downloadURL]

        let request = UNNotificationRequest(
            identifier: "com.17nas.keynap.update.\(version)",
            content: content,
            trigger: nil
        )
        UNUserNotificationCenter.current().add(request) { _ in }
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner])
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let actionID = response.actionIdentifier
        let userInfo = response.notification.request.content.userInfo
        let catID = response.notification.request.content.categoryIdentifier
        let updateURLStr = userInfo[IDs.updateURLUserInfoKey] as? String
        Task { @MainActor in
            if actionID == IDs.startBreakAction {
                self.onActionStartBreak?()
            } else if actionID == IDs.anotherRoundAction {
                self.onActionAnotherRound?()
            } else if actionID == IDs.downloadUpdateAction ||
                      (catID == IDs.updateCategory && actionID == UNNotificationDefaultActionIdentifier) {
                if let urlStr = updateURLStr, let url = URL(string: urlStr) {
                    NSWorkspace.shared.open(url)
                }
            }
        }
        completionHandler()
    }
}
