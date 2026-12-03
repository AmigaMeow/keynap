import SwiftUI
import AppKit

/// Side-by-side non-closing floating Permission Guide window (360pt fixed width, 24pt panel radius).
/// Features:
/// - Top live status bar (spinning "等待授权…" → green checkmark + auto-close on grant)
/// - Merged simulated System Settings window (Off→On toggle loop) + steps card
/// - Real draggable Keynap.app icon chip card
/// - Neutral-colored collapsible troubleshooting item
/// - Bottom "打开系统设置" primary + "重新检测" secondary buttons
struct PermissionGuideView: View {
    @ObservedObject var viewModel: CleaningViewModel
    let onClose: () -> Void

    @State private var showStaleHelp: Bool = false
    @State private var hoverClose: Bool = false

    var body: some View {
        ZStack {
            KeynapPanelBackdrop(cornerRadius: QPLayout.panelRadius)
                .overlay(
                    RoundedRectangle(cornerRadius: QPLayout.panelRadius, style: .continuous)
                        .stroke(QPColor.cardBorder, lineWidth: 1)
                )

            VStack(alignment: .leading, spacing: QPLayout.cardSpacing) {
                // Header: Logo + Title + Close button (NO subtitle)
                HStack(spacing: 8) {
                    BrandMarkView(size: 28)
                    Text(L10n.guideTitle)
                        .font(.system(size: 15.5, weight: .semibold))
                        .foregroundColor(QPColor.textPrimary)
                        .lineLimit(1)
                    Spacer()
                    Button(action: onClose) {
                        Image(systemName: "xmark")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(hoverClose ? QPColor.textPrimary : QPColor.textSecondary)
                            .frame(width: 28, height: 28)
                            .background(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(hoverClose ? QPColor.bgSubtle : Color.clear)
                            )
                    }
                    .buttonStyle(.plain)
                    .onHover { hoverClose = $0 }
                    .accessibilityLabel(L10n.cancel)
                }

                // Top live status bar
                topStatusBar

                // Merged simulated System Settings window + steps
                PermissionDemoView()

                // Draggable app icon card
                InsetGroupedCard(horizontalPadding: 14, verticalPadding: 12) {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(L10n.guideDragHeader)
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundColor(QPColor.textSecondary)
                                .lineLimit(1)
                            Spacer(minLength: 6)
                            Button(action: revealAppInFinder) {
                                Text(L10n.revealInFinder)
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundColor(QPColor.brandPrimary)
                                    .lineLimit(1)
                            }
                            .buttonStyle(.plain)
                        }
                        DraggableAppChip()
                    }
                }

                // Neutral collapsible troubleshooting item
                InsetGroupedCard(horizontalPadding: 14, verticalPadding: 11) {
                    VStack(alignment: .leading, spacing: 8) {
                        Button(action: {
                            withAnimation(QPAnimation.panelHeight) {
                                showStaleHelp.toggle()
                            }
                        }) {
                            HStack(spacing: 6) {
                                Image(systemName: showStaleHelp ? "chevron.down" : "chevron.right")
                                    .font(.system(size: 10, weight: .semibold))
                                    .foregroundColor(QPColor.textMuted)
                                    .frame(width: 12)
                                Text(L10n.guideStaleToggle)
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundColor(QPColor.textSecondary)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.86)
                                Spacer(minLength: 0)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)

                        if showStaleHelp {
                            VStack(alignment: .leading, spacing: 5) {
                                Text(L10n.guideStaleStep1)
                                Text(L10n.guideStaleStep2)
                                Text(L10n.guideStaleStep3)
                            }
                            .font(.system(size: 11, weight: .regular))
                            .foregroundColor(QPColor.textSecondary)
                            .lineSpacing(2)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.top, 2)
                            .transition(.opacity)
                        }
                    }
                }

                // Bottom Action Bar: Primary "打开系统设置" + Secondary "重新检测"
                HStack(spacing: 8) {
                    PrimaryActionButton(
                        title: L10n.openSystemSettingsBtn,
                        systemImage: "gearshape",
                        height: QPLayout.compactButtonHeight,
                        fontSize: 13,
                        backgroundColor: QPColor.brandPrimary,
                        foregroundColor: QPColor.brandOnPrimary,
                        action: { viewModel.openAccessibilitySettingsOnly() }
                    )

                    SecondaryActionButton(
                        title: L10n.checkAgain,
                        height: QPLayout.compactButtonHeight,
                        fontSize: 13,
                        action: {
                            viewModel.manualRecheckPermissions()
                            if !viewModel.isAccessibilityTrusted {
                                withAnimation(QPAnimation.panelHeight) {
                                    showStaleHelp = true
                                }
                            }
                        }
                    )
                    .frame(width: 98)
                }
            }
            .padding(QPLayout.outerPadding)
        }
        .frame(width: QPLayout.panelWidth)
        .fixedSize(horizontal: true, vertical: true)
        .animation(QPAnimation.panelHeight, value: showStaleHelp)
        .animation(QPAnimation.stateTransition, value: viewModel.isAccessibilityTrusted)
        .preferredColorScheme(viewModel.appearance.colorScheme)
    }

    private var topStatusBar: some View {
        HStack(spacing: 8) {
            if viewModel.isAccessibilityTrusted {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(QPColor.brandPrimary)
                Text(L10n.guideGrantedBar)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(QPColor.brandPrimary)
                    .lineLimit(1)
            } else {
                ProgressView()
                    .controlSize(.small)
                    .scaleEffect(0.78)
                    .frame(width: 14, height: 14)
                Text(L10n.guideWaitingBar)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(QPColor.textSecondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: QPLayout.buttonRadius, style: .continuous)
                .fill(viewModel.isAccessibilityTrusted ? QPColor.brandSurface : QPColor.bgCard)
        )
        .overlay(
            RoundedRectangle(cornerRadius: QPLayout.buttonRadius, style: .continuous)
                .stroke(viewModel.isAccessibilityTrusted ? QPColor.brandPrimary.opacity(0.45) : QPColor.divider.opacity(0.75), lineWidth: 1)
        )
    }

    private func revealAppInFinder() {
        NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.bundleURL])
    }
}
