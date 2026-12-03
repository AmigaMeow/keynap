import AppKit
import SwiftUI

/// Renders comprehensive 2x Retina Light & Dark screenshots of ALL redesigned Keynap V2.2 screens
/// (Cleaning 4-mode Ready, 3s Countdown, Active Cleaning w/ Emergency Esc note, Focus Idle w/ soft 35% ring,
/// Focus Active w/ Primary Pause + Anti-misclick End, Focus Paused, Focus Completed +1, Focus Break w/ 3 entries,
/// Expanded 7-Day Weekly Stats + Custom 3-Stepper, Complete Settings w/ Audio section, and Permission Guide).
@MainActor
enum GallerySnapshotter {
    private final class SnapshotMockService: KeyboardInterceptionServing {
        var onKeyBlocked: ((String) -> Void)?
        var onInterceptionUnexpectedlyLost: (() -> Void)?
        var onEmergencyEscHoldStateChanged: ((Bool) -> Void)?
        var onEmergencyEscHoldProgress: ((Double) -> Void)?
        var onEmergencyEscUnlockTriggered: (() -> Void)?
        var trusted: Bool = true
        var inputMonitoring: Bool = true

        func isAccessibilityTrusted(prompt: Bool) -> Bool { trusted }
        func hasInputMonitoringAccess() -> Bool { inputMonitoring }
        func openAccessibilitySettings() {}
        func openInputMonitoringSettings() {}
        func startInterception() -> Result<TapLayer, CleaningError> { .success(.hid) }
        func stopInterception() {}
    }

    private final class SnapshotNotif: FocusNotificationServing {
        var onActionStartBreak: (() -> Void)?
        var onActionAnotherRound: (() -> Void)?
        func requestAuthorizationIfNeeded() {}
        func sendNotification(title: String, body: String, kind: FocusNotificationKind) {}
    }

    private final class SnapshotSound: SoundEngineServing {
        func playCue(_ event: SoundCueEvent, forcePreview: Bool) {}
        func startAmbient(_ option: AmbientSoundOption) {}
        func stopAmbient(fadeOut: Bool) {}
        func updateAmbientVolume(_ volume: Double) {}
        func syncConfig(masterEnabled: Bool, masterVolume: Double, ambientVolume: Double, quietHoursEnabled: Bool) {}
    }

    static func captureAll(to outputDir: String) {
        let fm = FileManager.default
        try? fm.createDirectory(atPath: outputDir, withIntermediateDirectories: true)

        let suiteName = "com.17nas.keynap.v22snap-\(UUID().uuidString)"
        let tempDefaults = UserDefaults(suiteName: suiteName)!
        defer { tempDefaults.removePersistentDomain(forName: suiteName) }

        let tempHistory = FileManager.default.temporaryDirectory
            .appendingPathComponent("keynap_v22snap_\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: tempHistory) }

        let service = SnapshotMockService()
        let prefs = UserPreferences(defaults: tempDefaults)
        let now = Date()
        let vm = CleaningViewModel(
            interceptionService: service,
            preferences: prefs,
            nowProvider: { now },
            enableBackgroundPolling: false
        )
        let focusVM = FocusViewModel(
            preferences: prefs,
            historyStore: FocusHistoryStore(fileURL: tempHistory),
            notificationService: SnapshotNotif(),
            soundEngine: SnapshotSound(),
            nowProvider: { now }
        )

        let sampleWeek: [DailyFocusStat] = [
            DailyFocusStat(id: "-6", date: now, label: "四", pomodoros: 2, minutes: 50, isToday: false),
            DailyFocusStat(id: "-5", date: now, label: "五", pomodoros: 4, minutes: 100, isToday: false),
            DailyFocusStat(id: "-4", date: now, label: "六", pomodoros: 1, minutes: 25, isToday: false),
            DailyFocusStat(id: "-3", date: now, label: "日", pomodoros: 3, minutes: 75, isToday: false),
            DailyFocusStat(id: "-2", date: now, label: "一", pomodoros: 5, minutes: 125, isToday: false),
            DailyFocusStat(id: "-1", date: now, label: "二", pomodoros: 4, minutes: 100, isToday: false),
            DailyFocusStat(id: "0", date: now, label: "今", pomodoros: 3, minutes: 75, isToday: true),
        ]
        let sampleRecents = ["重构 Keynap 视觉", "写周报", "代码评审"]

        L10n.languageOverride = .zh

        // 01/02 Clean Tab Ready (4 clean modes + LED Switch ON) Light & Dark
        service.trusted = true
        vm.selectedMode = .keyboard
        vm.selectedDuration = .sec60
        vm.holdToUnlock = true
        vm.applyVisualPreviewState(.ready)
        focusVM.applyVisualPreview(phase: .idle, completedInCycle: 1, todayCount: 3, todayMinutes: 75, sampleWeeklyStats: sampleWeek, sampleStreak: 7, sampleRecentTasks: sampleRecents)
        vm.appearance = .light
        savePanel(name: "01-clean-ready-light", view: MenuBarRootView(viewModel: vm, focusViewModel: focusVM, initialTab: .clean), dark: false, dir: outputDir)
        vm.appearance = .dark
        savePanel(name: "02-clean-ready-dark", view: MenuBarRootView(viewModel: vm, focusViewModel: focusVM, initialTab: .clean), dark: true, dir: outputDir)

        // 03 Clean 3-second Pre-Lock Countdown (Light)
        vm.appearance = .light
        vm.applyVisualPreviewState(.countdown(remainingSeconds: 2))
        savePanel(name: "03-clean-countdown-light", view: MenuBarRootView(viewModel: vm, focusViewModel: focusVM, initialTab: .clean), dark: false, dir: outputDir)

        // 04/05 Active Cleaning (9pt ring + Fixed 3-line readout + Bencho Slide-to-Unlock + Hold Esc 3s) Light & Dark
        let activeClean = CleaningSession(
            id: UUID(),
            mode: .keyboard,
            duration: .sec60,
            holdToUnlock: true,
            tapLayer: .hid,
            startedAt: now.addingTimeInterval(-13),
            deadline: now.addingTimeInterval(47)
        )
        vm.applyVisualPreviewState(.active(activeClean), blocked: 5)
        vm.appearance = .light
        savePanel(name: "04-clean-active-light", view: FloatingSessionContainerView(viewModel: vm, focusViewModel: focusVM), dark: false, dir: outputDir, alreadyFramed: true)
        vm.appearance = .dark
        savePanel(name: "05-clean-active-dark", view: FloatingSessionContainerView(viewModel: vm, focusViewModel: focusVM), dark: true, dir: outputDir, alreadyFramed: true)

        // 06/07 Focus Idle (Soft 12% track + 35% full ring, Neutral Ready pill, unified Red selection, 3-line readout) Light & Dark
        vm.applyVisualPreviewState(.ready)
        focusVM.selectedPreset = .p25_5
        focusVM.breakBehavior = .none
        focusVM.applyVisualPreview(phase: .idle, completedInCycle: 1, todayCount: 3, todayMinutes: 75, sampleWeeklyStats: sampleWeek, sampleStreak: 7, sampleRecentTasks: sampleRecents)
        vm.appearance = .light
        savePanel(name: "06-focus-idle-light", view: MenuBarRootView(viewModel: vm, focusViewModel: focusVM, initialTab: .focus), dark: false, dir: outputDir)
        vm.appearance = .dark
        savePanel(name: "07-focus-idle-dark", view: MenuBarRootView(viewModel: vm, focusViewModel: focusVM, initialTab: .focus), dark: true, dir: outputDir)

        // 08 Focus Idle with Expanded Weekly 7-Day Bar Chart + Custom 3-Stepper (Light)
        focusVM.selectedPreset = .custom
        vm.appearance = .light
        savePanel(name: "08-focus-stats-custom-light", view: MenuBarRootView(viewModel: vm, focusViewModel: focusVM, initialTab: .focus, initialShowWeeklyStats: true), dark: false, dir: outputDir)
        focusVM.selectedPreset = .p25_5

        // 09/10 Focus Running (100% Red 9pt ring, Primary Pause + Anti-misclick End) Light & Dark
        let focusSess = FocusSession(
            id: UUID(),
            task: "重构 Keynap 视觉",
            startedAt: now.addingTimeInterval(-360),
            endDate: now.addingTimeInterval(1140),
            totalDuration: 1500,
            pomodoroIndex: 2
        )
        focusVM.applyVisualPreview(phase: .focusing(focusSess), task: "重构 Keynap 视觉", completedInCycle: 1, todayCount: 3, todayMinutes: 75, sampleWeeklyStats: sampleWeek, sampleStreak: 7)
        vm.appearance = .light
        savePanel(name: "09-focus-running-light", view: MenuBarRootView(viewModel: vm, focusViewModel: focusVM, initialTab: .focus), dark: false, dir: outputDir)
        vm.appearance = .dark
        savePanel(name: "10-focus-running-dark", view: MenuBarRootView(viewModel: vm, focusViewModel: focusVM, initialTab: .focus), dark: true, dir: outputDir)

        // 11 Focus Paused (Light & Dark)
        let pausedSess = PausedFocusSession(
            id: UUID(),
            task: "重构 Keynap 视觉",
            startedAt: now.addingTimeInterval(-360),
            remainingDuration: 1140,
            totalDuration: 1500,
            pomodoroIndex: 2,
            pausedByCleaning: false
        )
        focusVM.applyVisualPreview(phase: .paused(pausedSess), task: "重构 Keynap 视觉", completedInCycle: 1, todayCount: 3, todayMinutes: 75, sampleWeeklyStats: sampleWeek, sampleStreak: 7)
        vm.appearance = .dark
        savePanel(name: "11-focus-paused-dark", view: MenuBarRootView(viewModel: vm, focusViewModel: focusVM, initialTab: .focus), dark: true, dir: outputDir)

        // 12/13 Focus Completed (+1 番茄 feedback) Light & Dark
        let completedInfo = FocusCompletedInfo(
            id: UUID(),
            task: "重构 Keynap 视觉",
            nextBreakKind: .short,
            completedMinutes: 25,
            finishedAt: now
        )
        focusVM.applyVisualPreview(phase: .focusCompleted(completedInfo), task: "重构 Keynap 视觉", completedInCycle: 2, todayCount: 4, todayMinutes: 100, sampleWeeklyStats: sampleWeek, sampleStreak: 7)
        vm.appearance = .light
        savePanel(name: "12-focus-completed-light", view: MenuBarRootView(viewModel: vm, focusViewModel: focusVM, initialTab: .focus), dark: false, dir: outputDir)
        vm.appearance = .dark
        savePanel(name: "13-focus-completed-dark", view: MenuBarRootView(viewModel: vm, focusViewModel: focusVM, initialTab: .focus), dark: true, dir: outputDir)

        // 14/15 Focus Break (Deduplicated Mint Ring + Flat Lock Bar + [+1 min][End Break]) Light & Dark
        let breakSess = BreakSession(
            id: UUID(),
            kind: .short,
            behavior: .lockKeyboard,
            startedAt: now.addingTimeInterval(-60),
            endDate: now.addingTimeInterval(240),
            totalDuration: 300,
            maxAllowedEndDate: now.addingTimeInterval(1140),
            preLockDeadline: nil,
            isLockEngaged: true,
            lockDismissedEarly: false,
            extensionsUsed: 0,
            maxExtensions: 3
        )
        focusVM.applyVisualPreview(phase: .breaking(breakSess), completedInCycle: 2, todayCount: 4, todayMinutes: 100, sampleWeeklyStats: sampleWeek, sampleStreak: 7)
        vm.appearance = .light
        savePanel(name: "14-focus-break-light", view: MenuBarRootView(viewModel: vm, focusViewModel: focusVM, initialTab: .focus), dark: false, dir: outputDir)
        vm.appearance = .dark
        savePanel(name: "15-focus-break-dark", view: MenuBarRootView(viewModel: vm, focusViewModel: focusVM, initialTab: .focus), dark: true, dir: outputDir)

        // 15b Focus Break Live Esc-Hold Progress (62% filled) Dark
        vm.applyVisualPreviewState(.ready, blocked: 0, escProgress: 0.62)
        savePanel(name: "15b-focus-break-esc-progress-dark", view: MenuBarRootView(viewModel: vm, focusViewModel: focusVM, initialTab: .focus), dark: true, dir: outputDir)
        vm.applyVisualPreviewState(.ready, blocked: 0, escProgress: 0.0)

        // 15c/15d Focus Break Ended (Auto-Unlocked -> Solid CTA "Start Next Focus") Light & Dark
        let breakEndedInfo = BreakEndedInfo(id: UUID(), kind: .short, finishedAt: now)
        focusVM.applyVisualPreview(phase: .breakEnded(breakEndedInfo), completedInCycle: 2, todayCount: 4, todayMinutes: 100, sampleWeeklyStats: sampleWeek, sampleStreak: 7)
        vm.appearance = .light
        savePanel(name: "15c-focus-break-ended-light", view: MenuBarRootView(viewModel: vm, focusViewModel: focusVM, initialTab: .focus), dark: false, dir: outputDir)
        vm.appearance = .dark
        savePanel(name: "15d-focus-break-ended-dark", view: MenuBarRootView(viewModel: vm, focusViewModel: focusVM, initialTab: .focus), dark: true, dir: outputDir)

        // 16/17 Settings Full (General + Focus + Sounds & Ambience + Permissions + About) Light & Dark
        service.trusted = true
        service.inputMonitoring = true
        vm.checkPermissionsAndSyncState()
        focusVM.ambientSound = .rain
        focusVM.applyVisualPreview(phase: .idle)
        vm.appearance = .light
        let fullSettingsLight = SettingsView(viewModel: vm, focusViewModel: focusVM, unclippedForSnapshot: true)
            .frame(width: QPLayout.panelWidth)
            .background(KeynapPanelBackdrop())
        savePanel(name: "16-settings-full-light", view: fullSettingsLight, dark: false, dir: outputDir)

        vm.appearance = .dark
        let fullSettingsDark = SettingsView(viewModel: vm, focusViewModel: focusVM, unclippedForSnapshot: true)
            .frame(width: QPLayout.panelWidth)
            .background(KeynapPanelBackdrop())
        savePanel(name: "17-settings-full-dark", view: fullSettingsDark, dark: true, dir: outputDir)

        // 18/19 EN-US Full GitHub Gallery (Clean Light/Dark, Active Lock Dark, Focus Light/Dark, Break Dark)
        L10n.languageOverride = .en
        vm.selectedMode = .keyboard
        vm.selectedDuration = .sec60
        vm.holdToUnlock = true
        vm.applyVisualPreviewState(.ready)
        focusVM.ambientSound = .off
        focusVM.applyVisualPreview(phase: .idle, completedInCycle: 1, todayCount: 3, todayMinutes: 75, sampleWeeklyStats: sampleWeek, sampleStreak: 7, sampleRecentTasks: ["Design Review", "Refactor UI"])
        vm.appearance = .light
        savePanel(name: "20-en-clean-light", view: MenuBarRootView(viewModel: vm, focusViewModel: focusVM, initialTab: .clean), dark: false, dir: outputDir)
        vm.appearance = .dark
        savePanel(name: "21-en-clean-dark", view: MenuBarRootView(viewModel: vm, focusViewModel: focusVM, initialTab: .clean), dark: true, dir: outputDir)

        vm.applyVisualPreviewState(.active(activeClean), blocked: 5)
        vm.appearance = .dark
        savePanel(name: "22-en-clean-active-dark", view: FloatingSessionContainerView(viewModel: vm, focusViewModel: focusVM), dark: true, dir: outputDir, alreadyFramed: true)

        vm.applyVisualPreviewState(.ready)
        vm.appearance = .light
        savePanel(name: "18-focus-idle-light-en", view: MenuBarRootView(viewModel: vm, focusViewModel: focusVM, initialTab: .focus), dark: false, dir: outputDir)
        vm.appearance = .dark
        savePanel(name: "23-en-focus-dark", view: MenuBarRootView(viewModel: vm, focusViewModel: focusVM, initialTab: .focus), dark: true, dir: outputDir)

        focusVM.applyVisualPreview(phase: .breaking(breakSess), completedInCycle: 2, todayCount: 4, todayMinutes: 100)
        vm.appearance = .dark
        savePanel(name: "19-focus-break-dark-en", view: MenuBarRootView(viewModel: vm, focusViewModel: focusVM, initialTab: .focus), dark: true, dir: outputDir)

        // 26/27 Japanese & Korean visual verification spot-checks
        L10n.languageOverride = .ja
        vm.applyVisualPreviewState(.ready)
        focusVM.applyVisualPreview(phase: .idle, completedInCycle: 1, todayCount: 3, todayMinutes: 75)
        vm.appearance = .light
        savePanel(name: "26-ja-clean-light", view: MenuBarRootView(viewModel: vm, focusViewModel: focusVM, initialTab: .clean), dark: false, dir: outputDir)

        L10n.languageOverride = .ko
        vm.appearance = .dark
        savePanel(name: "27-ko-focus-dark", view: MenuBarRootView(viewModel: vm, focusViewModel: focusVM, initialTab: .focus), dark: true, dir: outputDir)

        L10n.languageOverride = nil
    }

    private static func savePanel<V: View>(name: String, view: V, dark: Bool, dir: String, alreadyFramed: Bool = false) {
        let appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        let wrapped: AnyView
        if alreadyFramed {
            wrapped = AnyView(
                view
                    .padding(20)
                    .background(dark ? QPColor.hex(0x111214) : QPColor.hex(0xE4E6EA))
                    .environment(\.colorScheme, dark ? .dark : .light)
            )
        } else {
            wrapped = AnyView(
                view
                    .clipShape(RoundedRectangle(cornerRadius: QPLayout.panelRadius, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: QPLayout.panelRadius, style: .continuous)
                            .stroke(dark ? Color.white.opacity(0.09) : Color.black.opacity(0.08), lineWidth: 1)
                    )
                    .padding(20)
                    .background(dark ? QPColor.hex(0x111214) : QPColor.hex(0xE4E6EA))
                    .environment(\.colorScheme, dark ? .dark : .light)
            )
        }

        let hosting = NSHostingView(rootView: wrapped)
        hosting.appearance = appearance
        let fit = hosting.fittingSize
        let size = NSSize(width: ceil(fit.width), height: ceil(fit.height))
        hosting.frame = NSRect(origin: .zero, size: size)
        hosting.layoutSubtreeIfNeeded()

        let panelPtW = Int(size.width - 40)
        let panelPtH = Int(size.height - 40)
        writeRetinaPNG(view: hosting, appearance: appearance, path: "\(dir)/\(name).png")
        print("CAPTURED \(name).png | panel=\(panelPtW)x\(panelPtH)pt | appearance=\(dark ? "dark" : "light")")
    }

    private static func writeRetinaPNG(view: NSView, appearance: NSAppearance?, path: String) {
        let scale: CGFloat = 2.0
        let pxW = Int(view.bounds.width * scale)
        let pxH = Int(view.bounds.height * scale)

        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: pxW,
            pixelsHigh: pxH,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ) else { return }

        rep.size = view.bounds.size

        NSGraphicsContext.saveGraphicsState()
        if let ctx = NSGraphicsContext(bitmapImageRep: rep) {
            NSGraphicsContext.current = ctx
            appearance?.performAsCurrentDrawingAppearance {
                view.displayIgnoringOpacity(view.bounds, in: ctx)
            }
        }
        NSGraphicsContext.restoreGraphicsState()

        if let data = rep.representation(using: .png, properties: [:]) {
            try? data.write(to: URL(fileURLWithPath: path))
        }
    }
}
