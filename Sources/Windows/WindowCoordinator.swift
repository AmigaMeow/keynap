import AppKit
import SwiftUI

/// Borderless NSPanel subclass that can become key so Keynap holds active foreground kiosk
/// presentation lock (blocking Mission Control, Dock, App Switching, and Symbolic Hotkeys universally).
private final class KeyableFloatingPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

/// Native AppKit window & menu bar coordinator implementing SessionPresentationManaging.
/// Owns:
/// 1. Monochrome template NSStatusItem + optional monospaced Pomodoro countdown text
/// 2. Content-sized fixed 360pt NSPopover (Clean Tab / Focus Tab / Settings / Safety) with animated height changes
/// 3. Independent floating draggable 360pt SessionPanel (Keyboard-Only Cleaning OR Break Keyboard Lock)
/// 4. Side-by-side upper-right Dock-safe PermissionGuidePanel
/// 5. Multi-monitor pure #000000 / #FFFFFF overlay windows + bottom-center HUDPanel
@MainActor
final class WindowCoordinator: NSObject, SessionPresentationManaging {
    private let viewModel: CleaningViewModel
    private let focusViewModel: FocusViewModel
    private let updateChecker: AppUpdateChecker
    private var statusItem: NSStatusItem!
    private var popover: NSPopover!
    private var sessionPanel: NSPanel?
    private var focusPillPanel: NSPanel?
    private var permissionGuidePanel: NSPanel?
    private var overlayWindows: [NSWindow] = []
    private var hudPanel: NSPanel?

    private var currentMenuBarTimerText: String? = nil
    private var currentMenuBarLocked: Bool = false
    private var currentMenuBarResting: Bool = false
    private var isKioskGuardActive: Bool = false
    private var kioskHidesMenuBar: Bool = false
    private var resignActiveObserver: NSObjectProtocol?

    init(viewModel: CleaningViewModel, focusViewModel: FocusViewModel, updateChecker: AppUpdateChecker) {
        self.viewModel = viewModel
        self.focusViewModel = focusViewModel
        self.updateChecker = updateChecker
        super.init()
        setupMenuBarAndPopover()
        applyAppearance(viewModel.appearance)
        installKioskFocusGuardObserver()
    }

    deinit {
        if let token = resignActiveObserver {
            NotificationCenter.default.removeObserver(token)
        }
    }

    private func installKioskFocusGuardObserver() {
        resignActiveObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didResignActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.isKioskGuardActive, self.viewModel.state.isActive else { return }
                // Prevent accidental mouse clicks outside Keynap's floating panel from dropping
                // macOS WindowServer Kiosk Presentation Lock or PushSymbolicHotKeyMode mid-clean.
                self.applyKioskPresentationOptions(hideMenuBar: self.kioskHidesMenuBar)
                (self.hudPanel ?? self.sessionPanel)?.makeKeyAndOrderFront(nil)
            }
        }
    }

    private func setupMenuBarAndPopover() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        updateMenuBarTimer(text: nil, isLocked: false)

        if let button = statusItem.button {
            button.target = self
            button.action = #selector(handleStatusItemClick(_:))
        }

        let rootView = MenuBarRootView(viewModel: viewModel, focusViewModel: focusViewModel, updateChecker: updateChecker)
        let hosting = NSHostingController(rootView: rootView)
        hosting.sizingOptions = [.preferredContentSize]

        popover = NSPopover()
        popover.behavior = .transient
        popover.animates = !QPAnimation.reduceMotion
        popover.contentViewController = hosting
    }

    func showPopoverOnLaunch() {
        showPopover()
    }

    func toggleFromHotKey() {
        handleStatusItemClick(nil)
    }

    @objc private func handleStatusItemClick(_ sender: AnyObject?) {
        if viewModel.state.isActive {
            if let panel = hudPanel {
                panel.orderFrontRegardless()
            } else if let panel = sessionPanel {
                panel.orderFrontRegardless()
            } else {
                showPopover()
            }
            return
        }

        if popover.isShown {
            popover.performClose(sender)
        } else {
            showPopover()
        }
    }

    func showPopover() {
        viewModel.checkPermissionsAndSyncState()
        focusViewModel.refreshTodayStats()
        guard let button = statusItem.button else { return }
        applyAppearance(viewModel.appearance)
        NSApp.activate(ignoringOtherApps: true)
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
    }

    // MARK: - SessionPresentationManaging

    func updateMenuBarIndicator(isLocked: Bool) {
        currentMenuBarLocked = isLocked
        renderMenuBarButton()
    }

    func updateMenuBarTimer(text: String?, isLocked: Bool) {
        updateMenuBarTimer(text: text, isLocked: isLocked, isResting: focusViewModel.phase.isBreaking)
    }

    func updateMenuBarTimer(text: String?, isLocked: Bool, isResting: Bool) {
        currentMenuBarTimerText = text
        currentMenuBarLocked = isLocked
        currentMenuBarResting = isResting
        renderMenuBarButton()
    }

    private func renderMenuBarButton() {
        guard let button = statusItem.button else { return }
        let desc = currentMenuBarLocked ? "\(L10n.appTitle) · \(L10n.keyboardLockedTitle)" : L10n.appTitle
        let image = KeynapMenuBarIcon.makeTemplateImage(isLocked: currentMenuBarLocked, isResting: currentMenuBarResting)
        image.accessibilityDescription = desc
        button.image = image
        button.toolTip = desc

        if let text = currentMenuBarTimerText, !text.isEmpty, viewModel.menuBarDisplayMode == .iconAndTime {
            let font = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium)
            let attrs: [NSAttributedString.Key: Any] = [
                .font: font,
                .baselineOffset: 0.5
            ]
            button.attributedTitle = NSAttributedString(string: " \(text)", attributes: attrs)
            button.imagePosition = .imageLeading
        } else {
            button.attributedTitle = NSAttributedString(string: "")
            button.title = ""
            button.imagePosition = .imageOnly
        }
    }

    func applyAppearance(_ appearance: AppearanceMode) {
        let nsAppearance: NSAppearance?
        switch appearance {
        case .system: nsAppearance = nil
        case .light: nsAppearance = NSAppearance(named: .aqua)
        case .dark: nsAppearance = NSAppearance(named: .darkAqua)
        }
        NSApp.appearance = nsAppearance
        popover?.appearance = nsAppearance
        sessionPanel?.appearance = nsAppearance
        focusPillPanel?.appearance = nsAppearance
        permissionGuidePanel?.appearance = nsAppearance
    }

    /// Shows or hides the compact, non-activating desktop Floating Focus Mini Pill during active Focus.
    func syncFloatingFocusPill(visible: Bool) {
        if !visible {
            focusPillPanel?.orderOut(nil)
            return
        }

        if let existing = focusPillPanel {
            applyAppearance(viewModel.appearance)
            existing.orderFrontRegardless()
            return
        }

        guard let targetScreen = statusItem.button?.window?.screen ?? NSScreen.main ?? NSScreen.screens.first else { return }
        let pillView = FloatingFocusPillView(
            focusViewModel: focusViewModel,
            onOpenMainPopover: { [weak self] in
                self?.showPopover()
            },
            onHidePill: { [weak self] in
                self?.focusViewModel.showFloatingFocusPill = false
            }
        )
        let hosting = NSHostingController(rootView: pillView)
        hosting.sizingOptions = [.preferredContentSize]

        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 140, height: 38),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = false
        panel.level = .floating
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.isMovableByWindowBackground = true
        panel.contentViewController = hosting

        applyAppearance(viewModel.appearance)
        hosting.view.layoutSubtreeIfNeeded()
        let fit = hosting.view.fittingSize
        let w = max(112, ceil(fit.width))
        let h = max(36, ceil(fit.height))

        let vf = targetScreen.visibleFrame
        let x = round(vf.maxX - w - 20)
        let y = round(vf.maxY - h - 16)
        panel.setFrame(NSRect(x: x, y: y, width: w, height: h), display: true)
        panel.orderFrontRegardless()
        focusPillPanel = panel
    }

    func presentPermissionGuide() {
        popover.performClose(nil)
        if let existing = permissionGuidePanel {
            existing.orderFrontRegardless()
            return
        }
        guard let targetScreen = statusItem.button?.window?.screen ?? NSScreen.main ?? NSScreen.screens.first else { return }

        let guideView = PermissionGuideView(viewModel: viewModel) { [weak self] in
            self?.viewModel.closePermissionGuide()
        }
        let hosting = NSHostingController(rootView: guideView)
        hosting.sizingOptions = [.preferredContentSize]

        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: QPLayout.panelWidth, height: 480),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = true
        panel.level = .floating
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.isMovableByWindowBackground = true
        panel.becomesKeyOnlyIfNeeded = true
        panel.contentViewController = hosting

        applyAppearance(viewModel.appearance)
        hosting.view.layoutSubtreeIfNeeded()
        let fitSize = hosting.view.fittingSize
        let finalW = QPLayout.panelWidth
        let finalH = max(440, ceil(fitSize.height))

        // Anchor neatly in upper-right below menu bar, well clear of bottom Dock
        let vf = targetScreen.visibleFrame
        let x = round(max(vf.minX + 24, vf.maxX - finalW - 28))
        let idealTopY = vf.maxY - finalH - 20
        let y = round(max(vf.minY + 32, idealTopY))

        panel.setFrame(NSRect(x: x, y: y, width: finalW, height: finalH), display: true)
        panel.orderFrontRegardless()
        permissionGuidePanel = panel
    }

    func dismissPermissionGuide(openReadyPopover: Bool) {
        permissionGuidePanel?.orderOut(nil)
        permissionGuidePanel = nil
        if openReadyPopover {
            showPopover()
        }
    }

    func presentActiveSession(_ session: CleaningSession) -> Bool {
        popover.performClose(nil)
        dismissSessionWindows()

        let presented: Bool
        if session.mode.usesScreenOverlay {
            presented = presentScreenOverlaysAndHUD(for: session)
        } else {
            presented = presentKeyboardSessionPanel()
        }

        if presented {
            engageUniversalKioskLock(hideMenuBar: session.mode.usesScreenOverlay)
            let hideMenu = session.mode.usesScreenOverlay
            DispatchQueue.main.async { [weak self] in
                guard let self, self.isKioskGuardActive, self.viewModel.state.isActive else { return }
                self.applyKioskPresentationOptions(hideMenuBar: hideMenu)
                (self.hudPanel ?? self.sessionPanel)?.makeKeyAndOrderFront(nil)
            }
        }
        return presented
    }

    private func engageUniversalKioskLock(hideMenuBar: Bool) {
        isKioskGuardActive = true
        kioskHidesMenuBar = hideMenuBar
        applyKioskPresentationOptions(hideMenuBar: hideMenuBar)
    }

    private func applyKioskPresentationOptions(hideMenuBar: Bool) {
        // Universal, device-agnostic macOS WindowServer lock:
        // Activating Keynap + Kiosk Presentation Options suppresses Dock, Mission Control, Show Desktop,
        // Cmd+Tab, Cmd+H, Force Quit, and activates PushSymbolicHotKeyMode across ALL keyboard brands.
        NSApp.activate(ignoringOtherApps: true)
        var opts: NSApplication.PresentationOptions = [
            .hideDock,
            .disableProcessSwitching,
            .disableHideApplication,
            .disableForceQuit
        ]
        if hideMenuBar {
            opts.insert(.hideMenuBar)
            opts.insert(.disableAppleMenu)
        }
        NSApp.presentationOptions = opts
    }

    private func releaseUniversalKioskLock() {
        isKioskGuardActive = false
        kioskHidesMenuBar = false
        if !NSApp.presentationOptions.isEmpty {
            NSApp.presentationOptions = []
        }
    }

    func resyncOverlaysIfNeeded(for session: CleaningSession) -> Bool {
        guard session.mode.usesScreenOverlay else { return true }
        dismissOverlayWindowsOnly()
        return presentScreenOverlaysAndHUD(for: session)
    }

    func updateScreenOverlayMode(_ mode: CleaningMode) {
        let color = overlayNSColor(for: mode)
        for win in overlayWindows {
            win.backgroundColor = color
            win.display()
        }
    }

    private func overlayNSColor(for mode: CleaningMode) -> NSColor {
        switch mode {
        case .white: return NSColor(srgbRed: 1, green: 1, blue: 1, alpha: 1)
        case .gray: return NSColor(srgbRed: 0.50, green: 0.50, blue: 0.50, alpha: 1)
        case .black, .keyboard: return NSColor(srgbRed: 0, green: 0, blue: 0, alpha: 1)
        }
    }

    func showRestoredConfirmation(for mode: CleaningMode) {
        releaseUniversalKioskLock()
        if mode.usesScreenOverlay {
            for win in overlayWindows {
                win.orderOut(nil)
            }
            overlayWindows.removeAll()
        }
    }

    func dismissSessionWindows() {
        releaseUniversalKioskLock()
        sessionPanel?.orderOut(nil)
        sessionPanel = nil
        dismissOverlayWindowsOnly()
    }

    private func dismissOverlayWindowsOnly() {
        hudPanel?.orderOut(nil)
        hudPanel = nil
        for win in overlayWindows {
            win.orderOut(nil)
        }
        overlayWindows.removeAll()
    }

    // MARK: - Independent Keyboard-Only Session Panel (Cleaning OR Focus Break Lock)

    private func presentKeyboardSessionPanel() -> Bool {
        guard let targetScreen = statusItem.button?.window?.screen ?? NSScreen.main ?? NSScreen.screens.first else { return false }

        let hosting = NSHostingController(
            rootView: FloatingSessionContainerView(viewModel: viewModel, focusViewModel: focusViewModel)
        )
        hosting.sizingOptions = [.preferredContentSize]

        let panel = KeyableFloatingPanel(
            contentRect: NSRect(x: 0, y: 0, width: QPLayout.panelWidth, height: 430),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = true
        panel.level = .floating
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.isMovableByWindowBackground = true
        panel.contentViewController = hosting

        applyAppearance(viewModel.appearance)
        hosting.view.layoutSubtreeIfNeeded()
        let finalW = QPLayout.panelWidth
        let finalH = max(380, ceil(hosting.view.fittingSize.height))

        let vf = targetScreen.visibleFrame
        let x = round(vf.midX - finalW / 2)
        let y = round(max(vf.minY + 40, vf.midY - finalH / 2 + 24))
        panel.setFrame(NSRect(x: x, y: y, width: finalW, height: finalH), display: true)
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
        sessionPanel = panel
        return true
    }

    // MARK: - Multi-Monitor Pure Black / Pure White / Neutral Gray Overlays + Bottom-Center HUD

    private func presentScreenOverlaysAndHUD(for session: CleaningSession) -> Bool {
        let screens = NSScreen.screens
        guard !screens.isEmpty else { return false }

        let pureColor = overlayNSColor(for: session.mode)
        let overlayLevel = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.screenSaverWindow)))

        for screen in screens {
            let win = NSWindow(
                contentRect: screen.frame,
                styleMask: [.borderless],
                backing: .buffered,
                defer: false
            )
            win.setFrame(screen.frame, display: true)
            win.backgroundColor = pureColor
            win.isOpaque = true
            win.hasShadow = false
            win.level = overlayLevel
            win.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
            win.ignoresMouseEvents = false
            win.orderFrontRegardless()
            overlayWindows.append(win)
        }

        guard let primaryScreen = statusItem.button?.window?.screen ?? NSScreen.main ?? screens.first else { return false }
        let hudView = ScreenOverlayHUDView(viewModel: viewModel)
        let hosting = NSHostingController(rootView: hudView)
        hosting.sizingOptions = [.preferredContentSize]

        let panel = KeyableFloatingPanel(
            contentRect: NSRect(x: 0, y: 0, width: QPLayout.hudWidth, height: 108),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = false
        panel.level = NSWindow.Level(rawValue: overlayLevel.rawValue + 1)
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        panel.isMovableByWindowBackground = true
        panel.contentViewController = hosting

        hosting.view.layoutSubtreeIfNeeded()
        let hudW = QPLayout.hudWidth
        let hudH = max(100, ceil(hosting.view.fittingSize.height))
        let frame = primaryScreen.frame
        let hudOrigin = NSPoint(
            x: round(frame.midX - hudW / 2),
            y: round(frame.minY + 34)
        )
        panel.setFrame(NSRect(origin: hudOrigin, size: NSSize(width: hudW, height: hudH)), display: true)
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
        hudPanel = panel
        return true
    }
}
