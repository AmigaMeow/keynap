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

// MARK: - Global HotKeys (⌥⌘K Toggle Panel, ⌥⌘P Start/Pause Focus, ⌥⌘E End Focus)

@MainActor
final class GlobalHotKeyManager {
    static let panelDisplayShortcut = "⌥⌘K"
    static let focusDisplayShortcut = "⌥⌘P"
    static let endFocusDisplayShortcut = "⌥⌘E"

    var onTogglePanel: (() -> Void)?
    var onToggleFocus: (() -> Void)?
    var onEndFocus: (() -> Void)?

    private var panelHotKeyRef: EventHotKeyRef?
    private var focusHotKeyRef: EventHotKeyRef?
    private var endFocusHotKeyRef: EventHotKeyRef?
    private var eventHandlerRef: EventHandlerRef?

    private let signature = OSType(0x4B4E4150) // 'KNAP'
    private let panelID: UInt32 = 1
    private let focusID: UInt32 = 2
    private let endFocusID: UInt32 = 3

    deinit {
        if let ref = panelHotKeyRef { UnregisterEventHotKey(ref) }
        if let ref = focusHotKeyRef { UnregisterEventHotKey(ref) }
        if let ref = endFocusHotKeyRef { UnregisterEventHotKey(ref) }
        if let handler = eventHandlerRef { RemoveEventHandler(handler) }
    }

    func update(panelEnabled: Bool, focusEnabled: Bool, endFocusEnabled: Bool = false) {
        unregisterAll()
        guard panelEnabled || focusEnabled || endFocusEnabled else { return }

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

        if panelEnabled {
            let hkID = EventHotKeyID(signature: signature, id: panelID)
            RegisterEventHotKey(UInt32(kVK_ANSI_K), modifiers, hkID, GetApplicationEventTarget(), 0, &panelHotKeyRef)
        }
        if focusEnabled {
            let hkID = EventHotKeyID(signature: signature, id: focusID)
            RegisterEventHotKey(UInt32(kVK_ANSI_P), modifiers, hkID, GetApplicationEventTarget(), 0, &focusHotKeyRef)
        }
        if endFocusEnabled {
            let hkID = EventHotKeyID(signature: signature, id: endFocusID)
            RegisterEventHotKey(UInt32(kVK_ANSI_E), modifiers, hkID, GetApplicationEventTarget(), 0, &endFocusHotKeyRef)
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
