import AppKit
import Foundation

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let preferences = UserPreferences()
    private let interceptionService = MacKeyboardInterceptionService()
    private let notificationService = MacFocusNotificationService()
    private let soundEngine = MacSoundEngine()
    private let historyStore = FocusHistoryStore()
    private let safetyObserver = SystemSafetyObserver()
    private let hotKeyManager = GlobalHotKeyManager()
    private let updateChecker = AppUpdateChecker()

    private lazy var viewModel = CleaningViewModel(
        interceptionService: interceptionService,
        preferences: preferences
    )
    private lazy var focusViewModel = FocusViewModel(
        preferences: preferences,
        historyStore: historyStore,
        notificationService: notificationService,
        soundEngine: soundEngine
    )
    private var coordinator: WindowCoordinator?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let args = CommandLine.arguments
        if let idx = args.firstIndex(of: "--capture-gallery"), idx + 1 < args.count {
            GallerySnapshotter.captureAll(to: args[idx + 1])
            NSApp.terminate(nil)
            return
        }

        // Crash-recovery guard: if a previous session was force-killed while hidutil mapping was active, restore immediately
        HIDSystemKeyBlocker.recoverIfNeededOnLaunch()

        DockIconManager.apply(hideDockIcon: preferences.hideDockIcon)
        viewModel.soundEngine = soundEngine

        // Wire Focus ↔ Cleaning mutual exclusion & upper-layer lock reuse
        focusViewModel.cleaningViewModel = viewModel
        viewModel.onBeforeCleaningStart = { [weak self] in
            self?.focusViewModel.handleCleaningWillStart()
        }
        viewModel.onAfterCleaningEnd = { [weak self] in
            self?.focusViewModel.handleCleaningDidEnd()
        }
        viewModel.onBreakLockExternallyReleased = { [weak self] in
            self?.focusViewModel.handleBreakLockExternallyReleased()
        }
        viewModel.onResetAllDefaults = { [weak self] in
            self?.focusViewModel.reloadFromPreferences()
            self?.hotKeyManager.update(
                panelEnabled: false,
                focusEnabled: false,
                endFocusEnabled: false,
                cleanEnabled: false,
                cleanShortcut: .defaultClean
            )
            LaunchAtLoginManager.setEnabled(false)
            DockIconManager.apply(hideDockIcon: true)
            self?.focusViewModel.emitMenuBarTimer()
        }

        let windowCoordinator = WindowCoordinator(
            viewModel: viewModel,
            focusViewModel: focusViewModel,
            updateChecker: updateChecker
        )
        coordinator = windowCoordinator
        viewModel.presenter = windowCoordinator
        updateChecker.onUpdateDiscovered = { [weak self] manifest in
            guard let self, self.preferences.notificationsEnabled else { return }
            self.notificationService.sendUpdateNotification(
                version: manifest.version,
                downloadURL: manifest.downloadURL
            )
        }
        viewModel.onRequestQuit = {
            NSApp.terminate(nil)
        }

        // Wire General & Audio settings integrations
        if LaunchAtLoginManager.isBundledApp {
            viewModel.syncLaunchAtLoginStatus(LaunchAtLoginManager.currentStatus)
        }
        viewModel.onLaunchAtLoginChanged = { [weak self] enabled in
            let status = LaunchAtLoginManager.setEnabled(enabled)
            if LaunchAtLoginManager.isBundledApp {
                self?.viewModel.syncLaunchAtLoginStatus(status)
            }
        }
        viewModel.onHideDockIconChanged = { hide in
            DockIconManager.apply(hideDockIcon: hide)
        }
        viewModel.onShortcutsChanged = { [weak self] panelOn, focusOn, endFocusOn, cleanOn, cleanShortcut in
            self?.hotKeyManager.update(
                panelEnabled: panelOn,
                focusEnabled: focusOn,
                endFocusEnabled: endFocusOn,
                cleanEnabled: cleanOn,
                cleanShortcut: cleanShortcut
            )
        }
        viewModel.onShortcutRecordingChanged = { [weak self] recording in
            self?.hotKeyManager.setSuspendedForRecording(recording)
        }
        viewModel.onSoundMasterChanged = { [weak self] _ in
            self?.focusViewModel.syncSoundEngine()
        }
        viewModel.onMenuBarDisplayChanged = { [weak self] _ in
            self?.focusViewModel.emitMenuBarTimer()
        }
        viewModel.onNotificationsEnabledChanged = { [weak self] enabled in
            if enabled {
                self?.notificationService.requestAuthorizationIfNeeded()
            }
        }
        focusViewModel.onMenuBarUpdate = { [weak self] timerText in
            guard let self else { return }
            self.coordinator?.updateMenuBarTimer(
                text: timerText,
                isLocked: self.viewModel.state.isActive,
                isResting: self.focusViewModel.phase.isBreaking
            )
        }
        focusViewModel.onFocusPillVisibilityChanged = { [weak self] visible in
            self?.coordinator?.syncFloatingFocusPill(visible: visible)
        }

        hotKeyManager.onTogglePanel = { [weak self] in
            self?.coordinator?.toggleFromHotKey()
        }
        hotKeyManager.onToggleFocus = { [weak self] in
            guard let self, !self.viewModel.state.isActive else { return }
            self.focusViewModel.toggleFocusFromShortcut()
        }
        hotKeyManager.onEndFocus = { [weak self] in
            guard let self, !self.viewModel.state.isActive else { return }
            self.focusViewModel.endFocusFromShortcut()
        }
        hotKeyManager.onStartClean = { [weak self] in
            guard let self, !self.viewModel.state.isActive else { return }
            self.viewModel.startCleaningFromShortcut()
        }
        hotKeyManager.update(
            panelEnabled: viewModel.globalShortcutEnabled,
            focusEnabled: viewModel.focusShortcutEnabled,
            endFocusEnabled: viewModel.endFocusShortcutEnabled,
            cleanEnabled: viewModel.cleanShortcutEnabled,
            cleanShortcut: viewModel.cleanShortcut
        )

        // Safety hooks: sleep/wake, active refresh, display hot-plug
        safetyObserver.onSystemWillSleep = { [weak self] in
            self?.focusViewModel.handleSystemWillSleep()
        }
        safetyObserver.onSystemDidWake = { [weak self] sleptSeconds in
            self?.focusViewModel.handleSystemDidWake(sleptSeconds: sleptSeconds)
        }
        safetyObserver.onSystemSleepOrResign = { [weak self] in
            self?.viewModel.handleSystemSleepOrResign()
        }
        safetyObserver.onAppDidBecomeActive = { [weak self] in
            self?.viewModel.checkPermissionsAndSyncState()
            if LaunchAtLoginManager.isBundledApp {
                self?.viewModel.syncLaunchAtLoginStatus(LaunchAtLoginManager.currentStatus)
            }
            self?.focusViewModel.refreshAllStats()
        }
        safetyObserver.onScreenParametersChanged = { [weak self] in
            self?.viewModel.handleScreenParametersChanged()
        }
        safetyObserver.startObserving()

        installSignalSafety()

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) { [weak self] in
            self?.coordinator?.showPopoverOnLaunch()
        }

        // Quiet background update check (throttled to once every 24h)
        DispatchQueue.main.asyncAfter(deadline: .now() + 5.0) { [weak self] in
            self?.updateChecker.checkInBackgroundIfNeeded()
        }
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        for url in urls {
            guard let cmd = KeynapURLCommand.parse(url: url) else { continue }
            switch cmd {
            case .startFocus(let task):
                if let task { focusViewModel.taskName = task }
                preferences.lastSelectedTabRaw = "focus"
                focusViewModel.startFocus()
            case .startClean(let mode):
                if let mode { viewModel.selectedMode = mode }
                preferences.lastSelectedTabRaw = "clean"
                viewModel.startCleaning()
            case .pauseFocus:
                focusViewModel.pauseFocus()
            case .resumeFocus:
                focusViewModel.resumeFocus()
            case .stopOrUnlock:
                if viewModel.state.isActive {
                    viewModel.unlockByUser()
                } else {
                    focusViewModel.endFocusFromShortcut()
                }
            }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        NSApp.presentationOptions = []
        hotKeyManager.unregisterAll()
        safetyObserver.stopObserving()
        focusViewModel.handleAppTerminating()
        viewModel.releaseSession(reason: .appTerminating)
    }

    private var sigIntSource: DispatchSourceSignal?
    private var sigTermSource: DispatchSourceSignal?

    private func installSignalSafety() {
        signal(SIGINT, SIG_IGN)
        signal(SIGTERM, SIG_IGN)

        let intSrc = DispatchSource.makeSignalSource(signal: SIGINT, queue: .main)
        intSrc.setEventHandler { [weak self] in
            NSApp.presentationOptions = []
            self?.focusViewModel.handleAppTerminating()
            self?.viewModel.releaseSession(reason: .appTerminating)
            NSApp.terminate(nil)
        }
        intSrc.resume()
        sigIntSource = intSrc

        let termSrc = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
        termSrc.setEventHandler { [weak self] in
            NSApp.presentationOptions = []
            self?.focusViewModel.handleAppTerminating()
            self?.viewModel.releaseSession(reason: .appTerminating)
            NSApp.terminate(nil)
        }
        termSrc.resume()
        sigTermSource = termSrc
    }
}

@main
struct KeyboardCleanV2Main {
    static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let delegate = AppDelegate()
        app.delegate = delegate
        withExtendedLifetime(delegate) {
            app.run()
        }
    }
}
