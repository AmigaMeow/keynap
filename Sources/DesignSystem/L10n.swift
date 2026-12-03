import Foundation

enum ResolvedLanguage: String, CaseIterable, Equatable {
    case en
    case zhHans
    case zhHant
    case ja
    case ko
    case es
    case fr
    case de
}

enum AppLanguage: String, CaseIterable, Identifiable, Equatable {
    case system
    case en
    case zh
    case zhHant
    case ja
    case ko
    case es
    case fr
    case de

    var id: String { rawValue }

    var label: String {
        switch self {
        case .system: return L10n.t("跟随系统", "Auto")
        case .en: return "English"
        case .zh: return "简体中文"
        case .zhHant: return "繁體中文"
        case .ja: return "日本語"
        case .ko: return "한국어"
        case .es: return "Español"
        case .fr: return "Français"
        case .de: return "Deutsch"
        }
    }
}

/// Global 8-language localization (English, Simplified Chinese, Traditional Chinese, Japanese, Korean,
/// Spanish, French, German) with automatic macOS system locale detection and English global fallback.
enum L10n {
    nonisolated(unsafe) static var languageOverride: AppLanguage? = nil

    static func resolveSystemLanguage(preferredLanguages: [String] = Locale.preferredLanguages) -> ResolvedLanguage {
        for raw in preferredLanguages {
            let code = raw.lowercased().replacingOccurrences(of: "_", with: "-")
            if code.hasPrefix("zh-hant") || code.hasPrefix("zh-tw") || code.hasPrefix("zh-hk") || code.hasPrefix("zh-mo") {
                return .zhHant
            }
            if code.hasPrefix("zh") {
                return .zhHans
            }
            if code.hasPrefix("ja") {
                return .ja
            }
            if code.hasPrefix("ko") {
                return .ko
            }
            if code.hasPrefix("es") {
                return .es
            }
            if code.hasPrefix("fr") {
                return .fr
            }
            if code.hasPrefix("de") {
                return .de
            }
            if code.hasPrefix("en") {
                return .en
            }
        }
        return .en
    }

    static var current: ResolvedLanguage {
        if let override = languageOverride {
            switch override {
            case .system: return resolveSystemLanguage()
            case .en: return .en
            case .zh: return .zhHans
            case .zhHant: return .zhHant
            case .ja: return .ja
            case .ko: return .ko
            case .es: return .es
            case .fr: return .fr
            case .de: return .de
            }
        }
        return resolveSystemLanguage()
    }

    static var isZH: Bool {
        current == .zhHans || current == .zhHant
    }

    static func t(_ zh: String, _ en: String) -> String {
        switch current {
        case .zhHans:
            return zh
        case .en:
            return en
        case .zhHant:
            return zhHantMap[en] ?? en
        case .ja:
            return jaMap[en] ?? en
        case .ko:
            return koMap[en] ?? en
        case .es:
            return esMap[en] ?? en
        case .fr:
            return frMap[en] ?? en
        case .de:
            return deMap[en] ?? en
        }
    }

    static func pick(
        en: String,
        zhHans: String,
        zhHant: String,
        ja: String,
        ko: String,
        es: String,
        fr: String,
        de: String
    ) -> String {
        switch current {
        case .en: return en
        case .zhHans: return zhHans
        case .zhHant: return zhHant
        case .ja: return ja
        case .ko: return ko
        case .es: return es
        case .fr: return fr
        case .de: return de
        }
    }

    // MARK: - Localized Weekday Labels (Mon..Sun, index 0 = Sun ... 6 = Sat)
    static func weekdayShort(calendarWeekday: Int) -> String {
        let idx = max(0, min(6, calendarWeekday - 1))
        switch current {
        case .zhHans, .zhHant:
            return ["日", "一", "二", "三", "四", "五", "六"][idx]
        case .ja:
            return ["日", "月", "火", "水", "木", "金", "土"][idx]
        case .ko:
            return ["일", "월", "화", "수", "목", "금", "토"][idx]
        case .es:
            return ["D", "L", "M", "X", "J", "V", "S"][idx]
        case .fr:
            return ["D", "L", "M", "M", "J", "V", "S"][idx]
        case .de:
            return ["So", "Mo", "Di", "Mi", "Do", "Fr", "Sa"][idx]
        case .en:
            return ["S", "M", "T", "W", "T", "F", "S"][idx]
        }
    }

    // MARK: - Brand, Header & Tabs
    static var appTitle: String { "Keynap" }
    static var settingsTitle: String { t("设置", "Settings") }
    static var back: String { t("返回", "Back") }
    static var tabClean: String { t("清洁", "Clean") }
    static var tabFocus: String { t("专注", "Focus") }
    static var readyPill: String { t("已就绪", "Ready") }
    static var focusingPill: String { t("专注中", "Focusing") }
    static var pausedPill: String { t("已暂停", "Paused") }
    static var completedPill: String { t("已完成", "Done") }
    static var breakingPill: String { t("休息中", "Break") }
    static var breakEndedPill: String { t("休息结束", "Break Done") }

    // MARK: - Cleaning Actions, Countdown & Emergency Unlock
    static var startCleaning: String { t("开始清洁", "Start Cleaning") }
    static var startingCleaning: String { t("正在锁定…", "Locking…") }
    static var checkingAccess: String { t("正在检测权限…", "Checking Access…") }
    static var preCleanStatus: String { t("准备锁定", "Get Ready") }
    static var preCleanSub: String { t("请将双手移开键盘", "Hands off keyboard") }
    static var preCleanCancel: String { t("取消锁定", "Cancel Lock") }
    static var cleaningDisabledInBreakLock: String {
        t("休息锁键盘期间不可开始清洁", "Cleaning unavailable while break lock is active")
    }
    static var emergencyUnlockNote: String {
        t("长按 Esc 3 秒可随时紧急解锁", "Hold Esc for 3s anytime to unlock")
    }
    static var escHoldingHint: String {
        t("继续按住 Esc 紧急解锁…", "Keep holding Esc to unlock…")
    }
    static func escHoldingCountdown(seconds: Int) -> String {
        pick(
            en: "Hold Esc to unlock · \(seconds)s",
            zhHans: "继续按住 Esc 解锁 · \(seconds)s",
            zhHant: "繼續按住 Esc 解鎖 · \(seconds)s",
            ja: "Esc 長押しで解除 · \(seconds)秒",
            ko: "Esc 길게 눌러 잠금 해제 · \(seconds)초",
            es: "Mantén Esc para desbloquear · \(seconds)s",
            fr: "Maintenir Esc pour déverrouiller · \(seconds)s",
            de: "Esc gedrückt halten · \(seconds)s"
        )
    }

    // MARK: - Permission Required Card (Inline on Main Home)
    static var permissionBadge: String { t("需要授权", "Permission Needed") }
    static var permissionTitle: String { t("需要辅助功能权限", "Accessibility Required") }
    static var permissionSubtitle: String { t("授权后即可安全拦截键盘输入", "Grant access to safely block keystrokes") }
    static var goToGrantBtn: String { t("前往授权", "Grant Access") }
    static var permissionBreadcrumb: String {
        t("系统设置 › 隐私与安全性 › 辅助功能", "Settings › Privacy & Security › Accessibility")
    }
    static var checkAgain: String { t("重新检测", "Recheck") }
    static var openVisualGuide: String { t("权限引导", "Visual Guide") }

    // MARK: - Permission Guide Floating Window
    static var guideTitle: String { t("权限引导", "Permission Guide") }
    static var guideWaitingBar: String { t("等待授权…", "Waiting for permission…") }
    static var guideGrantedBar: String { t("已授权，即将自动关闭", "Granted — closing automatically") }
    static var demoSettingsPaneTitle: String { t("辅助功能 / 设备控制", "Accessibility") }
    static var demoRowAllowed: String { t("已允许控制键盘输入", "Keyboard access enabled") }
    static var demoRowWaiting: String { t("打开右侧开关以启用", "Turn on the switch") }
    static var guideDragHeader: String { t("或拖入应用图标", "Or drag app icon into Settings") }
    static var dragChipSubtitle: String { t("按住拖入系统设置列表", "Drag into System Settings list") }
    static var revealInFinder: String { t("在访达中显示", "Show in Finder") }
    static var guideStep1: String { t("在「隐私与安全性 › 辅助功能」中找到 Keynap", "Find Keynap in Privacy & Security › Accessibility") }
    static var guideStep2: String { t("打开右侧开关，或将下方图标直接拖入列表", "Toggle it on, or drag the icon below into the list") }
    static var guideStaleToggle: String { t("已打开开关但仍提示未授权？", "Switched on, but still not working?") }
    static var guideStaleStep1: String { t("1. 在列表中选中旧的 Keynap，点击左下角「−」移除", "1. Select the old Keynap entry and click '−' to remove it") }
    static var guideStaleStep2: String { t("2. 将上方 Keynap.app 图标重新拖入列表并打开开关", "2. Drag Keynap.app above back into the list and enable it") }
    static var guideStaleStep3: String { t("3. 如仍未生效，点击下方「重新检测」刷新状态", "3. Click Recheck below to refresh permission status") }
    static var openSystemSettingsBtn: String { t("打开系统设置", "Open Settings") }

    // MARK: - Error & Recovery State
    static var errorBadge: String { t("拦截失败", "Lock Failed") }
    static var errorTitle: String { t("未能锁定键盘", "Couldn't Lock Keyboard") }
    static var errorSubtitle: String { t("请检查权限后重试，当前键盘未被锁定。", "Check permission and retry. Keyboard is not locked.") }
    static var errorRevokedTitle: String { t("辅助功能权限已失效", "Accessibility Revoked") }
    static var errorRevokedSubtitle: String { t("清洁已安全停止，键盘输入已恢复。", "Cleaning stopped safely and keyboard was restored.") }
    static var errorOverlayTitle: String { t("屏幕遮罩启动失败", "Overlay Failed") }
    static var errorOverlaySubtitle: String { t("已安全取消锁定并恢复键盘，请重试。", "Lock was canceled safely. Please try again.") }

    // MARK: - Cleaning Options (Keyboard / Black / White / Gray)
    static var cleaningModeLabel: String { t("清洁模式", "Cleaning Mode") }
    static var modeKeyboard: String { t("仅键盘", "Keyboard") }
    static var modeBlack: String { t("黑屏", "Black") }
    static var modeWhite: String { t("白屏", "White") }
    static var modeGray: String { t("灰屏", "Gray") }
    static var modeKeyboardTag: String { t("仅键盘模式", "Keyboard Only") }
    static var modeBlackTag: String { t("黑屏清洁", "Black Screen") }
    static var modeWhiteTag: String { t("白屏清洁", "White Screen") }
    static var modeGrayTag: String { t("灰屏清洁", "Gray Screen") }

    static var autoUnlockLabel: String { t("自动解锁", "Auto-Unlock") }
    static var durUnlimited: String { t("不限", "Manual") }
    static var dur30s: String { t("30 秒", "30s") }
    static var dur60s: String { t("1 分钟", "1m") }
    static var dur2m: String { t("2 分钟", "2m") }
    static var dur5m: String { t("5 分钟", "5m") }

    static var cleaningTipsTitle: String { t("清洁小贴士", "Cleaning Tips") }
    static var cleaningTip1: String { t("使用微湿的无绒超细纤维布轻擦键帽与屏幕。", "Use a slightly damp lint-free microfiber cloth.") }
    static var cleaningTip2: String { t("切勿直接向屏幕或键盘缝隙喷洒液体。", "Never spray liquid directly onto screen or keys.") }
    static var cleaningTip3: String { t("黑屏易看灰尘，白屏易看指纹污渍，灰屏易查条纹。", "Black spots dust, white spots smudges, gray spots streaks.") }
    static var cleaningReminderDueBadge: String { t("该清洁啦", "Time to clean") }
    static var cleaningReminderLabel: String { t("定期清洁提醒", "Clean Reminder") }
    static var cleaningReminderOff: String { t("关闭", "Off") }
    static func cleaningReminderDaysLabel(_ days: Int) -> String {
        pick(
            en: "\(days)d",
            zhHans: "\(days) 天",
            zhHant: "\(days) 天",
            ja: "\(days)日",
            ko: "\(days)일",
            es: "\(days)d",
            fr: "\(days)j",
            de: "\(days)T"
        )
    }
    static func lastCleanedText(daysAgo: Int?) -> String {
        guard let d = daysAgo else { return t("尚未清洁", "Not cleaned yet") }
        if d == 0 { return t("上次清洁：今天", "Cleaned today") }
        if d == 1 { return t("上次清洁：昨天", "Cleaned yesterday") }
        return pick(
            en: "Cleaned \(d)d ago",
            zhHans: "上次清洁：\(d) 天前",
            zhHant: "上次清潔：\(d) 天前",
            ja: "\(d)日前に清掃",
            ko: "\(d)일 전 청소함",
            es: "Hace \(d)d",
            fr: "Il y a \(d)j",
            de: "Vor \(d)T gereinigt"
        )
    }

    static var holdToUnlockTitle: String { t("滑动解锁键盘", "Slide to Unlock") }
    static var holdToUnlockSub: String { t("向右滑动滑块解锁，防止误触", "Slide handle across track to unlock") }
    static var slideToUnlockPrompt: String { t("滑动解锁键盘", "Slide to unlock") }
    static var slideUnlockedConfirm: String { t("已解锁", "Unlocked") }
    static var slideToEndBreakPrompt: String { t("滑动结束休息并解锁", "Slide to end break") }
    static var slideToEndFocusPrompt: String { t("滑动结束本次专注", "Slide to end focus") }
    static var slideEndedConfirm: String { t("已结束", "Ended") }
    static var githubRepoRow: String { t("开源仓库", "GitHub") }
    static var notifUpdateTitle: String { t("Keynap 有新版本可用", "Keynap Update Available") }
    static func notifUpdateBody(_ version: String) -> String {
        pick(
            en: "Version v\(version) is available. Click to download.",
            zhHans: "发现新版 v\(version)，点击查看更新并下载。",
            zhHant: "發現新版 v\(version)，點擊查看更新並下載。",
            ja: "新しいバージョン v\(version) が公開されました。クリックしてダウンロード。",
            ko: "새 버전 v\(version)이 출시되었습니다. 클릭하여 다운로드하세요.",
            es: "Versión v\(version) disponible. Haz clic para descargar.",
            fr: "Version v\(version) disponible. Cliquez pour télécharger.",
            de: "Version v\(version) verfügbar. Zum Herunterladen klicken."
        )
    }
    static var notifActionDownloadUpdate: String { t("前往下载", "Download") }
    static var launchAtLoginNeedsApproval: String { t("需在登录项允许", "Approve in Login Items") }
    static var launchAtLoginEnabledSub: String { t("登录 macOS 时自动在菜单栏启动", "Starts automatically in menu bar on login") }

    static func cleaningSummary(mode: CleaningMode, duration: AutoUnlockDuration, hold: Bool) -> String {
        var parts = [mode.label]
        if duration.isTimed {
            parts.append(pick(
                en: "\(duration.label) auto-unlock",
                zhHans: "\(duration.label)自动解锁",
                zhHant: "\(duration.label)自動解鎖",
                ja: "\(duration.label)で自動解除",
                ko: "\(duration.label) 후 자동 해제",
                es: "Auto \(duration.label)",
                fr: "Auto \(duration.label)",
                de: "Auto \(duration.label)"
            ))
        } else {
            parts.append(t("手动解锁", "Manual unlock"))
        }
        return parts.joined(separator: " · ")
    }

    // MARK: - Active Cleaning Session
    static var cleaningBadge: String { t("清洁中", "Cleaning") }
    static var cleaningRingStatus: String { t("键盘已锁", "Locked") }
    static var keyboardLockedTitle: String { t("键盘已锁定", "Keyboard Locked") }
    static var keyboardLockedSub: String { t("键盘输入已锁定 · 鼠标可移动解锁", "Keyboard input locked · Mouse active") }
    static var timeRemainingLabel: String { t("剩余时间", "Remaining") }
    static var elapsedTimeLabel: String { t("已清洁", "Elapsed") }
    static var unlockKeyboardBtn: String { t("解锁键盘", "Unlock Keyboard") }
    static var holdUnlockBtn: String { t("按住 1 秒解锁", "Hold 1s to Unlock") }
    static var holdingUnlockBtn: String { t("继续按住…", "Keep Holding…") }
    static var blockedCountFormat: String { t("已拦截 %d 次误触", "%d inputs blocked") }

    // MARK: - Restored Confirmation
    static var restoredTitle: String { t("键盘已恢复", "Keyboard Restored") }
    static var restoredSubtitle: String { t("清洁会话已结束", "Cleaning session ended") }

    // MARK: - Settings Sections & Rows
    static var sectionGeneral: String { t("通用", "General") }
    static var sectionFocus: String { t("专注", "Focus") }
    static var sectionAudio: String { t("音效与背景音", "Sounds & Ambience") }
    static var sectionPermissions: String { t("权限", "Permissions") }
    static var sectionAbout: String { t("关于", "About") }

    static var appearanceLabel: String { t("外观", "Appearance") }
    static var appearanceSystem: String { t("系统", "System") }
    static var appearanceLight: String { t("浅色", "Light") }
    static var appearanceDark: String { t("深色", "Dark") }
    static var languageLabel: String { t("语言", "Language") }

    static var launchAtLoginLabel: String { t("开机自启", "Launch at Login") }
    static var hideDockIconLabel: String { t("隐藏程序坞图标", "Hide Dock Icon") }
    static var menuBarDisplayLabel: String { t("菜单栏显示", "Menu Bar") }
    static var menuBarIconAndTime: String { t("图标+时间", "Icon + Time") }
    static var menuBarIconOnly: String { t("仅图标", "Icon Only") }
    static var globalShortcutPanelLabel: String { t("呼出面板快捷键", "Toggle Panel") }
    static var globalShortcutCleanLabel: String { t("一键开始清洁", "Start Cleaning Shortcut") }
    static var shortcutRecordPrompt: String { t("按下组合键…", "Press keys…") }
    static var shortcutNeedsSafeModifiers: String {
        t("请至少组合两个修饰键（含 ⌃ 或 ⌘）", "Use 2+ modifiers (include ⌃ or ⌘)")
    }
    static var shortcutReservedCommon: String {
        t("常用系统快捷键不可用，请加 ⌃ 或 ⌥ 组合", "Reserved common shortcut — add ⌃ or ⌥")
    }
    static var shortcutConflictsKeynap: String {
        t("与 Keynap 内置快捷键冲突，请换一个组合", "Conflicts with another Keynap shortcut")
    }
    static var shortcutClickToRecordHint: String {
        t("点击键帽自定义（自动避开常用快捷键）", "Click keycap to customize (avoids common shortcuts)")
    }
    static var globalShortcutFocusLabel: String { t("开始/暂停专注", "Focus Start/Pause") }
    static var globalShortcutEndFocusLabel: String { t("结束当前专注", "End Focus") }
    static var idleAutoPauseLabel: String { t("空闲自动暂停", "Idle Auto-Pause") }
    static var idleAutoPauseOff: String { t("关闭", "Off") }
    static func idleMinutesLabel(_ m: Int) -> String {
        pick(en: "\(m)m", zhHans: "\(m) 分", zhHant: "\(m) 分", ja: "\(m)分", ko: "\(m)분", es: "\(m)m", fr: "\(m)m", de: "\(m)m")
    }
    static var pausedByIdleNote: String { t("检测到长时间无操作，已自动暂停专注", "Auto-paused after idle timeout") }
    static var dndIntegrationLabel: String { t("专注时勿扰联动", "Focus DND Sync") }
    static var dndIntegrationHint: String {
        t("通过快捷指令触发：Keynap Focus On / Off", "Runs macOS Shortcut: Keynap Focus On / Off")
    }

    static var soundMasterLabel: String { t("提示音开关", "Sound Effects") }
    static var soundVolumeLabel: String { t("提示音量", "Cue Volume") }
    static var startFocusSoundLabel: String { t("开始专注音", "Start Sound") }
    static var focusEndSoundLabel: String { t("专注结束音", "Focus Complete") }
    static var breakEndSoundLabel: String { t("休息结束音", "Break Complete") }
    static var lastTenSecTickLabel: String { t("最后 10 秒滴答", "Last 10s Tick") }
    static var ambientSoundLabel: String { t("专注背景音", "Focus Ambience") }
    static var ambientVolumeLabel: String { t("背景音量", "Ambient Volume") }
    static var quietHoursLabel: String { t("深夜静音 (23–07)", "Quiet Hours (23–07)") }
    static var notificationsLabel: String { t("系统通知", "Notifications") }

    static var focusDurationLabel: String { t("专注时长", "Focus") }
    static var shortBreakDurationLabel: String { t("短休息时长", "Short Break") }
    static var longBreakDurationLabel: String { t("长休息时长", "Long Break") }
    static var longBreakIntervalLabel: String { t("长休息间隔", "Long Break Every") }
    static var autoStartNextLabel: String { t("自动进入下一轮", "Auto-Start Next") }
    static var defaultBreakBehaviorLabel: String { t("默认休息行为", "Break Action") }

    static func minutesText(_ m: Int) -> String {
        pick(
            en: "\(m) min",
            zhHans: "\(m) 分钟",
            zhHant: "\(m) 分鐘",
            ja: "\(m)分",
            ko: "\(m)분",
            es: "\(m) min",
            fr: "\(m) min",
            de: "\(m) Min"
        )
    }
    static func roundsText(_ n: Int) -> String {
        pick(
            en: "\(n) rounds",
            zhHans: "每 \(n) 轮",
            zhHant: "每 \(n) 輪",
            ja: "\(n)回ごと",
            ko: "\(n)회마다",
            es: "\(n) rondas",
            fr: "\(n) cycles",
            de: "\(n) Runden"
        )
    }

    static var accessibilityRow: String { t("辅助功能", "Accessibility") }
    static var inputMonitoringRow: String { t("输入监控", "Input Monitoring") }
    static var statusGranted: String { t("已授权", "Enabled") }
    static var statusNotGranted: String { t("未授权", "Off") }
    static var statusOptionalNotGranted: String { t("建议开启", "Optional") }
    static var checkShortBtn: String { t("检查", "Check") }

    static var versionRow: String { t("版本", "Version") }
    static var checkUpdateBtn: String { t("检查更新", "Check for Updates") }
    static var checkingUpdateText: String { t("正在检查…", "Checking…") }
    static var updateUpToDate: String { t("已是最新", "Up to date") }
    static func updateAvailableBadge(_ ver: String) -> String {
        pick(
            en: "v\(ver) available",
            zhHans: "有新版 v\(ver)",
            zhHant: "有新版 v\(ver)",
            ja: "v\(ver) 公開中",
            ko: "v\(ver) 업데이트",
            es: "v\(ver) disp.",
            fr: "v\(ver) dispo",
            de: "v\(ver) neu"
        )
    }
    static var updateDownloadBtn: String { t("前往下载", "Download") }
    static var updateCheckFailed: String { t("检查失败", "Check failed") }
    static var floatingPillToggleLabel: String { t("桌面悬浮胶囊", "Floating Mini Pill") }
    static var floatingPillShortLabel: String { t("悬浮窗", "Mini Pill") }
    static var quickAmbienceLabel: String { t("白噪音", "Sound") }
    static var officialWebsiteRow: String { t("官网", "Website") }
    static var websiteDisplay: String { "17nas.com" }
    static var safetyAndHelp: String { t("安全与帮助", "Safety & Help") }
    static var resetDefaultsBtn: String { t("恢复默认", "Reset Defaults") }
    static var quitAppBtn: String { t("退出程序", "Quit Keynap") }

    static var safetyNoticeTitle: String { t("安全与帮助", "Safety & Help") }
    static var safetyBullet1Title: String { t("鼠标解锁与长按 Esc 3 秒双保险", "Mouse Unlock & Hold Esc 3s") }
    static var safetyBullet1Body: String {
        t("任何时候均可点击解锁按钮，或持续长按物理 Esc 键 3 秒强制恢复全部输入。", "Click Unlock anytime or hold physical Esc for 3 seconds for emergency release.")
    }
    static var safetyBullet2Title: String { t("系统硬件键说明", "Hardware Keys Notice") }
    static var safetyBullet2Body: String {
        t("物理电源键与 Touch ID 由系统内核直接接管；若外接键盘装有厂商私有驱动快捷键，可能绕过系统事件队列。", "Power/Touch ID are kernel-managed; vendor-proprietary keyboard utilities may trigger actions outside macOS input.")
    }
    static var safetyBullet3Title: String { t("多重自动恢复机制", "Automatic Safe Recovery") }
    static var safetyBullet3Body: String {
        t("倒计时结束、电脑休眠唤醒或应用退出时均会立刻解除所有拦截。", "All interception stops automatically on timer end, sleep/wake, or quit.")
    }

    static var resetConfirmTitle: String { t("恢复默认设置？", "Reset to Defaults?") }
    static var resetConfirmBody: String {
        t("将重置清洁偏好、外观、音效及专注时长为出厂默认值。", "Resets cleaning options, appearance, audio, and focus timers to defaults.")
    }
    static var resetConfirmAction: String { t("恢复默认", "Reset") }
    static var cancel: String { t("取消", "Cancel") }

    // MARK: - Pomodoro Focus Tab
    static var presetCustom: String { t("自定义", "Custom") }
    static var presetEyeCare: String { "20-20" }
    static var ringReadyFocus: String { t("准备专注", "Ready to Focus") }
    static func ringBreakPreview(minutes: Int) -> String {
        pick(
            en: "\(minutes) min break",
            zhHans: "休息 \(minutes) 分钟",
            zhHant: "休息 \(minutes) 分鐘",
            ja: "休憩 \(minutes)分",
            ko: "휴식 \(minutes)분",
            es: "\(minutes) min pausa",
            fr: "Pause \(minutes) min",
            de: "\(minutes) Min Pause"
        )
    }
    static func ringBreakPreviewSeconds(_ seconds: Int) -> String {
        if seconds < 60 {
            return pick(
                en: "Look away \(seconds)s",
                zhHans: "护眼远眺 \(seconds) 秒",
                zhHant: "護眼遠眺 \(seconds) 秒",
                ja: "遠くを見る \(seconds)秒",
                ko: "먼 곳 보기 \(seconds)초",
                es: "Descansa ojos \(seconds)s",
                fr: "Regard au loin \(seconds)s",
                de: "In die Ferne \(seconds)s"
            )
        }
        return ringBreakPreview(minutes: seconds / 60)
    }
    static var ringPausedSub: String { t("点击下方继续", "Tap Resume below") }
    static var ringCompletedStatus: String { t("专注完成", "Session Done") }
    static var ringCompletedPlusOne: String { t("+1 番茄", "+1 Done") }
    static var ringCompletedSub: String { t("辛苦了，休息片刻", "Nice work — take five") }

    static var taskPlaceholder: String { t("输入专注任务（可选）", "Focus task (optional)") }
    static var recentTasksTitle: String { t("最近任务", "Recent Tasks") }
    static var breakBehaviorLabel: String { t("休息时", "On Break") }
    static var breakNone: String { t("不锁定", "None") }
    static var breakLockKeyboard: String { t("锁定键盘", "Lock Keys") }
    static var breakBlackScreen: String { t("黑屏遮罩", "Black Screen") }

    static var startFocusBtn: String { t("开始专注", "Start Focus") }
    static var startNextFocusBtn: String { t("开始下一轮专注", "Start Next Focus") }
    static var maybeLaterBtn: String { t("稍后再说", "Later") }
    static var startBreakBtn: String { t("开始休息", "Start Break") }
    static var startNextRoundBtn: String { t("再来一轮", "Another Round") }
    static var pauseBtn: String { t("暂停", "Pause") }
    static var resumeBtn: String { t("继续专注", "Resume Focus") }
    static var endFocusBtn: String { t("结束", "End") }
    static var holdingEndBtn: String { t("长按结束…", "Ending…") }
    static var confirmEndFocusTitle: String { t("确认结束本次专注？（长按「结束」1 秒亦可）", "End this focus session?") }
    static var confirmEndFocusBtn: String { t("确认结束", "End Now") }
    static var endBreakBtn: String { t("结束休息", "End Break") }
    static var addOneMinBtn: String { t("+1 分钟", "+1 min") }
    static func addOneMinWithRemaining(_ remaining: Int) -> String {
        pick(
            en: "+1 min (\(remaining))",
            zhHans: "+1 分钟 (\(remaining))",
            zhHant: "+1 分鐘 (\(remaining))",
            ja: "+1分 (\(remaining))",
            ko: "+1분 (\(remaining))",
            es: "+1 min (\(remaining))",
            fr: "+1 min (\(remaining))",
            de: "+1 Min (\(remaining))"
        )
    }
    static var addOneMinLimitReached: String { t("已达延时上限", "Max Added") }
    static var breakEndedStatus: String { t("休息结束", "Break Over") }
    static var breakEndedClock: String { t("已解锁", "Ready") }
    static var breakEndedSub: String { t("键盘已恢复", "Keyboard ready") }
    static var breakEndedCaption: String { t("手回键盘，开启下一轮专注", "Hands back — ready for the next focus round") }
    static var earlyUnlockBtn: String { t("结束休息", "End Break") }
    static var cancelPreLockBtn: String { t("取消锁定", "Cancel Lock") }

    static func pomodoroStepLabel(current: Int, total: Int) -> String {
        pick(
            en: "Pomodoro \(current) of \(total)",
            zhHans: "第 \(current) / \(total) 个番茄",
            zhHant: "第 \(current) / \(total) 個番茄",
            ja: "ポモドーロ \(current) / \(total)",
            ko: "뽀모도로 \(current) / \(total)",
            es: "Pomodoro \(current) de \(total)",
            fr: "Pomodoro \(current) sur \(total)",
            de: "Pomodoro \(current) von \(total)"
        )
    }

    static func pomodoroDotsTooltip(completed: Int, active: Bool, total: Int) -> String {
        if active {
            return pick(
                en: "\(completed) done, 1 active · Long break after \(total)",
                zhHans: "已完成 \(completed) 个，进行中 1 个，共 \(total) 个后长休息",
                zhHant: "已完成 \(completed) 個，進行中 1 個，滿 \(total) 個後長休息",
                ja: "\(completed)回完了・進行中1 · \(total)回で長い休憩",
                ko: "\(completed)회 완료 · 1회 진행 중 (\(total)회 후 긴 휴식)",
                es: "\(completed) hechos, 1 activo · Pausa larga tras \(total)",
                fr: "\(completed) faits, 1 en cours · Pause longue après \(total)",
                de: "\(completed) erledigt, 1 aktiv · Lange Pause nach \(total)"
            )
        }
        return pick(
            en: "\(completed) of \(total) done · Long break after \(total)",
            zhHans: "本轮已完成 \(completed) / \(total) 个，满 \(total) 个进入长休息",
            zhHant: "本輪已完成 \(completed) / \(total) 個，滿 \(total) 個進入長休息",
            ja: "\(completed) / \(total) 完了 · \(total)回で長い休憩",
            ko: "\(completed) / \(total) 완료 · \(total)회 후 긴 휴식",
            es: "\(completed) de \(total) hechos · Pausa larga tras \(total)",
            fr: "\(completed) sur \(total) faits · Pause longue après \(total)",
            de: "\(completed) von \(total) · Lange Pause nach \(total)"
        )
    }

    static func todayStatsText(count: Int, minutes: Int) -> String {
        if minutes >= 60 {
            let h = minutes / 60
            let m = minutes % 60
            if m == 0 {
                return pick(
                    en: "Today: \(count) · \(h)h",
                    zhHans: "今日 \(count) 个番茄 · 专注 \(h) 小时",
                    zhHant: "今日 \(count) 個番茄 · 專注 \(h) 小時",
                    ja: "今日 \(count)回 · \(h)時間",
                    ko: "오늘 \(count)회 · \(h)시간",
                    es: "Hoy: \(count) · \(h)h",
                    fr: "Aujourd'hui : \(count) · \(h)h",
                    de: "Heute: \(count) · \(h) Std"
                )
            }
            return pick(
                en: "Today: \(count) · \(h)h \(m)m",
                zhHans: "今日 \(count) 个番茄 · 专注 \(h) 小时 \(m) 分",
                zhHant: "今日 \(count) 個番茄 · 專注 \(h) 小時 \(m) 分",
                ja: "今日 \(count)回 · \(h)時間\(m)分",
                ko: "오늘 \(count)회 · \(h)시간 \(m)분",
                es: "Hoy: \(count) · \(h)h \(m)m",
                fr: "Aujourd'hui : \(count) · \(h)h\(m)m",
                de: "Heute: \(count) · \(h)h \(m)m"
            )
        }
        return pick(
            en: "Today: \(count) · \(minutes)m",
            zhHans: "今日 \(count) 个番茄 · 专注 \(minutes) 分钟",
            zhHant: "今日 \(count) 個番茄 · 專注 \(minutes) 分鐘",
            ja: "今日 \(count)回 · \(minutes)分",
            ko: "오늘 \(count)회 · \(minutes)분",
            es: "Hoy: \(count) · \(minutes)m",
            fr: "Aujourd'hui : \(count) · \(minutes)m",
            de: "Heute: \(count) · \(minutes)m"
        )
    }

    static var weeklyStatsTitle: String { t("近 7 日专注统计", "7-Day Focus Stats") }
    static func streakDaysText(_ days: Int) -> String {
        pick(
            en: "\(days)-day streak",
            zhHans: "连续 \(days) 天",
            zhHant: "連續 \(days) 天",
            ja: "\(days)日連続",
            ko: "\(days)일 연속",
            es: "Racha \(days)d",
            fr: "Série \(days)j",
            de: "\(days)T Serie"
        )
    }
    static func weeklyTotalText(count: Int, minutes: Int) -> String {
        let h = minutes / 60
        let m = minutes % 60
        if h > 0 {
            return pick(
                en: "7d: \(count) total · \(h)h \(m)m",
                zhHans: "本周 \(count) 番茄 · \(h)h \(m)m",
                zhHant: "本週 \(count) 番茄 · \(h)h \(m)m",
                ja: "7日間合計 \(count)回 · \(h)h \(m)m",
                ko: "7일 합계 \(count)회 · \(h)h \(m)m",
                es: "7d: \(count) total · \(h)h \(m)m",
                fr: "7j : \(count) total · \(h)h \(m)m",
                de: "7T: \(count) gesamt · \(h)h \(m)m"
            )
        }
        return pick(
            en: "7d: \(count) total · \(minutes)m",
            zhHans: "本周 \(count) 番茄 · \(minutes) 分钟",
            zhHant: "本週 \(count) 番茄 · \(minutes) 分鐘",
            ja: "7日間合計 \(count)回 · \(minutes)分",
            ko: "7일 합계 \(count)회 · \(minutes)분",
            es: "7d: \(count) total · \(minutes)m",
            fr: "7j : \(count) total · \(minutes)m",
            de: "7T: \(count) gesamt · \(minutes)m"
        )
    }

    static var shortBreakTitle: String { t("短休息", "Short Break") }
    static var longBreakTitle: String { t("长休息", "Long Break") }
    static var shortBreakTip: String { t("起身活动肩颈，眺望远处放松双眼", "Stretch your shoulders and rest your eyes") }
    static var longBreakTip: String { t("完成一轮专注，喝杯水彻底放松一下", "Full cycle done — take a real breather") }
    static var eyeCareBreakTip: String { t("眺望 6 米外远处 20 秒，缓解眼部疲劳", "Look 20 ft away for 20s to relax your eyes") }
    static func rotatingBreakTip(index: Int) -> (icon: String, text: String) {
        let items: [(String, String, String)] = [
            ("figure.walk", "起身走动片刻，舒展肩颈与腰背", "Stand up, walk around, and stretch your neck"),
            ("eye", "眺望 6 米外远处，让双眼彻底放松", "Look 20 ft into the distance to relax your eyes"),
            ("drop", "喝一口温水，给身体补充水分", "Take a sip of water and hydrate"),
            ("wind", "缓慢深呼吸三次，让思绪归零", "Take three slow, deep breaths"),
            ("sparkles", "趁键盘小睡一会儿，顺手擦一擦键帽", "While your keyboard naps, give the keys a quick wipe")
        ]
        let chosen = items[abs(index) % items.count]
        return (chosen.0, t(chosen.1, chosen.2))
    }
    static var breakKeyboardLockedPill: String { t("键盘已锁定 · 鼠标可用", "Keyboard locked · Mouse active") }
    static func preLockCountdownText(_ seconds: Int, blackScreen: Bool) -> String {
        if blackScreen {
            return pick(
                en: "Black screen lock in \(seconds)s",
                zhHans: "\(seconds) 秒后开启黑屏锁定",
                zhHant: "\(seconds) 秒後開啟黑屏鎖定",
                ja: "\(seconds)秒後に黒画面ロック",
                ko: "\(seconds)초 후 검은 화면 잠금",
                es: "Pantalla negra en \(seconds)s",
                fr: "Écran noir dans \(seconds)s",
                de: "Schwarzer Bildschirm in \(seconds)s"
            )
        }
        return pick(
            en: "Locking keyboard in \(seconds)s",
            zhHans: "\(seconds) 秒后锁定键盘",
            zhHant: "\(seconds) 秒後鎖定鍵盤",
            ja: "\(seconds)秒後にキーボードをロック",
            ko: "\(seconds)초 후 키보드 잠금",
            es: "Bloqueando teclado en \(seconds)s",
            fr: "Verrouillage clavier dans \(seconds)s",
            de: "Tastatursperre in \(seconds)s"
        )
    }

    static var pausedByCleaningNote: String { t("清洁期间已自动暂停，结束后自动恢复", "Paused for cleaning — resumes automatically") }
    static func sleepRecoveryTitle(minutes: Int) -> String {
        pick(
            en: "Mac slept for \(minutes) min",
            zhHans: "电脑休眠了 \(minutes) 分钟",
            zhHant: "電腦休眠了 \(minutes) 分鐘",
            ja: "Mac が \(minutes)分スリープしました",
            ko: "Mac이 \(minutes)분 동안 잠자기 상태였습니다",
            es: "El Mac reposó \(minutes) min",
            fr: "Veille du Mac : \(minutes) min",
            de: "Mac war \(minutes) Min im Ruhezustand"
        )
    }
    static var sleepRecoverySubtitle: String { t("是否继续当前专注会话？", "Continue this focus session or end it?") }
    static var continueFocusBtn: String { t("继续专注", "Continue") }
    static var endSessionBtn: String { t("结束本次", "End") }

    // System notifications & action buttons
    static var notifFocusDoneTitle: String { t("专注完成 · +1 番茄", "Focus Complete · +1") }
    static var notifFocusDoneBodyShort: String { t("辛苦了！可以开始短休息或直接再来一轮。", "Nice work! Start a short break or go another round.") }
    static var notifFocusDoneBodyLong: String { t("已完成整轮番茄！享受一次长休息吧。", "Full cycle complete! Enjoy your long break.") }
    static var notifBreakDoneTitle: String { t("休息结束", "Break Over") }
    static var notifBreakDoneBody: String { t("键盘已恢复可用，准备好开始下一轮专注了吗？", "Keyboard unlocked. Ready for the next round?") }
    static var notifActionStartBreak: String { t("开始休息", "Start Break") }
    static var notifActionAnotherRound: String { t("再来一轮", "Another Round") }

    // Accessibility
    static var a11ySelected: String { t("已选中", "Selected") }
    static var a11yHoldUnlockHint: String { t("按住鼠标左键 1 秒可解除键盘锁定", "Press and hold for 1 second to unlock keyboard") }
    static var a11ySlideUnlockHint: String { t("按住左侧滑块向右滑到底即可解除键盘锁定", "Drag the handle all the way right to unlock keyboard") }

    // MARK: - Full Multi-Language Translation Tables (zh-Hant, ja, ko, es, fr, de)

    private static let zhHantMap: [String: String] = [
        "Auto": "跟隨系統", "Settings": "設定", "Back": "返回", "Clean": "清潔", "Focus": "專注",
        "Ready": "已就緒", "Focusing": "專注中", "Paused": "已暫停", "Done": "已完成", "Break": "休息中", "Break Done": "休息結束",
        "Start Cleaning": "開始清潔", "Locking…": "正在鎖定…", "Checking Access…": "正在檢測權限…",
        "Get Ready": "準備鎖定", "Hands off keyboard": "請將雙手移開鍵盤", "Cancel Lock": "取消鎖定",
        "Cleaning unavailable while break lock is active": "休息鎖鍵盤期間不可開始清潔",
        "Hold Esc for 3s anytime to unlock": "長按 Esc 3 秒可隨時緊急解鎖",
        "Keep holding Esc to unlock…": "繼續按住 Esc 緊急解鎖…",
        "Permission Needed": "需要授權", "Accessibility Required": "需要輔助使用權限",
        "Grant access to safely block keystrokes": "授權後即可安全攔截鍵盤輸入", "Grant Access": "前往授權",
        "Settings › Privacy & Security › Accessibility": "系統設定 › 隱私權與安全性 › 輔助使用",
        "Recheck": "重新檢測", "Visual Guide": "權限引導", "Permission Guide": "權限引導",
        "Waiting for permission…": "等待授權…", "Granted — closing automatically": "已授權，即將自動關閉",
        "Accessibility": "輔助使用", "Keyboard access enabled": "已允許控制鍵盤輸入",
        "Turn on the switch": "打開右側開關以啟用", "Or drag app icon into Settings": "或拖入 App 圖示",
        "Drag into System Settings list": "按住拖入系統設定列表", "Show in Finder": "在 Finder 中顯示",
        "Find Keynap in Privacy & Security › Accessibility": "在「隱私權與安全性 › 輔助使用」中找到 Keynap",
        "Toggle it on, or drag the icon below into the list": "打開右側開關，或將下方圖示直接拖入列表",
        "Switched on, but still not working?": "已打開開關但仍提示未授權？",
        "1. Select the old Keynap entry and click '−' to remove it": "1. 在列表中選中舊的 Keynap，點擊左下角「−」移除",
        "2. Drag Keynap.app above back into the list and enable it": "2. 將上方 Keynap.app 圖示重新拖入列表並打開開關",
        "3. Click Recheck below to refresh permission status": "3. 如仍未生效，點擊下方「重新檢測」重新整理狀態",
        "Open Settings": "打開系統設定", "Lock Failed": "攔截失敗", "Couldn't Lock Keyboard": "未能鎖定鍵盤",
        "Check permission and retry. Keyboard is not locked.": "請檢查權限後重試，目前鍵盤未被鎖定。",
        "Accessibility Revoked": "輔助使用權限已失效", "Cleaning stopped safely and keyboard was restored.": "清潔已安全停止，鍵盤輸入已恢復。",
        "Overlay Failed": "螢幕遮罩啟動失敗", "Lock was canceled safely. Please try again.": "已安全取消鎖定並恢復鍵盤，請重試。",
        "Cleaning Mode": "清潔模式", "Keyboard": "僅鍵盤", "Black": "黑屏", "White": "白屏", "Gray": "灰屏",
        "Keyboard Only": "僅鍵盤模式", "Black Screen": "黑屏遮罩", "White Screen": "白屏清潔", "Gray Screen": "灰屏清潔",
        "Auto-Unlock": "自動解鎖", "Manual": "不限", "30s": "30 秒", "1m": "1 分鐘", "2m": "2 分鐘", "5m": "5 分鐘",
        "Cleaning Tips": "清潔小貼士",
        "Use a slightly damp lint-free microfiber cloth.": "使用微濕的無絨超細纖維布輕擦鍵帽與螢幕。",
        "Never spray liquid directly onto screen or keys.": "切勿直接向螢幕或鍵盤縫隙噴灑液體。",
        "Black spots dust, white spots smudges, gray spots streaks.": "黑屏易看灰塵，白屏易看指紋污漬，灰屏易查條紋。",
        "Time to clean": "該清潔啦", "Clean Reminder": "定期清潔提醒", "Off": "關閉",
        "Not cleaned yet": "尚未清潔", "Cleaned today": "上次清潔：今天", "Cleaned yesterday": "上次清潔：昨天",
        "Slide to Unlock": "滑動解鎖鍵盤", "Slide handle across track to unlock": "向右滑動滑塊解鎖，防止誤觸",
        "Slide to unlock": "滑動解鎖鍵盤", "Unlocked": "已解鎖", "Slide to end break": "滑動結束休息並解鎖",
        "Slide to end focus": "滑動結束本次專注", "Ended": "已結束", "GitHub": "開源倉庫",
        "Keynap Update Available": "Keynap 有新版本可用", "Download": "前往下載",
        "Approve in Login Items": "需在登入項目允許", "Starts automatically in menu bar on login": "登入 macOS 時自動在選單列啟動",
        "Manual unlock": "手動解鎖", "Slide unlock": "滑動解鎖",
        "Cleaning": "清潔中", "Locked": "鍵盤已鎖", "Keyboard Locked": "鍵盤已鎖定",
        "Keyboard input locked · Mouse active": "鍵盤輸入已鎖定 · 滑鼠可移動解鎖",
        "Remaining": "剩餘時間", "Elapsed": "已清潔", "Unlock Keyboard": "解鎖鍵盤",
        "Hold 1s to Unlock": "按住 1 秒解鎖", "Keep Holding…": "繼續按住…", "%d inputs blocked": "已攔截 %d 次誤觸",
        "Keyboard Restored": "鍵盤已恢復", "Cleaning session ended": "清潔會話已結束",
        "General": "一般", "Sounds & Ambience": "音效與背景音", "Permissions": "權限", "About": "關於",
        "Appearance": "外觀", "System": "系統", "Light": "淺色", "Dark": "深色", "Language": "語言",
        "Launch at Login": "開機自啟", "Hide Dock Icon": "隱藏 Dock 圖示", "Menu Bar": "選單列顯示",
        "Icon + Time": "圖示+時間", "Icon Only": "僅圖示", "Toggle Panel": "呼出面板快速鍵",
        "Start Cleaning Shortcut": "一鍵開始清潔", "Press keys…": "按下組合鍵…",
        "Use 2+ modifiers (include ⌃ or ⌘)": "請至少組合兩個修飾鍵（含 ⌃ 或 ⌘）",
        "Reserved common shortcut — add ⌃ or ⌥": "常用系統快速鍵不可用，請加 ⌃ 或 ⌥ 組合",
        "Conflicts with another Keynap shortcut": "與 Keynap 內建快速鍵衝突，請換一個組合",
        "Click keycap to customize (avoids common shortcuts)": "點擊鍵帽自訂（自動避開常用快速鍵）",
        "Focus Start/Pause": "開始/暫停專注", "End Focus": "結束目前專注", "Idle Auto-Pause": "閒置自動暫停",
        "Auto-paused after idle timeout": "偵測到長時間無操作，已自動暫停專注",
        "Focus DND Sync": "專注時勿擾聯動", "Runs macOS Shortcut: Keynap Focus On / Off": "透過捷徑觸發：Keynap Focus On / Off",
        "Sound Effects": "提示音開關", "Cue Volume": "提示音量", "Start Sound": "開始專注音",
        "Focus Complete": "專注結束音", "Break Complete": "休息結束音", "Last 10s Tick": "最後 10 秒滴答",
        "Focus Ambience": "專注背景音", "Ambient Volume": "背景音量", "Quiet Hours (23–07)": "深夜靜音 (23–07)",
        "Notifications": "系統通知", "Short Break": "短休息", "Long Break": "長休息",
        "Long Break Every": "長休息間隔", "Auto-Start Next": "自動進入下一輪", "Break Action": "預設休息行為",
        "Input Monitoring": "輸入監控", "Enabled": "已授權", "Optional": "建議開啟", "Check": "檢查",
        "Version": "版本", "Check for Updates": "檢查更新", "Checking…": "正在檢查…", "Up to date": "已是最新",
        "Check failed": "檢查失敗", "Floating Mini Pill": "桌面懸浮膠囊", "Mini Pill": "懸浮窗", "Sound": "白噪音",
        "Website": "官網", "Safety & Help": "安全與幫助", "Reset Defaults": "恢復預設", "Quit Keynap": "結束程式",
        "Mouse Unlock & Hold Esc 3s": "滑鼠解鎖與長按 Esc 3 秒雙保險",
        "Click Unlock anytime or hold physical Esc for 3 seconds for emergency release.": "任何時候均可點擊解鎖按鈕，或持續長按實體 Esc 鍵 3 秒強制恢復全部輸入。",
        "Hardware Keys Notice": "系統硬體鍵說明",
        "Power/Touch ID are kernel-managed; vendor-proprietary keyboard utilities may trigger actions outside macOS input.": "實體電源鍵與 Touch ID 由系統核心直接接管；若外接鍵盤裝有廠商私有驅動快速鍵，可能繞過系統事件佇列。",
        "Automatic Safe Recovery": "多重自動恢復機制",
        "All interception stops automatically on timer end, sleep/wake, or quit.": "倒數結束、電腦休眠喚醒或 App 結束時均會立刻解除所有攔截。",
        "Reset to Defaults?": "恢復預設設定？",
        "Resets cleaning options, appearance, audio, and focus timers to defaults.": "將重設清潔偏好、外觀、音效及專注時長為出廠預設值。",
        "Reset": "恢復預設", "Cancel": "取消", "Custom": "自訂", "Ready to Focus": "準備專注",
        "Tap Resume below": "點擊下方繼續", "Session Done": "專注完成", "+1 Done": "+1 番茄",
        "Nice work — take five": "辛苦了，休息片刻", "Focus task (optional)": "輸入專注任務（可選）",
        "Recent Tasks": "最近任務", "On Break": "休息時", "None": "不鎖定", "Lock Keys": "鎖定鍵盤",
        "Start Focus": "開始專注", "Start Next Focus": "開始下一輪專注", "Later": "稍後再說",
        "Start Break": "開始休息", "Another Round": "再來一輪", "Pause": "暫停", "Resume Focus": "繼續專注",
        "End": "結束", "Ending…": "長按結束…", "End this focus session?": "確認結束本次專注？",
        "End Now": "確認結束", "End Break": "結束休息", "+1 min": "+1 分鐘", "Max Added": "已達延時上限",
        "Break Over": "休息結束", "Keyboard ready": "鍵盤已恢復",
        "Hands back — ready for the next focus round": "手回鍵盤，開啟下一輪專注",
        "7-Day Focus Stats": "近 7 日專注統計",
        "Stretch your shoulders and rest your eyes": "起身活動肩頸，眺望遠處放鬆雙眼",
        "Full cycle done — take a real breather": "完成一輪專注，喝杯水徹底放鬆一下",
        "Look 20 ft away for 20s to relax your eyes": "眺望 6 公尺外遠處 20 秒，舒緩眼部疲勞",
        "Stand up, walk around, and stretch your neck": "起身走動片刻，舒展肩頸與腰背",
        "Look 20 ft into the distance to relax your eyes": "眺望 6 公尺外遠處，讓雙眼徹底放鬆",
        "Take a sip of water and hydrate": "喝一口溫水，給身體補充水分",
        "Take three slow, deep breaths": "緩慢深呼吸三次，讓思緒歸零",
        "While your keyboard naps, give the keys a quick wipe": "趁鍵盤小睡一會兒，順手擦一擦鍵帽",
        "Keyboard locked · Mouse active": "鍵盤已鎖定 · 滑鼠可用",
        "Paused for cleaning — resumes automatically": "清潔期間已自動暫停，結束後自動恢復",
        "Continue this focus session or end it?": "是否繼續目前專注會話？", "Continue": "繼續專注",
        "Focus Complete · +1": "專注完成 · +1 番茄",
        "Nice work! Start a short break or go another round.": "辛苦了！可以開始短休息或直接再來一輪。",
        "Full cycle complete! Enjoy your long break.": "已完成整輪番茄！享受一次長休息吧。",
        "Keyboard unlocked. Ready for the next round?": "鍵盤已恢復可用，準備好開始下一輪專注了嗎？",
        "Selected": "已選中",
        "Press and hold for 1 second to unlock keyboard": "按住滑鼠左鍵 1 秒可解除鍵盤鎖定",
        "Drag the handle all the way right to unlock keyboard": "按住左側滑塊向右滑到底即可解除鍵盤鎖定",
        "Now": "今", "On": "已開啟", "Preview": "試聽", "Cleaning Setup": "清潔參數",
        "Needs Access": "等待授權", "Lock Ready": "鍵盤攔截就緒", "Mouse stays active": "滑鼠保持可用",
        "Relax": "放鬆片刻", "Keyboard locked": "鍵盤已鎖 · 滑鼠可用",
        "HID + Event Tap Active": "HID + 系統事件攔截中", "Ready to wipe": "等待擦拭",
        "Woodblock": "木魚", "Soft Tap": "輕敲", "Bamboo": "竹韻",
        "Singing Bowl": "頌缽", "Soft Bell": "柔和鐘聲", "Triad Chime": "三音風鈴",
        "Bright Duo": "明亮雙音", "Marimba": "馬林巴", "Glass Bell": "清脆玻璃",
        "Brown": "棕噪聲", "Rain": "雨聲", "Cafe": "咖啡館",
        "Volume": "音量", "Brightness": "亮度", "Mute": "靜音", "Media": "媒體鍵", "Function": "功能鍵"
    ]

    private static let jaMap: [String: String] = [
        "Auto": "システムに従う", "Settings": "設定", "Back": "戻る", "Clean": "清掃", "Focus": "集中",
        "Ready": "待機中", "Focusing": "集中中", "Paused": "一時停止", "Done": "完了", "Break": "休憩中", "Break Done": "休憩終了",
        "Start Cleaning": "清掃を開始", "Locking…": "ロック中…", "Checking Access…": "権限を確認中…",
        "Get Ready": "ロック準備", "Hands off keyboard": "手を離してください", "Cancel Lock": "キャンセル",
        "Cleaning unavailable while break lock is active": "休憩ロック中は清掃を開始できません",
        "Hold Esc for 3s anytime to unlock": "Esc を 3 秒長押しでいつでも緊急解除",
        "Keep holding Esc to unlock…": "Esc を押し続けて解除…",
        "Permission Needed": "権限が必要", "Accessibility Required": "アクセシビリティ権限が必要",
        "Grant access to safely block keystrokes": "キー入力を安全にブロックするため許可してください", "Grant Access": "権限を許可",
        "Settings › Privacy & Security › Accessibility": "システム設定 › プライバシーとセキュリティ › アクセシビリティ",
        "Recheck": "再確認", "Visual Guide": "ガイドを見る", "Permission Guide": "権限ガイド",
        "Waiting for permission…": "許可を待機中…", "Granted — closing automatically": "許可されました（自動で閉じます）",
        "Accessibility": "アクセシビリティ", "Keyboard access enabled": "キーボード制御が許可されています",
        "Turn on the switch": "右のスイッチをオンにしてください", "Or drag app icon into Settings": "またはアイコンをドラッグ",
        "Drag into System Settings list": "システム設定のリストへドラッグ", "Show in Finder": "Finder で表示",
        "Find Keynap in Privacy & Security › Accessibility": "「プライバシーとセキュリティ › アクセシビリティ」で Keynap を探す",
        "Toggle it on, or drag the icon below into the list": "スイッチをオンにするか、下のアイコンをリストにドラッグ",
        "Switched on, but still not working?": "オンにしても動作しない場合",
        "1. Select the old Keynap entry and click '−' to remove it": "1. 古い Keynap を選び「−」で削除",
        "2. Drag Keynap.app above back into the list and enable it": "2. 上の Keynap.app を再度リストへドラッグして有効化",
        "3. Click Recheck below to refresh permission status": "3. 下の「再確認」をクリック",
        "Open Settings": "システム設定を開く", "Lock Failed": "ロック失敗", "Couldn't Lock Keyboard": "キーボードをロックできませんでした",
        "Check permission and retry. Keyboard is not locked.": "権限を確認して再試行してください。",
        "Accessibility Revoked": "アクセシビリティ権限が無効になりました",
        "Cleaning stopped safely and keyboard was restored.": "清掃を安全に停止し、キーボードを復元しました。",
        "Overlay Failed": "画面カバーの起動に失敗", "Lock was canceled safely. Please try again.": "ロックを安全に解除しました。再試行してください。",
        "Cleaning Mode": "清掃モード", "Keyboard": "キーのみ", "Black": "黒画面", "White": "白画面", "Gray": "灰画面",
        "Keyboard Only": "キーボードのみ", "Black Screen": "黒画面", "White Screen": "白画面", "Gray Screen": "灰画面",
        "Auto-Unlock": "自動解除", "Manual": "手動", "30s": "30秒", "1m": "1分", "2m": "2分", "5m": "5分",
        "Cleaning Tips": "清掃のヒント",
        "Use a slightly damp lint-free microfiber cloth.": "軽く湿らせたマイクロファイバークロスで優しく拭きます。",
        "Never spray liquid directly onto screen or keys.": "画面やキーボードへ直接液体を吹きかけないでください。",
        "Black spots dust, white spots smudges, gray spots streaks.": "黒はホコリ、白は指紋、灰は拭き跡が見やすくなります。",
        "Time to clean": "清掃の目安", "Clean Reminder": "定期清掃リマインダー", "Off": "オフ",
        "Not cleaned yet": "未清掃", "Cleaned today": "前回清掃：今日", "Cleaned yesterday": "前回清掃：昨日",
        "Slide to Unlock": "スライドでロック解除", "Slide handle across track to unlock": "誤操作を防ぐため右へスライドして解除",
        "Slide to unlock": "スライドしてロック解除", "Unlocked": "解除済み", "Slide to end break": "スライドして休憩を終了",
        "Slide to end focus": "スライドして集中を終了", "Ended": "終了しました", "GitHub": "GitHub",
        "Keynap Update Available": "Keynap の新バージョンがあります", "Download": "ダウンロード",
        "Approve in Login Items": "ログイン項目で許可が必要", "Starts automatically in menu bar on login": "ログイン時にメニューバーへ自動起動",
        "Manual unlock": "手動解除", "Slide unlock": "スライド解除",
        "Cleaning": "清掃中", "Locked": "ロック中", "Keyboard Locked": "キーボードロック中",
        "Keyboard input locked · Mouse active": "キーボード無効 · マウス操作可能",
        "Remaining": "残り時間", "Elapsed": "経過時間", "Unlock Keyboard": "ロック解除",
        "Hold 1s to Unlock": "1秒長押しで解除", "Keep Holding…": "そのまま長押し…", "%d inputs blocked": "%d 回の誤入力をブロック",
        "Keyboard Restored": "ロックを解除しました", "Cleaning session ended": "清掃が完了しました",
        "General": "一般", "Sounds & Ambience": "サウンド・環境音", "Permissions": "権限", "About": "情報",
        "Appearance": "外観", "System": "自動", "Light": "ライト", "Dark": "ダーク", "Language": "言語",
        "Launch at Login": "ログイン時に起動", "Hide Dock Icon": "Dock アイコンを隠す", "Menu Bar": "メニューバー表示",
        "Icon + Time": "アイコン+時間", "Icon Only": "アイコンのみ", "Toggle Panel": "パネル表示ショートカット",
        "Start Cleaning Shortcut": "ワンキー清掃開始", "Press keys…": "キーを入力…",
        "Use 2+ modifiers (include ⌃ or ⌘)": "修飾キーを2つ以上組み合わせてください",
        "Reserved common shortcut — add ⌃ or ⌥": "一般的なショートカットは不可（⌃ や ⌥ を追加）",
        "Conflicts with another Keynap shortcut": "他の Keynap ショートカットと競合します",
        "Click keycap to customize (avoids common shortcuts)": "キーキャップをクリックして変更（一般的なキーは除外）",
        "Focus Start/Pause": "集中 開始/一時停止", "End Focus": "集中を終了", "Idle Auto-Pause": "無操作で自動一時停止",
        "Auto-paused after idle timeout": "しばらく操作がなかったため自動一時停止しました",
        "Focus DND Sync": "集中モード連動", "Runs macOS Shortcut: Keynap Focus On / Off": "ショートカットを実行：Keynap Focus On / Off",
        "Sound Effects": "効果音", "Cue Volume": "効果音の音量", "Start Sound": "開始サウンド",
        "Focus Complete": "集中完了音", "Break Complete": "休憩終了音", "Last 10s Tick": "残り10秒の秒針音",
        "Focus Ambience": "集中用環境音", "Ambient Volume": "環境音の音量", "Quiet Hours (23–07)": "夜間ミュート (23–07)",
        "Notifications": "通知", "Short Break": "短い休憩", "Long Break": "長い休憩",
        "Long Break Every": "長い休憩の間隔", "Auto-Start Next": "自動で次へ進む", "Break Action": "休憩時の動作",
        "Input Monitoring": "入力監視", "Enabled": "許可済み", "Optional": "任意", "Check": "確認",
        "Version": "バージョン", "Check for Updates": "アップデート確認", "Checking…": "確認中…", "Up to date": "最新です",
        "Check failed": "確認失敗", "Floating Mini Pill": "デスクトップミニタイマー", "Mini Pill": "ミニ表示", "Sound": "環境音",
        "Website": "公式サイト", "Safety & Help": "安全とヘルプ", "Reset Defaults": "初期設定に戻す", "Quit Keynap": "Keynap を終了",
        "Mouse Unlock & Hold Esc 3s": "マウス解除 & Esc 3秒長押しの二重安全",
        "Click Unlock anytime or hold physical Esc for 3 seconds for emergency release.": "いつでもマウスで解除でき、物理 Esc キーの 3 秒長押しでも強制解除できます。",
        "Hardware Keys Notice": "ハードウェアキーについて",
        "Power/Touch ID are kernel-managed; vendor-proprietary keyboard utilities may trigger actions outside macOS input.": "電源キーと Touch ID はシステム管理のためロック対象外です。",
        "Automatic Safe Recovery": "自動安全復帰",
        "All interception stops automatically on timer end, sleep/wake, or quit.": "タイマー終了・スリープ・アプリ終了時にすべてのロックを自動解除します。",
        "Reset to Defaults?": "初期設定に戻しますか？",
        "Resets cleaning options, appearance, audio, and focus timers to defaults.": "清掃設定・外観・サウンド・集中タイマーを初期値にリセットします。",
        "Reset": "リセット", "Cancel": "キャンセル", "Custom": "カスタム", "Ready to Focus": "集中準備",
        "Tap Resume below": "下から再開", "Session Done": "集中完了", "+1 Done": "+1 達成",
        "Nice work — take five": "おつかれさま、ひと休みしましょう", "Focus task (optional)": "集中タスクを入力（任意）",
        "Recent Tasks": "最近のタスク", "On Break": "休憩時", "None": "ロックなし", "Lock Keys": "キーをロック",
        "Start Focus": "集中を開始", "Start Next Focus": "次の集中を開始", "Later": "あとで",
        "Start Break": "休憩を開始", "Another Round": "もう1セット", "Pause": "一時停止", "Resume Focus": "集中を再開",
        "End": "終了", "Ending…": "長押しで終了…", "End this focus session?": "この集中セッションを終了しますか？",
        "End Now": "終了する", "End Break": "休憩を終了", "+1 min": "+1分", "Max Added": "延長上限",
        "Break Over": "休憩終了", "Keyboard ready": "キーボード復帰",
        "Hands back — ready for the next focus round": "次の集中ラウンドを始めましょう",
        "7-Day Focus Stats": "過去 7 日間の集中統計",
        "Stretch your shoulders and rest your eyes": "肩と首を伸ばして目を休めましょう",
        "Full cycle done — take a real breather": "1サイクル完了！水分補給してリフレッシュ",
        "Look 20 ft away for 20s to relax your eyes": "6m 先を 20 秒眺めて目の疲れをほぐしましょう",
        "Stand up, walk around, and stretch your neck": "立ち上がって肩や首を軽く伸ばしましょう",
        "Look 20 ft into the distance to relax your eyes": "遠くを眺めて目をリラックスさせましょう",
        "Take a sip of water and hydrate": "コップ一杯の水を飲んでリフレッシュ",
        "Take three slow, deep breaths": "ゆっくり 3 回深呼吸しましょう",
        "While your keyboard naps, give the keys a quick wipe": "キーボードがお休み中に軽く拭いてみましょう",
        "Keyboard locked · Mouse active": "キーボードロック中 · マウス操作可能",
        "Paused for cleaning — resumes automatically": "清掃中は自動一時停止し、終了後に再開します",
        "Continue this focus session or end it?": "現在の集中セッションを続けますか？", "Continue": "続ける",
        "Focus Complete · +1": "集中完了 · +1",
        "Nice work! Start a short break or go another round.": "おつかれさま！短い休憩か次のセットへ進めます。",
        "Full cycle complete! Enjoy your long break.": "1サイクル完了！ゆっくり長い休憩を取りましょう。",
        "Keyboard unlocked. Ready for the next round?": "キーボードが復帰しました。次の集中を始めますか？",
        "Selected": "選択済み",
        "Press and hold for 1 second to unlock keyboard": "1秒長押しでロック解除",
        "Drag the handle all the way right to unlock keyboard": "右端までスライドしてロック解除",
        "Now": "今日", "On": "オン", "Preview": "試聴", "Cleaning Setup": "清掃設定",
        "Needs Access": "権限が必要", "Lock Ready": "ロック待機OK", "Mouse stays active": "マウスは使用可能",
        "Relax": "リラックス", "Keyboard locked": "キーボードロック中",
        "HID + Event Tap Active": "HID + イベント監視中", "Ready to wipe": "清掃できます",
        "Woodblock": "木魚", "Soft Tap": "ソフトタップ", "Bamboo": "竹音",
        "Singing Bowl": "シンギングボウル", "Soft Bell": "ソフトベル", "Triad Chime": "チャイム",
        "Bright Duo": "ブライト", "Marimba": "マリンバ", "Glass Bell": "グラスベル",
        "Brown": "ブラウン", "Rain": "雨音", "Cafe": "カフェ",
        "Volume": "音量", "Brightness": "輝度", "Mute": "消音", "Media": "メディア", "Function": "機能キー"
    ]

    private static let koMap: [String: String] = [
        "Auto": "시스템 따름", "Settings": "설정", "Back": "뒤로", "Clean": "청소", "Focus": "집중",
        "Ready": "준비됨", "Focusing": "집중 중", "Paused": "일시정지", "Done": "완료", "Break": "휴식 중", "Break Done": "휴식 종료",
        "Start Cleaning": "청소 시작", "Locking…": "잠그는 중…", "Checking Access…": "권한 확인 중…",
        "Get Ready": "잠금 준비", "Hands off keyboard": "키보드에서 손을 떼세요", "Cancel Lock": "취소",
        "Cleaning unavailable while break lock is active": "휴식 잠금 중에는 청소를 시작할 수 없습니다",
        "Hold Esc for 3s anytime to unlock": "언제든 Esc 3초 길게 눌러 긴급 해제",
        "Keep holding Esc to unlock…": "Esc를 계속 누르고 계세요…",
        "Permission Needed": "권한 필요", "Accessibility Required": "손쉬운 사용 권한 필요",
        "Grant access to safely block keystrokes": "안전한 키 입력 차단을 위해 권한을 허용하세요", "Grant Access": "권한 허용",
        "Settings › Privacy & Security › Accessibility": "시스템 설정 › 개인정보 보호 및 보안 › 손쉬운 사용",
        "Recheck": "다시 확인", "Visual Guide": "권한 가이드", "Permission Guide": "권한 설정 안내",
        "Waiting for permission…": "권한 허용 대기 중…", "Granted — closing automatically": "허용됨 — 자동으로 닫힙니다",
        "Accessibility": "손쉬운 사용", "Keyboard access enabled": "키보드 입력 제어가 허용됨",
        "Turn on the switch": "오른쪽 스위치를 켜세요", "Or drag app icon into Settings": "또는 앱 아이콘을 드래그",
        "Drag into System Settings list": "시스템 설정 목록으로 드래그하세요", "Show in Finder": "Finder에서 보기",
        "Find Keynap in Privacy & Security › Accessibility": "‘개인정보 보호 및 보안 › 손쉬운 사용’에서 Keynap 찾기",
        "Toggle it on, or drag the icon below into the list": "스위치를 켜거나 아래 아이콘을 목록으로 드래그하세요",
        "Switched on, but still not working?": "켰는데도 작동하지 않나요?",
        "1. Select the old Keynap entry and click '−' to remove it": "1. 기존 Keynap 항목을 선택하고 ‘−’로 제거",
        "2. Drag Keynap.app above back into the list and enable it": "2. 위 Keynap.app을 다시 목록으로 드래그해 활성화",
        "3. Click Recheck below to refresh permission status": "3. 아래 ‘다시 확인’을 클릭하세요",
        "Open Settings": "시스템 설정 열기", "Lock Failed": "잠금 실패", "Couldn't Lock Keyboard": "키보드를 잠글 수 없음",
        "Check permission and retry. Keyboard is not locked.": "권한을 확인한 후 다시 시도하세요.",
        "Accessibility Revoked": "손쉬운 사용 권한 해제됨",
        "Cleaning stopped safely and keyboard was restored.": "청소가 안전하게 종료되고 키보드가 복구되었습니다.",
        "Overlay Failed": "화면 덮개 실행 실패", "Lock was canceled safely. Please try again.": "잠금이 안전하게 취소되었습니다. 다시 시도하세요.",
        "Cleaning Mode": "청소 모드", "Keyboard": "키보드만", "Black": "검은 화면", "White": "흰 화면", "Gray": "회색 화면",
        "Keyboard Only": "키보드 전용", "Black Screen": "검은 화면", "White Screen": "흰 화면", "Gray Screen": "회색 화면",
        "Auto-Unlock": "자동 해제", "Manual": "수동", "30s": "30초", "1m": "1분", "2m": "2분", "5m": "5분",
        "Cleaning Tips": "청소 팁",
        "Use a slightly damp lint-free microfiber cloth.": "살짝 적신 극세사 천으로 부드럽게 닦으세요.",
        "Never spray liquid directly onto screen or keys.": "화면이나 키보드에 액체를 직접 분사하지 마세요.",
        "Black spots dust, white spots smudges, gray spots streaks.": "검은 화면은 먼지, 흰 화면은 지문, 회색은 얼룩 확인에 좋습니다.",
        "Time to clean": "청소할 시간", "Clean Reminder": "정기 청소 알림", "Off": "끔",
        "Not cleaned yet": "청소 기록 없음", "Cleaned today": "마지막 청소: 오늘", "Cleaned yesterday": "마지막 청소: 어제",
        "Slide to Unlock": "밀어서 잠금 해제", "Slide handle across track to unlock": "오른쪽으로 끝까지 밀어 오작동 방지",
        "Slide to unlock": "밀어서 키보드 잠금 해제", "Unlocked": "잠금 해제됨", "Slide to end break": "밀어서 휴식 종료 및 해제",
        "Slide to end focus": "밀어서 집중 종료", "Ended": "종료됨", "GitHub": "GitHub",
        "Keynap Update Available": "Keynap 새 버전 출시", "Download": "다운로드",
        "Approve in Login Items": "로그인 항목에서 승인 필요", "Starts automatically in menu bar on login": "로그인 시 메뉴 막대에서 자동 실행",
        "Manual unlock": "수동 해제", "Slide unlock": "슬라이드 해제",
        "Cleaning": "청소 중", "Locked": "잠김", "Keyboard Locked": "키보드 잠김",
        "Keyboard input locked · Mouse active": "키보드 잠김 · 마우스 사용 가능",
        "Remaining": "남은 시간", "Elapsed": "경과 시간", "Unlock Keyboard": "키보드 잠금 해제",
        "Hold 1s to Unlock": "1초 길게 눌러 해제", "Keep Holding…": "계속 누르세요…", "%d inputs blocked": "오입력 %d회 차단됨",
        "Keyboard Restored": "키보드 복구 완료", "Cleaning session ended": "청소 세션이 종료되었습니다",
        "General": "일반", "Sounds & Ambience": "사운드 및 배경음", "Permissions": "권한", "About": "정보",
        "Appearance": "화면 모드", "System": "시스템", "Light": "라이트", "Dark": "다크", "Language": "언어",
        "Launch at Login": "로그인 시 자동 실행", "Hide Dock Icon": "Dock 아이콘 숨기기", "Menu Bar": "메뉴 막대 표시",
        "Icon + Time": "아이콘+시간", "Icon Only": "아이콘만", "Toggle Panel": "패널 열기 단축키",
        "Start Cleaning Shortcut": "원키 청소 시작", "Press keys…": "단축키 입력…",
        "Use 2+ modifiers (include ⌃ or ⌘)": "보조 키를 2개 이상 조합해 주세요 (⌃ 또는 ⌘ 포함)",
        "Reserved common shortcut — add ⌃ or ⌥": "일반 단축키는 사용할 수 없습니다 (⌃ 또는 ⌥ 추가)",
        "Conflicts with another Keynap shortcut": "다른 Keynap 단축키와 충돌합니다",
        "Click keycap to customize (avoids common shortcuts)": "키캡을 클릭해 사용자 지정 (일반 단축키 자동 제외)",
        "Focus Start/Pause": "집중 시작/일시정지", "End Focus": "집중 종료", "Idle Auto-Pause": "자리 비움 자동 정지",
        "Auto-paused after idle timeout": "장시간 입력이 없어 자동으로 일시정지되었습니다",
        "Focus DND Sync": "집중 모드 연동", "Runs macOS Shortcut: Keynap Focus On / Off": "단축어 실행: Keynap Focus On / Off",
        "Sound Effects": "효과음", "Cue Volume": "효과음 볼륨", "Start Sound": "집중 시작음",
        "Focus Complete": "집중 완료음", "Break Complete": "휴식 종료음", "Last 10s Tick": "마지막 10초 초침 소리",
        "Focus Ambience": "집중 배경음", "Ambient Volume": "배경음 볼륨", "Quiet Hours (23–07)": "야간 무음 (23–07)",
        "Notifications": "시스템 알림", "Short Break": "짧은 휴식", "Long Break": "긴 휴식",
        "Long Break Every": "긴 휴식 간격", "Auto-Start Next": "다음 단계 자동 시작", "Break Action": "기본 휴식 동작",
        "Input Monitoring": "입력 모니터링", "Enabled": "허용됨", "Optional": "권장", "Check": "확인",
        "Version": "버전", "Check for Updates": "업데이트 확인", "Checking…": "확인 중…", "Up to date": "최신 버전",
        "Check failed": "확인 실패", "Floating Mini Pill": "데스크톱 미니 타이머", "Mini Pill": "미니창", "Sound": "배경음",
        "Website": "웹사이트", "Safety & Help": "안전 및 도움말", "Reset Defaults": "기본값 복원", "Quit Keynap": "Keynap 종료",
        "Mouse Unlock & Hold Esc 3s": "마우스 해제 & Esc 3초 길게 누르기",
        "Click Unlock anytime or hold physical Esc for 3 seconds for emergency release.": "언제든 마우스로 잠금을 해제하거나 Esc 키를 3초 길게 눌러 강제 복구할 수 있습니다.",
        "Hardware Keys Notice": "하드웨어 키 안내",
        "Power/Touch ID are kernel-managed; vendor-proprietary keyboard utilities may trigger actions outside macOS input.": "전원 키와 Touch ID는 시스템 커널이 직접 제어합니다.",
        "Automatic Safe Recovery": "자동 안전 복구",
        "All interception stops automatically on timer end, sleep/wake, or quit.": "타이머 종료, 잠자기 또는 앱 종료 시 모든 잠금이 자동 해제됩니다.",
        "Reset to Defaults?": "기본 설정으로 복원할까요?",
        "Resets cleaning options, appearance, audio, and focus timers to defaults.": "청소 설정, 화면 모드, 사운드 및 집중 타이머를 초기화합니다.",
        "Reset": "초기화", "Cancel": "취소", "Custom": "사용자 설정", "Ready to Focus": "집중 준비",
        "Tap Resume below": "아래에서 재개", "Session Done": "집중 완료", "+1 Done": "+1 완료",
        "Nice work — take five": "수고했어요, 잠시 쉬어가세요", "Focus task (optional)": "집중 작업 입력 (선택)",
        "Recent Tasks": "최근 작업", "On Break": "휴식 시", "None": "잠금 안 함", "Lock Keys": "키보드 잠금",
        "Start Focus": "집중 시작", "Start Next Focus": "다음 집중 시작", "Later": "나중에",
        "Start Break": "휴식 시작", "Another Round": "한 번 더", "Pause": "일시정지", "Resume Focus": "집중 재개",
        "End": "종료", "Ending…": "길게 눌러 종료…", "End this focus session?": "현재 집중 세션을 종료할까요?",
        "End Now": "종료", "End Break": "휴식 종료", "+1 min": "+1분", "Max Added": "연장 한도",
        "Break Over": "휴식 종료", "Keyboard ready": "키보드 복구됨",
        "Hands back — ready for the next focus round": "다음 집중 라운드를 시작할 준비가 되었습니다",
        "7-Day Focus Stats": "최근 7일 집중 통계",
        "Stretch your shoulders and rest your eyes": "어깨를 펴고 먼 곳을 바라보며 눈을 쉬세요",
        "Full cycle done — take a real breather": "한 사이클 완료! 물 한 잔 마시고 쉬어가세요",
        "Look 20 ft away for 20s to relax your eyes": "6m 밖을 20초간 바라보며 눈의 피로를 푸세요",
        "Stand up, walk around, and stretch your neck": "잠시 일어나 목과 어깨를 스트레칭하세요",
        "Look 20 ft into the distance to relax your eyes": "멀리 바라보며 눈의 긴장을 풀어주세요",
        "Take a sip of water and hydrate": "따뜻한 물 한 모금으로 수분을 보충하세요",
        "Take three slow, deep breaths": "천천히 세 번 깊게 숨을 들이쉬세요",
        "While your keyboard naps, give the keys a quick wipe": "키보드가 쉬는 동안 키캡을 가볍게 닦아보세요",
        "Keyboard locked · Mouse active": "키보드 잠김 · 마우스 사용 가능",
        "Paused for cleaning — resumes automatically": "청소 중 자동 일시정지되며 종료 후 재개됩니다",
        "Continue this focus session or end it?": "현재 집중 세션을 계속할까요?", "Continue": "계속하기",
        "Focus Complete · +1": "집중 완료 · +1",
        "Nice work! Start a short break or go another round.": "수고하셨습니다! 짧은 휴식을 시작하거나 한 번 더 집중하세요.",
        "Full cycle complete! Enjoy your long break.": "전체 사이클 완료! 긴 휴식을 즐기세요.",
        "Keyboard unlocked. Ready for the next round?": "키보드가 복구되었습니다. 다음 집중을 시작할까요?",
        "Selected": "선택됨",
        "Press and hold for 1 second to unlock keyboard": "1초간 길게 눌러 잠금 해제",
        "Drag the handle all the way right to unlock keyboard": "오른쪽 끝까지 밀어 잠금 해제",
        "Now": "오늘", "On": "켜짐", "Preview": "미리듣기", "Cleaning Setup": "청소 설정",
        "Needs Access": "권한 필요", "Lock Ready": "잠금 준비됨", "Mouse stays active": "마우스 활성 유지",
        "Relax": "휴식", "Keyboard locked": "키보드 잠김",
        "HID + Event Tap Active": "HID + 시스템 이벤트 차단 중", "Ready to wipe": "청소 준비됨",
        "Woodblock": "목탁", "Soft Tap": "소프트 탭", "Bamboo": "대나무",
        "Singing Bowl": "싱잉볼", "Soft Bell": "부드러운 종", "Triad Chime": "차임벨",
        "Bright Duo": "밝은 투톤", "Marimba": "마림바", "Glass Bell": "유리종",
        "Brown": "브라운", "Rain": "빗소리", "Cafe": "카페",
        "Volume": "볼륨", "Brightness": "밝기", "Mute": "음소거", "Media": "미디어", "Function": "기능키"
    ]

    private static let esMap: [String: String] = [
        "Auto": "Automático", "Settings": "Ajustes", "Back": "Atrás", "Clean": "Limpiar", "Focus": "Enfoque",
        "Ready": "Listo", "Focusing": "Enfocando", "Paused": "Pausado", "Done": "Hecho", "Break": "Descanso", "Break Done": "Fin pausa",
        "Start Cleaning": "Iniciar limpieza", "Locking…": "Bloqueando…", "Cancel Lock": "Cancelar",
        "Hold Esc for 3s anytime to unlock": "Mantén Esc 3s para desbloquear siempre",
        "Cleaning Mode": "Modo de limpieza", "Keyboard": "Teclado", "Black": "Negro", "White": "Blanco", "Gray": "Gris",
        "Keyboard Only": "Solo teclado", "Black Screen": "Pantalla negra", "White Screen": "Pantalla blanca", "Gray Screen": "Pantalla gris",
        "Auto-Unlock": "Autodesbloqueo", "Manual": "Manual", "Cleaning Tips": "Consejos de limpieza",
        "Slide to Unlock": "Deslizar para desbloquear", "Slide handle across track to unlock": "Desliza a la derecha para evitar toques",
        "Slide to unlock": "Desliza para desbloquear", "Unlocked": "Desbloqueado", "Slide to end break": "Desliza para terminar pausa",
        "Slide to end focus": "Desliza para terminar enfoque", "Ended": "Finalizado",
        "Keyboard Locked": "Teclado bloqueado", "Keyboard input locked · Mouse active": "Teclado bloqueado · Ratón activo",
        "Remaining": "Restante", "Elapsed": "Transcurrido", "Unlock Keyboard": "Desbloquear teclado",
        "General": "General", "Sounds & Ambience": "Sonidos y ambiente", "Permissions": "Permisos", "About": "Acerca de",
        "Appearance": "Apariencia", "System": "Sistema", "Light": "Claro", "Dark": "Oscuro", "Language": "Idioma",
        "Launch at Login": "Abrir al iniciar sesión", "Hide Dock Icon": "Ocultar icono del Dock", "Menu Bar": "Barra de menús",
        "Notifications": "Notificaciones", "Short Break": "Pausa corta", "Long Break": "Pausa larga",
        "Check for Updates": "Buscar actualizaciones", "Up to date": "Actualizado", "Download": "Descargar",
        "Safety & Help": "Seguridad y ayuda", "Reset Defaults": "Restablecer", "Quit Keynap": "Salir de Keynap",
        "Custom": "Custom", "Ready to Focus": "Listo para enfocar", "On Break": "En descanso", "None": "Sin bloqueo",
        "Lock Keys": "Bloquear teclas", "Start Focus": "Iniciar enfoque", "Start Next Focus": "Siguiente enfoque",
        "Start Break": "Iniciar pausa", "Another Round": "Otra ronda", "Pause": "Pausar", "Resume Focus": "Reanudar",
        "End": "Terminar", "End Break": "Terminar pausa", "Cancel": "Cancelar", "Cleaning Setup": "Configuración",
        "Mouse stays active": "Ratón activo", "Lock Ready": "Listo", "Preview": "Probar",
        "Brown": "Marrón", "Rain": "Lluvia", "Cafe": "Café", "Off": "No", "On": "Sí", "Now": "Hoy"
    ]

    private static let frMap: [String: String] = [
        "Auto": "Auto", "Settings": "Réglages", "Back": "Retour", "Clean": "Nettoyer", "Focus": "Focus",
        "Ready": "Prêt", "Focusing": "En focus", "Paused": "En pause", "Done": "Terminé", "Break": "Pause", "Break Done": "Fin pause",
        "Start Cleaning": "Lancer le nettoyage", "Locking…": "Verrouillage…", "Cancel Lock": "Annuler",
        "Hold Esc for 3s anytime to unlock": "Maintenez Échap 3s pour déverrouiller",
        "Cleaning Mode": "Mode de nettoyage", "Keyboard": "Clavier", "Black": "Noir", "White": "Blanc", "Gray": "Gris",
        "Keyboard Only": "Clavier seul", "Black Screen": "Écran noir", "White Screen": "Écran blanc", "Gray Screen": "Écran gris",
        "Auto-Unlock": "Déverrouillage auto", "Manual": "Manuel", "Cleaning Tips": "Conseils de nettoyage",
        "Slide to Unlock": "Glisser pour déverrouiller", "Slide handle across track to unlock": "Glissez vers la droite pour déverrouiller",
        "Slide to unlock": "Glisser pour déverrouiller", "Unlocked": "Déverrouillé", "Slide to end break": "Glisser pour finir la pause",
        "Slide to end focus": "Glisser pour arrêter le focus", "Ended": "Terminé",
        "Keyboard Locked": "Clavier verrouillé", "Keyboard input locked · Mouse active": "Clavier bloqué · Souris active",
        "Remaining": "Restant", "Elapsed": "Écoulé", "Unlock Keyboard": "Déverrouiller",
        "General": "Général", "Sounds & Ambience": "Sons et ambiance", "Permissions": "Autorisations", "About": "À propos",
        "Appearance": "Apparence", "System": "Système", "Light": "Clair", "Dark": "Sombre", "Language": "Langue",
        "Launch at Login": "Lancer au démarrage", "Hide Dock Icon": "Masquer l’icône du Dock", "Menu Bar": "Barre de menus",
        "Notifications": "Notifications", "Short Break": "Pause courte", "Long Break": "Pause longue",
        "Check for Updates": "Vérifier les mises à jour", "Up to date": "À jour", "Download": "Télécharger",
        "Safety & Help": "Sécurité et aide", "Reset Defaults": "Réinitialiser", "Quit Keynap": "Quitter Keynap",
        "Custom": "Perso", "Ready to Focus": "Prêt à se concentrer", "On Break": "En pause", "None": "Aucun",
        "Lock Keys": "Verrouiller", "Start Focus": "Démarrer le focus", "Start Next Focus": "Focus suivant",
        "Start Break": "Démarrer la pause", "Another Round": "Autre cycle", "Pause": "Pause", "Resume Focus": "Reprendre",
        "End": "Arrêter", "End Break": "Finir la pause", "Cancel": "Annuler", "Cleaning Setup": "Nettoyage",
        "Mouse stays active": "Souris active", "Lock Ready": "Prêt", "Preview": "Écouter",
        "Brown": "Brun", "Rain": "Pluie", "Cafe": "Café", "Off": "Non", "On": "Oui", "Now": "Auj."
    ]

    private static let deMap: [String: String] = [
        "Auto": "System", "Settings": "Einstellungen", "Back": "Zurück", "Clean": "Reinigen", "Focus": "Fokus",
        "Ready": "Bereit", "Focusing": "Fokus aktiv", "Paused": "Pausiert", "Done": "Fertig", "Break": "Pause", "Break Done": "Pause vorbei",
        "Start Cleaning": "Reinigung starten", "Locking…": "Sperren…", "Cancel Lock": "Abbrechen",
        "Hold Esc for 3s anytime to unlock": "Esc 3s gedrückt halten zum Entsperren",
        "Cleaning Mode": "Reinigungsmodus", "Keyboard": "Tastatur", "Black": "Schwarz", "White": "Weiß", "Gray": "Grau",
        "Keyboard Only": "Nur Tastatur", "Black Screen": "Schwarzbild", "White Screen": "Weißbild", "Gray Screen": "Graubild",
        "Auto-Unlock": "Auto-Entsperren", "Manual": "Manuell", "Cleaning Tips": "Reinigungstipps",
        "Slide to Unlock": "Zum Entsperren schieben", "Slide handle across track to unlock": "Regler nach rechts schieben",
        "Slide to unlock": "Zum Entsperren schieben", "Unlocked": "Entsperrt", "Slide to end break": "Schieben: Pause beenden",
        "Slide to end focus": "Schieben: Fokus beenden", "Ended": "Beendet",
        "Keyboard Locked": "Tastatur gesperrt", "Keyboard input locked · Mouse active": "Tastatur gesperrt · Maus aktiv",
        "Remaining": "Verbleibend", "Elapsed": "Vergangen", "Unlock Keyboard": "Entsperren",
        "General": "Allgemein", "Sounds & Ambience": "Töne & Ambiente", "Permissions": "Berechtigungen", "About": "Über",
        "Appearance": "Erscheinungsbild", "System": "System", "Light": "Hell", "Dark": "Dunkel", "Language": "Sprache",
        "Launch at Login": "Bei Anmeldung starten", "Hide Dock Icon": "Dock-Symbol ausblenden", "Menu Bar": "Menüleiste",
        "Notifications": "Mitteilungen", "Short Break": "Kurze Pause", "Long Break": "Lange Pause",
        "Check for Updates": "Nach Updates suchen", "Up to date": "Aktuell", "Download": "Laden",
        "Safety & Help": "Sicherheit & Hilfe", "Reset Defaults": "Zurücksetzen", "Quit Keynap": "Keynap beenden",
        "Custom": "Eigen", "Ready to Focus": "Bereit für Fokus", "On Break": "In der Pause", "None": "Aus",
        "Lock Keys": "Tasten sperren", "Start Focus": "Fokus starten", "Start Next Focus": "Nächster Fokus",
        "Start Break": "Pause starten", "Another Round": "Noch eine Runde", "Pause": "Pause", "Resume Focus": "Fortsetzen",
        "End": "Beenden", "End Break": "Pause beenden", "Cancel": "Abbrechen", "Cleaning Setup": "Reinigung",
        "Mouse stays active": "Maus bleibt aktiv", "Lock Ready": "Bereit", "Preview": "Test",
        "Brown": "Braun", "Rain": "Regen", "Cafe": "Café", "Off": "Aus", "On": "Ein", "Now": "Heute"
    ]
}
