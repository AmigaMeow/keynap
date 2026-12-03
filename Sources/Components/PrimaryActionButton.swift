import SwiftUI
import AppKit

/// Prevents AppKit's `isMovableByWindowBackground = true` from hijacking press-and-hold gestures
/// as a window drag when the mouse jitters slightly on Hold-to-Unlock or Hold-to-End controls.
struct NonDraggableMouseZone: NSViewRepresentable {
    final class BlockerView: NSView {
        override var mouseDownCanMoveWindow: Bool { false }
    }

    func makeNSView(context: Context) -> BlockerView {
        BlockerView()
    }

    func updateNSView(_ nsView: BlockerView, context: Context) {}
}

/// Solid primary action button (12pt radius) supporting Brand Green (Clean/Rest) and Focus Red (Pomodoro).
struct PrimaryActionButton: View {
    let title: String
    var systemImage: String? = nil
    var height: CGFloat = QPLayout.buttonHeight
    var fontSize: CGFloat = 14
    var backgroundColor: Color = QPColor.brandPrimary
    var foregroundColor: Color = QPColor.brandOnPrimary
    var isDisabled: Bool = false
    let action: () -> Void

    @State private var isHovering: Bool = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 7) {
                if let icon = systemImage {
                    Image(systemName: icon)
                        .font(.system(size: fontSize, weight: .semibold))
                }
                Text(title)
                    .font(.system(size: fontSize, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .foregroundColor(foregroundColor)
            .padding(.horizontal, 12)
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .background(
                RoundedRectangle(cornerRadius: QPLayout.buttonRadius, style: .continuous)
                    .fill(backgroundColor)
                    .brightness(isHovering && !isDisabled ? 0.04 : 0)
                    .shadow(color: backgroundColor.opacity(0.24), radius: 3, x: 0, y: 1.5)
            )
            .overlay(
                RoundedRectangle(cornerRadius: QPLayout.buttonRadius, style: .continuous)
                    .stroke(Color.white.opacity(0.14), lineWidth: 0.75)
            )
            .contentShape(RoundedRectangle(cornerRadius: QPLayout.buttonRadius, style: .continuous))
        }
        .buttonStyle(QuietPrecisionPressStyle())
        .disabled(isDisabled)
        .opacity(isDisabled ? 0.45 : 1.0)
        .onHover { hovering in
            withAnimation(QPAnimation.hover) {
                isHovering = hovering
            }
        }
    }
}

struct QuietPrecisionPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !QPAnimation.reduceMotion ? 0.985 : 1.0)
            .animation(QPAnimation.hover, value: configuration.isPressed)
    }
}

/// Secondary-styled Unlock control supporting both click unlock and 1000ms Hold-to-Unlock fill progress.
struct HoldToUnlockControl: View {
    let holdRequired: Bool
    var titleOverride: String? = nil
    var height: CGFloat = QPLayout.buttonHeight
    var fontSize: CGFloat = 13.5
    var backgroundColor: Color = QPColor.bgCard
    var borderColor: Color = QPColor.divider
    var foregroundColor: Color = QPColor.textPrimary
    var fillColor: Color = QPColor.brandPrimary
    let onUnlock: () -> Void

    @State private var isHovering: Bool = false
    @State private var isHolding: Bool = false
    @State private var progress: CGFloat = 0.0
    @State private var holdTimer: Timer? = nil
    @State private var didTriggerThisPress: Bool = false

    private let holdDuration: TimeInterval = 1.0

    var body: some View {
        if !holdRequired {
            Button(action: onUnlock) {
                HStack(spacing: 7) {
                    Image(systemName: "lock.open")
                        .font(.system(size: fontSize, weight: .medium))
                    Text(titleOverride ?? L10n.unlockKeyboardBtn)
                        .font(.system(size: fontSize, weight: .semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }
                .foregroundColor(foregroundColor)
                .padding(.horizontal, 12)
                .frame(maxWidth: .infinity)
                .frame(height: height)
                .background(
                    RoundedRectangle(cornerRadius: QPLayout.buttonRadius, style: .continuous)
                        .fill(backgroundColor)
                        .brightness(isHovering ? -0.02 : 0)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: QPLayout.buttonRadius, style: .continuous)
                        .stroke(isHovering ? fillColor.opacity(0.6) : borderColor, lineWidth: 1)
                )
                .contentShape(RoundedRectangle(cornerRadius: QPLayout.buttonRadius, style: .continuous))
            }
            .buttonStyle(QuietPrecisionPressStyle())
            .onHover { hovering in
                withAnimation(QPAnimation.hover) { isHovering = hovering }
            }
        } else {
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: QPLayout.buttonRadius, style: .continuous)
                        .fill(backgroundColor)

                    if progress > 0 {
                        Rectangle()
                            .fill(fillColor.opacity(0.24))
                            .frame(width: geo.size.width * min(1.0, max(0.0, progress)))
                    }

                    VStack {
                        Spacer()
                        if progress > 0 {
                            Rectangle()
                                .fill(fillColor)
                                .frame(width: geo.size.width * min(1.0, max(0.0, progress)), height: 3)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }

                    HStack(spacing: 7) {
                        Image(systemName: "lock.open")
                            .font(.system(size: fontSize, weight: .medium))
                        Text(isHolding ? L10n.holdingUnlockBtn : L10n.holdUnlockBtn)
                            .font(.system(size: fontSize, weight: .semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                    }
                    .foregroundColor(progress > 0.55 ? fillColor : foregroundColor)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .clipShape(RoundedRectangle(cornerRadius: QPLayout.buttonRadius, style: .continuous))
                .background(NonDraggableMouseZone())
                .overlay(
                    RoundedRectangle(cornerRadius: QPLayout.buttonRadius, style: .continuous)
                        .stroke(isHolding ? fillColor : (isHovering ? fillColor.opacity(0.6) : borderColor), lineWidth: isHolding ? 1.5 : 1)
                )
                .contentShape(RoundedRectangle(cornerRadius: QPLayout.buttonRadius, style: .continuous))
                .scaleEffect(isHolding && !QPAnimation.reduceMotion ? 0.99 : 1.0)
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            let inside = geo.frame(in: .local).insetBy(dx: -8, dy: -8).contains(value.location)
                            if inside {
                                if !isHolding && !didTriggerThisPress {
                                    beginHold()
                                }
                            } else {
                                cancelHold()
                            }
                        }
                        .onEnded { _ in
                            cancelHold()
                            didTriggerThisPress = false
                        }
                )
            }
            .frame(height: height)
            .onHover { hovering in
                isHovering = hovering
                if !hovering { cancelHold() }
            }
            .onDisappear { cancelHold() }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(L10n.holdUnlockBtn)
            .accessibilityHint(L10n.a11yHoldUnlockHint)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { onUnlock() }
        }
    }

    private func beginHold() {
        cancelHold()
        isHolding = true
        didTriggerThisPress = false
        progress = 0
        let started = Date()
        holdTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 60.0, repeats: true) { timer in
            let elapsed = Date().timeIntervalSince(started)
            let p = CGFloat(min(1.0, elapsed / holdDuration))
            DispatchQueue.main.async {
                guard self.isHolding else {
                    timer.invalidate()
                    return
                }
                self.progress = p
                if p >= 1.0 {
                    timer.invalidate()
                    self.holdTimer = nil
                    self.isHolding = false
                    self.didTriggerThisPress = true
                    self.progress = 0
                    self.onUnlock()
                }
            }
        }
    }

    private func cancelHold() {
        holdTimer?.invalidate()
        holdTimer = nil
        isHolding = false
        progress = 0
    }
}

/// Anti-misclick End Focus control:
/// - Secondary narrow styling so users never confuse it with Primary "Pause"
/// - Holding 1.0s fills progress and ends directly; quick tap triggers explicit 2-step confirmation!
struct AntiMisclickEndButton: View {
    var height: CGFloat = QPLayout.buttonHeight
    let onQuickTapNeedsConfirm: () -> Void
    let onHoldConfirmedEnd: () -> Void

    @State private var isHovering: Bool = false
    @State private var isHolding: Bool = false
    @State private var progress: CGFloat = 0.0
    @State private var holdTimer: Timer? = nil
    @State private var pressStart: Date? = nil
    @State private var didCompleteHold: Bool = false

    private let holdDuration: TimeInterval = 1.0

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: QPLayout.buttonRadius, style: .continuous)
                    .fill(isHovering ? QPColor.bgSubtle : QPColor.bgCard)

                if progress > 0 {
                    Rectangle()
                        .fill(QPColor.danger.opacity(0.20))
                        .frame(width: geo.size.width * min(1.0, max(0.0, progress)))
                }

                VStack {
                    Spacer()
                    if progress > 0 {
                        Rectangle()
                            .fill(QPColor.danger)
                            .frame(width: geo.size.width * min(1.0, max(0.0, progress)), height: 3)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }

                HStack(spacing: 5) {
                    Image(systemName: "stop.fill")
                        .font(.system(size: 11.5, weight: .semibold))
                    Text(isHolding && progress > 0.15 ? L10n.holdingEndBtn : L10n.endFocusBtn)
                        .font(.system(size: 13, weight: .semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.84)
                }
                .foregroundColor(QPColor.danger)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .clipShape(RoundedRectangle(cornerRadius: QPLayout.buttonRadius, style: .continuous))
            .background(NonDraggableMouseZone())
            .overlay(
                RoundedRectangle(cornerRadius: QPLayout.buttonRadius, style: .continuous)
                    .stroke(isHolding ? QPColor.danger : QPColor.divider, lineWidth: isHolding ? 1.5 : 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: QPLayout.buttonRadius, style: .continuous))
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        let inside = geo.frame(in: .local).insetBy(dx: -8, dy: -8).contains(value.location)
                        if inside {
                            if !isHolding && !didCompleteHold {
                                beginHold()
                            }
                        } else {
                            cancelHold()
                        }
                    }
                    .onEnded { value in
                        let inside = geo.frame(in: .local).insetBy(dx: -8, dy: -8).contains(value.location)
                        let wasQuickTap = !didCompleteHold && inside && (pressStart.map { Date().timeIntervalSince($0) < 0.45 } ?? false)
                        cancelHold()
                        didCompleteHold = false
                        if wasQuickTap {
                            onQuickTapNeedsConfirm()
                        }
                    }
            )
        }
        .frame(height: height)
        .onHover { hovering in
            isHovering = hovering
            if !hovering { cancelHold() }
        }
        .onDisappear { cancelHold() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L10n.endFocusBtn)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { onQuickTapNeedsConfirm() }
    }

    private func beginHold() {
        cancelHold()
        isHolding = true
        didCompleteHold = false
        progress = 0
        let started = Date()
        pressStart = started
        holdTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 60.0, repeats: true) { timer in
            let elapsed = Date().timeIntervalSince(started)
            let p = CGFloat(min(1.0, elapsed / holdDuration))
            DispatchQueue.main.async {
                guard self.isHolding else {
                    timer.invalidate()
                    return
                }
                self.progress = p
                if p >= 1.0 {
                    timer.invalidate()
                    self.holdTimer = nil
                    self.isHolding = false
                    self.didCompleteHold = true
                    self.progress = 0
                    self.onHoldConfirmedEnd()
                }
            }
        }
    }

    private func cancelHold() {
        holdTimer?.invalidate()
        holdTimer = nil
        isHolding = false
        progress = 0
        pressStart = nil
    }
}
