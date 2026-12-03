import SwiftUI
import AppKit

/// Expressive brand states for Keynap's smiling keycap mascot:
/// - `.idle`: Friendly awake keycap
/// - `.focusing`: Wide-eyed attentive keycap with emerald focus halo
/// - `.resting`: Sleeping keycap with closed eyes & floating "zZ"
/// - `.cleaning`: Gleaming keycap with tiny sparkle/brush badge
enum KeynapMascotMood: Equatable {
    case idle
    case focusing
    case resting
    case cleaning
}

/// Keynap Brand Mascot rendering the pearl-white Keybot-on-graphite squircle icon with live mood variants.
struct BrandMarkView: View {
    var size: CGFloat = 32
    var mood: KeynapMascotMood = .idle

    private static let cachedMarkImage: NSImage? = {
        if let url = Bundle.main.url(forResource: "KeynapMark", withExtension: "png"),
           let img = NSImage(contentsOf: url) {
            return img
        }
        return nil
    }()

    var body: some View {
        ZStack(alignment: .topTrailing) {
            baseSquircle

            // Expressive live mood overlay / badge (vector crisp at any Retina scale)
            switch mood {
            case .idle:
                EmptyView()

            case .focusing:
                Circle()
                    .fill(QPColor.accentFocus)
                    .frame(width: size * 0.28, height: size * 0.28)
                    .overlay(
                        Circle().stroke(QPColor.bgPanel, lineWidth: 1.4)
                    )
                    .offset(x: 2, y: -2)

            case .resting:
                ZStack {
                    RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
                        .fill(Color(red: 0.14, green: 0.16, blue: 0.20))
                        .overlay(
                            RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
                                .stroke(QPColor.accentBreak.opacity(0.65), lineWidth: 1.1)
                        )
                    // Pearl keycap sleeping face (closed curved eyes)
                    VStack(spacing: size * 0.06) {
                        HStack(spacing: size * 0.14) {
                            SleepingEyeShape()
                                .stroke(Color(red: 0.12, green: 0.14, blue: 0.18), style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
                                .frame(width: size * 0.17, height: size * 0.09)
                            SleepingEyeShape()
                                .stroke(Color(red: 0.12, green: 0.14, blue: 0.18), style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
                                .frame(width: size * 0.17, height: size * 0.09)
                        }
                    }
                    .frame(width: size * 0.68, height: size * 0.58)
                    .background(
                        RoundedRectangle(cornerRadius: size * 0.16, style: .continuous)
                            .fill(Color(red: 0.94, green: 0.96, blue: 0.98))
                    )
                    .offset(y: size * 0.03)
                }
                .frame(width: size, height: size)
                .overlay(alignment: .topTrailing) {
                    Text("zZ")
                        .font(.system(size: max(8, size * 0.28), weight: .bold, design: .rounded))
                        .foregroundColor(QPColor.accentBreak)
                        .padding(.horizontal, 3)
                        .background(
                            Capsule().fill(QPColor.bgPanel.opacity(0.92))
                        )
                        .offset(x: 5, y: -4)
                }

            case .cleaning:
                ZStack {
                    Circle()
                        .fill(QPColor.accentClean)
                        .frame(width: size * 0.44, height: size * 0.44)
                        .overlay(Circle().stroke(QPColor.bgPanel, lineWidth: 1.3))
                    Image(systemName: "sparkles")
                        .font(.system(size: size * 0.24, weight: .bold))
                        .foregroundColor(Color.white)
                }
                .offset(x: 4, y: -3)
            }
        }
        .frame(width: size, height: size)
        .animation(QPAnimation.stateTransition, value: mood)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private var baseSquircle: some View {
        if let nsImg = Self.cachedMarkImage {
            Image(nsImage: nsImg)
                .resizable()
                .interpolation(.high)
                .aspectRatio(contentMode: .fit)
                .frame(width: size, height: size)
                .clipShape(RoundedRectangle(cornerRadius: size * 0.26, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
                        .stroke(
                            mood == .focusing ? QPColor.accentFocus.opacity(0.55) :
                                (mood == .cleaning ? QPColor.accentClean.opacity(0.55) : Color.clear),
                            lineWidth: 1.2
                        )
                )
                .shadow(color: Color.black.opacity(0.12), radius: 2, x: 0, y: 1)
        } else {
            ZStack {
                RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
                    .fill(QPColor.markFill)
                    .overlay(
                        RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
                            .stroke(QPColor.markBorder, lineWidth: 1)
                    )
                Image(systemName: "keyboard")
                    .font(.system(size: size * 0.45, weight: .regular))
                    .foregroundColor(QPColor.markGlyph)
            }
            .frame(width: size, height: size)
        }
    }
}

private struct SleepingEyeShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.minY))
        p.addQuadCurve(
            to: CGPoint(x: rect.maxX, y: rect.minY),
            control: CGPoint(x: rect.midX, y: rect.maxY)
        )
        return p
    }
}

/// Monochrome macOS menu bar template icon echoing Keynap's smiling pause-eyed keycap silhouette.
/// - Ready / Focusing: Clean outline trapezoidal keycap with friendly awake eyes & smile
/// - Resting (Break): Sleeping closed-eye keycap silhouette
/// - Active (Locked): Solid filled keycap silhouette with crisp knockout "||" pause eyes
enum KeynapMenuBarIcon {
    static func makeTemplateImage(isLocked: Bool, isResting: Bool = false) -> NSImage {
        let size = NSSize(width: 18, height: 18)
        let image = NSImage(size: size, flipped: false) { _ in
            NSColor.black.set()

            let cap = NSBezierPath()
            cap.move(to: NSPoint(x: 6.4, y: 15.2))
            cap.line(to: NSPoint(x: 11.6, y: 15.2))
            cap.curve(to: NSPoint(x: 14.3, y: 13.0), controlPoint1: NSPoint(x: 13.1, y: 15.2), controlPoint2: NSPoint(x: 14.0, y: 14.3))
            cap.line(to: NSPoint(x: 15.8, y: 5.5))
            cap.curve(to: NSPoint(x: 13.3, y: 2.6), controlPoint1: NSPoint(x: 16.2, y: 3.6), controlPoint2: NSPoint(x: 15.1, y: 2.6))
            cap.line(to: NSPoint(x: 4.7, y: 2.6))
            cap.curve(to: NSPoint(x: 2.2, y: 5.5), controlPoint1: NSPoint(x: 2.9, y: 2.6), controlPoint2: NSPoint(x: 1.8, y: 3.6))
            cap.line(to: NSPoint(x: 3.7, y: 13.0))
            cap.curve(to: NSPoint(x: 6.4, y: 15.2), controlPoint1: NSPoint(x: 4.0, y: 14.3), controlPoint2: NSPoint(x: 4.9, y: 15.2))
            cap.close()

            if isLocked {
                cap.fill()
                if let ctx = NSGraphicsContext.current?.cgContext {
                    ctx.saveGState()
                    ctx.setBlendMode(.clear)
                    if isResting {
                        // Knockout sleeping curves inside solid keycap
                        let left = NSBezierPath()
                        left.move(to: NSPoint(x: 5.6, y: 9.6))
                        left.curve(to: NSPoint(x: 8.3, y: 9.6), controlPoint1: NSPoint(x: 6.4, y: 8.1), controlPoint2: NSPoint(x: 7.5, y: 8.1))
                        left.lineWidth = 1.5
                        left.lineCapStyle = .round
                        left.stroke()

                        let right = NSBezierPath()
                        right.move(to: NSPoint(x: 9.7, y: 9.6))
                        right.curve(to: NSPoint(x: 12.4, y: 9.6), controlPoint1: NSPoint(x: 10.5, y: 8.1), controlPoint2: NSPoint(x: 11.6, y: 8.1))
                        right.lineWidth = 1.5
                        right.lineCapStyle = .round
                        right.stroke()
                    } else {
                        let leftEye = NSBezierPath(roundedRect: NSRect(x: 6.1, y: 6.6, width: 2.1, height: 5.3), xRadius: 1.05, yRadius: 1.05)
                        let rightEye = NSBezierPath(roundedRect: NSRect(x: 9.8, y: 6.6, width: 2.1, height: 5.3), xRadius: 1.05, yRadius: 1.05)
                        leftEye.fill()
                        rightEye.fill()
                    }
                    ctx.restoreGState()
                }
            } else {
                cap.lineWidth = 1.45
                cap.lineJoinStyle = .round
                cap.stroke()

                if isResting {
                    let left = NSBezierPath()
                    left.move(to: NSPoint(x: 5.8, y: 9.5))
                    left.curve(to: NSPoint(x: 8.2, y: 9.5), controlPoint1: NSPoint(x: 6.5, y: 8.2), controlPoint2: NSPoint(x: 7.5, y: 8.2))
                    left.lineWidth = 1.35
                    left.lineCapStyle = .round
                    left.stroke()

                    let right = NSBezierPath()
                    right.move(to: NSPoint(x: 9.8, y: 9.5))
                    right.curve(to: NSPoint(x: 12.2, y: 9.5), controlPoint1: NSPoint(x: 10.5, y: 8.2), controlPoint2: NSPoint(x: 11.5, y: 8.2))
                    right.lineWidth = 1.35
                    right.lineCapStyle = .round
                    right.stroke()
                } else {
                    let leftEye = NSBezierPath(roundedRect: NSRect(x: 6.4, y: 7.5, width: 1.8, height: 4.2), xRadius: 0.9, yRadius: 0.9)
                    let rightEye = NSBezierPath(roundedRect: NSRect(x: 9.8, y: 7.5, width: 1.8, height: 4.2), xRadius: 0.9, yRadius: 0.9)
                    leftEye.fill()
                    rightEye.fill()

                    let smile = NSBezierPath()
                    smile.move(to: NSPoint(x: 7.7, y: 5.8))
                    smile.curve(to: NSPoint(x: 10.3, y: 5.8), controlPoint1: NSPoint(x: 8.4, y: 4.7), controlPoint2: NSPoint(x: 9.6, y: 4.7))
                    smile.lineWidth = 1.25
                    smile.lineCapStyle = .round
                    smile.stroke()
                }
            }
            return true
        }
        image.isTemplate = true
        return image
    }
}
