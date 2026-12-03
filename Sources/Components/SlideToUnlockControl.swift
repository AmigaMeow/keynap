import SwiftUI
import AppKit

/* ══ Slide to unlock (Native SwiftUI port of Bencho's SlideToConfirm, MIT — bencho.dev/licence) ══
   A handle you push across a track. It follows the pointer
   exactly, and past the mark it takes over and finishes the
   journey itself.

   THE HANDLE BECOMES THE ANSWER. On commit it does not hand
   over to a tick somewhere else — it unfurls leftward and
   fills the track it was crossing, and the arrow it was
   carrying becomes a check. One object changing shape, which
   is the case a morph is actually for, and the reason this
   needs no second element to say "done".

   The right edge does not move while that happens: the width
   grows by exactly what the offset loses. So the handle
   arrives, plants itself, and opens out behind it. */

/// Exact real-time spring physics driver matching Bencho's Framer Motion `useMotionValue` + `useTransform` math:
/// - `x`: honest spring/drag position (can go slightly negative on under-damped return!)
/// - `seen`: clamped `0...travel` so the handle NEVER paints outside its groove
/// - `over`: `max(0, -x)` converts left-wall impact energy into area-preserving horizontal squash (max 8%)
/// - `anchor`: planted commit offset; `wide = grip + clamp(anchor - seen, 0, travel)` keeps right edge stationary BY ARITHMETIC
/// - `pulse`: independent 0.42s settle dip (`1 → 0.974 → 1`, peak late at 0.62, delayed 0.1s) on the whole track
@MainActor
private final class SlideToUnlockPhysics: ObservableObject {
    @Published var x: CGFloat = 0
    @Published var anchor: CGFloat = 0
    @Published var pulse: CGFloat = 1.0
    @Published var arrowShown: CGFloat = 1.0
    @Published var isDone: Bool = false
    @Published var isHeld: Bool = false

    private var vx: CGFloat = 0
    private var targetX: CGFloat = 0
    private var springActive: Bool = false
    private var springStiffness: CGFloat = 580
    private var springDamping: CGFloat = 45.7
    private var springMass: CGFloat = 0.9

    private var pulseElapsed: CGFloat = 0
    private var pulseActive: Bool = false
    private var arrowFadeElapsed: CGFloat = 0
    private var arrowFadeActive: Bool = false

    private var displayTimer: Timer?
    private var commitFireTask: Task<Void, Never>?
    private var lastFrameTime: CFTimeInterval = 0

    // Bencho defaults: speed = 50 -> stiff = 260 + 0.5 * 640 = 580; mass = 0.9
    private static let defaultStiff: CGFloat = 580.0
    private static let defaultMass: CGFloat = 0.9
    // Critical damping: c = 2 * sqrt(k * m) so commit NEVER overshoots out the left edge
    private static let criticalDamping: CGFloat = 2.0 * sqrt(defaultStiff * defaultMass)
    // Under-damped return: 0.62 of critical so arriving home carries wall-impact squash energy
    private static let returnDamping: CGFloat = criticalDamping * 0.62

    func beginDrag() {
        guard !isDone else { return }
        springActive = false
        vx = 0
        isHeld = true
    }

    func updateDrag(to nextX: CGFloat) {
        guard !isDone else { return }
        x = nextX
    }

    func releaseDrag(travel: CGFloat, onCommit: @escaping () -> Void) {
        isHeld = false
        guard !isDone else { return }
        // The end IS the commit (tiny 4pt tolerance against track wall so pointer rounding never denies a full slide)
        let commitMark = max(0, travel - 4)
        if x >= commitMark && travel > 0 {
            commit(travel: travel, onCommit: onCommit)
        } else {
            returnHome()
        }
    }

    /// Preview injection helper for deterministic screenshot capture (idle / mid-slide / committed).
    func applyPreview(x previewX: CGFloat, done previewDone: Bool, travel: CGFloat) {
        stopTimers()
        if previewDone {
            isDone = true
            isHeld = false
            x = 0
            anchor = travel
            arrowShown = 0
            pulse = 1.0
        } else {
            isDone = false
            isHeld = previewX > 0
            x = min(travel, max(0, previewX))
            anchor = 0
            arrowShown = 1.0
            pulse = 1.0
        }
    }

    private func returnHome() {
        if QPAnimation.reduceMotion {
            x = 0
            vx = 0
            springActive = false
            return
        }
        targetX = 0
        springStiffness = Self.defaultStiff
        springDamping = Self.returnDamping
        springMass = Self.defaultMass
        springActive = true
        ensureTimerRunning()
    }

    private func commit(travel: CGFloat, onCommit: @escaping () -> Void) {
        isDone = true
        HapticFeedback.performLockChange()

        if QPAnimation.reduceMotion {
            anchor = travel
            x = 0
            arrowShown = 0
            pulse = 1.0
            commitFireTask?.cancel()
            commitFireTask = Task { @MainActor in
                try? await Task.sleep(nanoseconds: 220_000_000)
                guard !Task.isCancelled else { return }
                onCommit()
            }
            return
        }

        // Plant the right edge at the committed offset; x -> 0 on critical spring unfurls leftward seamlessly
        anchor = min(travel, max(0, x))
        targetX = 0
        vx = 0
        springStiffness = Self.defaultStiff
        springDamping = Self.criticalDamping
        springMass = Self.defaultMass
        springActive = true

        arrowFadeElapsed = 0
        arrowFadeActive = true

        pulseElapsed = 0
        pulseActive = true

        ensureTimerRunning()

        // Let the user feel the full leftward morph + 0.974 settle landing before dismissing the lock session
        commitFireTask?.cancel()
        commitFireTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 440_000_000)
            guard !Task.isCancelled else { return }
            onCommit()
        }
    }

    private func ensureTimerRunning() {
        guard displayTimer == nil else { return }
        lastFrameTime = CACurrentMediaTime()
        displayTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 120.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.stepFrame()
            }
        }
    }

    private func stepFrame() {
        let now = CACurrentMediaTime()
        let dt = CGFloat(min(1.0 / 30.0, max(1.0 / 240.0, now - lastFrameTime)))
        lastFrameTime = now

        if springActive {
            // Sub-stepped semi-implicit Euler keeps high stiffness rock-solid at any frame rate
            let subSteps = 2
            let h = dt / CGFloat(subSteps)
            for _ in 0..<subSteps {
                let displacement = x - targetX
                let force = -springStiffness * displacement - springDamping * vx
                let acc = force / springMass
                vx += acc * h
                x += vx * h
            }
            if abs(x - targetX) < 0.08 && abs(vx) < 0.25 {
                x = targetX
                vx = 0
                springActive = false
            }
        }

        if arrowFadeActive {
            arrowFadeElapsed += dt
            let frac = min(1.0, arrowFadeElapsed / 0.16)
            arrowShown = 1.0 - frac
            if frac >= 1.0 {
                arrowShown = 0
                arrowFadeActive = false
            }
        }

        if pulseActive {
            pulseElapsed += dt
            // Delay 0.10s behind unfurl so the LANDING dips, duration 0.42s, peak 0.974 late at 0.62
            let delay: CGFloat = 0.10
            let duration: CGFloat = 0.42
            if pulseElapsed >= delay {
                let t = min(1.0, (pulseElapsed - delay) / duration)
                let dip: CGFloat = 0.026
                if t < 0.62 {
                    let u = t / 0.62
                    // Smooth ease-out into peak compression
                    let eased = 1.0 - pow(1.0 - u, 2.2)
                    pulse = 1.0 - dip * eased
                } else {
                    let u = (t - 0.62) / 0.38
                    // Smooth ease-out back to 1.0
                    let eased = 1.0 - pow(1.0 - u, 2.0)
                    pulse = (1.0 - dip) + dip * eased
                }
                if t >= 1.0 {
                    pulse = 1.0
                    pulseActive = false
                }
            }
        }

        if !springActive && !arrowFadeActive && !pulseActive {
            displayTimer?.invalidate()
            displayTimer = nil
        }
    }

    func stopTimers() {
        displayTimer?.invalidate()
        displayTimer = nil
        commitFireTask?.cancel()
        commitFireTask = nil
        springActive = false
        pulseActive = false
        arrowFadeActive = false
    }

    deinit {
        displayTimer?.invalidate()
        commitFireTask?.cancel()
    }
}

/// Native macOS SwiftUI Slide-to-Unlock control built directly on Bencho's `SlideToConfirm` geometry & physics:
/// - Concentric track & handle radii (`gripR = corner - pad`)
/// - Solid-ink covered ground (`wash`) above the centered label so the advancing rounded cap cleanly WIPES the text
/// - Hover swell `SWELL = 1.03` (tiny 3% budget inside 4pt inset)
/// - Under-damped return spring converting left-wall overshoot into area-preserving horizontal squash (max 8%)
/// - Critically-damped leftward unfurl on commit with stationary right edge + "✓ 已解锁" + track settle dip (`0.974`)
/// - Wrapped in `NonDraggableMouseZone` so dragging NEVER moves the floating NSPanel
struct SlideToUnlockControl: View {
    var promptText: String = L10n.slideToUnlockPrompt
    var confirmedText: String = L10n.slideUnlockedConfirm
    var height: CGFloat = 50
    var trackColor: Color = QPColor.bgCard
    var trackBorderColor: Color = QPColor.divider
    var inkColor: Color = QPColor.accentClean
    var onInkColor: Color = QPColor.cleanOnPrimary
    var labelColor: Color = QPColor.textSecondary
    var previewFraction: CGFloat? = nil
    var previewDone: Bool = false
    let onUnlock: () -> Void

    @StateObject private var physics = SlideToUnlockPhysics()
    @State private var isHoveringGrip: Bool = false
    @State private var grabOffset: CGFloat? = nil

    private let pad: CGFloat = 4
    // Tiny 3% hover swell inside the 4pt inset budget
    private let swell: CGFloat = 1.03

    var body: some View {
        GeometryReader { geo in
            let span = max(180, geo.size.width)
            let grip = max(28, height - pad * 2)
            let travel = max(1, span - pad * 2 - grip)
            let corner = height / 2
            let gripR = max(0, corner - pad)

            // Both readings clamp so the handle NEVER paints outside its groove
            let seen = min(travel, max(0, physics.x))
            // Stationary right edge BY ARITHMETIC: pad + seen + wide == pad + grip + anchor
            let wide = grip + min(travel, max(0, physics.anchor - seen))
            // Wall-impact overshoot becomes area-preserving horizontal squash (max 8%)
            let over = max(0, -physics.x)
            let squash = 1.0 - min(0.08, over / 110.0)
            let hoverScale: CGFloat = (isHoveringGrip && !physics.isHeld && !physics.isDone) ? swell : 1.0
            let sx = squash * hoverScale
            let sy = (1.0 / squash) * hoverScale

            let washWidth = seen + grip
            let labelOpacity = Double(max(0, min(1, 1.0 - seen / max(1, travel * 0.55))))
            let arrowFadeByTravel = max(0, min(1, 1.0 - (seen - travel * 0.55) / max(1, travel * 0.40)))
            let arrowOpacity = Double(physics.arrowShown * arrowFadeByTravel)

            ZStack(alignment: .leading) {
                // Track slab (the ground)
                RoundedRectangle(cornerRadius: corner, style: .continuous)
                    .fill(trackColor)
                    .overlay(
                        RoundedRectangle(cornerRadius: corner, style: .continuous)
                            .stroke(trackBorderColor, lineWidth: 1)
                    )

                // Label centred in the pill (not pushed aside); covered cleanly by the advancing wash cap
                Text(promptText)
                    .font(.system(size: height >= 48 ? 13.5 : 12.5, weight: .medium))
                    .tracking(-0.15)
                    .foregroundColor(labelColor)
                    .lineLimit(1)
                    .opacity(physics.isDone ? 0 : labelOpacity)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .allowsHitTesting(false)

                // Covered ground ("sld-wash"): SAME SOLID INK as handle, zIndex above label so it WIPES the text
                RoundedRectangle(cornerRadius: gripR, style: .continuous)
                    .fill(inkColor)
                    .frame(width: physics.isDone ? wide : washWidth, height: grip)
                    .offset(x: pad + (physics.isDone ? seen : 0))
                    .allowsHitTesting(false)

                // The Handle ("sld-grip"): on commit unfurls leftward into the confirmation pill itself!
                ZStack {
                    RoundedRectangle(cornerRadius: gripR, style: .continuous)
                        .fill(inkColor)

                    // Arrow fades on travel & commit
                    Image(systemName: "arrow.right")
                        .font(.system(size: height >= 48 ? 16 : 14, weight: .semibold))
                        .foregroundColor(onInkColor)
                        .opacity(arrowOpacity)

                    // Confirmation arrives INSIDE the morphing handle once there is room for it
                    HStack(spacing: 6) {
                        Image(systemName: "checkmark")
                            .font(.system(size: height >= 48 ? 15 : 13.5, weight: .bold))
                        Text(confirmedText)
                            .font(.system(size: height >= 48 ? 13.5 : 12.5, weight: .semibold))
                            .tracking(-0.15)
                            .lineLimit(1)
                    }
                    .foregroundColor(onInkColor)
                    .opacity(physics.isDone ? 1 : 0)
                    .scaleEffect(physics.isDone ? 1 : 0.72)
                    .animation(
                        QPAnimation.reduceMotion
                            ? .easeOut(duration: 0.16)
                            : .timingCurve(0.33, 0.55, 0.2, 1.0, duration: 0.16),
                        value: physics.isDone
                    )
                }
                .frame(width: wide, height: grip)
                // Origin at LEFT edge (0%, 50%) so wall-impact squash compresses into the left wall it hit!
                .scaleEffect(x: sx, y: sy, anchor: .leading)
                .offset(x: pad + seen)
                .animation(QPAnimation.hover, value: isHoveringGrip)
                .onHover { hovering in
                    isHoveringGrip = hovering
                }
            }
            .scaleEffect(physics.pulse)
            .background(NonDraggableMouseZone())
            .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
            .gesture(
                DragGesture(minimumDistance: 0, coordinateSpace: .local)
                    .onChanged { value in
                        guard !physics.isDone else { return }
                        if !physics.isHeld {
                            // Bencho rule: take grab offset on the first move so pressing away from the
                            // handle NEVER teleports the handle; every move after it is a 1:1 delta.
                            physics.beginDrag()
                            grabOffset = value.location.x - physics.x
                        }
                        guard let offset = grabOffset else { return }
                        let next = min(travel, max(0, value.location.x - offset))
                        physics.updateDrag(to: next)
                    }
                    .onEnded { _ in
                        grabOffset = nil
                        physics.releaseDrag(travel: travel, onCommit: onUnlock)
                    }
            )
            .onAppear {
                if previewDone {
                    physics.applyPreview(x: 0, done: true, travel: travel)
                } else if let frac = previewFraction {
                    physics.applyPreview(x: travel * frac, done: false, travel: travel)
                }
            }
            .onDisappear {
                physics.stopTimers()
            }
        }
        .frame(height: height)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(physics.isDone ? confirmedText : promptText)
        .accessibilityHint(L10n.a11ySlideUnlockHint)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { onUnlock() }
    }
}
