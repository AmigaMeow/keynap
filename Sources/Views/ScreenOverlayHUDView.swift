import SwiftUI

/// Bottom-center compact HUD rendered above Pure Black (#000000), Pure White (#FFFFFF), or Neutral Gray (#808080) overlays.
/// Supports live Black / White / Gray switching mid-clean, Hold-Esc-3s live progress bar, and Break Lock overlay.
struct ScreenOverlayHUDView: View {
    @ObservedObject var viewModel: CleaningViewModel

    private var activeMode: CleaningMode {
        viewModel.state.activeSession?.mode ?? viewModel.selectedMode
    }

    private var isLightOverlay: Bool {
        activeMode == .white
    }

    var body: some View {
        Group {
            if case .completed = viewModel.state {
                HStack(spacing: 10) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundColor(accentColor)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L10n.restoredTitle)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(primaryText)
                        Text(L10n.restoredSubtitle)
                            .font(.system(size: 11, weight: .regular))
                            .foregroundColor(secondaryText)
                    }
                    Spacer()
                }
                .padding(.vertical, 6)
            } else if let session = viewModel.state.activeSession {
                let isBreakLock = (session.origin == .focusBreak)

                VStack(spacing: 10) {
                    HStack(alignment: .center, spacing: 10) {
                        Image(systemName: isBreakLock ? "cup.and.saucer" : "lock")
                            .font(.system(size: 17, weight: .medium))
                            .foregroundColor(accentColor)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(isBreakLock ? L10n.breakingPill : L10n.keyboardLockedTitle)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(primaryText)
                                .lineLimit(1)
                            Text(subtitle(for: session, isBreakLock: isBreakLock))
                                .font(.system(size: 11, weight: .regular))
                                .foregroundColor(viewModel.isHoldingEmergencyEsc ? QPColor.warning : secondaryText)
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                        }

                        Spacer(minLength: 8)

                        Text(CleaningSession.formatClock(viewModel.displaySeconds))
                            .font(.system(size: 20, weight: .semibold).monospacedDigit())
                            .foregroundColor(primaryText)
                    }

                    // Live Black / White / Gray screen switcher during screen cleaning
                    if !isBreakLock {
                        HStack(spacing: 6) {
                            ForEach([CleaningMode.black, CleaningMode.white, CleaningMode.gray], id: \.self) { m in
                                let selected = (session.mode == m)
                                Button(action: { viewModel.switchOverlayMode(m) }) {
                                    HStack(spacing: 5) {
                                        Circle()
                                            .fill(swatchColor(for: m))
                                            .overlay(Circle().stroke(hudBorder, lineWidth: 1))
                                            .frame(width: 10, height: 10)
                                        Text(m.label)
                                            .font(.system(size: 11.5, weight: selected ? .semibold : .medium))
                                            .foregroundColor(selected ? accentColor : secondaryText)
                                    }
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 26)
                                    .background(
                                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                                            .fill(selected ? accentColor.opacity(0.16) : actionBg.opacity(0.65))
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                                            .stroke(selected ? accentColor.opacity(0.75) : hudBorder, lineWidth: selected ? 1.2 : 0.75)
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    if isBreakLock || session.holdToUnlock {
                        SlideToUnlockControl(
                            promptText: isBreakLock ? L10n.slideToEndBreakPrompt : L10n.slideToUnlockPrompt,
                            confirmedText: L10n.slideUnlockedConfirm,
                            height: 44,
                            trackColor: actionBg,
                            trackBorderColor: hudBorder,
                            inkColor: accentColor,
                            onInkColor: isLightOverlay ? Color.white : Color(red: 0.02, green: 0.14, blue: 0.10),
                            labelColor: secondaryText,
                            onUnlock: { viewModel.unlockByUser() }
                        )
                    } else {
                        HoldToUnlockControl(
                            holdRequired: false,
                            titleOverride: nil,
                            height: QPLayout.hudButtonHeight,
                            fontSize: 12.5,
                            backgroundColor: actionBg,
                            borderColor: hudBorder,
                            foregroundColor: actionFg,
                            fillColor: accentColor,
                            onUnlock: { viewModel.unlockByUser() }
                        )
                    }

                    // Real-time Hold-Esc-3s progress bar inside the screen overlay HUD
                    VStack(spacing: 5) {
                        if viewModel.emergencyEscHoldProgress > 0.01 {
                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    Capsule()
                                        .fill(hudBorder)
                                    Capsule()
                                        .fill(QPColor.warning)
                                        .frame(width: geo.size.width * CGFloat(min(1.0, max(0.0, viewModel.emergencyEscHoldProgress))))
                                }
                            }
                            .frame(height: 4)
                        }

                        HStack(spacing: 5) {
                            Image(systemName: "escape")
                                .font(.system(size: 10, weight: .semibold))
                            Text(escHintText)
                                .font(.system(size: 11.5, weight: .medium).monospacedDigit())
                                .lineLimit(1)
                                .minimumScaleFactor(0.84)
                        }
                        .foregroundColor(viewModel.isHoldingEmergencyEsc ? QPColor.warning : secondaryText)
                    }
                }
            }
        }
        .padding(14)
        .frame(width: QPLayout.hudWidth)
        .background(
            RoundedRectangle(cornerRadius: QPLayout.cardRadius, style: .continuous)
                .fill(hudBg)
                .overlay(
                    RoundedRectangle(cornerRadius: QPLayout.cardRadius, style: .continuous)
                        .stroke(hudBorder, lineWidth: 1)
                )
        )
    }

    private func swatchColor(for mode: CleaningMode) -> Color {
        switch mode {
        case .black: return Color.black
        case .white: return Color.white
        case .gray: return Color(white: 0.5)
        case .keyboard: return Color.clear
        }
    }

    private var escHintText: String {
        if viewModel.emergencyEscHoldProgress > 0.01 {
            let rem = max(1, Int(ceil((1.0 - min(1.0, viewModel.emergencyEscHoldProgress)) * 3.0)))
            return L10n.escHoldingCountdown(seconds: rem)
        }
        return L10n.emergencyUnlockNote
    }

    private func subtitle(for session: CleaningSession, isBreakLock: Bool) -> String {
        if viewModel.isHoldingEmergencyEsc {
            return escHintText
        }
        if isBreakLock {
            return L10n.breakKeyboardLockedPill
        }
        if viewModel.blockedCount > 0 {
            return String(format: L10n.blockedCountFormat, viewModel.blockedCount)
        }
        return session.isTimed ? L10n.timeRemainingLabel : L10n.elapsedTimeLabel
    }

    private var hudBg: Color { isLightOverlay ? QPColor.whiteHUDCanvas : QPColor.blackHUDCanvas }
    private var hudBorder: Color { isLightOverlay ? QPColor.whiteHUDBorder : QPColor.blackHUDBorder }
    private var primaryText: Color { isLightOverlay ? QPColor.whiteHUDText : QPColor.blackHUDText }
    private var secondaryText: Color { isLightOverlay ? QPColor.whiteHUDSecondary : QPColor.blackHUDSecondary }
    private var accentColor: Color { isLightOverlay ? QPColor.whiteHUDAccent : QPColor.blackHUDAccent }
    private var actionBg: Color { isLightOverlay ? QPColor.whiteHUDAction : QPColor.blackHUDAction }
    private var actionFg: Color { isLightOverlay ? QPColor.whiteHUDActionFg : QPColor.blackHUDActionFg }
}
