import SwiftUI

private struct ActiveTabHeightKey: PreferenceKey {
    static var defaultValue: CGFloat? = nil
    static func reduce(value: inout CGFloat?, nextValue: () -> CGFloat?) {
        if let next = nextValue() {
            value = next
        }
    }
}

private struct OptionalAnimatableHeight: ViewModifier, Animatable {
    var height: CGFloat
    var isActive: Bool

    var animatableData: CGFloat {
        get { height }
        set { height = newValue }
    }

    func body(content: Content) -> some View {
        if isActive && height > 10 {
            content.frame(height: height, alignment: .top)
        } else {
            content
        }
    }
}

private struct SubtleSlideModifier: ViewModifier {
    let xOffset: CGFloat
    let opacity: Double

    func body(content: Content) -> some View {
        content
            .offset(x: xOffset)
            .opacity(opacity)
    }
}

private extension AnyTransition {
    static func subtleHorizontalSlide(fromLeading: Bool) -> AnyTransition {
        let shift: CGFloat = fromLeading ? -18 : 18
        return .modifier(
            active: SubtleSlideModifier(xOffset: shift, opacity: 0),
            identity: SubtleSlideModifier(xOffset: 0, opacity: 1)
        )
    }
}

/// Root container rendered inside the fixed 360pt menu bar popover.
/// Tactile Hardware Industrial layout:
/// - Edge-to-edge matte top header chrome (`MainPanelHeaderView`) with live LED status readout
/// - Vertical-ribbed ceramic (Light) / anodized carbon (Dark) chassis body
/// - Edge-to-edge matte bottom utility chrome (`HardwareFooterBar`) with quick action + version + `···`
struct MenuBarRootView: View {
    @ObservedObject var viewModel: CleaningViewModel
    @ObservedObject var focusViewModel: FocusViewModel
    @ObservedObject var updateChecker: AppUpdateChecker
    @State var selectedTab: MainTab
    @State private var showCleaningTips: Bool = false
    @State private var showWeeklyStats: Bool
    @State private var activeTabHeight: CGFloat? = nil
    private let persistTabSelection: Bool

    init(
        viewModel: CleaningViewModel,
        focusViewModel: FocusViewModel,
        updateChecker: AppUpdateChecker? = nil,
        initialTab: MainTab? = nil,
        initialShowWeeklyStats: Bool = false
    ) {
        self.viewModel = viewModel
        self.focusViewModel = focusViewModel
        self.updateChecker = updateChecker ?? AppUpdateChecker()
        let resolvedTab = initialTab ?? (MainTab(rawValue: viewModel.preferences.lastSelectedTabRaw) ?? .clean)
        self._selectedTab = State(initialValue: resolvedTab)
        self._showWeeklyStats = State(initialValue: initialShowWeeklyStats)
        self.persistTabSelection = (initialTab == nil)
    }

    var body: some View {
        ZStack {
            KeynapPanelBackdrop()
                .ignoresSafeArea()

            contentView
        }
        .id(viewModel.languageRevision)
        .frame(width: QPLayout.panelWidth)
        .fixedSize(horizontal: true, vertical: true)
        .preferredColorScheme(viewModel.appearance.colorScheme)
        .onChange(of: selectedTab) { newTab in
            if persistTabSelection {
                viewModel.preferences.lastSelectedTabRaw = newTab.rawValue
            }
        }
    }

    private var cleanTabTransition: AnyTransition {
        if QPAnimation.reduceMotion { return .identity }
        return .subtleHorizontalSlide(fromLeading: true)
    }

    private var focusTabTransition: AnyTransition {
        if QPAnimation.reduceMotion { return .identity }
        return .subtleHorizontalSlide(fromLeading: false)
    }

    @ViewBuilder
    private var contentView: some View {
        if viewModel.isShowingSettings && !viewModel.state.isCleaningActive && !viewModel.state.isCountdown {
            SettingsView(viewModel: viewModel, focusViewModel: focusViewModel, updateChecker: updateChecker)
                .transition(.opacity)
        } else if case .active(let session) = viewModel.state, session.origin == .cleaning {
            CleaningSessionView(viewModel: viewModel, session: session)
                .transition(.opacity)
        } else if case .completed = viewModel.state {
            RestoredConfirmationView()
                .transition(.opacity)
        } else {
            VStack(alignment: .leading, spacing: 0) {
                MainPanelHeaderView(
                    statusPillText: headerPill.text,
                    statusPillColor: headerPill.color,
                    statusPillSurface: headerPill.surface,
                    showSettingsButton: !viewModel.state.isCountdown,
                    subtitleDetail: headerSubtitleDetail,
                    mascotMood: currentMascotMood,
                    hasUpdateBadge: updateChecker.hasAvailableUpdate,
                    isEdgeToEdgeChrome: true,
                    onOpenSettings: { viewModel.openSettings() }
                )

                VStack(alignment: .leading, spacing: QPLayout.cardSpacing) {
                    if !viewModel.state.isCountdown {
                        MainTabSegmentBar(
                            selection: $selectedTab,
                            focusActiveTint: (focusViewModel.phase.isBreaking || focusViewModel.phase.isBreakEnded)
                                ? QPColor.accentBreak
                                : QPColor.accentFocus
                        )
                    }

                    // ZStack(alignment: .top) + live active-tab height preference prevents VStack double-stacking
                    // AND smoothly interpolates Clean <-> Focus height with zero delayed snap!
                    ZStack(alignment: .top) {
                        if selectedTab == .clean || viewModel.state.isCountdown {
                            ReadyControlsView(
                                viewModel: viewModel,
                                focusViewModel: focusViewModel,
                                showCleaningTips: $showCleaningTips
                            )
                            .fixedSize(horizontal: false, vertical: true)
                            .background(
                                GeometryReader { geo in
                                    Color.clear.preference(
                                        key: ActiveTabHeightKey.self,
                                        value: (selectedTab == .clean || viewModel.state.isCountdown) ? geo.size.height : nil
                                    )
                                }
                            )
                            .transition(cleanTabTransition)
                        }

                        if selectedTab == .focus && !viewModel.state.isCountdown {
                            FocusTabView(
                                focusViewModel: focusViewModel,
                                cleaningViewModel: viewModel,
                                showWeeklyStats: $showWeeklyStats
                            )
                            .fixedSize(horizontal: false, vertical: true)
                            .background(
                                GeometryReader { geo in
                                    Color.clear.preference(
                                        key: ActiveTabHeightKey.self,
                                        value: (selectedTab == .focus && !viewModel.state.isCountdown) ? geo.size.height : nil
                                    )
                                }
                            )
                            .transition(focusTabTransition)
                        }
                    }
                    .modifier(
                        OptionalAnimatableHeight(
                            height: activeTabHeight ?? 0,
                            isActive: activeTabHeight != nil
                        )
                    )
                    .clipped()
                    .onPreferenceChange(ActiveTabHeightKey.self) { newHeight in
                        guard let newHeight, newHeight > 10 else { return }
                        if activeTabHeight == nil || QPAnimation.reduceMotion {
                            activeTabHeight = newHeight
                        } else if abs((activeTabHeight ?? 0) - newHeight) > 0.5 {
                            withAnimation(.spring(response: 0.28, dampingFraction: 0.88)) {
                                activeTabHeight = newHeight
                            }
                        }
                    }
                    .onDisappear {
                        activeTabHeight = nil
                    }
                }
                .padding(.horizontal, QPLayout.outerPadding)
                .padding(.vertical, 12)

                if !viewModel.state.isCountdown {
                    bottomChromeBar
                }
            }
        }
    }

    @ViewBuilder
    private var bottomChromeBar: some View {
        HardwareFooterBar(
            onOpenHelp: { viewModel.openSafetyHelpDirect() }
        ) {
            ZStack(alignment: .leading) {
                if selectedTab == .clean {
                    Button(action: {
                        withAnimation(QPAnimation.panelHeight) {
                            showCleaningTips.toggle()
                        }
                    }) {
                        HStack(spacing: 4.5) {
                            Image(systemName: showCleaningTips ? "lightbulb.fill" : "lightbulb")
                                .font(.system(size: 11, weight: .medium))
                            Text(L10n.cleaningTipsTitle)
                                .font(.system(size: 11.5, weight: .medium))
                                .lineLimit(1)
                            if let days = viewModel.daysSinceLastClean {
                                Text("· \(L10n.lastCleanedText(daysAgo: days))")
                                    .font(.system(size: 11, weight: .regular))
                                    .foregroundColor(QPColor.textMuted)
                                    .lineLimit(1)
                            }
                        }
                        .foregroundColor(showCleaningTips ? QPColor.accentClean : QPColor.textSecondary)
                    }
                    .buttonStyle(.plain)
                    .transition(.opacity)
                } else {
                    Button(action: {
                        withAnimation(QPAnimation.panelHeight) {
                            showWeeklyStats.toggle()
                        }
                    }) {
                        HStack(spacing: 4.5) {
                            Image(systemName: "chart.bar")
                                .font(.system(size: 10.5, weight: .medium))
                            Text(L10n.todayStatsText(count: focusViewModel.todayPomodoroCount, minutes: focusViewModel.todayFocusMinutes))
                                .font(.system(size: 11.5, weight: .medium).monospacedDigit())
                                .lineLimit(1)
                                .minimumScaleFactor(0.84)
                            Image(systemName: showWeeklyStats ? "chevron.up" : "chevron.down")
                                .font(.system(size: 8.5, weight: .semibold))
                        }
                        .foregroundColor(showWeeklyStats ? QPColor.accentFocus : QPColor.textSecondary)
                    }
                    .buttonStyle(.plain)
                    .transition(.opacity)
                }
            }
        }
    }

    private var currentMascotMood: KeynapMascotMood {
        if viewModel.state.isCleaningActive || viewModel.state.isCountdown {
            return .cleaning
        }
        if selectedTab == .focus {
            switch focusViewModel.phase {
            case .focusing: return .focusing
            case .breaking: return .resting
            case .idle, .paused, .focusCompleted, .breakEnded: return .idle
            }
        }
        return .idle
    }

    private var headerSubtitleDetail: String? {
        if case .countdown = viewModel.state {
            return viewModel.selectedMode.label
        }
        if selectedTab == .focus {
            switch focusViewModel.phase {
            case .idle:
                return focusViewModel.selectedPreset.label
            case .focusing, .paused:
                return L10n.pomodoroStepLabel(current: focusViewModel.currentPomodoroNumber, total: focusViewModel.longBreakInterval)
            case .breaking(let b):
                return b.isLockEngaged ? L10n.t("键盘已锁", "Locked") : L10n.t("放松片刻", "Relax")
            case .focusCompleted, .breakEnded:
                return nil
            }
        } else {
            if case .ready = viewModel.state {
                return "\(viewModel.selectedMode.label) · \(viewModel.selectedDuration.label)"
            }
            return nil
        }
    }

    private var headerPill: (text: String?, color: Color, surface: Color?) {
        if case .countdown = viewModel.state {
            return (L10n.preCleanStatus, QPColor.accentClean, QPColor.cleanSurface)
        }
        if selectedTab == .focus {
            switch focusViewModel.phase {
            case .focusing:
                return (L10n.focusingPill, QPColor.accentFocus, QPColor.focusSurface)
            case .paused:
                return (L10n.pausedPill, QPColor.warning, QPColor.warningSurface)
            case .focusCompleted:
                return (L10n.completedPill, QPColor.accentFocus, QPColor.focusSurface)
            case .breaking:
                return (L10n.breakingPill, QPColor.accentBreak, QPColor.breakSurface)
            case .breakEnded:
                return (L10n.breakEndedPill, QPColor.accentBreak, QPColor.breakSurface)
            case .idle:
                if case .ready = viewModel.state {
                    return (L10n.readyPill, QPColor.ledOnline, QPColor.bgSubtle)
                }
                return (nil, QPColor.textSecondary, nil)
            }
        } else {
            if case .ready = viewModel.state {
                return (L10n.readyPill, QPColor.ledOnline, QPColor.bgSubtle)
            }
            return (nil, QPColor.textSecondary, nil)
        }
    }
}

/// Standalone floating 360pt hardware panel (18pt radius) for Active Cleaning Session OR Break Keyboard Lock.
struct FloatingSessionContainerView: View {
    @ObservedObject var viewModel: CleaningViewModel
    @ObservedObject var focusViewModel: FocusViewModel
    @State private var dummyWeeklyStats: Bool = false

    var body: some View {
        ZStack {
            KeynapPanelBackdrop(cornerRadius: QPLayout.panelRadius)

            Group {
                if case .active(let session) = viewModel.state, session.origin == .focusBreak {
                    VStack(alignment: .leading, spacing: 0) {
                        MainPanelHeaderView(
                            statusPillText: L10n.breakingPill,
                            statusPillColor: QPColor.accentBreak,
                            statusPillSurface: QPColor.breakSurface,
                            showSettingsButton: false,
                            subtitleDetail: L10n.t("键盘已锁 · 鼠标可用", "Keyboard locked"),
                            mascotMood: .resting,
                            isEdgeToEdgeChrome: true
                        )
                        FocusTabView(
                            focusViewModel: focusViewModel,
                            cleaningViewModel: viewModel,
                            showWeeklyStats: $dummyWeeklyStats
                        )
                        .padding(.horizontal, QPLayout.outerPadding)
                        .padding(.vertical, 12)
                    }
                } else if case .active(let session) = viewModel.state {
                    CleaningSessionView(viewModel: viewModel, session: session)
                } else if case .completed = viewModel.state {
                    RestoredConfirmationView()
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: QPLayout.panelRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: QPLayout.panelRadius, style: .continuous)
                .stroke(QPColor.cardBorder, lineWidth: 1)
        )
        .id(viewModel.languageRevision)
        .frame(width: QPLayout.panelWidth)
        .fixedSize(horizontal: true, vertical: true)
        .preferredColorScheme(viewModel.appearance.colorScheme)
    }
}
