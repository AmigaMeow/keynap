import Foundation
import SwiftUI

enum CleaningMode: String, CaseIterable, Identifiable, Equatable {
    case keyboard
    case black
    case white
    case gray

    var id: String { rawValue }

    var label: String {
        switch self {
        case .keyboard: return L10n.modeKeyboard
        case .black: return L10n.modeBlack
        case .white: return L10n.modeWhite
        case .gray: return L10n.modeGray
        }
    }

    var tagLabel: String {
        switch self {
        case .keyboard: return L10n.modeKeyboardTag
        case .black: return L10n.modeBlackTag
        case .white: return L10n.modeWhiteTag
        case .gray: return L10n.modeGrayTag
        }
    }

    /// Consistent outlined SF Symbols across all 4 cleaning modes
    var systemImage: String {
        switch self {
        case .keyboard: return "keyboard"
        case .black: return "moon"
        case .white: return "sun.max"
        case .gray: return "circle.lefthalf.filled"
        }
    }

    var usesScreenOverlay: Bool {
        self == .black || self == .white || self == .gray
    }
}

enum AutoUnlockDuration: Int, CaseIterable, Identifiable, Equatable {
    case unlimited = 0
    case sec30 = 30
    case sec60 = 60
    case sec120 = 120
    case sec300 = 300

    var id: Int { rawValue }

    var label: String {
        switch self {
        case .unlimited: return L10n.durUnlimited
        case .sec30: return L10n.dur30s
        case .sec60: return L10n.dur60s
        case .sec120: return L10n.dur2m
        case .sec300: return L10n.dur5m
        }
    }

    var isTimed: Bool { rawValue > 0 }
}

enum AppearanceMode: String, CaseIterable, Identifiable, Equatable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var label: String {
        switch self {
        case .system: return L10n.appearanceSystem
        case .light: return L10n.appearanceLight
        case .dark: return L10n.appearanceDark
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

enum TapLayer: String, Equatable {
    case hid
    case session
}

enum SessionOrigin: Equatable {
    case cleaning
    case focusBreak
}

enum CleaningError: Error, Equatable {
    case interceptionStartFailed
    case permissionRevoked
    case overlayFailed
    case releaseFailed

    var badge: String { L10n.errorBadge }

    var title: String {
        switch self {
        case .interceptionStartFailed, .releaseFailed:
            return L10n.errorTitle
        case .permissionRevoked:
            return L10n.errorRevokedTitle
        case .overlayFailed:
            return L10n.errorOverlayTitle
        }
    }

    var subtitle: String {
        switch self {
        case .interceptionStartFailed, .releaseFailed:
            return L10n.errorSubtitle
        case .permissionRevoked:
            return L10n.errorRevokedSubtitle
        case .overlayFailed:
            return L10n.errorOverlaySubtitle
        }
    }
}

struct CleaningSession: Equatable {
    let id: UUID
    var mode: CleaningMode
    let duration: AutoUnlockDuration
    let holdToUnlock: Bool
    let tapLayer: TapLayer
    let startedAt: Date
    var deadline: Date?
    var origin: SessionOrigin = .cleaning
    var customTotalSeconds: TimeInterval? = nil

    var isTimed: Bool {
        if origin == .focusBreak { return deadline != nil }
        return duration.isTimed && deadline != nil
    }

    func displaySeconds(at now: Date) -> Int {
        if let deadline {
            return max(0, Int(ceil(deadline.timeIntervalSince(now))))
        }
        return max(0, Int(floor(now.timeIntervalSince(startedAt))))
    }

    func progressFraction(at now: Date) -> Double {
        guard isTimed, let deadline else { return 1.0 }
        let total = max(1.0, customTotalSeconds ?? Double(duration.rawValue))
        let rem = max(0.0, deadline.timeIntervalSince(now))
        return min(1.0, max(0.0, rem / total))
    }

    static func formatClock(_ totalSeconds: Int) -> String {
        let s = max(0, totalSeconds)
        return String(format: "%02d:%02d", s / 60, s % 60)
    }
}

struct CleaningCompletion: Equatable {
    let sessionID: UUID
    let endedAt: Date
}

enum ReleaseReason: Equatable {
    case userUnlocked
    case emergencyEscHold
    case timerExpired
    case permissionRevoked
    case systemSleepOrWake
    case screenTopologyFailure
    case appTerminating
    case breakEndedByOwner
    case startFailed(CleaningError)
}

/// Strict finite state machine for keyboard/trackpad cleaning lock lifecycle (with 3-second pre-lock countdown).
enum CleaningState: Equatable {
    case checking
    case permissionRequired
    case ready
    case countdown(remainingSeconds: Int)
    case starting(sessionID: UUID)
    case active(CleaningSession)
    case releasing(sessionID: UUID)
    case completed(CleaningCompletion)
    case error(CleaningError)

    var isActive: Bool {
        if case .active = self { return true }
        return false
    }

    var isCountdown: Bool {
        if case .countdown = self { return true }
        return false
    }

    var isCleaningActive: Bool {
        if case .active(let s) = self, s.origin == .cleaning { return true }
        return false
    }

    var isBreakLockActive: Bool {
        if case .active(let s) = self, s.origin == .focusBreak { return true }
        return false
    }

    var activeSession: CleaningSession? {
        if case .active(let session) = self { return session }
        return nil
    }
}
