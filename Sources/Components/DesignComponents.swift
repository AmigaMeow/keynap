import SwiftUI
import AppKit

// MARK: - Tactile Hardware Ribbed Chassis Backdrop (Braun / Precision Instrument Aesthetic)

/// Draws ultra-fine 4pt-spaced vertical hairline ribs across the recessed chassis background,
/// giving Light mode a warm ceramic texture and Dark mode an anodized CNC aluminum finish.
struct HardwareRibbedTexture: View {
    @Environment(\.colorScheme) private var colorScheme
    var spacing: CGFloat = 4.5

    var body: some View {
        let stripeColor = (colorScheme == .dark)
            ? Color.white.opacity(0.028)
            : Color.black.opacity(0.025)
        Canvas { context, size in
            guard size.width > 0, size.height > 0 else { return }
            var path = Path()
            var x: CGFloat = 2
            while x < size.width {
                path.move(to: CGPoint(x: x, y: 0))
                path.addLine(to: CGPoint(x: x, y: size.height))
                x += spacing
            }
            context.stroke(path, with: .color(stripeColor), lineWidth: 0.75)
        }
        .allowsHitTesting(false)
    }
}

/// Reusable tactile hardware backdrop (warm ceramic alabaster in Light / matte anodized carbon in Dark).
struct KeynapPanelBackdrop: View {
    var cornerRadius: CGFloat = 0
    var showRibbing: Bool = true

    var body: some View {
        ZStack {
            QPColor.bgPanel
            if showRibbing {
                HardwareRibbedTexture()
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }
}

// MARK: - Hardware Section Header (Placed Directly on Ribbed Chassis)

struct HardwareSectionHeader: View {
    let title: String
    var trailing: String? = nil
    var trailingColor: Color = QPColor.textMuted

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(title)
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundColor(QPColor.textSecondary)
                .lineLimit(1)
            Spacer(minLength: 6)
            if let trailing, !trailing.isEmpty {
                Text(trailing)
                    .font(.system(size: 11, weight: .medium).monospacedDigit())
                    .foregroundColor(trailingColor)
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, 3)
        .padding(.bottom, -4)
    }
}

// MARK: - Hardware Keycap Badge (⌥⌘P / Esc / Fn)

struct HardwareKeycapBadge: View {
    let text: String
    var fontSize: CGFloat = 10.5

    var body: some View {
        Text(text)
            .font(.system(size: fontSize, weight: .semibold, design: .rounded).monospacedDigit())
            .foregroundColor(QPColor.textSecondary)
            .padding(.horizontal, 6.5)
            .padding(.vertical, 2.5)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(QPColor.keycapBg)
                    .shadow(color: QPColor.cardShadow, radius: 0.5, x: 0, y: 0.8)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .stroke(QPColor.keycapBorder, lineWidth: 0.85)
            )
    }
}

/// Interactive machined keycap shortcut recorder:
/// - Click to record a custom shortcut; press Esc to cancel.
/// - Automatically validates against `CustomShortcut.validate` so common system/app hotkeys are never overwritten.
struct ShortcutRecorderKeycap: View {
    @Binding var shortcut: CustomShortcut
    var accentColor: Color = QPColor.accentClean
    var onRecordingStateChanged: ((Bool) -> Void)? = nil
    var onShortcutCommitted: ((CustomShortcut) -> Void)? = nil
    var onValidationError: ((String?) -> Void)? = nil

    @State private var isRecording: Bool = false
    @State private var keyMonitor: Any? = nil

    var body: some View {
        HStack(spacing: 4) {
            Button(action: {
                if isRecording {
                    stopRecording()
                } else {
                    startRecording()
                }
            }) {
                HStack(spacing: 4) {
                    if isRecording {
                        HardwareLEDDot(color: accentColor, size: 5, glowing: true)
                    }
                    Text(isRecording ? L10n.shortcutRecordPrompt : shortcut.displayString)
                        .font(.system(size: 10.5, weight: .semibold, design: .rounded).monospacedDigit())
                        .foregroundColor(isRecording ? accentColor : QPColor.textPrimary)
                        .lineLimit(1)
                }
                .padding(.horizontal, 7.5)
                .padding(.vertical, 3)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(isRecording ? QPColor.cleanSurface : QPColor.keycapBg)
                        .shadow(color: QPColor.cardShadow, radius: 0.5, x: 0, y: 0.8)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .stroke(isRecording ? accentColor : QPColor.keycapBorder, lineWidth: isRecording ? 1.25 : 0.85)
                )
            }
            .buttonStyle(.plain)
            .help(L10n.shortcutClickToRecordHint)

            if shortcut != .defaultClean && !isRecording {
                Button(action: {
                    shortcut = .defaultClean
                    onValidationError?(nil)
                    onShortcutCommitted?(.defaultClean)
                }) {
                    Image(systemName: "arrow.counterclockwise")
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundColor(QPColor.textMuted)
                        .frame(width: 18, height: 18)
                }
                .buttonStyle(.plain)
                .help(L10n.resetDefaultsBtn)
            }
        }
        .onDisappear {
            stopRecording()
        }
    }

    private func startRecording() {
        stopRecording()
        isRecording = true
        onValidationError?(nil)
        onRecordingStateChanged?(true)

        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            let kc = UInt32(event.keyCode)
            // Esc cancels recording cleanly
            if kc == 53 {
                stopRecording()
                return nil
            }
            let carbonMods = CustomShortcut.carbonModifiers(from: event.modifierFlags)
            let candidate = CustomShortcut(keyCode: kc, carbonModifiers: carbonMods)
            switch CustomShortcut.validate(candidate) {
            case .valid:
                shortcut = candidate
                onValidationError?(nil)
                HapticFeedback.performLockChange()
                stopRecording()
                onShortcutCommitted?(candidate)
            case .needsSafeModifiers:
                onValidationError?(L10n.shortcutNeedsSafeModifiers)
            case .reservedCommonShortcut:
                onValidationError?(L10n.shortcutReservedCommon)
            case .conflictsWithKeynap:
                onValidationError?(L10n.shortcutConflictsKeynap)
            }
            return nil
        }
    }

    private func stopRecording() {
        if let monitor = keyMonitor {
            NSEvent.removeMonitor(monitor)
            keyMonitor = nil
        }
        if isRecording {
            isRecording = false
            onRecordingStateChanged?(false)
        }
    }
}

// MARK: - Elevated Hardware Module Card Container

struct InsetGroupedCard<Content: View>: View {
    var horizontalPadding: CGFloat = 14
    var verticalPadding: CGFloat = 12
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            content()
        }
        .padding(.horizontal, horizontalPadding)
        .padding(.vertical, verticalPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: QPLayout.cardRadius, style: .continuous)
                .fill(QPColor.bgCard)
                .shadow(color: QPColor.cardShadow, radius: 2.5, x: 0, y: 1)
        )
        .overlay(
            RoundedRectangle(cornerRadius: QPLayout.cardRadius, style: .continuous)
                .stroke(QPColor.cardBorder, lineWidth: 0.85)
        )
    }
}

/// Hardware module card with an integrated recessed telemetry footer strip (e.g. `● 键盘已锁   已拦截 5 次`).
struct HardwareTelemetryCard<Content: View, Footer: View>: View {
    var horizontalPadding: CGFloat = 14
    var verticalPadding: CGFloat = 12
    @ViewBuilder let content: () -> Content
    @ViewBuilder let footer: () -> Footer

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                content()
            }
            .padding(.horizontal, horizontalPadding)
            .padding(.vertical, verticalPadding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(QPColor.bgCard)

            Rectangle()
                .fill(QPColor.divider)
                .frame(height: 0.75)

            footer()
                .padding(.horizontal, horizontalPadding)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(QPColor.cardFooterBg)
        }
        .clipShape(RoundedRectangle(cornerRadius: QPLayout.cardRadius, style: .continuous))
        .shadow(color: QPColor.cardShadow, radius: 2.5, x: 0, y: 1)
        .overlay(
            RoundedRectangle(cornerRadius: QPLayout.cardRadius, style: .continuous)
                .stroke(QPColor.cardBorder, lineWidth: 0.85)
        )
    }
}

struct InsetGroupedDivider: View {
    var verticalPadding: CGFloat = 10

    var body: some View {
        Rectangle()
            .fill(QPColor.divider)
            .frame(height: 0.75)
            .padding(.vertical, verticalPadding)
    }
}

// MARK: - Micro LED Status Dot & Header Chrome

struct HardwareLEDDot: View {
    let color: Color
    var size: CGFloat = 6
    var glowing: Bool = true

    var body: some View {
        ZStack {
            if glowing {
                Circle()
                    .fill(color.opacity(0.32))
                    .frame(width: size + 4, height: size + 4)
                    .blur(radius: 1.5)
            }
            Circle()
                .fill(color)
                .frame(width: size, height: size)
        }
        .frame(width: size + 2, height: size + 2)
    }
}

struct StatusPillBadge: View {
    let text: String
    let color: Color
    var surface: Color? = nil

    var body: some View {
        HStack(spacing: 5) {
            HardwareLEDDot(color: color, size: 5.5, glowing: true)
            Text(text)
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(color)
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3.5)
        .background(
            Capsule(style: .continuous)
                .fill(surface ?? color.opacity(0.12))
        )
    }
}

/// Edge-to-edge solid hardware top chrome bar:
/// Left: Keynap keycap mascot + 2-line compact Title & live LED status readout (`● 已就绪 · 仅键盘`)
/// Right: Crisp tactile Settings gear button with LED update dot
struct MainPanelHeaderView: View {
    let statusPillText: String?
    let statusPillColor: Color
    let statusPillSurface: Color?
    let showSettingsButton: Bool
    var subtitleDetail: String? = nil
    var mascotMood: KeynapMascotMood = .idle
    var hasUpdateBadge: Bool = false
    var isEdgeToEdgeChrome: Bool = true
    var onOpenSettings: (() -> Void)? = nil

    @State private var hoverSettings: Bool = false

    private var ledColor: Color {
        if statusPillText == L10n.readyPill {
            return QPColor.ledOnline
        }
        return statusPillColor
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 9) {
                BrandMarkView(size: 30, mood: mascotMood)

                VStack(alignment: .leading, spacing: 1.5) {
                    Text(L10n.appTitle)
                        .font(.system(size: 14.5, weight: .semibold))
                        .foregroundColor(QPColor.textPrimary)
                        .tracking(-0.2)
                        .lineLimit(1)

                    HStack(spacing: 4.5) {
                        HardwareLEDDot(color: ledColor, size: 5.5, glowing: statusPillText != nil)

                        if let status = statusPillText {
                            Text(status)
                                .font(.system(size: 11, weight: .medium))
                                .foregroundColor(status == L10n.readyPill ? QPColor.textSecondary : statusPillColor)
                                .lineLimit(1)
                        }

                        if let detail = subtitleDetail, !detail.isEmpty {
                            Text("·")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundColor(QPColor.textMuted.opacity(0.7))
                            Text(detail)
                                .font(.system(size: 11, weight: .medium).monospacedDigit())
                                .foregroundColor(QPColor.textMuted)
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                        }
                    }
                }

                Spacer(minLength: 4)

                if showSettingsButton {
                    Button(action: { onOpenSettings?() }) {
                        ZStack(alignment: .topTrailing) {
                            Image(systemName: "gearshape")
                                .font(.system(size: 13.5, weight: .medium))
                                .foregroundColor(hoverSettings ? QPColor.textPrimary : QPColor.textSecondary)
                                .frame(width: 28, height: 28)
                                .background(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .fill(hoverSettings ? QPColor.bgSubtle : QPColor.keycapBg.opacity(0.85))
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .stroke(QPColor.keycapBorder, lineWidth: 0.8)
                                )

                            if hasUpdateBadge {
                                Circle()
                                    .fill(QPColor.brandPrimary)
                                    .frame(width: 7, height: 7)
                                    .overlay(Circle().stroke(QPColor.bgChrome, lineWidth: 1.3))
                                    .offset(x: -2.5, y: 2.5)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    .onHover { hoverSettings = $0 }
                    .accessibilityLabel(L10n.settingsTitle)
                }
            }
            .padding(.horizontal, isEdgeToEdgeChrome ? QPLayout.outerPadding : 0)
            .padding(.vertical, isEdgeToEdgeChrome ? 10 : 0)
            .background(isEdgeToEdgeChrome ? QPColor.bgChrome : Color.clear)

            if isEdgeToEdgeChrome {
                Rectangle()
                    .fill(QPColor.divider)
                    .frame(height: 0.75)
            }
        }
    }
}

/// Edge-to-edge solid hardware subpage header bar (Settings / Safety & Help).
struct SubPageHeaderView: View {
    let title: String
    var trailingText: String? = nil
    var isEdgeToEdgeChrome: Bool = true
    let onBack: () -> Void

    @State private var hoverBack: Bool = false

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Button(action: onBack) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundColor(hoverBack ? QPColor.textPrimary : QPColor.textSecondary)
                        .frame(width: 28, height: 28)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(hoverBack ? QPColor.bgSubtle : QPColor.keycapBg)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .stroke(QPColor.keycapBorder, lineWidth: 0.8)
                        )
                }
                .buttonStyle(.plain)
                .onHover { hoverBack = $0 }
                .accessibilityLabel(L10n.back)

                Text(title)
                    .font(.system(size: 14.5, weight: .semibold))
                    .foregroundColor(QPColor.textPrimary)
                    .tracking(-0.2)
                    .lineLimit(1)

                Spacer()

                if let trailingText {
                    Text(trailingText)
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .foregroundColor(QPColor.textMuted)
                }
            }
            .padding(.horizontal, isEdgeToEdgeChrome ? QPLayout.outerPadding : 0)
            .padding(.vertical, isEdgeToEdgeChrome ? 10 : 0)
            .background(isEdgeToEdgeChrome ? QPColor.bgChrome : Color.clear)

            if isEdgeToEdgeChrome {
                Rectangle()
                    .fill(QPColor.divider)
                    .frame(height: 0.75)
            }
        }
    }
}

/// Edge-to-edge solid hardware bottom utility bar (inspired by SiriRemoteControl footer chrome).
struct HardwareFooterBar<Leading: View>: View {
    var versionText: String = "v\((Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "2.3.0")"
    var onOpenHelp: (() -> Void)? = nil
    @ViewBuilder let leading: () -> Leading

    @State private var hoverHelp: Bool = false

    var body: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(QPColor.divider)
                .frame(height: 0.75)

            HStack(spacing: 8) {
                leading()

                Spacer(minLength: 6)

                Text(versionText)
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundColor(QPColor.textMuted)

                if let onOpenHelp {
                    Button(action: onOpenHelp) {
                        Image(systemName: "ellipsis")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(hoverHelp ? QPColor.textPrimary : QPColor.textSecondary)
                            .frame(width: 24, height: 22)
                            .background(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .fill(hoverHelp ? QPColor.bgSubtle : QPColor.keycapBg)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .stroke(QPColor.keycapBorder, lineWidth: 0.8)
                            )
                    }
                    .buttonStyle(.plain)
                    .onHover { hoverHelp = $0 }
                    .help(L10n.safetyAndHelp)
                    .accessibilityLabel(L10n.safetyAndHelp)
                }
            }
            .padding(.horizontal, QPLayout.outerPadding)
            .padding(.vertical, 8.5)
            .background(QPColor.bgChrome)
        }
    }
}

// MARK: - Segmented Tab Control (清洁 | 专注) — Recessed Hardware Well

enum MainTab: String, CaseIterable, Identifiable {
    case clean
    case focus

    var id: String { rawValue }

    var label: String {
        switch self {
        case .clean: return L10n.tabClean
        case .focus: return L10n.tabFocus
        }
    }

    var systemImage: String {
        switch self {
        case .clean: return "keyboard"
        case .focus: return "timer"
        }
    }
}

struct MainTabSegmentBar: View {
    @Binding var selection: MainTab
    var focusActiveTint: Color? = nil

    @Namespace private var tabPillNamespace

    var body: some View {
        HStack(spacing: 3) {
            ForEach(MainTab.allCases) { tab in
                let isSelected = (selection == tab)
                let activeAccent: Color = (tab == .focus) ? (focusActiveTint ?? QPColor.accentFocus) : QPColor.accentClean

                Button(action: {
                    guard selection != tab else { return }
                    withAnimation(QPAnimation.reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.88)) {
                        selection = tab
                    }
                }) {
                    HStack(spacing: 5) {
                        if isSelected {
                            HardwareLEDDot(color: activeAccent, size: 5, glowing: true)
                                .transition(.scale(scale: 0.5).combined(with: .opacity))
                        } else {
                            Image(systemName: tab.systemImage)
                                .font(.system(size: 11.5, weight: .medium))
                                .transition(.opacity)
                        }
                        Text(tab.label)
                            .font(.system(size: 12.5, weight: isSelected ? .semibold : .medium))
                            .lineLimit(1)
                    }
                    .foregroundColor(isSelected ? QPColor.textPrimary : QPColor.textSecondary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 29)
                    .background(
                        ZStack {
                            if isSelected {
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(QPColor.tabSelectedBg)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                                            .stroke(QPColor.tabSelectedBorder, lineWidth: 0.8)
                                    )
                                    .shadow(color: QPColor.cardShadow, radius: 1.5, x: 0, y: 1)
                                    .matchedGeometryEffect(id: "keynapActiveTabPill", in: tabPillNamespace)
                            }
                        }
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(tab.label)
                .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : [.isButton])
            }
        }
        .padding(3)
        .background(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(QPColor.bgSubtle)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .stroke(QPColor.divider, lineWidth: 0.75)
        )
    }
}

// MARK: - Hardware Miniature Display & Keyboard Glyphs (No Moon/Sun Icons!)

/// Clean hardware-industrial icon for the 4 Cleaning Modes:
/// - Keyboard: crisp keyboard symbol
/// - Black / White / Gray: miniature machined monitor screen filled with the actual screen color + bezel + tiny stand!
struct CleaningModeGlyph: View {
    let mode: CleaningMode
    let isSelected: Bool
    var accentColor: Color = QPColor.accentClean

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        switch mode {
        case .keyboard:
            Image(systemName: "keyboard")
                .font(.system(size: 14.5, weight: isSelected ? .semibold : .regular))
                .foregroundColor(isSelected ? accentColor : QPColor.textSecondary)
                .frame(height: 17)
        case .black, .white, .gray:
            MiniDisplaySwatch(
                fill: screenFill,
                bezel: isSelected ? accentColor : bezelStroke,
                standColor: isSelected ? accentColor : QPColor.textMuted.opacity(0.75)
            )
            .frame(height: 17)
        }
    }

    private var screenFill: Color {
        switch mode {
        case .black: return Color(red: 0.08, green: 0.09, blue: 0.11)
        case .white: return Color.white
        case .gray: return Color(red: 0.56, green: 0.59, blue: 0.63)
        case .keyboard: return .clear
        }
    }

    private var bezelStroke: Color {
        switch mode {
        case .black:
            return colorScheme == .dark ? Color.white.opacity(0.32) : Color.black.opacity(0.28)
        case .white:
            return colorScheme == .dark ? Color.white.opacity(0.38) : Color.black.opacity(0.26)
        case .gray:
            return colorScheme == .dark ? Color.white.opacity(0.28) : Color.black.opacity(0.22)
        case .keyboard:
            return .clear
        }
    }
}

/// Miniature tactile display icon (18x12pt bezel + subtle 6pt stand) for Black/White/Gray screen overlays.
struct MiniDisplaySwatch: View {
    let fill: Color
    let bezel: Color
    let standColor: Color

    var body: some View {
        VStack(spacing: 1.5) {
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .fill(fill)
                .frame(width: 19, height: 12.5)
                .overlay(
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .stroke(bezel, lineWidth: 1.15)
                )
            Capsule(style: .continuous)
                .fill(standColor)
                .frame(width: 7, height: 1.5)
        }
    }
}

/// Option tile accepting any custom icon view (used for miniature hardware screen swatches in Clean & Focus).
struct CustomGlyphOptionTile<Glyph: View>: View {
    let title: String
    let isSelected: Bool
    var accentColor: Color = QPColor.brandPrimary
    var accentSurface: Color = QPColor.brandSurface
    var isDisabled: Bool = false
    var height: CGFloat = QPLayout.modeHeight
    @ViewBuilder let glyph: () -> Glyph
    let action: () -> Void

    @State private var isHovering: Bool = false

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                glyph()
                Text(title)
                    .font(.system(size: 11.5, weight: isSelected ? .semibold : .medium))
                    .foregroundColor(isSelected ? accentColor : QPColor.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.82)
            }
            .padding(.horizontal, 4)
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .background(
                RoundedRectangle(cornerRadius: QPLayout.controlRadius, style: .continuous)
                    .fill(isSelected ? accentSurface : QPColor.keycapBg)
                    .shadow(color: isSelected ? Color.clear : QPColor.cardShadow, radius: 0.8, x: 0, y: 0.8)
            )
            .overlay(
                RoundedRectangle(cornerRadius: QPLayout.controlRadius, style: .continuous)
                    .stroke(
                        isSelected ? accentColor : (isHovering && !isDisabled ? accentColor.opacity(0.45) : QPColor.keycapBorder),
                        lineWidth: isSelected ? 1.35 : 0.85
                    )
            )
            .contentShape(RoundedRectangle(cornerRadius: QPLayout.controlRadius, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(isDisabled)
        .onHover { isHovering = $0 }
        .accessibilityLabel(title)
        .accessibilityValue(isSelected ? L10n.a11ySelected : "")
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : [.isButton])
    }
}

// MARK: - Tactile Keycap Selection Controls (Machined Bevel + Accent LED/Rim)

struct SelectableOptionTile: View {
    let title: String
    let systemImage: String
    let isSelected: Bool
    var accentColor: Color = QPColor.brandPrimary
    var accentSurface: Color = QPColor.brandSurface
    var isDisabled: Bool = false
    var height: CGFloat = QPLayout.modeHeight
    let action: () -> Void

    @State private var isHovering: Bool = false

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: systemImage)
                    .font(.system(size: 14.5, weight: isSelected ? .semibold : .regular))
                    .foregroundColor(isSelected ? accentColor : QPColor.textSecondary)
                Text(title)
                    .font(.system(size: 11.5, weight: isSelected ? .semibold : .medium))
                    .foregroundColor(isSelected ? accentColor : QPColor.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.82)
            }
            .padding(.horizontal, 4)
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .background(
                RoundedRectangle(cornerRadius: QPLayout.controlRadius, style: .continuous)
                    .fill(isSelected ? accentSurface : QPColor.keycapBg)
                    .shadow(color: isSelected ? Color.clear : QPColor.cardShadow, radius: 0.8, x: 0, y: 0.8)
            )
            .overlay(
                RoundedRectangle(cornerRadius: QPLayout.controlRadius, style: .continuous)
                    .stroke(
                        isSelected ? accentColor : (isHovering && !isDisabled ? accentColor.opacity(0.45) : QPColor.keycapBorder),
                        lineWidth: isSelected ? 1.35 : 0.85
                    )
            )
            .contentShape(RoundedRectangle(cornerRadius: QPLayout.controlRadius, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(isDisabled)
        .onHover { isHovering = $0 }
        .accessibilityLabel(title)
        .accessibilityValue(isSelected ? L10n.a11ySelected : "")
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : [.isButton])
    }
}

struct SelectableOptionPill: View {
    let title: String
    let isSelected: Bool
    var accentColor: Color = QPColor.brandPrimary
    var accentSurface: Color = QPColor.brandSurface
    var isDisabled: Bool = false
    var height: CGFloat = 29
    var fontSize: CGFloat = 11.5
    let action: () -> Void

    @State private var isHovering: Bool = false

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: fontSize, weight: isSelected ? .semibold : .medium).monospacedDigit())
                .foregroundColor(isSelected ? accentColor : QPColor.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.80)
                .padding(.horizontal, 6)
                .frame(maxWidth: .infinity)
                .frame(height: height)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(isSelected ? accentSurface : QPColor.keycapBg)
                        .shadow(color: isSelected ? Color.clear : QPColor.cardShadow, radius: 0.6, x: 0, y: 0.7)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(
                            isSelected ? accentColor : (isHovering && !isDisabled ? accentColor.opacity(0.45) : QPColor.keycapBorder),
                            lineWidth: isSelected ? 1.35 : 0.85
                        )
                )
                .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(isDisabled)
        .onHover { isHovering = $0 }
        .accessibilityLabel(title)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : [.isButton])
    }
}

// MARK: - Precision Ring (Unified Light/Dark Proportions, Soft Idle Mode, Fixed 3-Line Center Readout)

struct PrecisionProgressRing<CenterContent: View>: View {
    let progress: Double
    let accentColor: Color
    var size: CGFloat = QPLayout.ringSize
    var lineWidth: CGFloat = QPLayout.ringLineWidth
    var isIdlePreview: Bool = false
    var arcOpacity: Double = 1.0
    var isBreathing: Bool = true
    @ViewBuilder let centerContent: () -> CenterContent

    @State private var breathePulse: Bool = false

    private var clampedProgress: CGFloat {
        CGFloat(min(1.0, max(0.0, isIdlePreview ? 1.0 : progress)))
    }

    private var effectiveArcOpacity: Double {
        isIdlePreview ? 0.36 : arcOpacity
    }

    var body: some View {
        ZStack {
            if isBreathing && !isIdlePreview {
                Circle()
                    .stroke(accentColor.opacity(breathePulse ? 0.20 : 0.07), lineWidth: lineWidth + 5)
                    .blur(radius: breathePulse ? 9 : 4)
                    .scaleEffect(breathePulse ? 1.025 : 0.99)
                    .animation(QPAnimation.breathing, value: breathePulse)
            }

            // Machined recessed ring track
            Circle()
                .stroke(QPColor.ringTrack, lineWidth: lineWidth)

            // Progress arc receding counter-clockwise from 12 o'clock
            Circle()
                .trim(from: 0, to: clampedProgress)
                .stroke(
                    accentColor.opacity(effectiveArcOpacity),
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .animation(QPAnimation.reduceMotion ? nil : .linear(duration: 0.22), value: clampedProgress)
                .animation(QPAnimation.stateTransition, value: accentColor)

            centerContent()
        }
        .frame(width: size, height: size)
        .onAppear {
            if isBreathing && !isIdlePreview && !QPAnimation.reduceMotion {
                breathePulse = true
            }
        }
        .onChange(of: isBreathing) { active in
            breathePulse = active && !isIdlePreview && !QPAnimation.reduceMotion
        }
    }
}

/// Strictly fixed 3-line readout ([Status] / [Number] / [Sub-info]) with monospaced digits so numbers NEVER jitter.
struct RingThreeLineReadout: View {
    let statusText: String
    let clockText: String
    let subInfoText: String
    var statusColor: Color = QPColor.textSecondary
    var clockColor: Color = QPColor.textPrimary
    var clockFontSize: CGFloat = 37

    var body: some View {
        VStack(spacing: 2) {
            Text(statusText)
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundColor(statusColor)
                .lineLimit(1)
                .frame(height: 15)

            Text(clockText)
                .font(.system(size: clockFontSize, weight: .semibold, design: .default).monospacedDigit())
                .foregroundColor(clockColor)
                .tracking(-0.8)
                .lineLimit(1)
                .minimumScaleFactor(0.76)
                .frame(height: 41)

            Text(subInfoText)
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(QPColor.textMuted)
                .lineLimit(1)
                .minimumScaleFactor(0.84)
                .frame(height: 14)
        }
        .padding(.horizontal, 18)
    }
}

/// High-contrast Tactile Hardware Lock Status & Real-Time Hold-Esc-3s Progress Banner.
struct LockStatusBannerView: View {
    let statusText: String
    let emergencyText: String
    let accentColor: Color
    let escHoldProgress: Double
    var onDarkSurface: Bool = false

    private var clampedProgress: CGFloat {
        CGFloat(min(1.0, max(0.0, escHoldProgress)))
    }

    private var isHoldingEsc: Bool {
        escHoldProgress > 0.01
    }

    private var remainingEscSeconds: Int {
        max(1, Int(ceil((1.0 - min(1.0, max(0.0, escHoldProgress))) * 3.0)))
    }

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: QPLayout.cardRadius, style: .continuous)
                    .fill(onDarkSurface ? Color.white.opacity(0.08) : QPColor.bgCard)

                if isHoldingEsc {
                    Rectangle()
                        .fill(QPColor.warning.opacity(0.20))
                        .frame(width: geo.size.width * clampedProgress)

                    VStack {
                        Spacer()
                        Rectangle()
                            .fill(QPColor.warning)
                            .frame(width: geo.size.width * clampedProgress, height: 3)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }

                VStack(alignment: .leading, spacing: 3.5) {
                    HStack(spacing: 6) {
                        HardwareLEDDot(color: isHoldingEsc ? QPColor.warning : accentColor, size: 6, glowing: true)
                        Text(isHoldingEsc ? L10n.escHoldingCountdown(seconds: remainingEscSeconds) : statusText)
                            .font(.system(size: 12.5, weight: .semibold).monospacedDigit())
                            .foregroundColor(isHoldingEsc ? QPColor.warning : (onDarkSurface ? QPColor.blackHUDText : QPColor.textPrimary))
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                        Spacer(minLength: 0)
                        if isHoldingEsc {
                            Text("\(Int(round(clampedProgress * 100)))%")
                                .font(.system(size: 11.5, weight: .semibold).monospacedDigit())
                                .foregroundColor(QPColor.warning)
                        } else {
                            HardwareKeycapBadge(text: "Esc 3s", fontSize: 10)
                        }
                    }

                    Text(emergencyText)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(onDarkSurface ? QPColor.blackHUDSecondary : QPColor.textMuted)
                        .lineLimit(1)
                        .minimumScaleFactor(0.84)
                        .padding(.leading, 14)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
            }
            .clipShape(RoundedRectangle(cornerRadius: QPLayout.cardRadius, style: .continuous))
            .shadow(color: onDarkSurface ? .clear : QPColor.cardShadow, radius: 2, x: 0, y: 1)
            .overlay(
                RoundedRectangle(cornerRadius: QPLayout.cardRadius, style: .continuous)
                    .stroke(isHoldingEsc ? QPColor.warning.opacity(0.75) : QPColor.cardBorder, lineWidth: isHoldingEsc ? 1.25 : 0.85)
            )
        }
        .frame(height: 54)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(statusText), \(emergencyText)")
    }
}

// MARK: - Secondary Action Button, Breathing Pomodoro Dots & Signature Recessed LED Toggle Switch

struct SecondaryActionButton: View {
    let title: String
    var systemImage: String? = nil
    var height: CGFloat = QPLayout.buttonHeight
    var fontSize: CGFloat = 13
    var foregroundColor: Color = QPColor.textPrimary
    var isDisabled: Bool = false
    let action: () -> Void

    @State private var isHovering: Bool = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let icon = systemImage {
                    Image(systemName: icon)
                        .font(.system(size: fontSize, weight: .medium))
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
                    .fill(isHovering && !isDisabled ? QPColor.keycapBg : QPColor.bgCard)
                    .shadow(color: QPColor.cardShadow, radius: 1.5, x: 0, y: 1)
            )
            .overlay(
                RoundedRectangle(cornerRadius: QPLayout.buttonRadius, style: .continuous)
                    .stroke(QPColor.keycapBorder, lineWidth: 0.9)
            )
            .contentShape(RoundedRectangle(cornerRadius: QPLayout.buttonRadius, style: .continuous))
        }
        .buttonStyle(QuietPrecisionPressStyle())
        .disabled(isDisabled)
        .opacity(isDisabled ? 0.5 : 1.0)
        .onHover { hovering in
            withAnimation(QPAnimation.hover) {
                isHovering = hovering
            }
        }
    }
}

struct PomodoroCycleDotsView: View {
    let current: Int
    let completed: Int
    let total: Int
    let isActiveRound: Bool
    let accent: Color

    @State private var dotPulse: Bool = false
    @State private var isHovered: Bool = false
    @State private var showPinnedTip: Bool = false

    private var showTooltip: Bool { isHovered || showPinnedTip }

    var body: some View {
        VStack(spacing: 5) {
            Button(action: {
                withAnimation(QPAnimation.hover) {
                    showPinnedTip.toggle()
                }
            }) {
                HStack(spacing: 8) {
                    HStack(spacing: 6) {
                        ForEach(1...max(2, total), id: \.self) { idx in
                            let isDone = idx <= completed
                            let isCurrent = idx == current && !isDone
                            ZStack {
                                if isCurrent && isActiveRound && !QPAnimation.reduceMotion {
                                    Circle()
                                        .fill(accent.opacity(dotPulse ? 0.35 : 0.10))
                                        .frame(width: 14, height: 14)
                                        .scaleEffect(dotPulse ? 1.12 : 0.88)
                                        .animation(QPAnimation.dotPulse, value: dotPulse)
                                }
                                Circle()
                                    .fill(isDone ? accent : (isCurrent ? accent.opacity(0.32) : QPColor.divider))
                                    .overlay(
                                        Circle()
                                            .stroke(isCurrent ? accent : Color.clear, lineWidth: 1.4)
                                    )
                                    .frame(width: 7.5, height: 7.5)
                            }
                            .frame(width: 12, height: 12)
                        }
                    }

                    Text(L10n.pomodoroStepLabel(current: current, total: total))
                        .font(.system(size: 11.5, weight: .medium).monospacedDigit())
                        .foregroundColor(QPColor.textSecondary)
                        .lineLimit(1)

                    Image(systemName: "info.circle")
                        .font(.system(size: 10.5))
                        .foregroundColor(QPColor.textMuted)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .onHover { hovering in
                withAnimation(QPAnimation.hover) {
                    isHovered = hovering
                }
            }

            if showTooltip {
                Text(L10n.pomodoroDotsTooltip(completed: completed, active: isActiveRound, total: total))
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(QPColor.textSecondary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(QPColor.bgSubtle)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(QPColor.divider, lineWidth: 0.75)
                    )
                    .transition(.opacity)
            }
        }
        .onAppear {
            if isActiveRound && !QPAnimation.reduceMotion {
                dotPulse = true
            }
        }
        .onChange(of: isActiveRound) { active in
            dotPulse = active && !QPAnimation.reduceMotion
        }
    }
}

/// Signature Tactile Hardware LED Toggle Switch (inspired by Braun / SiriRemoteControl):
/// - Recessed machined pill trough (`42×22pt`) with crisp hairline rim
/// - Tiny glowing semantic LED indicator dot seated in the left bay when ON
/// - Physical circular ceramic/graphite thumb that glides smoothly left/right
struct QuietSwitch: View {
    @Binding var isOn: Bool
    var tint: Color = QPColor.brandPrimary
    var isDisabled: Bool = false

    var body: some View {
        Button(action: {
            withAnimation(QPAnimation.reduceMotion ? nil : .spring(response: 0.26, dampingFraction: 0.78)) {
                isOn.toggle()
            }
        }) {
            ZStack {
                // Recessed trough with crisp inner hairline
                Capsule(style: .continuous)
                    .fill(QPColor.switchTrack)
                    .overlay(
                        Capsule(style: .continuous)
                            .stroke(isOn ? tint.opacity(0.28) : QPColor.divider, lineWidth: 0.9)
                    )

                // Micro LED indicator seated in the left bay when switched ON
                HStack {
                    ZStack {
                        if isOn {
                            Circle()
                                .fill(tint.opacity(0.36))
                                .frame(width: 9, height: 9)
                                .blur(radius: 1.6)
                            Circle()
                                .fill(tint)
                                .frame(width: 5, height: 5)
                        }
                    }
                    .frame(width: 14, height: 14)
                    .padding(.leading, 4.5)
                    Spacer(minLength: 0)
                }

                // Physical circular sliding thumb
                HStack {
                    if isOn { Spacer(minLength: 0) }
                    Circle()
                        .fill(QPColor.switchThumb)
                        .overlay(
                            Circle()
                                .stroke(QPColor.switchThumbBorder, lineWidth: 0.75)
                        )
                        .frame(width: 17, height: 17)
                        .shadow(color: Color.black.opacity(0.20), radius: 1.6, x: 0, y: 1)
                        .padding(2.5)
                    if !isOn { Spacer(minLength: 0) }
                }
            }
            .frame(width: 42, height: 22)
            .contentShape(Capsule(style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(isDisabled)
        .opacity(isDisabled ? 0.55 : 1.0)
        .accessibilityValue(isOn ? L10n.t("已开启", "On") : L10n.t("已关闭", "Off"))
    }
}

/// Minimal footer kept for backward compatibility.
struct MinimalHelpFooterView: View {
    let onOpenSafetyHelp: () -> Void
    @State private var isHovering: Bool = false

    var body: some View {
        HStack {
            Spacer()
            Button(action: onOpenSafetyHelp) {
                HStack(spacing: 4) {
                    Image(systemName: "questionmark.circle")
                        .font(.system(size: 11.5, weight: .medium))
                    Text(L10n.safetyAndHelp)
                        .font(.system(size: 11.5, weight: .medium))
                        .lineLimit(1)
                }
                .foregroundColor(isHovering ? QPColor.textPrimary : QPColor.textMuted)
            }
            .buttonStyle(.plain)
            .onHover { isHovering = $0 }
            Spacer()
        }
    }
}
