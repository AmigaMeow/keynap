import SwiftUI

/// Active Cleaning Session view in Tactile Hardware Industrial layout.
/// Features:
/// - Edge-to-edge top hardware header chrome (`● 清洁中 · 仅键盘`)
/// - HardwareTelemetryCard: 9pt clean countdown ring + recessed telemetry strip (`● 键盘已锁定` | `已拦截 X 次`)
/// - LockStatusBannerView with real-time Hold-Esc-3s progress & machined `Esc 3s` keycap badge
/// - Bencho physical Slide-to-Unlock control
struct CleaningSessionView: View {
    @ObservedObject var viewModel: CleaningViewModel
    let session: CleaningSession

    var body: some View {
        VStack(spacing: 0) {
            MainPanelHeaderView(
                statusPillText: L10n.cleaningBadge,
                statusPillColor: QPColor.accentClean,
                statusPillSurface: QPColor.cleanSurface,
                showSettingsButton: false,
                subtitleDetail: session.mode.tagLabel,
                mascotMood: .cleaning,
                isEdgeToEdgeChrome: true
            )

            VStack(spacing: QPLayout.cardSpacing) {
                HardwareTelemetryCard(horizontalPadding: 16, verticalPadding: 14) {
                    VStack(spacing: 8) {
                        PrecisionProgressRing(
                            progress: session.isTimed ? viewModel.timerProgress : 1.0,
                            accentColor: QPColor.accentClean,
                            size: QPLayout.ringSize,
                            lineWidth: QPLayout.ringLineWidth,
                            isBreathing: true
                        ) {
                            RingThreeLineReadout(
                                statusText: session.mode.tagLabel,
                                clockText: CleaningSession.formatClock(viewModel.displaySeconds),
                                subInfoText: session.isTimed ? L10n.timeRemainingLabel : L10n.elapsedTimeLabel,
                                statusColor: QPColor.accentClean
                            )
                        }
                        .padding(.vertical, 2)
                    }
                    .frame(maxWidth: .infinity)
                } footer: {
                    HStack(spacing: 6) {
                        HardwareLEDDot(color: QPColor.accentClean, size: 5.5, glowing: true)
                        Text(L10n.t("HID + 系统事件拦截中", "HID + Event Tap Active"))
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(QPColor.textSecondary)
                            .lineLimit(1)
                        Spacer(minLength: 6)
                        Text(
                            viewModel.blockedCount > 0
                                ? String(format: L10n.blockedCountFormat, viewModel.blockedCount)
                                : L10n.t("等待擦拭", "Ready to wipe")
                        )
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .foregroundColor(QPColor.textMuted)
                        .lineLimit(1)
                    }
                }

                LockStatusBannerView(
                    statusText: L10n.keyboardLockedSub,
                    emergencyText: L10n.emergencyUnlockNote,
                    accentColor: QPColor.accentClean,
                    escHoldProgress: viewModel.emergencyEscHoldProgress
                )

                if session.holdToUnlock {
                    SlideToUnlockControl(
                        promptText: L10n.slideToUnlockPrompt,
                        confirmedText: L10n.slideUnlockedConfirm,
                        height: 50,
                        trackColor: QPColor.bgCard,
                        trackBorderColor: QPColor.cardBorder,
                        inkColor: QPColor.accentClean,
                        onInkColor: QPColor.cleanOnPrimary,
                        labelColor: QPColor.textSecondary,
                        onUnlock: { viewModel.unlockByUser() }
                    )
                } else {
                    HoldToUnlockControl(
                        holdRequired: false,
                        fillColor: QPColor.accentClean,
                        onUnlock: { viewModel.unlockByUser() }
                    )
                }
            }
            .padding(.horizontal, QPLayout.outerPadding)
            .padding(.vertical, 12)
        }
    }
}

struct RestoredConfirmationView: View {
    var body: some View {
        VStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(QPColor.brandSurface)
                    .frame(width: 56, height: 56)
                Image(systemName: "checkmark")
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundColor(QPColor.brandPrimary)
            }
            .padding(.bottom, 4)

            Text(L10n.restoredTitle)
                .font(.system(size: 17, weight: .semibold))
                .foregroundColor(QPColor.textPrimary)

            Text(L10n.restoredSubtitle)
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(QPColor.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 44)
    }
}
