import Foundation

// MARK: - Menu Bar Display & Focus Settings Enums

enum MenuBarDisplayMode: String, CaseIterable, Identifiable, Equatable {
    case iconAndTime
    case iconOnly

    var id: String { rawValue }

    var label: String {
        switch self {
        case .iconAndTime: return L10n.menuBarIconAndTime
        case .iconOnly: return L10n.menuBarIconOnly
        }
    }
}

enum FocusPreset: String, CaseIterable, Identifiable, Equatable {
    case p25_5
    case p50_10
    case p15_3
    case eye20
    case custom

    var id: String { rawValue }

    var label: String {
        switch self {
        case .p25_5: return "25/5"
        case .p50_10: return "50/10"
        case .p15_3: return "15/3"
        case .eye20: return L10n.presetEyeCare
        case .custom: return L10n.presetCustom
        }
    }

    var focusMinutes: Int? {
        switch self {
        case .p25_5: return 25
        case .p50_10: return 50
        case .p15_3: return 15
        case .eye20: return 20
        case .custom: return nil
        }
    }

    var shortBreakMinutes: Int? {
        switch self {
        case .p25_5: return 5
        case .p50_10: return 10
        case .p15_3: return 3
        case .eye20: return 1
        case .custom: return nil
        }
    }

    /// Exact break duration in seconds (supports 20-20-20 eye care: 20 min focus / 20 sec look-away break).
    var shortBreakSeconds: Int? {
        switch self {
        case .p25_5: return 5 * 60
        case .p50_10: return 10 * 60
        case .p15_3: return 3 * 60
        case .eye20: return 20
        case .custom: return nil
        }
    }
}

enum BreakBehavior: String, CaseIterable, Identifiable, Equatable {
    case none
    case lockKeyboard
    case blackScreen

    var id: String { rawValue }

    var label: String {
        switch self {
        case .none: return L10n.breakNone
        case .lockKeyboard: return L10n.breakLockKeyboard
        case .blackScreen: return L10n.breakBlackScreen
        }
    }

    var systemImage: String {
        switch self {
        case .none: return "cup.and.saucer"
        case .lockKeyboard: return "keyboard"
        case .blackScreen: return "moon"
        }
    }

    var locksKeyboard: Bool {
        self == .lockKeyboard || self == .blackScreen
    }

    var cleaningMode: CleaningMode {
        switch self {
        case .blackScreen: return .black
        case .lockKeyboard, .none: return .keyboard
        }
    }
}

enum BreakKind: String, Codable, Equatable {
    case short
    case long

    var title: String {
        switch self {
        case .short: return L10n.shortBreakTitle
        case .long: return L10n.longBreakTitle
        }
    }

    var tip: String {
        switch self {
        case .short: return L10n.shortBreakTip
        case .long: return L10n.longBreakTip
        }
    }
}

// MARK: - Focus FSM Payloads

struct FocusSession: Equatable {
    let id: UUID
    let task: String
    let startedAt: Date
    let endDate: Date
    let totalDuration: TimeInterval
    let pomodoroIndex: Int

    func remainingSeconds(at now: Date) -> Int {
        max(0, Int(ceil(endDate.timeIntervalSince(now))))
    }

    func progressFraction(at now: Date) -> Double {
        guard totalDuration > 0 else { return 0 }
        let rem = max(0, endDate.timeIntervalSince(now))
        return min(1.0, max(0.0, rem / totalDuration))
    }
}

struct PausedFocusSession: Equatable {
    let id: UUID
    let task: String
    let startedAt: Date
    let remainingDuration: TimeInterval
    let totalDuration: TimeInterval
    let pomodoroIndex: Int
    let pausedByCleaning: Bool
    var pausedByIdle: Bool = false

    var remainingSeconds: Int {
        max(0, Int(ceil(remainingDuration)))
    }

    var progressFraction: Double {
        guard totalDuration > 0 else { return 0 }
        return min(1.0, max(0.0, remainingDuration / totalDuration))
    }
}

struct FocusCompletedInfo: Equatable {
    let id: UUID
    let task: String
    let nextBreakKind: BreakKind
    let completedMinutes: Int
    let finishedAt: Date
}

struct BreakSession: Equatable {
    let id: UUID
    let kind: BreakKind
    let behavior: BreakBehavior
    let startedAt: Date
    var endDate: Date
    var totalDuration: TimeInterval
    let maxAllowedEndDate: Date
    var preLockDeadline: Date?
    var isLockEngaged: Bool
    var lockDismissedEarly: Bool
    var extensionsUsed: Int = 0
    var maxExtensions: Int = 3
    var tipIndex: Int = 0
    var isEyeCare: Bool = false

    var displayTip: (icon: String, text: String) {
        if isEyeCare {
            return ("eye", L10n.eyeCareBreakTip)
        }
        return L10n.rotatingBreakTip(index: tipIndex)
    }

    var remainingExtensions: Int {
        max(0, maxExtensions - extensionsUsed)
    }

    var canExtendOneMinute: Bool {
        extensionsUsed < maxExtensions && endDate < maxAllowedEndDate
    }

    func remainingSeconds(at now: Date) -> Int {
        max(0, Int(ceil(endDate.timeIntervalSince(now))))
    }

    func progressFraction(at now: Date) -> Double {
        guard totalDuration > 0 else { return 0 }
        let rem = max(0, endDate.timeIntervalSince(now))
        return min(1.0, max(0.0, rem / totalDuration))
    }
}

struct BreakEndedInfo: Equatable {
    let id: UUID
    let kind: BreakKind
    let finishedAt: Date
}

struct SleepRecoveryPrompt: Equatable {
    let sleptMinutes: Int
    let pausedSession: PausedFocusSession
}

/// Strict Pomodoro State Machine: idle → focusing ⇄ paused → focusCompleted → breaking(short/long) → breakEnded → idle/focusing
enum FocusPhase: Equatable {
    case idle
    case focusing(FocusSession)
    case paused(PausedFocusSession)
    case focusCompleted(FocusCompletedInfo)
    case breaking(BreakSession)
    case breakEnded(BreakEndedInfo)

    var isRunningOrPaused: Bool {
        if case .idle = self { return false }
        return true
    }

    var isFocusing: Bool {
        if case .focusing = self { return true }
        return false
    }

    var isPaused: Bool {
        if case .paused = self { return true }
        return false
    }

    var isCompleted: Bool {
        if case .focusCompleted = self { return true }
        return false
    }

    var isBreaking: Bool {
        if case .breaking = self { return true }
        return false
    }

    var isBreakEnded: Bool {
        if case .breakEnded = self { return true }
        return false
    }

    var isBreakLockActive: Bool {
        if case .breaking(let b) = self { return b.isLockEngaged }
        return false
    }
}

// MARK: - Local Persistence Record, Weekly Stats & Task History

enum FocusRecordType: String, Codable, Equatable {
    case focus
    case shortBreak
    case longBreak
}

struct FocusRecord: Codable, Identifiable, Equatable {
    let id: UUID
    let type: FocusRecordType
    let startAt: Date
    let endAt: Date
    let task: String
    let completed: Bool
}

struct DailyFocusStat: Identifiable, Equatable {
    let id: String
    let date: Date
    let label: String
    let pomodoros: Int
    let minutes: Int
    let isToday: Bool
}

/// Persists Pomodoro sessions locally as JSON (`{id, type, startAt, endAt, task, completed}`).
final class FocusHistoryStore {
    private let fileURL: URL
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder
    private(set) var records: [FocusRecord] = []

    init(fileURL: URL? = nil) {
        if let fileURL {
            self.fileURL = fileURL
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? URL(fileURLWithPath: NSTemporaryDirectory())
            let folder = appSupport.appendingPathComponent("Keynap", isDirectory: true)
            try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            self.fileURL = folder.appendingPathComponent("focus_records.json")
        }

        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .iso8601
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        self.encoder = enc

        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        self.decoder = dec

        self.records = loadFromDisk()
    }

    func append(_ record: FocusRecord) {
        records.append(record)
        if records.count > 1000 {
            records.removeFirst(records.count - 1000)
        }
        saveToDisk()
    }

    func todayStats(now: Date = Date(), calendar: Calendar = .current) -> (pomodoros: Int, focusMinutes: Int) {
        var count = 0
        var totalSeconds: TimeInterval = 0
        for rec in records where rec.type == .focus && rec.completed {
            if calendar.isDate(rec.endAt, inSameDayAs: now) {
                count += 1
                totalSeconds += max(0, rec.endAt.timeIntervalSince(rec.startAt))
            }
        }
        return (count, Int(round(totalSeconds / 60.0)))
    }

    /// Returns 7-day breakdown from oldest (6 days ago) to today for the expandable weekly chart.
    func last7DaysStats(now: Date = Date(), calendar: Calendar = .current) -> [DailyFocusStat] {
        let todayStart = calendar.startOfDay(for: now)
        let zhWeekdays = ["日", "一", "二", "三", "四", "五", "六"]
        let enWeekdays = ["S", "M", "T", "W", "T", "F", "S"]

        var result: [DailyFocusStat] = []
        for offset in stride(from: -6, through: 0, by: 1) {
            guard let day = calendar.date(byAdding: .day, value: offset, to: todayStart) else { continue }
            var count = 0
            var secs: TimeInterval = 0
            for rec in records where rec.type == .focus && rec.completed {
                if calendar.isDate(rec.endAt, inSameDayAs: day) {
                    count += 1
                    secs += max(0, rec.endAt.timeIntervalSince(rec.startAt))
                }
            }
            let wd = max(1, min(7, calendar.component(.weekday, from: day)))
            let label = offset == 0 ? L10n.t("今", "Now") : (L10n.isZH ? zhWeekdays[wd - 1] : enWeekdays[wd - 1])
            result.append(DailyFocusStat(
                id: "\(offset)",
                date: day,
                label: label,
                pomodoros: count,
                minutes: Int(round(secs / 60.0)),
                isToday: offset == 0
            ))
        }
        return result
    }

    /// Computes consecutive days with >= 1 completed Pomodoro (counting today or yesterday if today not yet done).
    func currentStreakDays(now: Date = Date(), calendar: Calendar = .current) -> Int {
        let completedDays = Set(
            records
                .filter { $0.type == .focus && $0.completed }
                .map { calendar.startOfDay(for: $0.endAt) }
        )
        let today = calendar.startOfDay(for: now)
        var cursor = today
        if !completedDays.contains(today),
           let yesterday = calendar.date(byAdding: .day, value: -1, to: today),
           completedDays.contains(yesterday) {
            cursor = yesterday
        }

        var streak = 0
        while completedDays.contains(cursor) {
            streak += 1
            guard let prev = calendar.date(byAdding: .day, value: -1, to: cursor) else { break }
            cursor = prev
        }
        return streak
    }

    /// Most recently used unique non-empty task names from completed or attempted focus sessions.
    func recentTaskNames(limit: Int = 6) -> [String] {
        var seen = Set<String>()
        var list: [String] = []
        for rec in records.reversed() where rec.type == .focus {
            let trimmed = rec.task.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty, !seen.contains(trimmed) else { continue }
            seen.insert(trimmed)
            list.append(trimmed)
            if list.count >= limit { break }
        }
        return list
    }

    private func loadFromDisk() -> [FocusRecord] {
        guard let data = try? Data(contentsOf: fileURL),
              let decoded = try? decoder.decode([FocusRecord].self, from: data) else {
            return []
        }
        return decoded
    }

    private func saveToDisk() {
        let dir = fileURL.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        if let data = try? encoder.encode(records) {
            try? data.write(to: fileURL, options: .atomic)
        }
    }
}
