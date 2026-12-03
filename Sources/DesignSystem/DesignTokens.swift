import SwiftUI
import AppKit

/// Keynap V2.3 Tactile Hardware Industrial Design System Tokens.
/// Inspired by Braun / Teenage Engineering precision desktop instruments:
/// - Light Mode: Warm Ceramic Alabaster (#F4F3EF) ribbed chassis + crisp pure-white (#FFFFFF) modules + matte #FAF9F6 chrome
/// - Dark Mode: Matte Anodized Carbon (#17181A) ribbed chassis + lifted graphite (#222428) modules + matte #1D1F23 chrome
/// - Restrained Keynap Brand Semantics:
///   * Focus: Deep Brand Green (#126B52 Light / #34D399 Dark)
///   * Break: Soft Mint Green  (#1B8A6E Light / #5EEAD4 Dark)
///   * Clean: Crisp Teal-Cyan  (#0D7490 Light / #38BDF8 Dark)
/// - WCAG AA (>= 4.5:1) contrast verified for primary, secondary, and engraved muted typography
enum QPColor {
    // MARK: - Core Brand & Per-State Semantic Accents
    /// Deep Brand Green: Focus & Brand primary (#126B52 Light / #34D399 Dark)
    static let brandPrimary   = dynamic(light: 0x126B52, dark: 0x34D399)
    /// Text on brandPrimary solid CTA (#FFFFFF Light / #042419 Dark)
    static let brandOnPrimary = dynamic(light: 0xFFFFFF, dark: 0x052218)
    /// Soft tinted surface for selected Brand Green options
    static let brandSurface   = dynamic(light: 0xE7F5F0, dark: 0x162E27)

    /// Focus Accent: Deep Brand Green
    static let accentFocus    = dynamic(light: 0x126B52, dark: 0x34D399)
    static let focusOnPrimary = dynamic(light: 0xFFFFFF, dark: 0x052218)
    static let focusSurface   = dynamic(light: 0xE7F5F0, dark: 0x162E27)

    /// Break Accent: Soft Relaxed Mint Green
    static let accentBreak    = dynamic(light: 0x1B8A6E, dark: 0x5EEAD4)
    static let breakSurface   = dynamic(light: 0xE7F7F2, dark: 0x152F2A)

    /// Clean Accent: Crisp Precision Teal-Cyan
    static let accentClean    = dynamic(light: 0x0D7490, dark: 0x38BDF8)
    static let cleanOnPrimary = dynamic(light: 0xFFFFFF, dark: 0x041F2B)
    static let cleanSurface   = dynamic(light: 0xE5F4F8, dark: 0x142B35)

    /// Micro LED indicator for ready / online / connected states
    static let ledOnline      = dynamic(light: 0x22A06B, dark: 0x34D399)

    // MARK: - Tactile Hardware Surface Hierarchy (Ceramic Light / Anodized Carbon Dark)
    /// Recessed ribbed chassis base (#F4F3EF Warm Alabaster Light / #17181A Anodized Carbon Dark)
    static let bgPanel        = dynamic(light: 0xF4F3EF, dark: 0x17181A)
    /// Ultra-fine vertical hairline rib stripe layered over bgPanel
    static let ribStripe      = dynamicAlpha(light: 0x000000, lightAlpha: 0.025, dark: 0xFFFFFF, darkAlpha: 0.026)
    /// Solid matte header & footer hardware chrome strips
    static let bgChrome       = dynamic(light: 0xFAF9F6, dark: 0x1D1F23)
    /// Legacy translucent tint alias (now crisp hardware neutral)
    static let panelTint      = dynamicAlpha(light: 0xF4F3EF, lightAlpha: 0.0, dark: 0x17181A, darkAlpha: 0.0)
    /// Elevated opaque module cards (#FFFFFF Ceramic White Light / #222428 Matte Graphite Dark)
    static let bgCard         = dynamic(light: 0xFFFFFF, dark: 0x222428)
    /// Subtle recessed technical telemetry footer strip inside cards
    static let cardFooterBg   = dynamic(light: 0xF8F7F3, dark: 0x1C1E22)
    /// Card hairline rim border
    static let cardBorder     = dynamicAlpha(light: 0x000000, lightAlpha: 0.085, dark: 0xFFFFFF, darkAlpha: 0.085, hcLightAlpha: 0.30, hcDarkAlpha: 0.34)
    /// Subtle physical elevation shadow under cards
    static let cardShadow     = dynamicAlpha(light: 0x000000, lightAlpha: 0.035, dark: 0x000000, darkAlpha: 0.30)

    /// Recessed trough / segmented well / sunken input field (#ECEAE4 Light / #141518 Dark)
    static let bgSubtle       = dynamic(light: 0xECEAE4, dark: 0x141518)
    /// Unselected machined keycap fill (#F7F6F2 Light / #2A2C32 Dark)
    static let keycapBg       = dynamic(light: 0xF7F6F2, dark: 0x2A2C32)
    /// Machined keycap hairline rim
    static let keycapBorder   = dynamicAlpha(light: 0x000000, lightAlpha: 0.11, dark: 0xFFFFFF, darkAlpha: 0.11, hcLightAlpha: 0.35, hcDarkAlpha: 0.36)

    /// Recessed LED toggle switch hardware tokens
    static let switchTrack    = dynamic(light: 0xEAE8E2, dark: 0x131417)
    static let switchThumb    = dynamic(light: 0xFFFFFF, dark: 0x353840)
    static let switchThumbBorder = dynamicAlpha(light: 0x000000, lightAlpha: 0.11, dark: 0xFFFFFF, darkAlpha: 0.15)

    /// Elevated selected Tab capsule inside recessed segmented well
    static let tabSelectedBg  = dynamic(light: 0xFFFFFF, dark: 0x2A2D33)
    static let tabSelectedBorder = dynamicAlpha(light: 0x000000, lightAlpha: 0.09, dark: 0xFFFFFF, darkAlpha: 0.12)
    /// High-visibility circular ring track
    static let ringTrack      = dynamicAlpha(light: 0x000000, lightAlpha: 0.085, dark: 0xFFFFFF, darkAlpha: 0.13)
    /// Crisp hairline dividers & control outlines
    static let divider        = dynamicAlpha(light: 0x000000, lightAlpha: 0.085, dark: 0xFFFFFF, darkAlpha: 0.09, hcLightAlpha: 0.32, hcDarkAlpha: 0.35)

    // MARK: - High-Contrast Machined Typography (>= 4.5:1 WCAG AA)
    static let textPrimary    = dynamic(light: 0x18191B, dark: 0xF2F3F5)
    static let textSecondary  = dynamic(light: 0x4A4E55, dark: 0xB4B8C2)
    static let textMuted      = dynamic(light: 0x6B7079, dark: 0x858A95)

    // MARK: - Status Tokens
    static let warning        = dynamic(light: 0xB55E0B, dark: 0xF5B258)
    static let warningSurface = dynamic(light: 0xFDF2E6, dark: 0x34281B)
    static let danger         = dynamic(light: 0xC93030, dark: 0xFF6E6E)
    static let dangerSurface  = dynamic(light: 0xFDEAEA, dark: 0x362022)

    // MARK: - Backward-compatible aliases
    static let canvas         = bgPanel
    static let surface        = bgCard
    static let raised         = bgSubtle
    static let accent         = brandPrimary
    static let action         = brandPrimary
    static let actionText     = brandOnPrimary
    static let accentSurface  = brandSurface
    static let error          = danger

    // Brand Mark fallback
    static let markFill       = hex(0x232730)
    static let markBorder     = hex(0x444B59)
    static let markGlyph      = hex(0xF3F4F6)

    // MARK: - Pure Screen Overlay HUD Palettes (Anodized Carbon & Matte Ceramic)
    static let blackHUDCanvas    = hex(0x1B1C1F)
    static let blackHUDBorder    = hex(0x32353C)
    static let blackHUDText      = hex(0xF2F3F5)
    static let blackHUDSecondary = hex(0xA8ADB8)
    static let blackHUDAccent    = hex(0x34D399)
    static let blackHUDAction    = hex(0x26282E)
    static let blackHUDActionFg  = hex(0xF2F3F5)

    static let whiteHUDCanvas    = hex(0xF4F3EF)
    static let whiteHUDBorder    = hex(0xD8D5CD)
    static let whiteHUDText      = hex(0x18191B)
    static let whiteHUDSecondary = hex(0x52565E)
    static let whiteHUDAccent    = hex(0x126B52)
    static let whiteHUDAction    = hex(0xFFFFFF)
    static let whiteHUDActionFg  = hex(0x18191B)

    static func hex(_ value: UInt32, alpha: Double = 1.0) -> Color {
        Color(
            .sRGB,
            red: Double((value >> 16) & 0xFF) / 255.0,
            green: Double((value >> 8) & 0xFF) / 255.0,
            blue: Double(value & 0xFF) / 255.0,
            opacity: alpha
        )
    }

    static func nsHex(_ value: UInt32, alpha: CGFloat = 1.0) -> NSColor {
        NSColor(
            srgbRed: CGFloat((value >> 16) & 0xFF) / 255.0,
            green: CGFloat((value >> 8) & 0xFF) / 255.0,
            blue: CGFloat(value & 0xFF) / 255.0,
            alpha: alpha
        )
    }

    private static func dynamic(light: UInt32, dark: UInt32, hcLight: UInt32? = nil, hcDark: UInt32? = nil) -> Color {
        let nsColor = NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            let highContrast = appearance.bestMatch(from: [
                .accessibilityHighContrastDarkAqua,
                .accessibilityHighContrastAqua,
                .darkAqua,
                .aqua
            ]).map { $0 == .accessibilityHighContrastDarkAqua || $0 == .accessibilityHighContrastAqua } ?? false
            if isDark {
                return nsHex(highContrast ? (hcDark ?? dark) : dark)
            } else {
                return nsHex(highContrast ? (hcLight ?? light) : light)
            }
        }
        return Color(nsColor: nsColor)
    }

    private static func dynamicAlpha(
        light: UInt32,
        lightAlpha: CGFloat,
        dark: UInt32,
        darkAlpha: CGFloat,
        hcLightAlpha: CGFloat? = nil,
        hcDarkAlpha: CGFloat? = nil
    ) -> Color {
        let nsColor = NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            let highContrast = appearance.bestMatch(from: [
                .accessibilityHighContrastDarkAqua,
                .accessibilityHighContrastAqua,
                .darkAqua,
                .aqua
            ]).map { $0 == .accessibilityHighContrastDarkAqua || $0 == .accessibilityHighContrastAqua } ?? false
            if isDark {
                return nsHex(dark, alpha: highContrast ? (hcDarkAlpha ?? darkAlpha) : darkAlpha)
            } else {
                return nsHex(light, alpha: highContrast ? (hcLightAlpha ?? lightAlpha) : lightAlpha)
            }
        }
        return Color(nsColor: nsColor)
    }
}

enum QPLayout {
    static let panelWidth: CGFloat = 360
    static let hudWidth: CGFloat = 348

    // 8pt Grid & Tactile Instrument Proportions
    static let grid: CGFloat = 8
    static let outerPadding: CGFloat = 14
    static let horizontalPadding: CGFloat = 14
    static let cardSpacing: CGFloat = 10
    static let cardInnerPadding: CGFloat = 14

    static let panelRadius: CGFloat = 18
    static let cardRadius: CGFloat = 13
    static let buttonRadius: CGFloat = 11
    static let controlRadius: CGFloat = 9

    // Consistent Ring & Control Proportions
    static let buttonHeight: CGFloat = 41
    static let compactButtonHeight: CGFloat = 37
    static let hudButtonHeight: CGFloat = 36
    static let modeHeight: CGFloat = 46
    static let segmentHeight: CGFloat = 30
    static let ringSize: CGFloat = 152
    static let ringLineWidth: CGFloat = 8.5
    static let settingsMaxHeight: CGFloat = 472
}

enum QPAnimation {
    static var reduceMotion: Bool {
        NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    }

    /// 0.3s smooth state & accent color transition per design spec
    static var stateTransition: Animation? {
        reduceMotion ? nil : .easeInOut(duration: 0.30)
    }

    static var panelHeight: Animation? {
        reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.86)
    }

    static var hover: Animation? {
        reduceMotion ? nil : .easeOut(duration: 0.14)
    }

    static var breathing: Animation? {
        reduceMotion ? nil : .easeInOut(duration: 2.6).repeatForever(autoreverses: true)
    }

    static var dotPulse: Animation? {
        reduceMotion ? nil : .easeInOut(duration: 1.8).repeatForever(autoreverses: true)
    }
}
