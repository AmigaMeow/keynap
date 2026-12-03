import Foundation
import Combine

/// Window & menu bar presentation abstraction keeping ViewModels pure, testable, and decoupled from AppKit.
@MainActor
protocol SessionPresentationManaging: AnyObject {
    func presentActiveSession(_ session: CleaningSession) -> Bool
    func resyncOverlaysIfNeeded(for session: CleaningSession) -> Bool
    func updateScreenOverlayMode(_ mode: CleaningMode)
    func showRestoredConfirmation(for mode: CleaningMode)
    func dismissSessionWindows()
    func presentPermissionGuide()
    func dismissPermissionGuide(openReadyPopover: Bool)
    func updateMenuBarIndicator(isLocked: Bool)
    func updateMenuBarTimer(text: String?, isLocked: Bool)
    func applyAppearance(_ appearance: AppearanceMode)
}

extension SessionPresentationManaging {
    func updateMenuBarTimer(text: String?, isLocked: Bool) {
        updateMenuBarIndicator(isLocked: isLocked)
    }
    func updateScreenOverlayMode(_ mode: CleaningMode) {}
}

/// Single source of truth for Cleaning lifecycle (universal keyboard lock, Hold-Esc-3s emergency unlock
/// with real-time progress, IOPMAssertion display sleep guard, audio/haptic feedback, permissions, and General settings).
@MainActor
final class CleaningViewModel: ObservableObject {
    @Published private(set) var state: CleaningState = .checking
    @Published var isShowingSettings: Bool = false
    @Published var isShowingSafetyDetail: Bool = false
    @Published private(set) var isHoldingEmergencyEsc: Bool = false
    @Published private(set) var emergencyEscHoldProgress: Double = 0.0

    // Cleaning preferences (persisted)
    @Published var selectedMode: CleaningMode {
        didSet { preferences.mode = selectedMode }
    }
    @Published var selectedDuration: AutoUnlockDuration {
        didSet { preferences.duration = selectedDuration }
    }
    @Published var holdToUnlock: Bool {
        didSet { preferences.holdToUnlock = holdToUnlock }
    }
    @Published var appearance: AppearanceMode {
        didSet {
            preferences.appearance = appearance
            presenter?.applyAppearance(appearance)
        }
    }

    // General preferences (persisted)
    @Published var appLanguage: AppLanguage {
        didSet {
            preferences.appLanguage = appLanguage
            L10n.languageOverride = (appLanguage == .system) ? nil : appLanguage
            languageRevision += 1
        }
    }
    /// Incremented whenever user switches language so SwiftUI views immediately re-render localized text.
    @Published private(set) var languageRevision: Int = 0

    @Published var launchAtLogin: Bool {
        didSet {
            guard !isSyncingLaunchAtLogin else { return }
            preferences.launchAtLogin = launchAtLogin
            onLaunchAtLoginChanged?(launchAtLogin)
        }
    }
    @Published private(set) var launchAtLoginRequiresApproval: Bool = false
    private var isSyncingLaunchAtLogin: Bool = false
    @Published var hideDockIcon: Bool {
        didSet {
            preferences.hideDockIcon = hideDockIcon
            onHideDockIconChanged?(hideDockIcon)
        }
    }
    @Published var menuBarDisplayMode: MenuBarDisplayMode {
        didSet {
            preferences.menuBarDisplayMode = menuBarDisplayMode
            onMenuBarDisplayChanged?(menuBarDisplayMode)
        }
    }
    @Published var globalShortcutEnabled: Bool {
        didSet {
            preferences.globalShortcutEnabled = globalShortcutEnabled
            emitShortcutsChanged()
        }
    }
    @Published var focusShortcutEnabled: Bool {
        didSet {
            preferences.focusShortcutEnabled = focusShortcutEnabled
            emitShortcutsChanged()
        }
    }
    @Published var endFocusShortcutEnabled: Bool {
        didSet {
            preferences.endFocusShortcutEnabled = endFocusShortcutEnabled
            emitShortcutsChanged()
        }
    }
    @Published var cleanShortcutEnabled: Bool {
        didSet {
            preferences.cleanShortcutEnabled = cleanShortcutEnabled
            emitShortcutsChanged()
        }
    }
    @Published var cleanShortcut: CustomShortcut {
        didSet {
            preferences.cleanShortcut = cleanShortcut
            emitShortcutsChanged()
        }
    }
    @Published var cleaningReminderDays: Int {
        didSet { preferences.cleaningReminderDays = cleaningReminderDays }
    }
    @Published private(set) var lastCleanedAt: Date? = nil
    @Published var dndIntegrationEnabled: Bool {
        didSet { preferences.dndIntegrationEnabled = dndIntegrationEnabled }
    }
    @Published var soundEnabled: Bool {
        didSet {
            preferences.soundEnabled = soundEnabled
            onSoundMasterChanged?(soundEnabled)
        }
    }
    @Published var notificationsEnabled: Bool {
        didSet {
            preferences.notificationsEnabled = notificationsEnabled
            onNotificationsEnabledChanged?(notificationsEnabled)
        }
    }

    // Live diagnostics & session telemetry
    @Published private(set) var isAccessibilityTrusted: Bool = false
    @Published private(set) var hasInputMonitoring: Bool = false
    @Published private(set) var blockedCount: Int = 0
    @Published private(set) var displaySeconds: Int = 0
    @Published private(set) var timerProgress: Double = 1.0

    let interceptionService: KeyboardInterceptionServing
    let preferences: UserPreferences
    weak var presenter: SessionPresentationManaging?
    var soundEngine: SoundEngineServing?
    private let displaySleepAssertion = DisplaySleepAssertion()

    // Coordination hooks
    var onRequestQuit: (() -> Void)?
    var onLaunchAtLoginChanged: ((Bool) -> Void)?
    var onHideDockIconChanged: ((Bool) -> Void)?
    var onMenuBarDisplayChanged: ((MenuBarDisplayMode) -> Void)?
    var onShortcutsChanged: ((Bool, Bool, Bool, Bool, CustomShortcut) -> Void)?
    var onShortcutRecordingChanged: ((Bool) -> Void)?
    var onSoundMasterChanged: ((Bool) -> Void)?
    var onNotificationsEnabledChanged: ((Bool) -> Void)?
    var onBeforeCleaningStart: (() -> Void)?
    var onAfterCleaningEnd: (() -> Void)?
    var onBreakLockExternallyReleased: (() -> Void)?
    var onResetAllDefaults: (() -> Void)?

    /// Configurable pre-lock countdown seconds (3s in production; set 0 in fast unit tests if needed).
    var preCleanCountdownSeconds: Int = 3

    private var currentSessionID: UUID?
    private var tickTimer: Timer?
    private var permissionTimer: Timer?
    private var preCleanTask: Task<Void, Never>?
    private var completionTask: Task<Void, Never>?
    private var guideDismissTask: Task<Void, Never>?
    private var isPermissionGuidePresented: Bool = false
    private var nowProvider: () -> Date
    private var completionDisplayNanoseconds: UInt64

    var appVersionString: String {
        let short = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "2.2.0"
        return "v\(short)"
    }

    var isBreakLockActive: Bool {
        state.isBreakLockActive
    }

    init(
        interceptionService: KeyboardInterceptionServing,
        preferences: UserPreferences = UserPreferences(),
        nowProvider: @escaping () -> Date = Date.init,
        completionDisplayNanoseconds: UInt64 = 950_000_000,
        enableBackgroundPolling: Bool = true
    ) {
        self.interceptionService = interceptionService
        self.preferences = preferences
        self.nowProvider = nowProvider
        self.completionDisplayNanoseconds = completionDisplayNanoseconds

        self.selectedMode = preferences.mode
        self.selectedDuration = preferences.duration
        self.holdToUnlock = preferences.holdToUnlock
        self.appearance = preferences.appearance

        let savedLang = preferences.appLanguage
        self.appLanguage = savedLang
        L10n.languageOverride = (savedLang == .system) ? nil : savedLang

        self.launchAtLogin = preferences.launchAtLogin
        self.hideDockIcon = preferences.hideDockIcon
        self.menuBarDisplayMode = preferences.menuBarDisplayMode
        self.globalShortcutEnabled = preferences.globalShortcutEnabled
        self.focusShortcutEnabled = preferences.focusShortcutEnabled
        self.endFocusShortcutEnabled = preferences.endFocusShortcutEnabled
        self.cleanShortcutEnabled = preferences.cleanShortcutEnabled
        self.cleanShortcut = preferences.cleanShortcut
        self.cleaningReminderDays = preferences.cleaningReminderDays
        self.lastCleanedAt = preferences.lastCleanedAt
        self.dndIntegrationEnabled = preferences.dndIntegrationEnabled
        self.soundEnabled = preferences.soundEnabled
        self.notificationsEnabled = preferences.notificationsEnabled

        self.interceptionService.onKeyBlocked = { [weak self] _ in
            guard let self, self.state.isActive else { return }
            self.blockedCount += 1
        }
        self.interceptionService.onInterceptionUnexpectedlyLost = { [weak self] in
            guard let self else { return }
            self.handleUnexpectedTapLoss()
        }
        self.interceptionService.onEmergencyEscHoldStateChanged = { [weak self] holding in
            self?.isHoldingEmergencyEsc = holding
            if !holding {
                self?.emergencyEscHoldProgress = 0.0
            }
        }
        self.interceptionService.onEmergencyEscHoldProgress = { [weak self] progress in
            self?.emergencyEscHoldProgress = progress
        }
        self.interceptionService.onEmergencyEscUnlockTriggered = { [weak self] in
            self?.emergencyEscHoldProgress = 0.0
            self?.releaseSession(reason: .emergencyEscHold)
        }

        checkPermissionsAndSyncState()
        if enableBackgroundPolling {
            startPermissionPolling()
        }
    }

    deinit {
        tickTimer?.invalidate()
        permissionTimer?.invalidate()
        preCleanTask?.cancel()
        completionTask?.cancel()
    }

    // MARK: - Permission & State Synchronization

    func checkPermissionsAndSyncState() {
        let trusted = interceptionService.isAccessibilityTrusted(prompt: false)
        let listen = interceptionService.hasInputMonitoringAccess()

        isAccessibilityTrusted = trusted
        hasInputMonitoring = listen

        switch state {
        case .checking:
            state = trusted ? .ready : .permissionRequired

        case .permissionRequired:
            if trusted {
                state = .ready
                autoDismissPermissionGuideIfNeeded()
            }

        case .ready:
            if !trusted {
                state = .permissionRequired
            } else {
                autoDismissPermissionGuideIfNeeded()
            }

        case .error(let err):
            if !trusted {
                state = .permissionRequired
            } else if err == .permissionRevoked {
                state = .ready
                autoDismissPermissionGuideIfNeeded()
            }

        case .active:
            if !trusted {
                releaseSession(reason: .permissionRevoked)
            }

        case .countdown, .starting, .releasing, .completed:
            break
        }
    }

    func manualRecheckPermissions() {
        let trusted = interceptionService.isAccessibilityTrusted(prompt: false)
        isAccessibilityTrusted = trusted
        hasInputMonitoring = interceptionService.hasInputMonitoringAccess()

        if !state.isActive && !state.isCountdown {
            state = trusted ? .ready : .permissionRequired
            if trusted {
                autoDismissPermissionGuideIfNeeded()
            }
        } else if !trusted && state.isActive {
            releaseSession(reason: .permissionRevoked)
        }
    }

    func openAccessibilitySettings() {
        isPermissionGuidePresented = true
        presenter?.presentPermissionGuide()
        interceptionService.openAccessibilitySettings()
    }

    func openAccessibilitySettingsOnly() {
        interceptionService.openAccessibilitySettings()
    }

    func openPermissionGuideOnly() {
        isPermissionGuidePresented = true
        presenter?.presentPermissionGuide()
    }

    func closePermissionGuide() {
        guideDismissTask?.cancel()
        guideDismissTask = nil
        isPermissionGuidePresented = false
        presenter?.dismissPermissionGuide(openReadyPopover: false)
    }

    private func autoDismissPermissionGuideIfNeeded() {
        guard isPermissionGuidePresented else { return }
        guideDismissTask?.cancel()
        guideDismissTask = Task { @MainActor [weak self] in
            guard let self else { return }
            if self.completionDisplayNanoseconds > 0 {
                try? await Task.sleep(nanoseconds: self.completionDisplayNanoseconds)
            }
            guard !Task.isCancelled, self.isAccessibilityTrusted, self.isPermissionGuidePresented else { return }
            self.isPermissionGuidePresented = false
            self.presenter?.dismissPermissionGuide(openReadyPopover: true)
        }
    }

    func openInputMonitoringSettings() {
        interceptionService.openInputMonitoringSettings()
    }

    // MARK: - Cleaning Session Lifecycle (with 3-Second Pre-Lock Countdown)

    /// Initiates cleaning: runs a 3-second hands-off countdown (`countdown(3→2→1)`) unless `skipCountdown == true`.
    func beginCleaningWithCountdown(skipCountdown: Bool = false) {
        guard !state.isBreakLockActive else { return }

        guard case .ready = state else {
            if case .error = state {
                manualRecheckPermissions()
                if case .ready = state {
                    beginCleaningWithCountdown(skipCountdown: skipCountdown)
                }
            }
            return
        }

        let trusted = interceptionService.isAccessibilityTrusted(prompt: false)
        isAccessibilityTrusted = trusted
        guard trusted else {
            state = .permissionRequired
            return
        }

        if skipCountdown || preCleanCountdownSeconds <= 0 {
            engageCleaningLockNow()
            return
        }

        preCleanTask?.cancel()
        let lead = preCleanCountdownSeconds
        state = .countdown(remainingSeconds: lead)

        preCleanTask = Task { @MainActor [weak self] in
            guard let self else { return }
            for sec in stride(from: lead, through: 1, by: -1) {
                guard !Task.isCancelled else { return }
                self.state = .countdown(remainingSeconds: sec)
                try? await Task.sleep(nanoseconds: 1_000_000_000)
            }
            guard !Task.isCancelled, case .countdown = self.state else { return }
            self.engageCleaningLockNow()
        }
    }

    func cancelPreCleanCountdown() {
        preCleanTask?.cancel()
        preCleanTask = nil
        if case .countdown = state {
            state = interceptionService.isAccessibilityTrusted(prompt: false) ? .ready : .permissionRequired
        }
    }

    /// Direct immediate lock entry point (used by countdown completion and synchronous state-machine tests).
    func startCleaning() {
        beginCleaningWithCountdown(skipCountdown: true)
    }

    private func engageCleaningLockNow() {
        preCleanTask?.cancel()
        preCleanTask = nil

        guard !state.isBreakLockActive else { return }
        switch state {
        case .ready, .countdown:
            break
        default:
            return
        }

        let trusted = interceptionService.isAccessibilityTrusted(prompt: false)
        isAccessibilityTrusted = trusted
        guard trusted else {
            state = .permissionRequired
            return
        }

        completionTask?.cancel()
        completionTask = nil
        isShowingSettings = false
        isShowingSafetyDetail = false
        isHoldingEmergencyEsc = false

        onBeforeCleaningStart?()

        let sessionID = UUID()
        currentSessionID = sessionID
        state = .starting(sessionID: sessionID)

        let result = interceptionService.startInterception()
        switch result {
        case .failure(let err):
            currentSessionID = nil
            interceptionService.stopInterception()
            presenter?.dismissSessionWindows()
            presenter?.updateMenuBarIndicator(isLocked: false)
            if err == .permissionRevoked || !interceptionService.isAccessibilityTrusted(prompt: false) {
                isAccessibilityTrusted = false
                state = .permissionRequired
            } else {
                state = .error(err)
            }
            onAfterCleaningEnd?()
            return

        case .success(let layer):
            let now = nowProvider()
            let deadline: Date? = selectedDuration.isTimed
                ? now.addingTimeInterval(TimeInterval(selectedDuration.rawValue))
                : nil

            let session = CleaningSession(
                id: sessionID,
                mode: selectedMode,
                duration: selectedDuration,
                holdToUnlock: holdToUnlock,
                tapLayer: layer,
                startedAt: now,
                deadline: deadline,
                origin: .cleaning
            )

            blockedCount = 0
            displaySeconds = session.displaySeconds(at: now)
            timerProgress = session.progressFraction(at: now)

            if let presenter = presenter {
                let presented = presenter.presentActiveSession(session)
                if !presented {
                    interceptionService.stopInterception()
                    presenter.dismissSessionWindows()
                    presenter.updateMenuBarIndicator(isLocked: false)
                    currentSessionID = nil
                    state = .error(.overlayFailed)
                    onAfterCleaningEnd?()
                    return
                }
                presenter.updateMenuBarIndicator(isLocked: true)
            }

            if session.mode.usesScreenOverlay {
                displaySleepAssertion.acquire(reason: "Keynap screen cleaning session")
            }
            state = .active(session)
            HapticFeedback.performLockChange()
            soundEngine?.playCue(.cleaningLock, forcePreview: false)
            startSessionTickTimer(for: sessionID)
        }
    }

    // MARK: - Upper-Layer Reuse for Pomodoro Break Lock

    @discardableResult
    func startBreakLock(mode: CleaningMode, deadline: Date) -> Bool {
        if case .active(let existing) = state, existing.origin == .cleaning {
            return false
        }
        cancelPreCleanCountdown()

        let trusted = interceptionService.isAccessibilityTrusted(prompt: false)
        isAccessibilityTrusted = trusted
        guard trusted else { return false }

        let now = nowProvider()
        let remaining = max(1, deadline.timeIntervalSince(now))

        completionTask?.cancel()
        completionTask = nil
        isHoldingEmergencyEsc = false

        let sessionID = UUID()
        currentSessionID = sessionID
        state = .starting(sessionID: sessionID)

        let result = interceptionService.startInterception()
        switch result {
        case .failure:
            currentSessionID = nil
            interceptionService.stopInterception()
            presenter?.dismissSessionWindows()
            presenter?.updateMenuBarIndicator(isLocked: false)
            state = interceptionService.isAccessibilityTrusted(prompt: false) ? .ready : .permissionRequired
            return false

        case .success(let layer):
            let session = CleaningSession(
                id: sessionID,
                mode: mode,
                duration: .sec300,
                holdToUnlock: false,
                tapLayer: layer,
                startedAt: now,
                deadline: deadline,
                origin: .focusBreak,
                customTotalSeconds: remaining
            )

            blockedCount = 0
            displaySeconds = session.displaySeconds(at: now)
            timerProgress = session.progressFraction(at: now)

            if let presenter = presenter {
                let presented = presenter.presentActiveSession(session)
                if !presented {
                    interceptionService.stopInterception()
                    presenter.dismissSessionWindows()
                    presenter.updateMenuBarIndicator(isLocked: false)
                    currentSessionID = nil
                    state = .ready
                    return false
                }
                presenter.updateMenuBarIndicator(isLocked: true)
            }

            if session.mode.usesScreenOverlay {
                displaySleepAssertion.acquire(reason: "Keynap screen cleaning session")
            }
            state = .active(session)
            HapticFeedback.performLockChange()
            soundEngine?.playCue(.cleaningLock, forcePreview: false)
            startSessionTickTimer(for: sessionID)
            return true
        }
    }

    func updateBreakLockDeadline(_ newDeadline: Date) {
        guard case .active(var session) = state, session.origin == .focusBreak else { return }
        let now = nowProvider()
        session.deadline = newDeadline
        let total = max(session.customTotalSeconds ?? 1, newDeadline.timeIntervalSince(session.startedAt))
        session.customTotalSeconds = total
        state = .active(session)
        displaySeconds = session.displaySeconds(at: now)
        timerProgress = session.progressFraction(at: now)
    }

    func stopBreakLock() {
        guard case .active(let session) = state, session.origin == .focusBreak else { return }
        releaseSession(reason: .breakEndedByOwner)
    }

    var daysSinceLastClean: Int? {
        guard let last = lastCleanedAt else { return nil }
        let cal = Calendar.current
        let d1 = cal.startOfDay(for: last)
        let d2 = cal.startOfDay(for: nowProvider())
        return max(0, cal.dateComponents([.day], from: d1, to: d2).day ?? 0)
    }

    var isCleaningReminderDue: Bool {
        guard cleaningReminderDays > 0 else { return false }
        guard let days = daysSinceLastClean else { return false }
        return days >= cleaningReminderDays
    }

    /// Live-switches screen overlay color (Black / White / Gray) mid-cleaning without releasing keyboard lock.
    func switchOverlayMode(_ newMode: CleaningMode) {
        guard newMode.usesScreenOverlay,
              case .active(var session) = state,
              session.mode.usesScreenOverlay,
              session.mode != newMode else { return }
        session.mode = newMode
        state = .active(session)
        selectedMode = newMode
        presenter?.updateScreenOverlayMode(newMode)
    }

    func unlockByUser() {
        releaseSession(reason: .userUnlocked)
    }

    func releaseSession(reason: ReleaseReason) {
        if case .countdown = state {
            cancelPreCleanCountdown()
            return
        }

        guard case .active(let session) = state else {
            if reason == .appTerminating || reason == .systemSleepOrWake {
                displaySleepAssertion.release()
                interceptionService.stopInterception()
                presenter?.dismissSessionWindows()
                presenter?.updateMenuBarIndicator(isLocked: false)
            }
            return
        }

        guard currentSessionID == session.id else { return }

        tickTimer?.invalidate()
        tickTimer = nil
        isHoldingEmergencyEsc = false
        emergencyEscHoldProgress = 0.0
        displaySleepAssertion.release()
        state = .releasing(sessionID: session.id)

        interceptionService.stopInterception()
        HapticFeedback.performLockChange()
        presenter?.updateMenuBarIndicator(isLocked: false)

        let endedSessionID = session.id
        let wasFocusBreak = (session.origin == .focusBreak)
        currentSessionID = nil

        if wasFocusBreak {
            presenter?.dismissSessionWindows()
            let stillTrusted = interceptionService.isAccessibilityTrusted(prompt: false)
            isAccessibilityTrusted = stillTrusted
            state = stillTrusted ? .ready : .permissionRequired
            if reason != .breakEndedByOwner {
                soundEngine?.playCue(.cleaningUnlock, forcePreview: false)
                onBreakLockExternallyReleased?()
            }
            return
        }

        switch reason {
        case .userUnlocked, .emergencyEscHold, .timerExpired:
            soundEngine?.playCue(.cleaningUnlock, forcePreview: false)
            let finishedAt = nowProvider()
            preferences.lastCleanedAt = finishedAt
            lastCleanedAt = finishedAt
            let completion = CleaningCompletion(sessionID: endedSessionID, endedAt: finishedAt)
            state = .completed(completion)
            presenter?.showRestoredConfirmation(for: session.mode)
            onAfterCleaningEnd?()

            completionTask?.cancel()
            completionTask = Task { @MainActor [weak self] in
                guard let self else { return }
                if self.completionDisplayNanoseconds > 0 {
                    try? await Task.sleep(nanoseconds: self.completionDisplayNanoseconds)
                }
                guard !Task.isCancelled else { return }
                guard case .completed(let c) = self.state, c.sessionID == endedSessionID else { return }
                self.presenter?.dismissSessionWindows()
                let stillTrusted = self.interceptionService.isAccessibilityTrusted(prompt: false)
                self.isAccessibilityTrusted = stillTrusted
                self.state = stillTrusted ? .ready : .permissionRequired
            }

        case .permissionRevoked:
            presenter?.dismissSessionWindows()
            isAccessibilityTrusted = false
            state = .error(.permissionRevoked)
            onAfterCleaningEnd?()

        case .screenTopologyFailure:
            presenter?.dismissSessionWindows()
            state = .error(.overlayFailed)
            onAfterCleaningEnd?()

        case .systemSleepOrWake:
            presenter?.dismissSessionWindows()
            let stillTrusted = interceptionService.isAccessibilityTrusted(prompt: false)
            isAccessibilityTrusted = stillTrusted
            state = stillTrusted ? .ready : .permissionRequired
            onAfterCleaningEnd?()

        case .appTerminating, .breakEndedByOwner:
            presenter?.dismissSessionWindows()
            state = .ready

        case .startFailed(let err):
            presenter?.dismissSessionWindows()
            state = .error(err)
            onAfterCleaningEnd?()
        }
    }

    func handleScreenParametersChanged() {
        guard case .active(let session) = state, session.mode.usesScreenOverlay else { return }
        if let presenter = presenter, !presenter.resyncOverlaysIfNeeded(for: session) {
            releaseSession(reason: .screenTopologyFailure)
        }
    }

    func handleSystemSleepOrResign() {
        if state.isActive || state.isCountdown {
            releaseSession(reason: .systemSleepOrWake)
        }
    }

    func handleUnexpectedTapLoss() {
        guard state.isActive else { return }
        let trusted = interceptionService.isAccessibilityTrusted(prompt: false)
        releaseSession(reason: trusted ? .startFailed(.interceptionStartFailed) : .permissionRevoked)
    }

    // MARK: - Settings & Navigation

    func syncLaunchAtLoginStatus(_ status: LaunchAtLoginStatus) {
        isSyncingLaunchAtLogin = true
        let enabled = (status == .enabled || status == .requiresApproval)
        launchAtLogin = enabled
        launchAtLoginRequiresApproval = (status == .requiresApproval)
        preferences.launchAtLogin = enabled
        isSyncingLaunchAtLogin = false
    }

    func openSettings() {
        guard !state.isCleaningActive && !state.isCountdown else { return }
        checkPermissionsAndSyncState()
        isShowingSafetyDetail = false
        isShowingSettings = true
    }

    func openSafetyHelpDirect() {
        guard !state.isCleaningActive && !state.isCountdown else { return }
        checkPermissionsAndSyncState()
        isShowingSettings = true
        isShowingSafetyDetail = true
    }

    func closeSettings() {
        isShowingSafetyDetail = false
        isShowingSettings = false
        checkPermissionsAndSyncState()
    }

    func resetDefaults() {
        preferences.resetToDefaults()
        selectedMode = preferences.mode
        selectedDuration = preferences.duration
        holdToUnlock = preferences.holdToUnlock
        appearance = preferences.appearance
        appLanguage = preferences.appLanguage
        launchAtLogin = preferences.launchAtLogin
        hideDockIcon = preferences.hideDockIcon
        menuBarDisplayMode = preferences.menuBarDisplayMode
        globalShortcutEnabled = preferences.globalShortcutEnabled
        focusShortcutEnabled = preferences.focusShortcutEnabled
        endFocusShortcutEnabled = preferences.endFocusShortcutEnabled
        cleanShortcutEnabled = preferences.cleanShortcutEnabled
        cleanShortcut = preferences.cleanShortcut
        cleaningReminderDays = preferences.cleaningReminderDays
        dndIntegrationEnabled = preferences.dndIntegrationEnabled
        soundEnabled = preferences.soundEnabled
        notificationsEnabled = preferences.notificationsEnabled
        onResetAllDefaults?()
    }

    private func emitShortcutsChanged() {
        onShortcutsChanged?(
            globalShortcutEnabled,
            focusShortcutEnabled,
            endFocusShortcutEnabled,
            cleanShortcutEnabled,
            cleanShortcut
        )
    }

    /// Triggered by user-customized global cleaning shortcut (one-key instant start using current cleaning mode).
    func startCleaningFromShortcut() {
        guard !state.isActive && !state.isCountdown else { return }
        startCleaning()
    }

    func requestQuit() {
        releaseSession(reason: .appTerminating)
        onRequestQuit?()
    }

    // MARK: - Timers

    func tickSession(now: Date? = nil) {
        guard case .active(let session) = state, currentSessionID == session.id else {
            tickTimer?.invalidate()
            tickTimer = nil
            return
        }

        let current = now ?? nowProvider()
        displaySeconds = session.displaySeconds(at: current)
        timerProgress = session.progressFraction(at: current)

        if session.isTimed, let deadline = session.deadline, current >= deadline {
            releaseSession(reason: .timerExpired)
        }
    }

    private func startSessionTickTimer(for sessionID: UUID) {
        tickTimer?.invalidate()
        tickTimer = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.currentSessionID == sessionID else { return }
                self.tickSession()
            }
        }
    }

    private func startPermissionPolling() {
        permissionTimer?.invalidate()
        permissionTimer = Timer.scheduledTimer(withTimeInterval: 1.2, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                switch self.state {
                case .permissionRequired, .error, .active, .checking:
                    self.checkPermissionsAndSyncState()
                case .ready where self.isShowingSettings:
                    self.checkPermissionsAndSyncState()
                default:
                    break
                }
            }
        }
    }

    // MARK: - Preview / Snapshot Injection

    func applyVisualPreviewState(
        _ previewState: CleaningState,
        blocked: Int = 0,
        showSettings: Bool = false,
        showSafetyDetail: Bool = false,
        escProgress: Double = 0.0
    ) {
        tickTimer?.invalidate()
        tickTimer = nil
        preCleanTask?.cancel()
        preCleanTask = nil
        completionTask?.cancel()
        completionTask = nil
        isShowingSettings = showSettings
        isShowingSafetyDetail = showSafetyDetail
        blockedCount = blocked
        isHoldingEmergencyEsc = escProgress > 0.01
        emergencyEscHoldProgress = escProgress
        state = previewState
        if case .active(let s) = previewState {
            currentSessionID = s.id
            let now = nowProvider()
            displaySeconds = s.displaySeconds(at: now)
            timerProgress = s.progressFraction(at: now)
        } else {
            currentSessionID = nil
        }
    }
}
