import Foundation
import CoreGraphics
import Carbon

@MainActor
private final class MockInterceptionService: KeyboardInterceptionServing {
    var onKeyBlocked: ((String) -> Void)?
    var onInterceptionUnexpectedlyLost: (() -> Void)?
    var onEmergencyEscHoldStateChanged: ((Bool) -> Void)?
    var onEmergencyEscHoldProgress: ((Double) -> Void)?
    var onEmergencyEscUnlockTriggered: (() -> Void)?

    var trusted: Bool = true
    var inputMonitoring: Bool = true
    var nextStartResult: Result<TapLayer, CleaningError> = .success(.hid)
    var startCallCount: Int = 0
    var stopCallCount: Int = 0
    var isCurrentlyIntercepting: Bool = false

    func isAccessibilityTrusted(prompt: Bool) -> Bool { trusted }
    func hasInputMonitoringAccess() -> Bool { inputMonitoring }
    func openAccessibilitySettings() {}
    func openInputMonitoringSettings() {}

    func startInterception() -> Result<TapLayer, CleaningError> {
        startCallCount += 1
        if case .success = nextStartResult {
            isCurrentlyIntercepting = true
        }
        return nextStartResult
    }

    func stopInterception() {
        stopCallCount += 1
        isCurrentlyIntercepting = false
    }
}

@MainActor
private final class MockPresenter: SessionPresentationManaging {
    var shouldSucceedPresenting: Bool = true
    var shouldSucceedResync: Bool = true
    var presentCount: Int = 0
    var dismissCount: Int = 0
    var restoredShownCount: Int = 0
    var guidePresentedCount: Int = 0
    var guideDismissedCount: Int = 0
    var lastMenuBarLocked: Bool = false
    var lastMenuBarTimer: String? = nil
    var lastAppearance: AppearanceMode = .system

    func presentActiveSession(_ session: CleaningSession) -> Bool {
        presentCount += 1
        return shouldSucceedPresenting
    }
    func resyncOverlaysIfNeeded(for session: CleaningSession) -> Bool { shouldSucceedResync }
    func showRestoredConfirmation(for mode: CleaningMode) { restoredShownCount += 1 }
    func dismissSessionWindows() { dismissCount += 1 }
    func presentPermissionGuide() { guidePresentedCount += 1 }
    func dismissPermissionGuide(openReadyPopover: Bool) { guideDismissedCount += 1 }
    func updateMenuBarIndicator(isLocked: Bool) { lastMenuBarLocked = isLocked }
    func updateMenuBarTimer(text: String?, isLocked: Bool) {
        lastMenuBarTimer = text
        lastMenuBarLocked = isLocked
    }
    func applyAppearance(_ appearance: AppearanceMode) { lastAppearance = appearance }
}

@MainActor
private final class MockNotificationService: FocusNotificationServing {
    var onActionStartBreak: (() -> Void)?
    var onActionAnotherRound: (() -> Void)?
    var sentCount = 0

    func requestAuthorizationIfNeeded() {}
    func sendNotification(title: String, body: String, kind: FocusNotificationKind) {
        sentCount += 1
    }
}

@MainActor
private final class MockSoundEngine: SoundEngineServing {
    var playedEvents: [String] = []
    var activeAmbient: AmbientSoundOption = .off

    func playCue(_ event: SoundCueEvent, forcePreview: Bool) {
        switch event {
        case .startFocus: playedEvents.append("startFocus")
        case .focusComplete: playedEvents.append("focusComplete")
        case .breakComplete: playedEvents.append("breakComplete")
        case .pauseOrResume: playedEvents.append("pauseOrResume")
        case .lastTenSecondsTick: playedEvents.append("tick")
        case .cleaningLock: playedEvents.append("cleanLock")
        case .cleaningUnlock: playedEvents.append("cleanUnlock")
        }
    }
    func startAmbient(_ option: AmbientSoundOption) { activeAmbient = option }
    func stopAmbient(fadeOut: Bool) { activeAmbient = .off }
    func updateAmbientVolume(_ volume: Double) {}
    func syncConfig(masterEnabled: Bool, masterVolume: Double, ambientVolume: Double, quietHoursEnabled: Bool) {}
}

private var passedCount = 0
private var failedCount = 0

private func expect(_ condition: Bool, _ label: String) {
    if condition {
        passedCount += 1
        print("  ✓ \(label)")
    } else {
        failedCount += 1
        print("  ✗ FAIL: \(label)")
    }
}

@main
struct StateMachineTestRunner {
    @MainActor
    static func main() async {
        print("Running Keynap V2.2 Cleaning + Pomodoro + Audio State Machine Tests...")

        let suiteName = "com.17nas.keynap.v22tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let tempHistoryURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("keynap_v22_test_\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: tempHistoryURL) }

        var fakeNow = Date(timeIntervalSince1970: 1_700_000_000)

        let prefs = UserPreferences(defaults: defaults)
        expect(prefs.mode == .keyboard, "Default mode is Keyboard only")
        expect(prefs.duration == .sec60, "Default auto-unlock duration is 60s")
        expect(prefs.holdToUnlock == true, "Default slide-to-unlock is ON")
        expect(prefs.appearance == .system, "Default appearance is System")
        expect(prefs.breakBehavior == .none, "Default Pomodoro break behavior is None")
        expect(prefs.lastTenSecondsTick == false, "Last 10s tick is OFF by default")
        expect(prefs.ambientSound == .off, "Ambient sound is OFF by default")

        let mockSvc = MockInterceptionService()
        let mockAudio = MockSoundEngine()
        mockSvc.trusted = false
        let presenter = MockPresenter()
        let vm = CleaningViewModel(
            interceptionService: mockSvc,
            preferences: prefs,
            nowProvider: { fakeNow },
            completionDisplayNanoseconds: 10_000_000,
            enableBackgroundPolling: false
        )
        vm.presenter = presenter
        vm.soundEngine = mockAudio
        expect(vm.state == .permissionRequired, "Initial state is permissionRequired when untrusted")

        vm.startCleaning()
        expect(mockSvc.startCallCount == 0 && !vm.state.isActive, "Cannot start cleaning while untrusted")

        vm.openAccessibilitySettings()
        expect(presenter.guidePresentedCount == 1, "Opening Accessibility settings presents side-by-side Permission Guide")
        mockSvc.trusted = true
        vm.checkPermissionsAndSyncState()
        expect(vm.state == .ready, "Permission grant transitions cleanly to ready")
        expect(!vm.state.isActive && mockSvc.startCallCount == 0, "Permission grant never auto-starts cleaning")
        try? await Task.sleep(nanoseconds: 50_000_000)
        expect(presenter.guideDismissedCount == 1, "Permission Guide auto-dismisses once permission is granted")

        // 3-second pre-clean countdown & cancel
        vm.beginCleaningWithCountdown(skipCountdown: false)
        expect(vm.state == .countdown(remainingSeconds: 3), "Pre-clean countdown starts at 3s")
        vm.cancelPreCleanCountdown()
        expect(vm.state == .ready && !mockSvc.isCurrentlyIntercepting, "Cancelling pre-clean countdown returns safely to ready")

        // Start cleaning locks keyboard immediately and Hold Esc 3s unlocks cleanly
        vm.selectedMode = .keyboard
        vm.startCleaning()
        expect(vm.state.isActive && mockSvc.isCurrentlyIntercepting, "Cleaning locks keyboard while keeping mouse/trackpad untouched")
        expect(mockAudio.playedEvents.contains("cleanLock"), "Cleaning lock plays lock cue")
        mockSvc.onEmergencyEscUnlockTriggered?()
        expect(!mockSvc.isCurrentlyIntercepting && mockAudio.playedEvents.contains("cleanUnlock"), "Hold Esc 3s emergency unlock stops interception and plays unlock cue")
        try? await Task.sleep(nanoseconds: 50_000_000)
        expect(vm.state == .ready, "Returns to ready after emergency Esc unlock")

        // Standard timed 60s cleaning, duplicate start guard, monotonic deadline
        vm.selectedMode = .keyboard
        vm.startCleaning()
        let firstSessionID = vm.state.activeSession?.id
        vm.startCleaning()
        expect(vm.state.activeSession?.id == firstSessionID, "Duplicate start ignored safely")

        mockSvc.onKeyBlocked?("")
        mockSvc.onKeyBlocked?("Volume")
        expect(vm.blockedCount == 2, "Blocked key counter increments accurately")

        fakeNow = fakeNow.addingTimeInterval(25)
        vm.tickSession()
        expect(vm.displaySeconds == 35, "Monotonic deadline computes 35s remaining")

        fakeNow = fakeNow.addingTimeInterval(36)
        vm.tickSession()
        expect(!mockSvc.isCurrentlyIntercepting && !presenter.lastMenuBarLocked, "Timer expiry stops interception immediately")
        try? await Task.sleep(nanoseconds: 50_000_000)
        expect(vm.state == .ready, "Returns to ready automatically after confirmation")

        // Overlay failure rolls back interception
        presenter.shouldSucceedPresenting = false
        vm.startCleaning()
        expect(!mockSvc.isCurrentlyIntercepting && vm.state == .error(.overlayFailed), "Overlay failure rolls back tap cleanly")
        presenter.shouldSucceedPresenting = true
        vm.manualRecheckPermissions()

        // Mid-session revocation
        vm.startCleaning()
        mockSvc.trusted = false
        vm.checkPermissionsAndSyncState()
        expect(!mockSvc.isCurrentlyIntercepting && vm.state == .error(.permissionRevoked), "Mid-session revocation releases tap immediately")
        mockSvc.trusted = true
        vm.manualRecheckPermissions()

        // Sleep releases cleaning
        vm.startCleaning()
        vm.handleSystemSleepOrResign()
        expect(!mockSvc.isCurrentlyIntercepting && vm.state == .ready, "System sleep releases cleaning safely")

        // ============================================================
        // PART B: Pomodoro V2.2 FSM (focusCompleted, Audio, Ambient, Weekly Stats, Notifications, Mutual Exclusion)
        // ============================================================

        let store = FocusHistoryStore(fileURL: tempHistoryURL)
        let notif = MockNotificationService()
        let focusVM = FocusViewModel(
            preferences: prefs,
            historyStore: store,
            notificationService: notif,
            soundEngine: mockAudio,
            nowProvider: { fakeNow }
        )
        focusVM.autoAdvanceDelayNanoseconds = 0
        focusVM.cleaningViewModel = vm
        vm.onBeforeCleaningStart = { focusVM.handleCleaningWillStart() }
        vm.onAfterCleaningEnd = { focusVM.handleCleaningDidEnd() }
        vm.onBreakLockExternallyReleased = { focusVM.handleBreakLockExternallyReleased() }
        var lastMenuText: String? = nil
        focusVM.onMenuBarUpdate = { lastMenuText = $0 }

        // Start focus with ambient rain & task -> starts ambient, never locks keyboard, emits "🍅 25:00"
        focusVM.ambientSound = .rain
        focusVM.lastTenSecondsTick = true
        focusVM.taskName = "Design Polish"
        focusVM.startFocus()
        expect(focusVM.phase.isFocusing && !mockSvc.isCurrentlyIntercepting, "Focus starts without intercepting input")
        expect(mockAudio.activeAmbient == .rain, "Ambient rain starts on focus")
        expect(lastMenuText == "🍅 25:00", "Menu bar displays 🍅 25:00 countdown")
        expect(focusVM.recentTasks.first == "Design Polish", "Recent tasks persists entered task")

        // Mutual exclusion: Cleaning pauses Focus & fades out ambient, then resumes Focus & ambient
        vm.startCleaning()
        if case .paused(let p) = focusVM.phase {
            expect(p.pausedByCleaning && mockAudio.activeAmbient == .off, "Cleaning auto-pauses Focus and stops ambient")
        } else {
            expect(false, "Expected Focus paused by Cleaning")
        }
        fakeNow = fakeNow.addingTimeInterval(20)
        vm.unlockByUser()
        expect(focusVM.phase.isFocusing && mockAudio.activeAmbient == .rain, "Cleaning end resumes Focus and ambient")
        try? await Task.sleep(nanoseconds: 50_000_000)

        // Sleep > 5 min prompts Continue vs End
        fakeNow = fakeNow.addingTimeInterval(600)
        focusVM.handleSystemDidWake(sleptSeconds: 600)
        expect(focusVM.sleepRecoveryPrompt != nil && focusVM.sleepRecoveryPrompt?.sleptMinutes == 10, "Sleep >5m prompts recovery (10m)")
        focusVM.resolveSleepPromptContinue()
        expect(focusVM.phase.isFocusing && focusVM.sleepRecoveryPrompt == nil, "Continue resumes Focus cleanly")

        // Last 10s tick fires
        fakeNow = fakeNow.addingTimeInterval(25 * 60 - 5)
        focusVM.tick()
        expect(mockAudio.playedEvents.contains("tick"), "Last 10s pendulum tick plays when enabled")

        // Focus completes -> stops ambient, plays chime, sends notification, enters .focusCompleted (+1 feedback)
        focusVM.breakBehavior = .lockKeyboard
        fakeNow = fakeNow.addingTimeInterval(10)
        focusVM.tick()
        expect(focusVM.phase.isCompleted && mockAudio.activeAmbient == .off, "Focus completion stops ambient and enters .focusCompleted screen")
        expect(focusVM.todayPomodoroCount == 1 && focusVM.todayFocusMinutes == 25, "Today stats accurately records 1 pomodoro / 25m")
        expect(focusVM.currentStreakDays == 1 && focusVM.weeklyStats.count == 7, "Weekly stats builds 7-day breakdown & 1-day streak")

        // User starts break from completed -> 10s pre-lock countdown -> locks keyboard -> blocks cleaning
        focusVM.startBreakFromCompleted()
        expect(focusVM.phase.isBreaking && focusVM.preLockCountdownSeconds == 10, "Break begins with 10s pre-lock countdown")
        expect(lastMenuText?.hasPrefix("☕ ") == true, "Menu bar displays ☕ break countdown")

        fakeNow = fakeNow.addingTimeInterval(11)
        focusVM.tick()
        expect(mockSvc.isCurrentlyIntercepting && focusVM.isBreakLockBlockingCleaning, "After 10s pre-lock, keyboard lock engages")

        let startsBefore = mockSvc.startCallCount
        vm.startCleaning()
        expect(mockSvc.startCallCount == startsBefore, "Manual Cleaning blocked during active Break Lock")

        // "+1 min" is strictly capped at 3 extensions per break
        focusVM.addOneMinuteToBreak()
        focusVM.addOneMinuteToBreak()
        focusVM.addOneMinuteToBreak()
        let endAfter3 = {
            if case .breaking(let b) = focusVM.phase { return (b.extensionsUsed, b.endDate, b.canExtendOneMinute) }
            return (-1, fakeNow, true)
        }()
        focusVM.addOneMinuteToBreak() // 4th attempt MUST be ignored
        let endAfter4 = {
            if case .breaking(let b) = focusVM.phase { return (b.extensionsUsed, b.endDate, b.canExtendOneMinute) }
            return (-1, fakeNow, true)
        }()
        expect(endAfter3.0 == 3 && !endAfter3.2 && endAfter4.0 == 3 && endAfter4.1 == endAfter3.1, "+1 min extension is strictly capped at 3 per break")

        fakeNow = fakeNow.addingTimeInterval(900)
        focusVM.tick()
        expect(!mockSvc.isCurrentlyIntercepting && focusVM.phase.isBreakEnded, "Break expiration auto-unlocks and enters .breakEnded with Next Focus CTA")

        // Emergency unexpected EventTap loss MUST automatically release keyboard lock safely
        vm.startCleaning()
        expect(vm.state.isActive && mockSvc.isCurrentlyIntercepting, "Cleaning active before simulated tap loss")
        mockSvc.onInterceptionUnexpectedlyLost?()
        expect(!mockSvc.isCurrentlyIntercepting && !vm.state.isActive, "Unexpected CGEventTap disable automatically releases lock safely")
        vm.manualRecheckPermissions()
        expect(vm.state == .ready, "Recheck restores ready state after tap loss")

        // Real-time Hold-Esc progress updates smoothly and resets on unlock
        vm.startCleaning()
        mockSvc.onEmergencyEscHoldStateChanged?(true)
        mockSvc.onEmergencyEscHoldProgress?(0.55)
        expect(vm.isHoldingEmergencyEsc && abs(vm.emergencyEscHoldProgress - 0.55) < 0.001, "Hold-Esc progress propagates smoothly to ViewModel")
        mockSvc.onEmergencyEscUnlockTriggered?()
        expect(!mockSvc.isCurrentlyIntercepting && vm.emergencyEscHoldProgress == 0.0, "Hold-Esc unlock resets progress and releases lock")
        try? await Task.sleep(nanoseconds: 50_000_000)

        // End Break during active Break Lock immediately unlocks keyboard and returns to .idle
        focusVM.dismissBreakEnded()
        expect(focusVM.phase == .idle, "Dismissing .breakEnded returns cleanly to .idle")

        // Last-used Tab persists cleanly in UserPreferences
        prefs.lastSelectedTabRaw = "focus"
        expect(prefs.lastSelectedTabRaw == "focus", "UserPreferences remembers last active tab across launches")

        // 4th Pomodoro triggers Long Break
        focusVM.breakBehavior = .lockKeyboard
        for round in 2...4 {
            focusVM.startFocus()
            fakeNow = fakeNow.addingTimeInterval(25 * 60 + 2)
            focusVM.tick()
            if case .focusCompleted(let info) = focusVM.phase {
                if round < 4 {
                    expect(info.nextBreakKind == .short, "Pomodoro \(round)/4 queues Short Break")
                    focusVM.startAnotherRound()
                } else {
                    expect(info.nextBreakKind == .long, "Pomodoro 4/4 queues Long Break")
                    focusVM.startBreakFromCompleted()
                }
            } else {
                expect(false, "Expected .focusCompleted on round \(round)")
            }
        }
        if case .breaking(let b) = focusVM.phase {
            expect(b.kind == .long, "Long Break active after 4th Pomodoro")
        } else {
            expect(false, "Expected Long Break active")
        }
        fakeNow = fakeNow.addingTimeInterval(11)
        focusVM.tick()
        expect(mockSvc.isCurrentlyIntercepting, "Long Break engages keyboard lock")
        focusVM.endBreak()
        expect(!mockSvc.isCurrentlyIntercepting && focusVM.phase == .idle, "End Break immediately unlocks keyboard and returns to .idle")

        // Reload JSON history from disk verifies persistence
        let reloaded = FocusHistoryStore(fileURL: tempHistoryURL)
        expect(reloaded.todayStats(now: fakeNow).pomodoros == 4, "JSON FocusHistoryStore persists 4 completed pomodoros across reloads")

        // Global shortcut toggle starts/pauses focus cleanly
        focusVM.toggleFocusFromShortcut()
        expect(focusVM.phase.isFocusing, "Shortcut starts focus from idle")
        focusVM.toggleFocusFromShortcut()
        expect(focusVM.phase.isPaused, "Shortcut pauses active focus")
        focusVM.toggleFocusFromShortcut()
        expect(focusVM.phase.isFocusing, "Shortcut resumes paused focus")

        // HIDSystemKeyBlocker safety invariants & user UserKeyMapping preservation
        let escUsage: UInt64 = 0x700000029
        expect(!HIDSystemKeyBlocker.blockedSourceUsages.contains(escUsage), "HID blocker NEVER remaps Esc so Hold-Esc-3s emergency unlock stays intact")
        expect(HIDSystemKeyBlocker.blockedSourceUsages.contains(0x700000039), "HID blocker covers Caps Lock (LED & IME switch)")
        expect(HIDSystemKeyBlocker.blockedSourceUsages.contains(0xC0000029F) && HIDSystemKeyBlocker.blockedSourceUsages.contains(0xC000002A0), "HID blocker covers Mission Control & Show Desktop")
        expect(HIDSystemKeyBlocker.blockedSourceUsages.contains(0xFF0100000010) && HIDSystemKeyBlocker.blockedSourceUsages.contains(0xFF0100000011), "HID blocker covers Apple Vendor Expose All & Expose Desktop (12-hex 0xFF01)")

        let sampleHidutilOut = """
        RegistryID  Key                   Value
        100000858   UserKeyMapping   (
                {
                HIDKeyboardModifierMappingDst = 30064771113;
                HIDKeyboardModifierMappingSrc = 30064771129;
            },
                {
                HIDKeyboardModifierMappingDst = 30064771072;
                HIDKeyboardModifierMappingSrc = 30064771130;
            }
        )
        10000082d   UserKeyMapping   (
                {
                HIDKeyboardModifierMappingDst = 30064771113;
                HIDKeyboardModifierMappingSrc = 30064771129;
            }
        )
        """
        let parsedUserMap = HIDSystemKeyBlocker.parseExistingUserMappingPayload(from: sampleHidutilOut)
        expect(parsedUserMap == "{\"UserKeyMapping\":[{\"HIDKeyboardModifierMappingSrc\":30064771129,\"HIDKeyboardModifierMappingDst\":30064771113}]}", "HID parser preserves deduplicated user remaps (CapsLock→Esc) while filtering Keynap NoEvent entries")

        // P1: 20-20-20 Eye Care preset (20 min focus / 20 sec break) & rotating tips
        focusVM.endFocusFromShortcut()
        focusVM.selectedPreset = .eye20
        expect(focusVM.effectiveFocusMinutes == 20 && focusVM.effectiveShortBreakSeconds == 20, "20-20-20 Eye Care preset configures 20m focus and 20s break")
        focusVM.breakBehavior = .none
        focusVM.startFocus()
        fakeNow = fakeNow.addingTimeInterval(20 * 60 + 2)
        focusVM.tick()
        focusVM.startBreakFromCompleted()
        if case .breaking(let eyeBreak) = focusVM.phase {
            expect(eyeBreak.isEyeCare && Int(eyeBreak.totalDuration) == 20, "20-20-20 starts 20-second eye care break")
        } else {
            expect(false, "Expected 20s eye care break active")
        }
        focusVM.endBreak()

        // P1: Idle auto-pause pauses active Focus when idle exceeds configured threshold
        var simulatedIdleSeconds: TimeInterval = 0
        let idleFocusVM = FocusViewModel(
            preferences: prefs,
            historyStore: FocusHistoryStore(fileURL: tempHistoryURL),
            notificationService: notif,
            soundEngine: mockAudio,
            nowProvider: { fakeNow },
            idleSecondsProvider: { simulatedIdleSeconds }
        )
        idleFocusVM.selectedPreset = .p15_3
        idleFocusVM.idleAutoPauseMinutes = 5
        idleFocusVM.startFocus()
        expect(idleFocusVM.phase.isFocusing, "15/3 Focus starts cleanly")
        simulatedIdleSeconds = 310 // > 5 min
        idleFocusVM.tick()
        if case .paused(let p) = idleFocusVM.phase {
            expect(p.pausedByIdle, "Idle auto-pause pauses Focus automatically when idle exceeds 5m")
        } else {
            expect(false, "Expected Focus auto-paused by idle")
        }

        // P1: Live Gray screen overlay switching & Last Cleaned reminder check
        vm.selectedMode = .black
        vm.startCleaning()
        vm.switchOverlayMode(.gray)
        expect(vm.state.activeSession?.mode == .gray && mockSvc.isCurrentlyIntercepting, "Live Black → Gray overlay switch preserves active lock")
        vm.unlockByUser()
        expect(vm.lastCleanedAt != nil, "Cleaning completion records lastCleanedAt timestamp")
        vm.cleaningReminderDays = 7
        fakeNow = fakeNow.addingTimeInterval(8 * 86400)
        expect(vm.isCleaningReminderDue, "Periodic cleaning reminder triggers once overdue")

        // P2: URL Scheme keynap:// command parser
        let c1 = KeynapURLCommand.parse(url: URL(string: "keynap://start?mode=focus&task=WriteSpec")!)
        let c2 = KeynapURLCommand.parse(url: URL(string: "keynap://start?mode=clean&screen=gray")!)
        let c3 = KeynapURLCommand.parse(url: URL(string: "keynap://pause")!)
        let c4 = KeynapURLCommand.parse(url: URL(string: "keynap://unlock")!)
        expect(c1 == .startFocus(task: "WriteSpec") && c2 == .startClean(mode: .gray) && c3 == .pauseFocus && c4 == .stopOrUnlock, "URL Scheme keynap:// parses focus, clean+screen, pause, and unlock commands")

        // Floating Focus Pill visibility & SemVer UpdateChecker comparison
        focusVM.showFloatingFocusPill = true
        focusVM.selectedPreset = .p25_5
        focusVM.startFocus()
        expect(focusVM.shouldShowFloatingFocusPill, "Floating Focus Pill shows automatically when focusing")
        focusVM.showFloatingFocusPill = false
        expect(!focusVM.shouldShowFloatingFocusPill, "Floating Focus Pill hides when user toggles it off")
        focusVM.endFocusConfirmed()

        expect(AppUpdateChecker.isRemoteVersion("2.3.1", newerThan: "2.3.0"), "SemVer recognizes patch update 2.3.1 > 2.3.0")
        expect(AppUpdateChecker.isRemoteVersion("v2.10.0", newerThan: "2.9.9"), "SemVer compares numeric minor versions 2.10.0 > 2.9.9")
        expect(!AppUpdateChecker.isRemoteVersion("2.3.0", newerThan: "2.3.0"), "SemVer reports same version as up to date")
        expect(!AppUpdateChecker.isRemoteVersion("2.2.9", newerThan: "2.3.0"), "SemVer never downgrades older remote version")

        // GitHub Releases JSON parser prefers .dmg asset and falls back to html_url
        let ghJSON = """
        {
          "tag_name": "v2.4.0",
          "html_url": "https://github.com/AmigaMeow/keynap/releases/tag/v2.4.0",
          "body": "Added Focus Slide-to-End and automatic update notifications.",
          "assets": [
            {"name": "Keynap-2.4.0-Universal.dmg.sha256", "browser_download_url": "https://example.com/sha"},
            {"name": "Keynap-2.4.0-Universal.dmg", "browser_download_url": "https://github.com/AmigaMeow/keynap/releases/download/v2.4.0/Keynap-2.4.0-Universal.dmg"}
          ]
        }
        """.data(using: .utf8)!
        let parsedGH = AppUpdateChecker.parseGitHubRelease(data: ghJSON)
        expect(parsedGH?.version == "2.4.0" && parsedGH?.downloadURL.hasSuffix(".dmg") == true, "GitHub release parser extracts SemVer and prefers .dmg asset download URL")

        // Launch at Login status sync reflects enabled / requiresApproval / disabled accurately
        vm.syncLaunchAtLoginStatus(.requiresApproval)
        expect(vm.launchAtLogin && vm.launchAtLoginRequiresApproval, "Launch at Login surfaces macOS requiresApproval prompt")
        vm.syncLaunchAtLoginStatus(.enabled)
        expect(vm.launchAtLogin && !vm.launchAtLoginRequiresApproval, "Launch at Login clears approval flag once enabled")
        vm.syncLaunchAtLoginStatus(.disabled)
        expect(!vm.launchAtLogin && !vm.launchAtLoginRequiresApproval, "Launch at Login syncs disabled state cleanly")

        // Global i18n system locale auto-detection & English fallback
        expect(L10n.resolveSystemLanguage(preferredLanguages: ["ja-JP", "en-US"]) == .ja, "Auto-detects Japanese macOS locale")
        expect(L10n.resolveSystemLanguage(preferredLanguages: ["ko-KR", "en-US"]) == .ko, "Auto-detects Korean macOS locale")
        expect(L10n.resolveSystemLanguage(preferredLanguages: ["zh-Hant-TW"]) == .zhHant, "Auto-detects Traditional Chinese macOS locale")
        expect(L10n.resolveSystemLanguage(preferredLanguages: ["zh-Hans-CN"]) == .zhHans, "Auto-detects Simplified Chinese macOS locale")
        expect(L10n.resolveSystemLanguage(preferredLanguages: ["pt-BR", "it-IT"]) == .en, "Falls back to English for unsupported global locales")
        L10n.languageOverride = .ja
        expect(L10n.startCleaning == "清掃を開始", "Japanese localization returns native UI string")
        L10n.languageOverride = .ko
        expect(L10n.startCleaning == "청소 시작", "Korean localization returns native UI string")
        L10n.languageOverride = nil

        // Customizable Clean Shortcut conflict guard tests
        expect(CustomShortcut.validate(.defaultClean) == .valid, "Default clean shortcut ⌃⌥⌘C is valid and non-conflicting")
        expect(CustomShortcut.defaultClean.displayString == "⌃⌥⌘C", "Default clean shortcut formats cleanly as ⌃⌥⌘C")
        let cmdC = CustomShortcut(keyCode: 8, carbonModifiers: UInt32(cmdKey))
        expect(CustomShortcut.validate(cmdC) == .reservedCommonShortcut, "Blocks universal ⌘C copy shortcut")
        let cmdShift4 = CustomShortcut(keyCode: 21, carbonModifiers: UInt32(cmdKey | shiftKey))
        expect(CustomShortcut.validate(cmdShift4) == .reservedCommonShortcut, "Blocks macOS ⌘⇧4 screenshot shortcut")
        let keynapPanel = CustomShortcut(keyCode: 40, carbonModifiers: UInt32(optionKey | cmdKey))
        expect(CustomShortcut.validate(keynapPanel) == .conflictsWithKeynap, "Blocks conflict with built-in ⌥⌘K shortcut")
        let customSafe = CustomShortcut(keyCode: 37, carbonModifiers: UInt32(optionKey | cmdKey)) // ⌥⌘L
        expect(CustomShortcut.validate(customSafe) == .valid && customSafe.displayString == "⌥⌘L", "Allows custom safe shortcut ⌥⌘L")
        let optL = CustomShortcut(keyCode: 37, carbonModifiers: UInt32(optionKey)) // ⌥L
        expect(CustomShortcut.validate(optL) == .valid && optL.displayString == "⌥L", "Allows convenient single-modifier shortcut ⌥L")
        let cmdShiftL = CustomShortcut(keyCode: 37, carbonModifiers: UInt32(cmdKey | shiftKey)) // ⇧⌘L
        expect(CustomShortcut.validate(cmdShiftL) == .valid, "Allows convenient ⇧⌘L shortcut")

        print("\nTest Summary: \(passedCount) passed, \(failedCount) failed")
        exit(failedCount == 0 ? 0 : 1)
    }
}
