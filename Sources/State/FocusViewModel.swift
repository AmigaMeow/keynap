import Foundation
import Combine

/// Complete Pomodoro Focus state machine (`idle → focusing ⇄ paused → focusCompleted → breaking(short/long) → idle`).
/// Features:
/// - Strict `endDate` absolute time calculations (zero tick drift)
/// - Full audio engine integration (start/end/break/pause/last-10s tick + ambient fade-in/fade-out)
/// - Actionable system notifications + optional macOS Focus/DND Shortcut sync
/// - 7-day weekly bar stats, consecutive streak tracking, and MRU task history
/// - 10-second pre-lock countdown, bounded max break lock, sleep >5m recovery, and Cleaning mutual exclusion
@MainActor
final class FocusViewModel: ObservableObject {
    @Published private(set) var phase: FocusPhase = .idle
    @Published var taskName: String = ""

    // Persisted Focus settings
    @Published var selectedPreset: FocusPreset {
        didSet {
            preferences.focusPreset = selectedPreset
            refreshIdleDisplay()
        }
    }
    @Published var customFocusMinutes: Int {
        didSet {
            let clamped = min(120, max(1, customFocusMinutes))
            if clamped != customFocusMinutes { customFocusMinutes = clamped; return }
            preferences.customFocusMinutes = clamped
            refreshIdleDisplay()
        }
    }
    @Published var customShortBreakMinutes: Int {
        didSet {
            let clamped = min(30, max(1, customShortBreakMinutes))
            if clamped != customShortBreakMinutes { customShortBreakMinutes = clamped; return }
            preferences.customShortBreakMinutes = clamped
        }
    }
    @Published var longBreakMinutes: Int {
        didSet {
            let clamped = min(60, max(5, longBreakMinutes))
            if clamped != longBreakMinutes { longBreakMinutes = clamped; return }
            preferences.longBreakMinutes = clamped
        }
    }
    @Published var longBreakInterval: Int {
        didSet {
            let clamped = min(8, max(2, longBreakInterval))
            if clamped != longBreakInterval { longBreakInterval = clamped; return }
            preferences.longBreakInterval = clamped
        }
    }
    @Published var autoStartNextRound: Bool {
        didSet { preferences.autoStartNextRound = autoStartNextRound }
    }
    @Published var breakBehavior: BreakBehavior {
        didSet { preferences.breakBehavior = breakBehavior }
    }
    @Published var idleAutoPauseMinutes: Int {
        didSet { preferences.idleAutoPauseMinutes = idleAutoPauseMinutes }
    }
    @Published var showFloatingFocusPill: Bool {
        didSet {
            preferences.showFloatingFocusPill = showFloatingFocusPill
            emitFloatingPillVisibility()
        }
    }

    // Audio & Ambient settings (persisted & synced live to SoundEngine)
    @Published var soundVolume: Double {
        didSet {
            preferences.soundVolume = soundVolume
            syncSoundEngine()
        }
    }
    @Published var ambientVolume: Double {
        didSet {
            preferences.ambientVolume = ambientVolume
            soundEngine.updateAmbientVolume(ambientVolume)
            syncSoundEngine()
        }
    }
    @Published var startFocusSound: StartFocusSoundOption {
        didSet { preferences.startFocusSound = startFocusSound }
    }
    @Published var focusEndSound: FocusEndSoundOption {
        didSet { preferences.focusEndSound = focusEndSound }
    }
    @Published var breakEndSound: BreakEndSoundOption {
        didSet { preferences.breakEndSound = breakEndSound }
    }
    @Published var lastTenSecondsTick: Bool {
        didSet { preferences.lastTenSecondsTick = lastTenSecondsTick }
    }
    @Published var ambientSound: AmbientSoundOption {
        didSet {
            preferences.ambientSound = ambientSound
            if case .focusing = phase {
                soundEngine.startAmbient(ambientSound)
            } else {
                soundEngine.stopAmbient(fadeOut: true)
            }
        }
    }
    @Published var quietHoursEnabled: Bool {
        didSet {
            preferences.quietHoursEnabled = quietHoursEnabled
            syncSoundEngine()
        }
    }

    // Cycle, stats & live telemetry
    @Published private(set) var completedInCurrentCycle: Int = 0
    @Published private(set) var displaySeconds: Int = 25 * 60
    @Published private(set) var ringProgress: Double = 1.0
    @Published private(set) var preLockCountdownSeconds: Int? = nil
    @Published private(set) var sleepRecoveryPrompt: SleepRecoveryPrompt? = nil
    @Published private(set) var todayPomodoroCount: Int = 0
    @Published private(set) var todayFocusMinutes: Int = 0
    @Published private(set) var weeklyStats: [DailyFocusStat] = []
    @Published private(set) var currentStreakDays: Int = 0
    @Published private(set) var recentTasks: [String] = []

    let preferences: UserPreferences
    let historyStore: FocusHistoryStore
    let notificationService: FocusNotificationServing
    let soundEngine: SoundEngineServing
    weak var cleaningViewModel: CleaningViewModel?

    var onMenuBarUpdate: ((String?) -> Void)?
    var onFocusPillVisibilityChanged: ((Bool) -> Void)?

    var preLockLeadSeconds: TimeInterval = 10
    var sleepPromptThresholdSeconds: TimeInterval = 300
    var autoAdvanceDelayNanoseconds: UInt64 = 2_400_000_000
    static let maxBreakLockSeconds: TimeInterval = 60 * 60

    private var tickTimer: Timer?
    private var autoAdvanceTask: Task<Void, Never>?
    private var lastTickSoundSecond: Int? = nil
    private var breakTipCounter: Int = 0
    private var nowProvider: () -> Date
    private var idleSecondsProvider: () -> TimeInterval

    var effectiveFocusMinutes: Int {
        selectedPreset.focusMinutes ?? customFocusMinutes
    }

    var effectiveShortBreakMinutes: Int {
        selectedPreset.shortBreakMinutes ?? customShortBreakMinutes
    }

    var effectiveShortBreakSeconds: Int {
        selectedPreset.shortBreakSeconds ?? (customShortBreakMinutes * 60)
    }

    var currentPomodoroNumber: Int {
        switch phase {
        case .focusing(let s): return s.pomodoroIndex
        case .paused(let p): return p.pomodoroIndex
        case .focusCompleted, .breaking:
            return completedInCurrentCycle == 0 ? longBreakInterval : completedInCurrentCycle
        case .idle, .breakEnded:
            return (completedInCurrentCycle % longBreakInterval) + 1
        }
    }

    var weeklyTotalPomodoros: Int {
        weeklyStats.reduce(0) { $0 + $1.pomodoros }
    }

    var weeklyTotalMinutes: Int {
        weeklyStats.reduce(0) { $0 + $1.minutes }
    }

    var isBreakLockBlockingCleaning: Bool {
        if case .breaking(let b) = phase {
            return b.isLockEngaged
        }
        return false
    }

    init(
        preferences: UserPreferences = UserPreferences(),
        historyStore: FocusHistoryStore = FocusHistoryStore(),
        notificationService: FocusNotificationServing? = nil,
        soundEngine: SoundEngineServing? = nil,
        nowProvider: @escaping () -> Date = Date.init,
        idleSecondsProvider: @escaping () -> TimeInterval = SystemIdleDetector.secondsSinceLastInput
    ) {
        self.preferences = preferences
        self.historyStore = historyStore
        self.notificationService = notificationService ?? MacFocusNotificationService()
        self.soundEngine = soundEngine ?? MacSoundEngine()
        self.nowProvider = nowProvider
        self.idleSecondsProvider = idleSecondsProvider

        self.selectedPreset = preferences.focusPreset
        self.customFocusMinutes = preferences.customFocusMinutes
        self.customShortBreakMinutes = preferences.customShortBreakMinutes
        self.longBreakMinutes = preferences.longBreakMinutes
        self.longBreakInterval = preferences.longBreakInterval
        self.autoStartNextRound = preferences.autoStartNextRound
        self.breakBehavior = preferences.breakBehavior
        self.idleAutoPauseMinutes = preferences.idleAutoPauseMinutes
        self.showFloatingFocusPill = preferences.showFloatingFocusPill

        self.soundVolume = preferences.soundVolume
        self.ambientVolume = preferences.ambientVolume
        self.startFocusSound = preferences.startFocusSound
        self.focusEndSound = preferences.focusEndSound
        self.breakEndSound = preferences.breakEndSound
        self.lastTenSecondsTick = preferences.lastTenSecondsTick
        self.ambientSound = preferences.ambientSound
        self.quietHoursEnabled = preferences.quietHoursEnabled

        self.notificationService.onActionStartBreak = { [weak self] in
            self?.startBreakFromCompleted()
        }
        self.notificationService.onActionAnotherRound = { [weak self] in
            self?.startAnotherRound()
        }

        syncSoundEngine()
        refreshAllStats()
        refreshIdleDisplay()
    }

    deinit {
        tickTimer?.invalidate()
        autoAdvanceTask?.cancel()
    }

    func syncSoundEngine() {
        soundEngine.syncConfig(
            masterEnabled: preferences.soundEnabled,
            masterVolume: soundVolume,
            ambientVolume: ambientVolume,
            quietHoursEnabled: quietHoursEnabled
        )
    }

    func previewSound(_ event: SoundCueEvent) {
        syncSoundEngine()
        soundEngine.playCue(event, forcePreview: true)
    }

    func reloadFromPreferences() {
        selectedPreset = preferences.focusPreset
        customFocusMinutes = preferences.customFocusMinutes
        customShortBreakMinutes = preferences.customShortBreakMinutes
        longBreakMinutes = preferences.longBreakMinutes
        longBreakInterval = preferences.longBreakInterval
        autoStartNextRound = preferences.autoStartNextRound
        breakBehavior = preferences.breakBehavior
        idleAutoPauseMinutes = preferences.idleAutoPauseMinutes
        showFloatingFocusPill = preferences.showFloatingFocusPill

        soundVolume = preferences.soundVolume
        ambientVolume = preferences.ambientVolume
        startFocusSound = preferences.startFocusSound
        focusEndSound = preferences.focusEndSound
        breakEndSound = preferences.breakEndSound
        lastTenSecondsTick = preferences.lastTenSecondsTick
        ambientSound = preferences.ambientSound
        quietHoursEnabled = preferences.quietHoursEnabled

        syncSoundEngine()
        refreshIdleDisplay()
    }

    // MARK: - Core FSM Transitions

    func toggleFocusFromShortcut() {
        switch phase {
        case .idle, .focusCompleted, .breakEnded:
            startFocus()
        case .focusing:
            pauseFocus()
        case .paused:
            resumeFocus()
        case .breaking:
            endBreak()
        }
    }

    func startFocus() {
        if cleaningViewModel?.state.isCleaningActive == true { return }

        autoAdvanceTask?.cancel()
        autoAdvanceTask = nil

        if preferences.notificationsEnabled {
            notificationService.requestAuthorizationIfNeeded()
        }

        if case .breaking = phase {
            cleaningViewModel?.stopBreakLock()
        }

        sleepRecoveryPrompt = nil
        preLockCountdownSeconds = nil
        lastTickSoundSecond = nil

        let trimmedTask = taskName.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedTask.isEmpty {
            preferences.recordRecentTask(trimmedTask)
            refreshRecentTasks()
        }

        let now = nowProvider()
        let total = TimeInterval(effectiveFocusMinutes * 60)
        let index = (completedInCurrentCycle % longBreakInterval) + 1
        let session = FocusSession(
            id: UUID(),
            task: trimmedTask,
            startedAt: now,
            endDate: now.addingTimeInterval(total),
            totalDuration: total,
            pomodoroIndex: index
        )

        phase = .focusing(session)
        displaySeconds = session.remainingSeconds(at: now)
        ringProgress = 1.0
        startTickTimer()

        syncSoundEngine()
        soundEngine.playCue(.startFocus(startFocusSound), forcePreview: false)
        soundEngine.startAmbient(ambientSound)
        if preferences.dndIntegrationEnabled {
            ShortcutsFocusModeBridge.setFocusMode(active: true)
        }
        emitMenuBarTimer()
    }

    func endFocusFromShortcut() {
        switch phase {
        case .focusing, .paused:
            endFocusConfirmed()
        case .breaking:
            endBreak()
        case .focusCompleted, .breakEnded:
            phase = .idle
            refreshIdleDisplay()
            emitMenuBarTimer()
        case .idle:
            break
        }
    }

    func pauseFocus(byCleaning: Bool = false, byIdle: Bool = false) {
        guard case .focusing(let session) = phase else { return }
        let now = nowProvider()
        let remaining = max(1, session.endDate.timeIntervalSince(now))
        let paused = PausedFocusSession(
            id: session.id,
            task: session.task,
            startedAt: session.startedAt,
            remainingDuration: remaining,
            totalDuration: session.totalDuration,
            pomodoroIndex: session.pomodoroIndex,
            pausedByCleaning: byCleaning,
            pausedByIdle: byIdle
        )
        phase = .paused(paused)
        displaySeconds = paused.remainingSeconds
        ringProgress = paused.progressFraction
        stopTickTimer()

        soundEngine.stopAmbient(fadeOut: true)
        if !byCleaning && !byIdle {
            soundEngine.playCue(.pauseOrResume, forcePreview: false)
        }
        if preferences.dndIntegrationEnabled {
            ShortcutsFocusModeBridge.setFocusMode(active: false)
        }
        emitMenuBarTimer()
    }

    func resumeFocus() {
        guard case .paused(let paused) = phase else { return }
        sleepRecoveryPrompt = nil
        lastTickSoundSecond = nil
        let now = nowProvider()
        let resumed = FocusSession(
            id: paused.id,
            task: paused.task,
            startedAt: paused.startedAt,
            endDate: now.addingTimeInterval(paused.remainingDuration),
            totalDuration: paused.totalDuration,
            pomodoroIndex: paused.pomodoroIndex
        )
        phase = .focusing(resumed)
        displaySeconds = resumed.remainingSeconds(at: now)
        ringProgress = resumed.progressFraction(at: now)
        startTickTimer()

        syncSoundEngine()
        if !paused.pausedByCleaning {
            soundEngine.playCue(.pauseOrResume, forcePreview: false)
        }
        soundEngine.startAmbient(ambientSound)
        if preferences.dndIntegrationEnabled {
            ShortcutsFocusModeBridge.setFocusMode(active: true)
        }
        emitMenuBarTimer()
    }

    func endFocusConfirmed() {
        autoAdvanceTask?.cancel()
        autoAdvanceTask = nil
        let now = nowProvider()
        switch phase {
        case .focusing(let s):
            let activeElapsed = max(0, s.totalDuration - max(0, s.endDate.timeIntervalSince(now)))
            appendRecord(type: .focus, startAt: now.addingTimeInterval(-activeElapsed), endAt: now, task: s.task, completed: false)
        case .paused(let p):
            let activeElapsed = max(0, p.totalDuration - p.remainingDuration)
            appendRecord(type: .focus, startAt: now.addingTimeInterval(-activeElapsed), endAt: now, task: p.task, completed: false)
        case .idle, .focusCompleted, .breaking, .breakEnded:
            break
        }
        sleepRecoveryPrompt = nil
        preLockCountdownSeconds = nil
        lastTickSoundSecond = nil
        stopTickTimer()
        soundEngine.stopAmbient(fadeOut: true)
        if preferences.dndIntegrationEnabled {
            ShortcutsFocusModeBridge.setFocusMode(active: false)
        }
        phase = .idle
        refreshIdleDisplay()
        emitMenuBarTimer()
    }

    func startBreakFromCompleted() {
        guard case .focusCompleted(let info) = phase else { return }
        autoAdvanceTask?.cancel()
        autoAdvanceTask = nil
        beginBreak(kind: info.nextBreakKind, at: nowProvider())
    }

    func startAnotherRound() {
        autoAdvanceTask?.cancel()
        autoAdvanceTask = nil
        if case .breaking(let b) = phase {
            if b.isLockEngaged {
                cleaningViewModel?.stopBreakLock()
            }
            let recType: FocusRecordType = (b.kind == .long) ? .longBreak : .shortBreak
            appendRecord(type: recType, startAt: b.startedAt, endAt: nowProvider(), task: "", completed: false)
        }
        startFocus()
    }

    // MARK: - Break Controls

    func addOneMinuteToBreak() {
        guard case .breaking(var b) = phase else { return }
        guard b.canExtendOneMinute else { return }
        let now = nowProvider()
        let candidateEnd = b.endDate.addingTimeInterval(60)
        let clampedEnd = min(b.maxAllowedEndDate, candidateEnd)
        let added = max(0, clampedEnd.timeIntervalSince(b.endDate))
        guard added > 0 else { return }

        b.endDate = clampedEnd
        b.totalDuration += added
        b.extensionsUsed += 1
        phase = .breaking(b)
        displaySeconds = b.remainingSeconds(at: now)
        ringProgress = b.progressFraction(at: now)

        if b.isLockEngaged {
            cleaningViewModel?.updateBreakLockDeadline(b.endDate)
        }
        emitMenuBarTimer()
    }

    /// Ends the current break, unconditionally unlocks the keyboard if locked, and returns to ready `.idle`.
    func endBreak() {
        guard case .breaking(let b) = phase else { return }
        let now = nowProvider()
        if b.isLockEngaged {
            cleaningViewModel?.stopBreakLock()
        }
        let recType: FocusRecordType = (b.kind == .long) ? .longBreak : .shortBreak
        appendRecord(type: recType, startAt: b.startedAt, endAt: now, task: "", completed: false)

        preLockCountdownSeconds = nil
        stopTickTimer()
        phase = .idle
        refreshIdleDisplay()
        emitMenuBarTimer()
    }

    func skipBreak() {
        endBreak()
    }

    func dismissBreakEnded() {
        guard case .breakEnded = phase else { return }
        phase = .idle
        refreshIdleDisplay()
        emitMenuBarTimer()
    }

    func cancelPreLockCountdown() {
        guard case .breaking(var b) = phase else { return }
        b.preLockDeadline = nil
        b.lockDismissedEarly = true
        preLockCountdownSeconds = nil
        phase = .breaking(b)
    }

    func unlockBreakKeyboardEarly() {
        guard case .breaking(var b) = phase else { return }
        if b.isLockEngaged {
            cleaningViewModel?.stopBreakLock()
        }
        b.isLockEngaged = false
        b.preLockDeadline = nil
        b.lockDismissedEarly = true
        preLockCountdownSeconds = nil
        phase = .breaking(b)
        emitMenuBarTimer()
    }

    func handleBreakLockExternallyReleased() {
        guard case .breaking(var b) = phase else { return }
        b.isLockEngaged = false
        b.preLockDeadline = nil
        b.lockDismissedEarly = true
        preLockCountdownSeconds = nil
        phase = .breaking(b)
        emitMenuBarTimer()
    }

    // MARK: - Mutual Exclusion with Cleaning

    func handleCleaningWillStart() {
        if case .focusing = phase {
            pauseFocus(byCleaning: true)
        }
    }

    func handleCleaningDidEnd() {
        if case .paused(let p) = phase, p.pausedByCleaning {
            resumeFocus()
        }
    }

    // MARK: - Sleep / Wake & App Termination Safety

    func handleSystemWillSleep() {
        soundEngine.stopAmbient(fadeOut: false)
        if case .breaking(var b) = phase, b.isLockEngaged {
            cleaningViewModel?.stopBreakLock()
            b.isLockEngaged = false
            b.preLockDeadline = nil
            b.lockDismissedEarly = true
            preLockCountdownSeconds = nil
            phase = .breaking(b)
        }
    }

    func handleSystemDidWake(sleptSeconds: TimeInterval) {
        let now = nowProvider()

        switch phase {
        case .focusing(let session):
            if sleptSeconds >= sleepPromptThresholdSeconds {
                let preSleepMoment = now.addingTimeInterval(-sleptSeconds)
                let preservedRemaining = max(1, min(session.totalDuration, session.endDate.timeIntervalSince(preSleepMoment)))
                let paused = PausedFocusSession(
                    id: session.id,
                    task: session.task,
                    startedAt: session.startedAt,
                    remainingDuration: preservedRemaining,
                    totalDuration: session.totalDuration,
                    pomodoroIndex: session.pomodoroIndex,
                    pausedByCleaning: false
                )
                stopTickTimer()
                phase = .paused(paused)
                displaySeconds = paused.remainingSeconds
                ringProgress = paused.progressFraction
                sleepRecoveryPrompt = SleepRecoveryPrompt(
                    sleptMinutes: max(5, Int(round(sleptSeconds / 60.0))),
                    pausedSession: paused
                )
                emitMenuBarTimer()
            } else {
                tick(now: now)
            }

        case .breaking(var b):
            if b.isLockEngaged {
                cleaningViewModel?.stopBreakLock()
                b.isLockEngaged = false
                b.lockDismissedEarly = true
                phase = .breaking(b)
            }
            if now >= b.endDate {
                finishBreak(b, at: now, allowAutoStartFocus: false)
            } else {
                tick(now: now)
            }

        case .idle, .paused, .focusCompleted, .breakEnded:
            break
        }
    }

    func resolveSleepPromptContinue() {
        sleepRecoveryPrompt = nil
        resumeFocus()
    }

    func resolveSleepPromptEnd() {
        sleepRecoveryPrompt = nil
        endFocusConfirmed()
    }

    func handleAppTerminating() {
        autoAdvanceTask?.cancel()
        stopTickTimer()
        soundEngine.stopAmbient(fadeOut: false)
        if preferences.dndIntegrationEnabled, case .focusing = phase {
            ShortcutsFocusModeBridge.setFocusMode(active: false)
        }
        if case .breaking(let b) = phase, b.isLockEngaged {
            cleaningViewModel?.stopBreakLock()
        }
    }

    // MARK: - Absolute endDate Tick Loop

    func tick(now customNow: Date? = nil) {
        let now = customNow ?? nowProvider()

        switch phase {
        case .focusing(let session):
            if idleAutoPauseMinutes > 0,
               idleSecondsProvider() >= TimeInterval(idleAutoPauseMinutes * 60) {
                pauseFocus(byIdle: true)
                return
            }

            let rem = session.remainingSeconds(at: now)
            displaySeconds = rem
            ringProgress = session.progressFraction(at: now)
            emitMenuBarTimer()

            // Optional soft pendulum tick during final 10 seconds
            if lastTenSecondsTick, rem >= 1 && rem <= 10, lastTickSoundSecond != rem {
                lastTickSoundSecond = rem
                soundEngine.playCue(.lastTenSecondsTick, forcePreview: false)
            }

            if now >= session.endDate {
                completeFocusSession(session, at: now)
            }

        case .breaking(var b):
            displaySeconds = b.remainingSeconds(at: now)
            ringProgress = b.progressFraction(at: now)

            if now >= b.endDate {
                finishBreak(b, at: now, allowAutoStartFocus: true)
                return
            }

            if b.behavior.locksKeyboard && !b.isLockEngaged && !b.lockDismissedEarly {
                if let preDeadline = b.preLockDeadline {
                    if now >= preDeadline {
                        b.preLockDeadline = nil
                        preLockCountdownSeconds = nil
                        let locked = cleaningViewModel?.startBreakLock(
                            mode: b.behavior.cleaningMode,
                            deadline: b.endDate
                        ) ?? false
                        if locked {
                            b.isLockEngaged = true
                        } else {
                            b.lockDismissedEarly = true
                        }
                        phase = .breaking(b)
                    } else {
                        preLockCountdownSeconds = max(1, Int(ceil(preDeadline.timeIntervalSince(now))))
                    }
                }
            } else {
                preLockCountdownSeconds = nil
            }

            emitMenuBarTimer()

        case .idle, .paused, .focusCompleted, .breakEnded:
            stopTickTimer()
        }
    }

    // MARK: - Internal Phase Transitions

    private func completeFocusSession(_ session: FocusSession, at now: Date) {
        stopTickTimer()
        soundEngine.stopAmbient(fadeOut: true)
        if preferences.dndIntegrationEnabled {
            ShortcutsFocusModeBridge.setFocusMode(active: false)
        }

        let effectiveStart = session.endDate.addingTimeInterval(-session.totalDuration)
        appendRecord(
            type: .focus,
            startAt: effectiveStart,
            endAt: session.endDate,
            task: session.task,
            completed: true
        )

        completedInCurrentCycle += 1
        let isLongBreak = (completedInCurrentCycle >= longBreakInterval)
        let nextKind: BreakKind = isLongBreak ? .long : .short
        if isLongBreak {
            completedInCurrentCycle = 0
        }

        syncSoundEngine()
        soundEngine.playCue(.focusComplete(focusEndSound), forcePreview: false)

        if preferences.notificationsEnabled {
            notificationService.sendNotification(
                title: L10n.notifFocusDoneTitle,
                body: isLongBreak ? L10n.notifFocusDoneBodyLong : L10n.notifFocusDoneBodyShort,
                kind: .focusComplete
            )
        }

        let info = FocusCompletedInfo(
            id: UUID(),
            task: session.task,
            nextBreakKind: nextKind,
            completedMinutes: Int(round(session.totalDuration / 60.0)),
            finishedAt: now
        )
        phase = .focusCompleted(info)
        ringProgress = 1.0
        emitMenuBarTimer()

        if autoStartNextRound {
            let completedID = info.id
            autoAdvanceTask?.cancel()
            autoAdvanceTask = Task { @MainActor [weak self] in
                guard let self else { return }
                if self.autoAdvanceDelayNanoseconds > 0 {
                    try? await Task.sleep(nanoseconds: self.autoAdvanceDelayNanoseconds)
                }
                guard !Task.isCancelled else { return }
                if case .focusCompleted(let current) = self.phase, current.id == completedID {
                    self.beginBreak(kind: current.nextBreakKind, at: self.nowProvider())
                }
            }
        }
    }

    private func beginBreak(kind: BreakKind, at now: Date) {
        let rawSeconds: TimeInterval = (kind == .long)
            ? TimeInterval(max(1, longBreakMinutes) * 60)
            : TimeInterval(max(10, effectiveShortBreakSeconds))
        let duration = min(Self.maxBreakLockSeconds, rawSeconds)
        let endDate = now.addingTimeInterval(duration)
        let maxEnd = now.addingTimeInterval(min(Self.maxBreakLockSeconds, duration + 15 * 60))

        let behavior = breakBehavior
        let preDeadline: Date? = behavior.locksKeyboard
            ? now.addingTimeInterval(min(preLockLeadSeconds, max(1, duration / 2)))
            : nil

        let tipIdx = breakTipCounter
        breakTipCounter += 1
        let isEye = (selectedPreset == .eye20 && kind == .short)

        let session = BreakSession(
            id: UUID(),
            kind: kind,
            behavior: behavior,
            startedAt: now,
            endDate: endDate,
            totalDuration: duration,
            maxAllowedEndDate: maxEnd,
            preLockDeadline: preDeadline,
            isLockEngaged: false,
            lockDismissedEarly: false,
            extensionsUsed: 0,
            maxExtensions: 3,
            tipIndex: tipIdx,
            isEyeCare: isEye
        )

        phase = .breaking(session)
        displaySeconds = session.remainingSeconds(at: now)
        ringProgress = 1.0
        preLockCountdownSeconds = preDeadline.map { max(1, Int(ceil($0.timeIntervalSince(now)))) }
        startTickTimer()
        emitMenuBarTimer()
    }

    private func finishBreak(_ b: BreakSession, at now: Date, allowAutoStartFocus: Bool) {
        if b.isLockEngaged {
            cleaningViewModel?.stopBreakLock()
        }

        let recType: FocusRecordType = (b.kind == .long) ? .longBreak : .shortBreak
        appendRecord(type: recType, startAt: b.startedAt, endAt: b.endDate, task: "", completed: true)

        preLockCountdownSeconds = nil
        stopTickTimer()

        syncSoundEngine()
        soundEngine.playCue(.breakComplete(breakEndSound), forcePreview: false)

        if preferences.notificationsEnabled {
            notificationService.sendNotification(
                title: L10n.notifBreakDoneTitle,
                body: L10n.notifBreakDoneBody,
                kind: .breakComplete
            )
        }

        if allowAutoStartFocus && autoStartNextRound {
            startFocus()
        } else {
            let endedInfo = BreakEndedInfo(
                id: UUID(),
                kind: b.kind,
                finishedAt: now
            )
            phase = .breakEnded(endedInfo)
            displaySeconds = 0
            ringProgress = 1.0
            emitMenuBarTimer()
        }
    }

    private func appendRecord(type: FocusRecordType, startAt: Date, endAt: Date, task: String, completed: Bool) {
        let record = FocusRecord(
            id: UUID(),
            type: type,
            startAt: startAt,
            endAt: endAt,
            task: task,
            completed: completed
        )
        historyStore.append(record)
        refreshAllStats()
    }

    func refreshAllStats() {
        let now = nowProvider()
        let stats = historyStore.todayStats(now: now)
        todayPomodoroCount = stats.pomodoros
        todayFocusMinutes = stats.focusMinutes
        weeklyStats = historyStore.last7DaysStats(now: now)
        currentStreakDays = historyStore.currentStreakDays(now: now)
        refreshRecentTasks()
    }

    func refreshTodayStats() {
        refreshAllStats()
    }

    private func refreshRecentTasks() {
        var combined = preferences.recentTasks
        for name in historyStore.recentTaskNames(limit: 6) where !combined.contains(name) {
            combined.append(name)
        }
        recentTasks = Array(combined.prefix(6))
    }

    private func refreshIdleDisplay() {
        guard case .idle = phase else { return }
        displaySeconds = effectiveFocusMinutes * 60
        ringProgress = 1.0
    }

    func emitMenuBarTimer() {
        emitFloatingPillVisibility()
        guard preferences.menuBarDisplayMode == .iconAndTime else {
            onMenuBarUpdate?(nil)
            return
        }
        switch phase {
        case .focusing, .paused:
            onMenuBarUpdate?("🍅 \(CleaningSession.formatClock(displaySeconds))")
        case .breaking:
            onMenuBarUpdate?("☕ \(CleaningSession.formatClock(displaySeconds))")
        case .idle, .focusCompleted, .breakEnded:
            onMenuBarUpdate?(nil)
        }
    }

    var shouldShowFloatingFocusPill: Bool {
        guard showFloatingFocusPill else { return false }
        if cleaningViewModel?.state.isActive == true { return false }
        switch phase {
        case .focusing, .paused: return true
        case .idle, .focusCompleted, .breaking, .breakEnded: return false
        }
    }

    func emitFloatingPillVisibility() {
        onFocusPillVisibilityChanged?(shouldShowFloatingFocusPill)
    }

    private func startTickTimer() {
        stopTickTimer()
        tickTimer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.tick()
            }
        }
    }

    private func stopTickTimer() {
        tickTimer?.invalidate()
        tickTimer = nil
    }

    // MARK: - Visual Preview State Injection (GallerySnapshotter only)

    func applyVisualPreview(
        phase newPhase: FocusPhase,
        task: String = "",
        completedInCycle: Int = 0,
        todayCount: Int = 3,
        todayMinutes: Int = 75,
        preLockSeconds: Int? = nil,
        sleepPrompt: SleepRecoveryPrompt? = nil,
        sampleWeeklyStats: [DailyFocusStat]? = nil,
        sampleStreak: Int = 5,
        sampleRecentTasks: [String]? = nil
    ) {
        stopTickTimer()
        autoAdvanceTask?.cancel()
        self.taskName = task
        self.completedInCurrentCycle = completedInCycle
        self.todayPomodoroCount = todayCount
        self.todayFocusMinutes = todayMinutes
        self.preLockCountdownSeconds = preLockSeconds
        self.sleepRecoveryPrompt = sleepPrompt
        self.currentStreakDays = sampleStreak
        if let stats = sampleWeeklyStats {
            self.weeklyStats = stats
        }
        if let recents = sampleRecentTasks {
            self.recentTasks = recents
        }
        self.phase = newPhase

        let now = nowProvider()
        switch newPhase {
        case .idle:
            displaySeconds = effectiveFocusMinutes * 60
            ringProgress = 1.0
        case .focusing(let s):
            displaySeconds = s.remainingSeconds(at: now)
            ringProgress = s.progressFraction(at: now)
        case .paused(let p):
            displaySeconds = p.remainingSeconds
            ringProgress = p.progressFraction
        case .focusCompleted:
            displaySeconds = 0
            ringProgress = 1.0
        case .breaking(let b):
            displaySeconds = b.remainingSeconds(at: now)
            ringProgress = b.progressFraction(at: now)
        case .breakEnded:
            displaySeconds = 0
            ringProgress = 1.0
        }
    }
}
