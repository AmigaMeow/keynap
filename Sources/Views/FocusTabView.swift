import SwiftUI

/// Pomodoro Focus Tab implementing ALL P0 & P1 visual refinements and full feature set:
/// - Soft idle ring (12% track + 35% full ring) transitioning smoothly to 100% 9pt active ring
/// - Fixed 3-line ring center layout ([Status] / [Number] / [Sub-info]) with zero vertical jump
/// - Unified Tab selection tint: Red (`accentFocus`) across ALL Focus controls; Green ONLY for active Break
/// - Anti-misclick Focus controls: Primary "暂停" + narrow Secondary "结束" (Hold 1s OR 2-step confirm)
/// - Full Idle / Focusing / Paused / Completed (+1 feedback) / Breaking screens
/// - Hover/click tooltip & breathing pulse on Pomodoro cycle dots
/// - Clickable bottom stats expanding 7-day bar chart + streak, plus recent tasks selector
struct FocusTabView: View {
    @ObservedObject var focusViewModel: FocusViewModel
    @ObservedObject var cleaningViewModel: CleaningViewModel

    @State private var showEndConfirmation: Bool = false
    @Binding var showWeeklyStats: Bool
    @State private var showRecentTasks: Bool = false

    init(
        focusViewModel: FocusViewModel,
        cleaningViewModel: CleaningViewModel,
        showWeeklyStats: Binding<Bool>
    ) {
        self.focusViewModel = focusViewModel
        self.cleaningViewModel = cleaningViewModel
        self._showWeeklyStats = showWeeklyStats
    }

    var body: some View {
        VStack(alignment: .leading, spacing: QPLayout.cardSpacing) {
            switch focusViewModel.phase {
            case .idle:
                idleView
            case .focusing(let session):
                activeFocusView(
                    task: session.task,
                    pomodoroIndex: session.pomodoroIndex,
                    isPaused: false,
                    pausedByCleaning: false,
                    pausedByIdle: false
                )
            case .paused(let paused):
                activeFocusView(
                    task: paused.task,
                    pomodoroIndex: paused.pomodoroIndex,
                    isPaused: true,
                    pausedByCleaning: paused.pausedByCleaning,
                    pausedByIdle: paused.pausedByIdle
                )
            case .focusCompleted(let info):
                completedView(info)
            case .breaking(let breakSession):
                breakingView(breakSession)
            case .breakEnded(let endedInfo):
                breakEndedView(endedInfo)
            }
        }
        .onChange(of: focusViewModel.phase) { newPhase in
            if !newPhase.isFocusing && !newPhase.isPaused {
                showEndConfirmation = false
            }
        }
    }

    // MARK: - 1. Idle State

    private var idleView: some View {
        VStack(alignment: .leading, spacing: QPLayout.cardSpacing) {
            // Presets: 25/5, 50/10, 90/20, Custom (Focus Red)
            HStack(spacing: 6) {
                ForEach(FocusPreset.allCases) { preset in
                    SelectableOptionPill(
                        title: preset.label,
                        isSelected: focusViewModel.selectedPreset == preset,
                        accentColor: QPColor.accentFocus,
                        accentSurface: QPColor.focusSurface,
                        height: 30,
                        fontSize: 11.5
                    ) {
                        withAnimation(QPAnimation.panelHeight) {
                            focusViewModel.selectedPreset = preset
                        }
                    }
                }
            }

            // Custom 3-item stepper card (Focus / Short Break / Long Break)
            if focusViewModel.selectedPreset == .custom {
                InsetGroupedCard(horizontalPadding: 14, verticalPadding: 10) {
                    VStack(spacing: 0) {
                        customStepperRow(
                            label: L10n.focusDurationLabel,
                            value: focusViewModel.customFocusMinutes,
                            minVal: 5, maxVal: 120, step: 5
                        ) { focusViewModel.customFocusMinutes = $0 }
                        InsetGroupedDivider(verticalPadding: 7)
                        customStepperRow(
                            label: L10n.shortBreakTitle,
                            value: focusViewModel.customShortBreakMinutes,
                            minVal: 1, maxVal: 30, step: 1
                        ) { focusViewModel.customShortBreakMinutes = $0 }
                        InsetGroupedDivider(verticalPadding: 7)
                        customStepperRow(
                            label: L10n.longBreakTitle,
                            value: focusViewModel.longBreakMinutes,
                            minVal: 5, maxVal: 60, step: 5
                        ) { focusViewModel.longBreakMinutes = $0 }
                    }
                }
                .transition(.opacity)
            }

            // Soft 9pt Idle Ring inside Tactile Hardware Card + recessed cycle telemetry strip
            HardwareTelemetryCard(horizontalPadding: 14, verticalPadding: 10) {
                VStack(spacing: 4) {
                    PrecisionProgressRing(
                        progress: 1.0,
                        accentColor: QPColor.accentFocus,
                        size: 138,
                        lineWidth: QPLayout.ringLineWidth,
                        isIdlePreview: true,
                        isBreathing: false
                    ) {
                        RingThreeLineReadout(
                            statusText: L10n.ringReadyFocus,
                            clockText: CleaningSession.formatClock(focusViewModel.displaySeconds),
                            subInfoText: L10n.ringBreakPreviewSeconds(focusViewModel.effectiveShortBreakSeconds),
                            statusColor: QPColor.textSecondary,
                            clockFontSize: 34
                        )
                    }
                }
                .frame(maxWidth: .infinity)
            } footer: {
                PomodoroCycleDotsView(
                    current: focusViewModel.currentPomodoroNumber,
                    completed: focusViewModel.completedInCurrentCycle,
                    total: focusViewModel.longBreakInterval,
                    isActiveRound: false,
                    accent: QPColor.accentFocus
                )
                .frame(maxWidth: .infinity)
            }

            // Task Name (+ Recent Task History) & Break Behavior (Unified Brand Deep Green!)
            InsetGroupedCard(horizontalPadding: 12, verticalPadding: 10) {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 8) {
                        Image(systemName: "pencil")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(QPColor.textMuted)
                        TextField(L10n.taskPlaceholder, text: $focusViewModel.taskName)
                            .textFieldStyle(.plain)
                            .font(.system(size: 12.5, weight: .regular))
                            .foregroundColor(QPColor.textPrimary)

                        if !focusViewModel.taskName.isEmpty {
                            Button(action: { focusViewModel.taskName = "" }) {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.system(size: 12))
                                    .foregroundColor(QPColor.textMuted)
                            }
                            .buttonStyle(.plain)
                        }

                        if !focusViewModel.recentTasks.isEmpty {
                            Button(action: {
                                withAnimation(QPAnimation.panelHeight) {
                                    showRecentTasks.toggle()
                                }
                            }) {
                                Image(systemName: showRecentTasks ? "clock.fill" : "clock.arrow.circlepath")
                                    .font(.system(size: 12.5, weight: .medium))
                                    .foregroundColor(showRecentTasks ? QPColor.accentFocus : QPColor.textSecondary)
                            }
                            .buttonStyle(.plain)
                            .help(L10n.recentTasksTitle)
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(QPColor.bgSubtle.opacity(0.75))
                    )

                    if showRecentTasks && !focusViewModel.recentTasks.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) {
                                ForEach(focusViewModel.recentTasks, id: \.self) { recent in
                                    Button(action: {
                                        focusViewModel.taskName = recent
                                        withAnimation(QPAnimation.hover) { showRecentTasks = false }
                                    }) {
                                        Text(recent)
                                            .font(.system(size: 11, weight: .medium))
                                            .foregroundColor(QPColor.textSecondary)
                                            .lineLimit(1)
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 4)
                                            .background(
                                                Capsule(style: .continuous)
                                                    .fill(QPColor.bgSubtle)
                                            )
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.top, 8)
                        }
                        .transition(.opacity)
                    }

                    InsetGroupedDivider(verticalPadding: 11)

                    // Break behavior: unified Focus Red selection tint (no mixed green inside Focus idle!)
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(L10n.breakBehaviorLabel)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(QPColor.textSecondary)
                            Spacer()
                            if focusViewModel.breakBehavior.locksKeyboard && !cleaningViewModel.isAccessibilityTrusted {
                                Button(action: { cleaningViewModel.openAccessibilitySettings() }) {
                                    Text(L10n.permissionBadge)
                                        .font(.system(size: 11, weight: .semibold))
                                        .foregroundColor(QPColor.warning)
                                }
                                .buttonStyle(.plain)
                            }
                        }

                        HStack(spacing: 8) {
                            ForEach(BreakBehavior.allCases) { behavior in
                                let selected = (focusViewModel.breakBehavior == behavior)
                                CustomGlyphOptionTile(
                                    title: behavior.label,
                                    isSelected: selected,
                                    accentColor: QPColor.accentFocus,
                                    accentSurface: QPColor.focusSurface,
                                    height: 46
                                ) {
                                    if behavior == .blackScreen {
                                        MiniDisplaySwatch(
                                            fill: Color(red: 0.08, green: 0.09, blue: 0.11),
                                            bezel: selected ? QPColor.accentFocus : QPColor.textMuted.opacity(0.55),
                                            standColor: selected ? QPColor.accentFocus : QPColor.textMuted.opacity(0.65)
                                        )
                                        .frame(height: 17)
                                    } else {
                                        Image(systemName: behavior.systemImage)
                                            .font(.system(size: 14.5, weight: selected ? .semibold : .regular))
                                            .foregroundColor(selected ? QPColor.accentFocus : QPColor.textSecondary)
                                            .frame(height: 17)
                                    }
                                } action: {
                                    withAnimation(QPAnimation.hover) {
                                        focusViewModel.breakBehavior = behavior
                                    }
                                }
                            }
                        }
                    }
                }
            }

            VStack(spacing: 8) {
                PrimaryActionButton(
                    title: L10n.startFocusBtn,
                    systemImage: "play.fill",
                    backgroundColor: QPColor.accentFocus,
                    foregroundColor: QPColor.focusOnPrimary,
                    action: { focusViewModel.startFocus() }
                )

                clickableTodayStatsSection
            }
        }
    }

    // MARK: - 2. Focusing & Paused States (Fixed 3-Line Ring + Primary Pause + Anti-Misclick End)

    private func activeFocusView(
        task: String,
        pomodoroIndex: Int,
        isPaused: Bool,
        pausedByCleaning: Bool,
        pausedByIdle: Bool
    ) -> some View {
        VStack(alignment: .leading, spacing: QPLayout.cardSpacing) {
            if let prompt = focusViewModel.sleepRecoveryPrompt {
                InsetGroupedCard(horizontalPadding: 14, verticalPadding: 12) {
                    VStack(alignment: .leading, spacing: 9) {
                        HStack(spacing: 8) {
                            Image(systemName: "moon.zzz")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(QPColor.warning)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(L10n.sleepRecoveryTitle(minutes: prompt.sleptMinutes))
                                    .font(.system(size: 12.5, weight: .semibold))
                                    .foregroundColor(QPColor.textPrimary)
                                Text(L10n.sleepRecoverySubtitle)
                                    .font(.system(size: 11.5, weight: .regular))
                                    .foregroundColor(QPColor.textSecondary)
                            }
                            Spacer(minLength: 0)
                        }

                        HStack(spacing: 8) {
                            PrimaryActionButton(
                                title: L10n.continueFocusBtn,
                                height: 34,
                                fontSize: 12.5,
                                backgroundColor: QPColor.accentFocus,
                                foregroundColor: QPColor.focusOnPrimary,
                                action: { focusViewModel.resolveSleepPromptContinue() }
                            )
                            SecondaryActionButton(
                                title: L10n.endSessionBtn,
                                height: 34,
                                fontSize: 12.5,
                                action: { focusViewModel.resolveSleepPromptEnd() }
                            )
                            .frame(width: 96)
                        }
                    }
                }
            }

            if pausedByCleaning || pausedByIdle {
                HStack(spacing: 6) {
                    Image(systemName: pausedByCleaning ? "sparkles" : "pause.circle")
                        .font(.system(size: 11.5, weight: .medium))
                    Text(pausedByCleaning ? L10n.pausedByCleaningNote : L10n.pausedByIdleNote)
                        .font(.system(size: 11.5, weight: .medium))
                        .lineLimit(1)
                        .minimumScaleFactor(0.84)
                    Spacer(minLength: 0)
                }
                .foregroundColor(pausedByCleaning ? QPColor.accentClean : QPColor.warning)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(
                    RoundedRectangle(cornerRadius: QPLayout.controlRadius, style: .continuous)
                        .fill(pausedByCleaning ? QPColor.cleanSurface : QPColor.warningSurface)
                )
            }

            HardwareTelemetryCard(horizontalPadding: 16, verticalPadding: 14) {
                VStack(spacing: 10) {
                    if !task.isEmpty {
                        HStack(spacing: 5) {
                            Image(systemName: "flag")
                                .font(.system(size: 11, weight: .medium))
                            Text(task)
                                .font(.system(size: 12, weight: .semibold))
                                .lineLimit(1)
                                .truncationMode(.tail)
                        }
                        .foregroundColor(QPColor.accentFocus)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 3.5)
                        .background(Capsule(style: .continuous).fill(QPColor.focusSurface))
                    }

                    PrecisionProgressRing(
                        progress: focusViewModel.ringProgress,
                        accentColor: QPColor.accentFocus,
                        size: QPLayout.ringSize,
                        lineWidth: QPLayout.ringLineWidth,
                        isIdlePreview: false,
                        arcOpacity: isPaused ? 0.65 : 1.0,
                        isBreathing: !isPaused
                    ) {
                        RingThreeLineReadout(
                            statusText: isPaused ? L10n.pausedPill : L10n.focusingPill,
                            clockText: CleaningSession.formatClock(focusViewModel.displaySeconds),
                            subInfoText: isPaused ? L10n.ringPausedSub : L10n.timeRemainingLabel,
                            statusColor: isPaused ? QPColor.warning : QPColor.accentFocus
                        )
                    }
                    .padding(.vertical, 2)

                    PomodoroCycleDotsView(
                        current: pomodoroIndex,
                        completed: focusViewModel.completedInCurrentCycle,
                        total: focusViewModel.longBreakInterval,
                        isActiveRound: !isPaused,
                        accent: QPColor.accentFocus
                    )
                }
                .frame(maxWidth: .infinity)
            } footer: {
                quickFocusCompanionBar
            }

            // Anti-misclick buttons: Primary "暂停 / 继续" + narrow Secondary "结束" (Hold 1s OR Slide-to-End confirm)
            if showEndConfirmation {
                InsetGroupedCard(horizontalPadding: 12, verticalPadding: 10) {
                    VStack(spacing: 8) {
                        HStack {
                            Text(L10n.confirmEndFocusTitle)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(QPColor.textPrimary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.84)
                            Spacer(minLength: 6)
                            Button(action: {
                                withAnimation(QPAnimation.stateTransition) {
                                    showEndConfirmation = false
                                }
                            }) {
                                Text(L10n.cancel)
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .foregroundColor(QPColor.textSecondary)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(Capsule().fill(QPColor.bgSubtle))
                            }
                            .buttonStyle(.plain)
                        }

                        SlideToUnlockControl(
                            promptText: L10n.slideToEndFocusPrompt,
                            confirmedText: L10n.slideEndedConfirm,
                            height: 44,
                            trackColor: QPColor.bgSubtle,
                            trackBorderColor: QPColor.danger.opacity(0.35),
                            inkColor: QPColor.danger,
                            onInkColor: Color.white,
                            labelColor: QPColor.textSecondary,
                            onUnlock: {
                                showEndConfirmation = false
                                focusViewModel.endFocusConfirmed()
                            }
                        )
                    }
                }
                .transition(.opacity)
            } else {
                HStack(spacing: 10) {
                    PrimaryActionButton(
                        title: isPaused ? L10n.resumeBtn : L10n.pauseBtn,
                        systemImage: isPaused ? "play.fill" : "pause.fill",
                        height: QPLayout.buttonHeight,
                        fontSize: 13.5,
                        backgroundColor: QPColor.accentFocus,
                        foregroundColor: QPColor.focusOnPrimary,
                        action: {
                            if isPaused {
                                focusViewModel.resumeFocus()
                            } else {
                                focusViewModel.pauseFocus()
                            }
                        }
                    )

                    AntiMisclickEndButton(
                        height: QPLayout.buttonHeight,
                        onQuickTapNeedsConfirm: {
                            withAnimation(QPAnimation.stateTransition) {
                                showEndConfirmation = true
                            }
                        },
                        onHoldConfirmedEnd: {
                            showEndConfirmation = false
                            focusViewModel.endFocusConfirmed()
                        }
                    )
                    .frame(width: 96)
                }
            }

            clickableTodayStatsSection
        }
    }

    /// Compact 1-row companion toolbar inside active focus: quick ambience switcher + desktop floating pill toggle.
    private var quickFocusCompanionBar: some View {
        HStack(spacing: 5) {
            ForEach(AmbientSoundOption.allCases) { opt in
                let selected = (focusViewModel.ambientSound == opt)
                Button(action: {
                    withAnimation(QPAnimation.hover) {
                        focusViewModel.ambientSound = opt
                    }
                }) {
                    Text(opt.label)
                        .font(.system(size: 10.5, weight: selected ? .semibold : .medium))
                        .foregroundColor(selected ? QPColor.accentFocus : QPColor.textMuted)
                        .lineLimit(1)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 4)
                        .background(
                            Capsule(style: .continuous)
                                .fill(selected ? QPColor.focusSurface : QPColor.bgSubtle)
                        )
                        .overlay(
                            Capsule(style: .continuous)
                                .stroke(selected ? QPColor.accentFocus.opacity(0.6) : Color.clear, lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)
            }

            Spacer(minLength: 2)

            Button(action: {
                withAnimation(QPAnimation.hover) {
                    focusViewModel.showFloatingFocusPill.toggle()
                }
            }) {
                HStack(spacing: 3) {
                    Image(systemName: focusViewModel.showFloatingFocusPill ? "pip.fill" : "pip")
                        .font(.system(size: 10.5, weight: .semibold))
                    Text(L10n.floatingPillShortLabel)
                        .font(.system(size: 10.5, weight: .semibold))
                        .lineLimit(1)
                }
                .foregroundColor(focusViewModel.showFloatingFocusPill ? QPColor.accentFocus : QPColor.textMuted)
                .padding(.horizontal, 7)
                .padding(.vertical, 4)
                .background(
                    Capsule(style: .continuous)
                        .fill(focusViewModel.showFloatingFocusPill ? QPColor.focusSurface : QPColor.bgSubtle)
                )
            }
            .buttonStyle(.plain)
            .help(L10n.floatingPillToggleLabel)
        }
        .padding(.top, 2)
    }

    // MARK: - 3. Focus Completed Feedback State (+1 番茄, Start Break / Another Round)

    private func completedView(_ info: FocusCompletedInfo) -> some View {
        VStack(alignment: .leading, spacing: QPLayout.cardSpacing) {
            InsetGroupedCard(horizontalPadding: 16, verticalPadding: 20) {
                VStack(spacing: 12) {
                    HStack(spacing: 5) {
                        Image(systemName: "checkmark.seal.fill")
                            .font(.system(size: 12, weight: .semibold))
                        Text(info.task.isEmpty ? L10n.ringCompletedStatus : info.task)
                            .font(.system(size: 12, weight: .semibold))
                            .lineLimit(1)
                            .truncationMode(.tail)
                    }
                    .foregroundColor(QPColor.brandPrimary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Capsule(style: .continuous).fill(QPColor.brandSurface))

                    PrecisionProgressRing(
                        progress: 1.0,
                        accentColor: QPColor.brandPrimary,
                        size: QPLayout.ringSize,
                        lineWidth: QPLayout.ringLineWidth,
                        isBreathing: false
                    ) {
                        RingThreeLineReadout(
                            statusText: L10n.ringCompletedStatus,
                            clockText: L10n.ringCompletedPlusOne,
                            subInfoText: L10n.ringCompletedSub,
                            statusColor: QPColor.brandPrimary,
                            clockColor: QPColor.brandPrimary
                        )
                    }
                    .padding(.vertical, 2)

                    PomodoroCycleDotsView(
                        current: focusViewModel.currentPomodoroNumber,
                        completed: focusViewModel.completedInCurrentCycle == 0 ? focusViewModel.longBreakInterval : focusViewModel.completedInCurrentCycle,
                        total: focusViewModel.longBreakInterval,
                        isActiveRound: false,
                        accent: QPColor.brandPrimary
                    )
                }
                .frame(maxWidth: .infinity)
            }

            // Start Break (Primary Green) + Another Round (Secondary)
            HStack(spacing: 10) {
                PrimaryActionButton(
                    title: L10n.startBreakBtn,
                    systemImage: "cup.and.saucer",
                    height: QPLayout.buttonHeight,
                    fontSize: 13.5,
                    backgroundColor: QPColor.brandPrimary,
                    foregroundColor: QPColor.brandOnPrimary,
                    action: { focusViewModel.startBreakFromCompleted() }
                )

                SecondaryActionButton(
                    title: L10n.startNextRoundBtn,
                    systemImage: "arrow.clockwise",
                    height: QPLayout.buttonHeight,
                    fontSize: 13,
                    action: { focusViewModel.startAnotherRound() }
                )
                .frame(width: 118)
            }

            clickableTodayStatsSection
        }
    }

    // MARK: - 4. Breaking State (Clean Deduplicated Mint Ring + Flat Lock Bar + 2 Secondary Buttons)

    private func breakingView(_ breakSession: BreakSession) -> some View {
        VStack(alignment: .leading, spacing: QPLayout.cardSpacing) {
            if let preSec = focusViewModel.preLockCountdownSeconds {
                HStack(spacing: 8) {
                    Image(systemName: "lock.badge.clock")
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundColor(QPColor.warning)
                    Text(L10n.preLockCountdownText(preSec, blackScreen: breakSession.behavior == .blackScreen))
                        .font(.system(size: 12, weight: .semibold).monospacedDigit())
                        .foregroundColor(QPColor.warning)
                        .lineLimit(1)
                        .minimumScaleFactor(0.84)
                    Spacer(minLength: 4)
                    Button(action: { focusViewModel.cancelPreLockCountdown() }) {
                        Text(L10n.cancelPreLockBtn)
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundColor(QPColor.textSecondary)
                            .lineLimit(1)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(
                    RoundedRectangle(cornerRadius: QPLayout.buttonRadius, style: .continuous)
                        .fill(QPColor.warningSurface)
                )
            }

            // Soft Mint Rest Ring inside Hardware Telemetry Card
            HardwareTelemetryCard(horizontalPadding: 16, verticalPadding: 14) {
                VStack(spacing: 6) {
                    PrecisionProgressRing(
                        progress: focusViewModel.ringProgress,
                        accentColor: QPColor.accentBreak,
                        size: QPLayout.ringSize,
                        lineWidth: QPLayout.ringLineWidth,
                        isBreathing: true
                    ) {
                        RingThreeLineReadout(
                            statusText: breakSession.kind.title,
                            clockText: CleaningSession.formatClock(focusViewModel.displaySeconds),
                            subInfoText: L10n.timeRemainingLabel,
                            statusColor: QPColor.accentBreak
                        )
                    }
                    .padding(.vertical, 2)
                }
                .frame(maxWidth: .infinity)
            } footer: {
                let tip = breakSession.displayTip
                HStack(spacing: 6) {
                    Image(systemName: tip.icon)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(QPColor.accentBreak)
                    Text(tip.text)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(QPColor.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.84)
                }
                .frame(maxWidth: .infinity, alignment: .center)
            }

            // Flat high-contrast lock status row with real-time Hold-Esc-3s progress fill (NO nested cards!)
            if breakSession.isLockEngaged {
                LockStatusBannerView(
                    statusText: L10n.breakKeyboardLockedPill,
                    emergencyText: L10n.emergencyUnlockNote,
                    accentColor: QPColor.accentBreak,
                    escHoldProgress: cleaningViewModel.emergencyEscHoldProgress
                )
            }

            // When Break Lock is active: Bencho Slide-to-End-Break prevents accidental unlock + compact "+1 min"
            // When unlocked Break: strictly TWO relaxed secondary buttons ("+1 min" & "End Break")
            if breakSession.isLockEngaged {
                VStack(spacing: 8) {
                    SlideToUnlockControl(
                        promptText: L10n.slideToEndBreakPrompt,
                        confirmedText: L10n.slideUnlockedConfirm,
                        height: 46,
                        trackColor: QPColor.bgCard,
                        trackBorderColor: QPColor.divider,
                        inkColor: QPColor.accentBreak,
                        onInkColor: QPColor.brandOnPrimary,
                        labelColor: QPColor.textSecondary,
                        onUnlock: { focusViewModel.endBreak() }
                    )

                    SecondaryActionButton(
                        title: addOneMinuteLabel(for: breakSession),
                        systemImage: "plus.circle",
                        height: 34,
                        fontSize: 12.5,
                        foregroundColor: breakSession.canExtendOneMinute ? QPColor.accentBreak : QPColor.textMuted,
                        isDisabled: !breakSession.canExtendOneMinute,
                        action: { focusViewModel.addOneMinuteToBreak() }
                    )
                }
            } else {
                HStack(spacing: 10) {
                    SecondaryActionButton(
                        title: addOneMinuteLabel(for: breakSession),
                        systemImage: nil,
                        height: QPLayout.compactButtonHeight,
                        fontSize: 13,
                        foregroundColor: breakSession.canExtendOneMinute ? QPColor.accentBreak : QPColor.textMuted,
                        isDisabled: !breakSession.canExtendOneMinute,
                        action: { focusViewModel.addOneMinuteToBreak() }
                    )

                    SecondaryActionButton(
                        title: L10n.endBreakBtn,
                        systemImage: "stop.circle",
                        height: QPLayout.compactButtonHeight,
                        fontSize: 13,
                        foregroundColor: QPColor.textPrimary,
                        action: { focusViewModel.endBreak() }
                    )
                }
            }
        }
    }

    private func addOneMinuteLabel(for breakSession: BreakSession) -> String {
        if !breakSession.canExtendOneMinute {
            return L10n.addOneMinLimitReached
        }
        if breakSession.extensionsUsed > 0 {
            return L10n.addOneMinWithRemaining(breakSession.remainingExtensions)
        }
        return L10n.addOneMinBtn
    }

    // MARK: - 5. Break Ended State (Auto-Unlocked -> Solid Primary CTA "开始下一轮专注")

    private func breakEndedView(_ info: BreakEndedInfo) -> some View {
        VStack(alignment: .leading, spacing: QPLayout.cardSpacing) {
            InsetGroupedCard(horizontalPadding: 16, verticalPadding: 16) {
                VStack(spacing: 10) {
                    PrecisionProgressRing(
                        progress: 1.0,
                        accentColor: QPColor.accentBreak,
                        size: QPLayout.ringSize,
                        lineWidth: QPLayout.ringLineWidth,
                        isBreathing: false
                    ) {
                        RingThreeLineReadout(
                            statusText: L10n.breakEndedStatus,
                            clockText: L10n.breakEndedClock,
                            subInfoText: L10n.breakEndedSub,
                            statusColor: QPColor.accentBreak,
                            clockColor: QPColor.accentBreak,
                            clockFontSize: 28
                        )
                    }
                    .padding(.vertical, 2)

                    Text(L10n.breakEndedCaption)
                        .font(.system(size: 12.5, weight: .regular))
                        .foregroundColor(QPColor.textSecondary)
                        .multilineTextAlignment(.center)

                    PomodoroCycleDotsView(
                        current: focusViewModel.currentPomodoroNumber,
                        completed: focusViewModel.completedInCurrentCycle,
                        total: focusViewModel.longBreakInterval,
                        isActiveRound: false,
                        accent: QPColor.accentFocus
                    )
                }
                .frame(maxWidth: .infinity)
            }

            HStack(spacing: 10) {
                PrimaryActionButton(
                    title: L10n.startNextFocusBtn,
                    systemImage: "play.fill",
                    height: QPLayout.buttonHeight,
                    fontSize: 13.5,
                    backgroundColor: QPColor.accentFocus,
                    foregroundColor: QPColor.focusOnPrimary,
                    action: { focusViewModel.startFocus() }
                )

                SecondaryActionButton(
                    title: L10n.maybeLaterBtn,
                    height: QPLayout.buttonHeight,
                    fontSize: 13,
                    action: { focusViewModel.dismissBreakEnded() }
                )
                .frame(width: 88)
            }

            clickableTodayStatsSection
        }
    }

    // MARK: - Expandable 7-Day Bar Chart & Streak (Controlled from Hardware Footer Bar)

    @ViewBuilder
    private var clickableTodayStatsSection: some View {
        if showWeeklyStats {
            weeklyStatsCard
                .transition(.opacity)
        }
    }

    private var weeklyStatsCard: some View {
        let maxCount = max(1, focusViewModel.weeklyStats.map(\.pomodoros).max() ?? 1)

        return InsetGroupedCard(horizontalPadding: 14, verticalPadding: 12) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(L10n.weeklyStatsTitle)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(QPColor.textPrimary)
                    Spacer()
                    HStack(spacing: 4) {
                        Image(systemName: "flame.fill")
                            .font(.system(size: 10.5))
                        Text(L10n.streakDaysText(focusViewModel.currentStreakDays))
                            .font(.system(size: 11, weight: .semibold).monospacedDigit())
                    }
                    .foregroundColor(QPColor.accentFocus)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule(style: .continuous).fill(QPColor.focusSurface))
                }

                // 7-day bar chart
                HStack(alignment: .bottom, spacing: 8) {
                    ForEach(focusViewModel.weeklyStats) { day in
                        VStack(spacing: 4) {
                            Text(day.pomodoros > 0 ? "\(day.pomodoros)" : "")
                                .font(.system(size: 10, weight: .semibold).monospacedDigit())
                                .foregroundColor(day.isToday ? QPColor.accentFocus : QPColor.textMuted)
                                .frame(height: 12)

                            ZStack(alignment: .bottom) {
                                RoundedRectangle(cornerRadius: 4, style: .continuous)
                                    .fill(QPColor.bgSubtle)
                                    .frame(height: 46)

                                if day.pomodoros > 0 {
                                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                                        .fill(day.isToday ? QPColor.accentFocus : QPColor.accentFocus.opacity(0.45))
                                        .frame(height: max(6, CGFloat(day.pomodoros) / CGFloat(maxCount) * 46))
                                }
                            }

                            Text(day.label)
                                .font(.system(size: 10.5, weight: day.isToday ? .semibold : .medium))
                                .foregroundColor(day.isToday ? QPColor.textPrimary : QPColor.textMuted)
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }

                HStack {
                    Text(L10n.weeklyTotalText(
                        count: focusViewModel.weeklyTotalPomodoros,
                        minutes: focusViewModel.weeklyTotalMinutes
                    ))
                    .font(.system(size: 11, weight: .medium).monospacedDigit())
                    .foregroundColor(QPColor.textMuted)
                    Spacer()
                }
            }
        }
    }

    // MARK: - Helpers

    private func customStepperRow(
        label: String,
        value: Int,
        minVal: Int,
        maxVal: Int,
        step: Int,
        onChange: @escaping (Int) -> Void
    ) -> some View {
        HStack(spacing: 8) {
            Text(label)
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(QPColor.textSecondary)
                .lineLimit(1)
            Spacer()
            HStack(spacing: 6) {
                Button(action: { onChange(max(minVal, value - step)) }) {
                    Image(systemName: "minus")
                        .font(.system(size: 10, weight: .bold))
                        .frame(width: 22, height: 22)
                        .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(QPColor.bgSubtle))
                }
                .buttonStyle(.plain)
                .disabled(value <= minVal)

                Text(L10n.minutesText(value))
                    .font(.system(size: 12, weight: .semibold).monospacedDigit())
                    .foregroundColor(QPColor.textPrimary)
                    .frame(minWidth: 52, alignment: .center)

                Button(action: { onChange(min(maxVal, value + step)) }) {
                    Image(systemName: "plus")
                        .font(.system(size: 10, weight: .bold))
                        .frame(width: 22, height: 22)
                        .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(QPColor.bgSubtle))
                }
                .buttonStyle(.plain)
                .disabled(value >= maxVal)
            }
        }
    }
}

/// Ultra-compact, draggable, non-activating frosted Focus Mini Pill floating gently on desktop while focusing.
/// Gives immediate visual presence on screen without interrupting typing or stealing focus from other apps.
struct FloatingFocusPillView: View {
    @ObservedObject var focusViewModel: FocusViewModel
    let onOpenMainPopover: () -> Void
    let onHidePill: () -> Void

    @State private var isHovering: Bool = false

    private var isPaused: Bool { focusViewModel.phase.isPaused }

    private var currentTask: String {
        switch focusViewModel.phase {
        case .focusing(let s): return s.task
        case .paused(let p): return p.task
        default: return ""
        }
    }

    var body: some View {
        HStack(spacing: 8) {
            ZStack {
                Circle()
                    .stroke(QPColor.ringTrack, lineWidth: 2.5)
                Circle()
                    .trim(from: 0, to: CGFloat(min(1.0, max(0.0, focusViewModel.ringProgress))))
                    .stroke(
                        isPaused ? QPColor.warning : QPColor.accentFocus,
                        style: StrokeStyle(lineWidth: 2.5, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
            }
            .frame(width: 16, height: 16)

            Text(CleaningSession.formatClock(focusViewModel.displaySeconds))
                .font(.system(size: 13.5, weight: .semibold).monospacedDigit())
                .foregroundColor(QPColor.textPrimary)

            if !currentTask.isEmpty {
                Text("·")
                    .font(.system(size: 12))
                    .foregroundColor(QPColor.textMuted)
                Text(currentTask)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(QPColor.textSecondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .frame(maxWidth: 112, alignment: .leading)
            }

            if isHovering {
                HStack(spacing: 4) {
                    Button(action: {
                        if isPaused { focusViewModel.resumeFocus() } else { focusViewModel.pauseFocus() }
                    }) {
                        Image(systemName: isPaused ? "play.fill" : "pause.fill")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundColor(QPColor.accentFocus)
                            .frame(width: 22, height: 22)
                            .background(Circle().fill(QPColor.focusSurface))
                    }
                    .buttonStyle(.plain)

                    Button(action: onOpenMainPopover) {
                        Image(systemName: "arrow.up.left.and.arrow.down.right")
                            .font(.system(size: 9.5, weight: .semibold))
                            .foregroundColor(QPColor.textSecondary)
                            .frame(width: 22, height: 22)
                            .background(Circle().fill(QPColor.bgSubtle))
                    }
                    .buttonStyle(.plain)

                    Button(action: onHidePill) {
                        Image(systemName: "xmark")
                            .font(.system(size: 9.5, weight: .semibold))
                            .foregroundColor(QPColor.textMuted)
                            .frame(width: 20, height: 20)
                            .background(Circle().fill(QPColor.bgSubtle))
                    }
                    .buttonStyle(.plain)
                }
                .transition(.opacity)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(
            Capsule(style: .continuous)
                .fill(QPColor.bgChrome)
        )
        .overlay(
            Capsule(style: .continuous)
                .stroke(
                    isPaused ? QPColor.warning.opacity(0.55) : QPColor.cardBorder,
                    lineWidth: 1
                )
        )
        .shadow(color: Color.black.opacity(0.16), radius: 8, x: 0, y: 3)
        .onHover { hovering in
            withAnimation(QPAnimation.hover) {
                isHovering = hovering
            }
        }
        .fixedSize()
    }
}
