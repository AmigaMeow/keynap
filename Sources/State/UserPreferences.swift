import Foundation

/// Persists all Keynap Cleaning, General, Audio, and Pomodoro Focus preferences safely across launches.
final class UserPreferences {
    private let defaults: UserDefaults

    private enum Keys {
        // Cleaning preferences (preserved keys for seamless upgrades)
        static let mode = "17nas.kclean.v2.mode"
        static let duration = "17nas.kclean.v2.duration"
        static let holdToUnlock = "keynap.v3.slideToUnlock"
        static let appearance = "17nas.kclean.v2.appearance"
        static let lastCleanedAt = "keynap.v3.lastCleanedAt"
        static let cleaningReminderDays = "keynap.v3.cleaningReminderDays"

        // General preferences
        static let appLanguage = "keynap.v3.appLanguage"
        static let lastSelectedTab = "keynap.v3.lastSelectedTab"
        static let launchAtLogin = "keynap.v3.launchAtLogin"
        static let hideDockIcon = "keynap.v3.hideDockIcon"
        static let menuBarDisplayMode = "keynap.v3.menuBarDisplayMode"
        static let globalShortcutEnabled = "keynap.v3.globalShortcutEnabled"
        static let focusShortcutEnabled = "keynap.v3.focusShortcutEnabled"
        static let endFocusShortcutEnabled = "keynap.v3.endFocusShortcutEnabled"
        static let cleanShortcutEnabled = "keynap.v3.cleanShortcutEnabled"
        static let cleanShortcutKeyCode = "keynap.v3.cleanShortcutKeyCode"
        static let cleanShortcutModifiers = "keynap.v3.cleanShortcutModifiers"
        static let dndIntegrationEnabled = "keynap.v3.dndIntegrationEnabled"
        static let notificationsEnabled = "keynap.v3.notificationsEnabled"

        // Audio & Ambient preferences
        static let soundEnabled = "keynap.v3.soundEnabled"
        static let soundVolume = "keynap.v3.soundVolume"
        static let ambientVolume = "keynap.v3.ambientVolume"
        static let startFocusSound = "keynap.v3.startFocusSound"
        static let focusEndSound = "keynap.v3.focusEndSound"
        static let breakEndSound = "keynap.v3.breakEndSound"
        static let lastTenSecondsTick = "keynap.v3.lastTenSecondsTick"
        static let ambientSound = "keynap.v3.ambientSound"
        static let quietHoursEnabled = "keynap.v3.quietHoursEnabled"

        // Pomodoro Focus preferences
        static let focusPreset = "keynap.v3.focusPreset"
        static let customFocusMinutes = "keynap.v3.customFocusMinutes"
        static let customShortBreakMinutes = "keynap.v3.customShortBreakMinutes"
        static let longBreakMinutes = "keynap.v3.longBreakMinutes"
        static let longBreakInterval = "keynap.v3.longBreakInterval"
        static let autoStartNextRound = "keynap.v3.autoStartNextRound"
        static let breakBehavior = "keynap.v3.breakBehavior"
        static let idleAutoPauseMinutes = "keynap.v3.idleAutoPauseMinutes"
        static let showFloatingFocusPill = "keynap.v3.showFloatingFocusPill"
        static let recentTasks = "keynap.v3.recentTasks"
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    // MARK: - Cleaning

    var mode: CleaningMode {
        get {
            guard let raw = defaults.string(forKey: Keys.mode),
                  let val = CleaningMode(rawValue: raw) else { return .keyboard }
            return val
        }
        set { defaults.set(newValue.rawValue, forKey: Keys.mode) }
    }

    var duration: AutoUnlockDuration {
        get {
            guard defaults.object(forKey: Keys.duration) != nil,
                  let val = AutoUnlockDuration(rawValue: defaults.integer(forKey: Keys.duration)) else { return .sec60 }
            return val
        }
        set { defaults.set(newValue.rawValue, forKey: Keys.duration) }
    }

    /// Slide-to-unlock anti-misclick control (default ON so unlocking uses Bencho slide morph).
    var holdToUnlock: Bool {
        get {
            guard defaults.object(forKey: Keys.holdToUnlock) != nil else { return true }
            return defaults.bool(forKey: Keys.holdToUnlock)
        }
        set { defaults.set(newValue, forKey: Keys.holdToUnlock) }
    }

    var appearance: AppearanceMode {
        get {
            guard let raw = defaults.string(forKey: Keys.appearance),
                  let val = AppearanceMode(rawValue: raw) else { return .system }
            return val
        }
        set { defaults.set(newValue.rawValue, forKey: Keys.appearance) }
    }

    var lastCleanedAt: Date? {
        get {
            let ts = defaults.double(forKey: Keys.lastCleanedAt)
            return ts > 0 ? Date(timeIntervalSince1970: ts) : nil
        }
        set {
            if let d = newValue {
                defaults.set(d.timeIntervalSince1970, forKey: Keys.lastCleanedAt)
            } else {
                defaults.removeObject(forKey: Keys.lastCleanedAt)
            }
        }
    }

    /// Optional periodic cleaning reminder interval in days: 0 = Off, 7 / 14 / 30 days.
    var cleaningReminderDays: Int {
        get {
            let v = defaults.integer(forKey: Keys.cleaningReminderDays)
            return [0, 7, 14, 30].contains(v) ? v : 0
        }
        set { defaults.set([0, 7, 14, 30].contains(newValue) ? newValue : 0, forKey: Keys.cleaningReminderDays) }
    }

    // MARK: - General

    var appLanguage: AppLanguage {
        get {
            guard let raw = defaults.string(forKey: Keys.appLanguage),
                  let val = AppLanguage(rawValue: raw) else { return .system }
            return val
        }
        set { defaults.set(newValue.rawValue, forKey: Keys.appLanguage) }
    }

    /// Remembers whether the user last used Clean ("clean") or Focus ("focus") tab across launches.
    var lastSelectedTabRaw: String {
        get { defaults.string(forKey: Keys.lastSelectedTab) ?? "clean" }
        set { defaults.set(newValue, forKey: Keys.lastSelectedTab) }
    }

    var launchAtLogin: Bool {
        get {
            guard defaults.object(forKey: Keys.launchAtLogin) != nil else { return false }
            return defaults.bool(forKey: Keys.launchAtLogin)
        }
        set { defaults.set(newValue, forKey: Keys.launchAtLogin) }
    }

    var hideDockIcon: Bool {
        get {
            guard defaults.object(forKey: Keys.hideDockIcon) != nil else { return true }
            return defaults.bool(forKey: Keys.hideDockIcon)
        }
        set { defaults.set(newValue, forKey: Keys.hideDockIcon) }
    }

    var menuBarDisplayMode: MenuBarDisplayMode {
        get {
            guard let raw = defaults.string(forKey: Keys.menuBarDisplayMode),
                  let val = MenuBarDisplayMode(rawValue: raw) else { return .iconAndTime }
            return val
        }
        set { defaults.set(newValue.rawValue, forKey: Keys.menuBarDisplayMode) }
    }

    var globalShortcutEnabled: Bool {
        get {
            guard defaults.object(forKey: Keys.globalShortcutEnabled) != nil else { return false }
            return defaults.bool(forKey: Keys.globalShortcutEnabled)
        }
        set { defaults.set(newValue, forKey: Keys.globalShortcutEnabled) }
    }

    var focusShortcutEnabled: Bool {
        get {
            guard defaults.object(forKey: Keys.focusShortcutEnabled) != nil else { return false }
            return defaults.bool(forKey: Keys.focusShortcutEnabled)
        }
        set { defaults.set(newValue, forKey: Keys.focusShortcutEnabled) }
    }

    var endFocusShortcutEnabled: Bool {
        get {
            guard defaults.object(forKey: Keys.endFocusShortcutEnabled) != nil else { return false }
            return defaults.bool(forKey: Keys.endFocusShortcutEnabled)
        }
        set { defaults.set(newValue, forKey: Keys.endFocusShortcutEnabled) }
    }

    var cleanShortcutEnabled: Bool {
        get {
            guard defaults.object(forKey: Keys.cleanShortcutEnabled) != nil else { return false }
            return defaults.bool(forKey: Keys.cleanShortcutEnabled)
        }
        set { defaults.set(newValue, forKey: Keys.cleanShortcutEnabled) }
    }

    var cleanShortcut: CustomShortcut {
        get {
            guard defaults.object(forKey: Keys.cleanShortcutKeyCode) != nil,
                  defaults.object(forKey: Keys.cleanShortcutModifiers) != nil else {
                return .defaultClean
            }
            let candidate = CustomShortcut(
                keyCode: UInt32(max(0, defaults.integer(forKey: Keys.cleanShortcutKeyCode))),
                carbonModifiers: UInt32(max(0, defaults.integer(forKey: Keys.cleanShortcutModifiers)))
            )
            return CustomShortcut.validate(candidate) == .valid ? candidate : .defaultClean
        }
        set {
            defaults.set(Int(newValue.keyCode), forKey: Keys.cleanShortcutKeyCode)
            defaults.set(Int(newValue.carbonModifiers), forKey: Keys.cleanShortcutModifiers)
        }
    }

    var dndIntegrationEnabled: Bool {
        get {
            guard defaults.object(forKey: Keys.dndIntegrationEnabled) != nil else { return false }
            return defaults.bool(forKey: Keys.dndIntegrationEnabled)
        }
        set { defaults.set(newValue, forKey: Keys.dndIntegrationEnabled) }
    }

    var notificationsEnabled: Bool {
        get {
            guard defaults.object(forKey: Keys.notificationsEnabled) != nil else { return true }
            return defaults.bool(forKey: Keys.notificationsEnabled)
        }
        set { defaults.set(newValue, forKey: Keys.notificationsEnabled) }
    }

    // MARK: - Audio & Ambient

    var soundEnabled: Bool {
        get {
            guard defaults.object(forKey: Keys.soundEnabled) != nil else { return true }
            return defaults.bool(forKey: Keys.soundEnabled)
        }
        set { defaults.set(newValue, forKey: Keys.soundEnabled) }
    }

    var soundVolume: Double {
        get {
            guard defaults.object(forKey: Keys.soundVolume) != nil else { return 0.72 }
            return min(1.0, max(0.0, defaults.double(forKey: Keys.soundVolume)))
        }
        set { defaults.set(min(1.0, max(0.0, newValue)), forKey: Keys.soundVolume) }
    }

    var ambientVolume: Double {
        get {
            guard defaults.object(forKey: Keys.ambientVolume) != nil else { return 0.35 }
            return min(1.0, max(0.0, defaults.double(forKey: Keys.ambientVolume)))
        }
        set { defaults.set(min(1.0, max(0.0, newValue)), forKey: Keys.ambientVolume) }
    }

    var startFocusSound: StartFocusSoundOption {
        get {
            guard let raw = defaults.string(forKey: Keys.startFocusSound),
                  let val = StartFocusSoundOption(rawValue: raw) else { return .woodblock }
            return val
        }
        set { defaults.set(newValue.rawValue, forKey: Keys.startFocusSound) }
    }

    var focusEndSound: FocusEndSoundOption {
        get {
            guard let raw = defaults.string(forKey: Keys.focusEndSound),
                  let val = FocusEndSoundOption(rawValue: raw) else { return .singingBowl }
            return val
        }
        set { defaults.set(newValue.rawValue, forKey: Keys.focusEndSound) }
    }

    var breakEndSound: BreakEndSoundOption {
        get {
            guard let raw = defaults.string(forKey: Keys.breakEndSound),
                  let val = BreakEndSoundOption(rawValue: raw) else { return .brightDuo }
            return val
        }
        set { defaults.set(newValue.rawValue, forKey: Keys.breakEndSound) }
    }

    var lastTenSecondsTick: Bool {
        get {
            guard defaults.object(forKey: Keys.lastTenSecondsTick) != nil else { return false }
            return defaults.bool(forKey: Keys.lastTenSecondsTick)
        }
        set { defaults.set(newValue, forKey: Keys.lastTenSecondsTick) }
    }

    var ambientSound: AmbientSoundOption {
        get {
            guard let raw = defaults.string(forKey: Keys.ambientSound),
                  let val = AmbientSoundOption(rawValue: raw) else { return .off }
            return val
        }
        set { defaults.set(newValue.rawValue, forKey: Keys.ambientSound) }
    }

    var quietHoursEnabled: Bool {
        get {
            guard defaults.object(forKey: Keys.quietHoursEnabled) != nil else { return false }
            return defaults.bool(forKey: Keys.quietHoursEnabled)
        }
        set { defaults.set(newValue, forKey: Keys.quietHoursEnabled) }
    }

    // MARK: - Pomodoro Focus

    var focusPreset: FocusPreset {
        get {
            guard let raw = defaults.string(forKey: Keys.focusPreset),
                  let val = FocusPreset(rawValue: raw) else { return .p25_5 }
            return val
        }
        set { defaults.set(newValue.rawValue, forKey: Keys.focusPreset) }
    }

    var customFocusMinutes: Int {
        get {
            let v = defaults.integer(forKey: Keys.customFocusMinutes)
            return v > 0 ? min(120, max(1, v)) : 25
        }
        set { defaults.set(min(120, max(1, newValue)), forKey: Keys.customFocusMinutes) }
    }

    var customShortBreakMinutes: Int {
        get {
            let v = defaults.integer(forKey: Keys.customShortBreakMinutes)
            return v > 0 ? min(30, max(1, v)) : 5
        }
        set { defaults.set(min(30, max(1, newValue)), forKey: Keys.customShortBreakMinutes) }
    }

    var longBreakMinutes: Int {
        get {
            let v = defaults.integer(forKey: Keys.longBreakMinutes)
            return v > 0 ? min(60, max(5, v)) : 15
        }
        set { defaults.set(min(60, max(5, newValue)), forKey: Keys.longBreakMinutes) }
    }

    var longBreakInterval: Int {
        get {
            let v = defaults.integer(forKey: Keys.longBreakInterval)
            return v >= 2 ? min(8, v) : 4
        }
        set { defaults.set(min(8, max(2, newValue)), forKey: Keys.longBreakInterval) }
    }

    var autoStartNextRound: Bool {
        get {
            guard defaults.object(forKey: Keys.autoStartNextRound) != nil else { return false }
            return defaults.bool(forKey: Keys.autoStartNextRound)
        }
        set { defaults.set(newValue, forKey: Keys.autoStartNextRound) }
    }

    var breakBehavior: BreakBehavior {
        get {
            guard let raw = defaults.string(forKey: Keys.breakBehavior),
                  let val = BreakBehavior(rawValue: raw) else { return .none }
            return val
        }
        set { defaults.set(newValue.rawValue, forKey: Keys.breakBehavior) }
    }

    /// Idle auto-pause threshold in minutes during Focus: 0 = Off, 5 / 10 / 15 minutes.
    var idleAutoPauseMinutes: Int {
        get {
            let v = defaults.integer(forKey: Keys.idleAutoPauseMinutes)
            return [0, 5, 10, 15].contains(v) ? v : 0
        }
        set { defaults.set([0, 5, 10, 15].contains(newValue) ? newValue : 0, forKey: Keys.idleAutoPauseMinutes) }
    }

    /// Shows a compact, draggable, non-activating Focus Mini Pill on screen while focusing (default ON).
    var showFloatingFocusPill: Bool {
        get {
            guard defaults.object(forKey: Keys.showFloatingFocusPill) != nil else { return true }
            return defaults.bool(forKey: Keys.showFloatingFocusPill)
        }
        set { defaults.set(newValue, forKey: Keys.showFloatingFocusPill) }
    }

    var recentTasks: [String] {
        get { defaults.stringArray(forKey: Keys.recentTasks) ?? [] }
        set { defaults.set(Array(newValue.prefix(8)), forKey: Keys.recentTasks) }
    }

    func recordRecentTask(_ task: String) {
        let trimmed = task.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        var list = recentTasks.filter { $0 != trimmed }
        list.insert(trimmed, at: 0)
        recentTasks = list
    }

    func resetToDefaults() {
        mode = .keyboard
        duration = .sec60
        holdToUnlock = true
        appearance = .system
        cleaningReminderDays = 0

        appLanguage = .system
        launchAtLogin = false
        hideDockIcon = true
        menuBarDisplayMode = .iconAndTime
        globalShortcutEnabled = false
        focusShortcutEnabled = false
        endFocusShortcutEnabled = false
        cleanShortcutEnabled = false
        cleanShortcut = .defaultClean
        dndIntegrationEnabled = false
        notificationsEnabled = true

        soundEnabled = true
        soundVolume = 0.72
        ambientVolume = 0.35
        startFocusSound = .woodblock
        focusEndSound = .singingBowl
        breakEndSound = .brightDuo
        lastTenSecondsTick = false
        ambientSound = .off
        quietHoursEnabled = false

        focusPreset = .p25_5
        customFocusMinutes = 25
        customShortBreakMinutes = 5
        longBreakMinutes = 15
        longBreakInterval = 4
        autoStartNextRound = false
        breakBehavior = .none
        idleAutoPauseMinutes = 0
        showFloatingFocusPill = true
    }
}
