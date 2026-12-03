import Foundation

enum AppLanguage: String, CaseIterable, Identifiable, Equatable {
    case system
    case zh
    case en

    var id: String { rawValue }

    var label: String {
        switch self {
        case .system: return L10n.t("系统", "Auto")
        case .zh: return "中文"
        case .en: return "EN"
        }
    }
}

/// Bilingual localization (Simplified Chinese & English) with live preference switching
/// and strict 360pt width calibration (zero truncation or accidental line wrap).
enum L10n {
    nonisolated(unsafe) static var languageOverride: AppLanguage? = nil

    private static let systemIsZH: Bool = {
        guard let first = Locale.preferredLanguages.first?.lowercased() else { return false }
        return first.hasPrefix("zh")
    }()

    static var isZH: Bool {
        if let override = languageOverride {
            switch override {
            case .zh: return true
            case .en: return false
            case .system: return systemIsZH
            }
        }
        return systemIsZH
    }

    static func t(_ zh: String, _ en: String) -> String {
        isZH ? zh : en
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
        t("继续按住 Esc 解锁 · \(seconds)s", "Hold Esc to unlock · \(seconds)s")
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
        t("\(days) 天", "\(days)d")
    }
    static func lastCleanedText(daysAgo: Int?) -> String {
        guard let d = daysAgo else { return t("尚未清洁", "Not cleaned yet") }
        if d == 0 { return t("上次清洁：今天", "Cleaned today") }
        if d == 1 { return t("上次清洁：昨天", "Cleaned yesterday") }
        return t("上次清洁：\(d) 天前", "Cleaned \(d)d ago")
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
        t("发现新版 v\(version)，点击查看更新并下载。", "Version v\(version) is available. Click to download.")
    }
    static var notifActionDownloadUpdate: String { t("前往下载", "Download") }
    static var launchAtLoginNeedsApproval: String { t("需在登录项允许", "Approve in Login Items") }
    static var launchAtLoginEnabledSub: String { t("登录 macOS 时自动在菜单栏启动", "Starts automatically in menu bar on login") }

    static func cleaningSummary(mode: CleaningMode, duration: AutoUnlockDuration, hold: Bool) -> String {
        var parts = [mode.label]
        if duration.isTimed {
            parts.append(t("\(duration.label)自动解锁", "\(duration.label) auto-unlock"))
        } else {
            parts.append(t("手动解锁", "Manual unlock"))
        }
        if hold {
            parts.append(t("滑动解锁", "Slide unlock"))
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
    static var globalShortcutFocusLabel: String { t("开始/暂停专注", "Focus Start/Pause") }
    static var globalShortcutEndFocusLabel: String { t("结束当前专注", "End Focus") }
    static var idleAutoPauseLabel: String { t("空闲自动暂停", "Idle Auto-Pause") }
    static var idleAutoPauseOff: String { t("关闭", "Off") }
    static func idleMinutesLabel(_ m: Int) -> String { t("\(m) 分", "\(m)m") }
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
        t("\(m) 分钟", "\(m) min")
    }
    static func roundsText(_ n: Int) -> String {
        t("每 \(n) 轮", "\(n) rounds")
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
    static func updateAvailableBadge(_ ver: String) -> String { t("有新版 v\(ver)", "v\(ver) available") }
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

    // MARK: - Pomodoro Focus Tab (Fixed 3-line Ring Labels + Controls + Weekly Stats)
    static var presetCustom: String { t("自定义", "Custom") }
    static var presetEyeCare: String { t("20-20", "20-20") }
    static var ringReadyFocus: String { t("准备专注", "Ready to Focus") }
    static func ringBreakPreview(minutes: Int) -> String {
        t("休息 \(minutes) 分钟", "\(minutes) min break")
    }
    static func ringBreakPreviewSeconds(_ seconds: Int) -> String {
        if seconds < 60 {
            return t("护眼远眺 \(seconds) 秒", "Look away \(seconds)s")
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
        t("+1 分钟 (\(remaining))", "+1 min (\(remaining))")
    }
    static var addOneMinLimitReached: String { t("已达延时上限", "Max Added") }
    static var breakEndedStatus: String { t("休息结束", "Break Over") }
    static var breakEndedClock: String { t("已解锁", "Ready") }
    static var breakEndedSub: String { t("键盘已恢复", "Keyboard ready") }
    static var breakEndedCaption: String { t("手回键盘，开启下一轮专注", "Hands back — ready for the next focus round") }
    static var earlyUnlockBtn: String { t("结束休息", "End Break") }
    static var cancelPreLockBtn: String { t("取消锁定", "Cancel Lock") }

    static func pomodoroStepLabel(current: Int, total: Int) -> String {
        t("第 \(current) / \(total) 个番茄", "Pomodoro \(current) of \(total)")
    }

    static func pomodoroDotsTooltip(completed: Int, active: Bool, total: Int) -> String {
        if active {
            return t("已完成 \(completed) 个，进行中 1 个，共 \(total) 个后长休息", "\(completed) done, 1 active · Long break after \(total)")
        }
        return t("本轮已完成 \(completed) / \(total) 个，满 \(total) 个进入长休息", "\(completed) of \(total) done · Long break after \(total)")
    }

    static func todayStatsText(count: Int, minutes: Int) -> String {
        if minutes >= 60 {
            let h = minutes / 60
            let m = minutes % 60
            if m == 0 {
                return t("今日 \(count) 个番茄 · 专注 \(h) 小时", "Today: \(count) pomodoros · \(h)h")
            }
            return t("今日 \(count) 个番茄 · 专注 \(h) 小时 \(m) 分", "Today: \(count) pomodoros · \(h)h \(m)m")
        }
        return t("今日 \(count) 个番茄 · 专注 \(minutes) 分钟", "Today: \(count) pomodoros · \(minutes)m")
    }

    static var weeklyStatsTitle: String { t("近 7 日专注统计", "7-Day Focus Stats") }
    static func streakDaysText(_ days: Int) -> String {
        t("连续 \(days) 天", "\(days)-day streak")
    }
    static func weeklyTotalText(count: Int, minutes: Int) -> String {
        let h = minutes / 60
        let m = minutes % 60
        if h > 0 {
            return t("本周 \(count) 番茄 · \(h)h \(m)m", "7d: \(count) total · \(h)h \(m)m")
        }
        return t("本周 \(count) 番茄 · \(minutes) 分钟", "7d: \(count) total · \(minutes)m")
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
            return t("\(seconds) 秒后开启黑屏锁定", "Black screen lock in \(seconds)s")
        }
        return t("\(seconds) 秒后锁定键盘", "Locking keyboard in \(seconds)s")
    }

    static var pausedByCleaningNote: String { t("清洁期间已自动暂停，结束后自动恢复", "Paused for cleaning — resumes automatically") }
    static func sleepRecoveryTitle(minutes: Int) -> String {
        t("电脑休眠了 \(minutes) 分钟", "Mac slept for \(minutes) min")
    }
    static var sleepRecoverySubtitle: String {
        t("是否继续当前专注会话？", "Continue this focus session or end it?")
    }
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
}
