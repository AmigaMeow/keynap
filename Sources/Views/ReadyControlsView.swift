import SwiftUI

/// Cleaning Tab body inside the fixed 360pt Hardware Industrial Main Panel.
/// - External hardware section header directly on the ribbed chassis
/// - 4-mode keycap row (Keyboard / Black / White / Gray); mouse/trackpad always stay free
/// - Immediate lock on clicking Start Cleaning
/// - Recessed LED toggle switch for Bencho Slide-to-Unlock
struct ReadyControlsView: View {
    @ObservedObject var viewModel: CleaningViewModel
    @ObservedObject var focusViewModel: FocusViewModel
    @Binding var showCleaningTips: Bool

    private var isPermissionBlocked: Bool {
        if case .permissionRequired = viewModel.state { return true }
        return false
    }

    private var isErrorState: Bool {
        if case .error = viewModel.state { return true }
        return false
    }

    private var isStarting: Bool {
        if case .starting = viewModel.state { return true }
        return false
    }

    private var isChecking: Bool {
        if case .checking = viewModel.state { return true }
        return false
    }

    private var isBlockedByBreakLock: Bool {
        focusViewModel.isBreakLockBlockingCleaning || viewModel.isBreakLockActive
    }

    private var optionsDisabled: Bool {
        isPermissionBlocked || isStarting || isBlockedByBreakLock
    }

    var body: some View {
        if case .countdown(let remaining) = viewModel.state {
            preCleanCountdownView(remaining: remaining)
        } else {
            standardCleaningControls
        }
    }

    // MARK: - 3-Second Hands-Off Countdown Before Locking

    private func preCleanCountdownView(remaining: Int) -> some View {
        VStack(spacing: QPLayout.cardSpacing) {
            HardwareTelemetryCard(horizontalPadding: 16, verticalPadding: 18) {
                VStack(spacing: 12) {
                    PrecisionProgressRing(
                        progress: Double(remaining) / Double(max(1, viewModel.preCleanCountdownSeconds)),
                        accentColor: QPColor.accentClean,
                        size: QPLayout.ringSize,
                        lineWidth: QPLayout.ringLineWidth,
                        isBreathing: true
                    ) {
                        RingThreeLineReadout(
                            statusText: L10n.preCleanStatus,
                            clockText: "\(remaining)",
                            subInfoText: L10n.preCleanSub,
                            statusColor: QPColor.accentClean
                        )
                    }
                }
                .frame(maxWidth: .infinity)
            } footer: {
                HStack(spacing: 6) {
                    HardwareLEDDot(color: QPColor.accentClean, size: 5.5, glowing: true)
                    Text(viewModel.selectedMode.tagLabel)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(QPColor.textSecondary)
                    Spacer()
                    HardwareKeycapBadge(text: "Esc 3s", fontSize: 10)
                }
            }

            SecondaryActionButton(
                title: L10n.preCleanCancel,
                systemImage: "xmark",
                action: { viewModel.cancelPreCleanCountdown() }
            )
        }
    }

    // MARK: - Standard Cleaning Controls

    private var standardCleaningControls: some View {
        VStack(alignment: .leading, spacing: QPLayout.cardSpacing) {
            if isPermissionBlocked {
                permissionGuideCard
            } else if case .error(let err) = viewModel.state {
                errorRecoveryCard(err)
            } else if isBlockedByBreakLock {
                breakLockMutualExclusionBanner
            }

            HardwareSectionHeader(
                title: L10n.t("清洁参数", "Cleaning Setup"),
                trailing: viewModel.isCleaningReminderDue
                    ? L10n.cleaningReminderDueBadge
                    : (isPermissionBlocked ? L10n.t("等待授权", "Needs Access") : L10n.t("键盘拦截就绪", "Lock Ready")),
                trailingColor: viewModel.isCleaningReminderDue
                    ? QPColor.accentClean
                    : (isPermissionBlocked ? QPColor.warning : QPColor.textMuted)
            )

            // Hardware module card containing Mode, Duration, and Slide-to-Unlock LED Switch
            InsetGroupedCard(horizontalPadding: 14, verticalPadding: 13) {
                cleaningModeSection
                InsetGroupedDivider(verticalPadding: 11)
                autoUnlockSection
                InsetGroupedDivider(verticalPadding: 11)
                holdToUnlockSection
            }
            .disabled(optionsDisabled)
            .opacity(isPermissionBlocked ? 0.45 : (isBlockedByBreakLock ? 0.55 : 1.0))

            if !isPermissionBlocked && !isErrorState {
                VStack(spacing: 7) {
                    PrimaryActionButton(
                        title: primaryButtonTitle,
                        systemImage: "lock.fill",
                        backgroundColor: QPColor.accentClean,
                        foregroundColor: QPColor.cleanOnPrimary,
                        isDisabled: isStarting || isChecking || isBlockedByBreakLock,
                        action: { viewModel.startCleaning() }
                    )

                    Text(L10n.cleaningSummary(
                        mode: viewModel.selectedMode,
                        duration: viewModel.selectedDuration,
                        hold: viewModel.holdToUnlock
                    ))
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(QPColor.textMuted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.84)
                    .frame(maxWidth: .infinity, alignment: .center)
                }
            }

            if showCleaningTips {
                InsetGroupedCard(horizontalPadding: 12, verticalPadding: 10) {
                    VStack(alignment: .leading, spacing: 6) {
                        tipRow(icon: "drop.halffull", text: L10n.cleaningTip1)
                        tipRow(icon: "exclamationmark.bubble", text: L10n.cleaningTip2)
                        tipRow(icon: "circle.lefthalf.filled", text: L10n.cleaningTip3)
                    }
                }
                .transition(.opacity)
            }
        }
    }

    private func tipRow(icon: String, text: String) -> some View {
        HStack(alignment: .top, spacing: 7) {
            Image(systemName: icon)
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(QPColor.accentClean)
                .frame(width: 14)
                .padding(.top, 1.5)
            Text(text)
                .font(.system(size: 11.5, weight: .regular))
                .foregroundColor(QPColor.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var primaryButtonTitle: String {
        if isStarting { return L10n.startingCleaning }
        if isChecking { return L10n.checkingAccess }
        return L10n.startCleaning
    }

    // MARK: - Permission Required & Error Cards

    private var permissionGuideCard: some View {
        InsetGroupedCard(horizontalPadding: 14, verticalPadding: 13) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top, spacing: 10) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(QPColor.warningSurface)
                            .frame(width: 34, height: 34)
                        Image(systemName: "hand.raised")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundColor(QPColor.warning)
                    }

                    VStack(alignment: .leading, spacing: 3) {
                        Text(L10n.permissionTitle)
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundColor(QPColor.textPrimary)
                            .lineLimit(1)
                        Text(L10n.permissionSubtitle)
                            .font(.system(size: 11.5, weight: .regular))
                            .foregroundColor(QPColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }

                HStack(spacing: 5) {
                    Image(systemName: "gearshape")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundColor(QPColor.textMuted)
                    Text(L10n.permissionBreadcrumb)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(QPColor.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.76)
                        .allowsTightening(true)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(QPColor.bgSubtle)
                )

                PrimaryActionButton(
                    title: L10n.goToGrantBtn,
                    systemImage: "arrow.up.forward.app",
                    height: QPLayout.compactButtonHeight,
                    fontSize: 13.5,
                    backgroundColor: QPColor.brandPrimary,
                    foregroundColor: QPColor.brandOnPrimary,
                    action: { viewModel.openAccessibilitySettings() }
                )

                HStack {
                    Button(action: { viewModel.manualRecheckPermissions() }) {
                        HStack(spacing: 4) {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 11, weight: .semibold))
                            Text(L10n.checkAgain)
                                .font(.system(size: 12, weight: .semibold))
                                .lineLimit(1)
                        }
                        .foregroundColor(QPColor.brandPrimary)
                    }
                    .buttonStyle(.plain)

                    Spacer()

                    Button(action: { viewModel.openPermissionGuideOnly() }) {
                        Text(L10n.openVisualGuide)
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundColor(QPColor.textSecondary)
                            .lineLimit(1)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.top, 2)
            }
        }
    }

    private func errorRecoveryCard(_ error: CleaningError) -> some View {
        InsetGroupedCard(horizontalPadding: 14, verticalPadding: 13) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top, spacing: 10) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(QPColor.dangerSurface)
                            .frame(width: 34, height: 34)
                        Image(systemName: "exclamationmark.triangle")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundColor(QPColor.danger)
                    }

                    VStack(alignment: .leading, spacing: 3) {
                        Text(error.title)
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundColor(QPColor.textPrimary)
                        Text(error.subtitle)
                            .font(.system(size: 11.5, weight: .regular))
                            .foregroundColor(QPColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }

                PrimaryActionButton(
                    title: L10n.checkAgain,
                    systemImage: "arrow.clockwise",
                    height: QPLayout.compactButtonHeight,
                    fontSize: 13.5,
                    backgroundColor: QPColor.brandPrimary,
                    foregroundColor: QPColor.brandOnPrimary,
                    action: { viewModel.manualRecheckPermissions() }
                )
            }
        }
    }

    private var breakLockMutualExclusionBanner: some View {
        HStack(spacing: 8) {
            HardwareLEDDot(color: QPColor.warning, size: 6, glowing: true)
            Text(L10n.cleaningDisabledInBreakLock)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundColor(QPColor.warning)
                .lineLimit(1)
                .minimumScaleFactor(0.84)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: QPLayout.buttonRadius, style: .continuous)
                .fill(QPColor.warningSurface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: QPLayout.buttonRadius, style: .continuous)
                .stroke(QPColor.warning.opacity(0.28), lineWidth: 0.8)
        )
    }

    // MARK: - Option Rows

    private var cleaningModeSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(L10n.cleaningModeLabel)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(QPColor.textPrimary)
                Spacer()
                Text(L10n.t("鼠标保持可用", "Mouse stays active"))
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundColor(QPColor.textMuted)
            }

            HStack(spacing: 6) {
                ForEach(CleaningMode.allCases) { mode in
                    modeTile(mode)
                }
            }
        }
    }

    private func modeTile(_ mode: CleaningMode) -> some View {
        SelectableOptionTile(
            title: mode.label,
            systemImage: mode.systemImage,
            isSelected: viewModel.selectedMode == mode,
            accentColor: QPColor.accentClean,
            accentSurface: QPColor.cleanSurface,
            isDisabled: optionsDisabled,
            height: 46
        ) {
            withAnimation(QPAnimation.hover) {
                viewModel.selectedMode = mode
            }
        }
    }

    private var autoUnlockSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(L10n.autoUnlockLabel)
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(QPColor.textPrimary)

            HStack(spacing: 6) {
                ForEach(AutoUnlockDuration.allCases) { dur in
                    SelectableOptionPill(
                        title: dur.label,
                        isSelected: viewModel.selectedDuration == dur,
                        accentColor: QPColor.accentClean,
                        accentSurface: QPColor.cleanSurface,
                        isDisabled: optionsDisabled
                    ) {
                        withAnimation(QPAnimation.hover) {
                            viewModel.selectedDuration = dur
                        }
                    }
                }
            }
        }
    }

    private var holdToUnlockSection: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(L10n.holdToUnlockTitle)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundColor(QPColor.textPrimary)
                    .lineLimit(1)
                Text(L10n.holdToUnlockSub)
                    .font(.system(size: 11, weight: .regular))
                    .foregroundColor(QPColor.textMuted)
                    .lineLimit(1)
            }
            Spacer(minLength: 8)
            QuietSwitch(
                isOn: $viewModel.holdToUnlock,
                tint: QPColor.accentClean,
                isDisabled: optionsDisabled
            )
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(L10n.holdToUnlockTitle), \(L10n.holdToUnlockSub)")
    }
}
