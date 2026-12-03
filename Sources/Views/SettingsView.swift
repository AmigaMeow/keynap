import SwiftUI

/// Redesigned Inset Grouped Settings Page (fixed 360pt width).
/// Sections: 通用 / 专注 / 音效与背景音 / 权限 / 关于.
struct SettingsView: View {
    @ObservedObject var viewModel: CleaningViewModel
    @ObservedObject var focusViewModel: FocusViewModel
    @ObservedObject var updateChecker: AppUpdateChecker
    var unclippedForSnapshot: Bool = false
    @State private var showResetConfirm: Bool = false
    @State private var cleanShortcutError: String? = nil

    init(
        viewModel: CleaningViewModel,
        focusViewModel: FocusViewModel,
        updateChecker: AppUpdateChecker? = nil,
        unclippedForSnapshot: Bool = false
    ) {
        self.viewModel = viewModel
        self.focusViewModel = focusViewModel
        self.updateChecker = updateChecker ?? AppUpdateChecker()
        self.unclippedForSnapshot = unclippedForSnapshot
    }

    var body: some View {
        if viewModel.isShowingSafetyDetail {
            SafetyHelpDetailView(
                onBack: {
                    withAnimation(QPAnimation.stateTransition) {
                        viewModel.isShowingSafetyDetail = false
                    }
                }
            )
        } else {
            mainSettingsContent
        }
    }

    private var mainSettingsContent: some View {
        VStack(alignment: .leading, spacing: 0) {
            SubPageHeaderView(
                title: L10n.settingsTitle,
                trailingText: "v\((Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "2.3.0")",
                isEdgeToEdgeChrome: true
            ) {
                viewModel.closeSettings()
            }

            if unclippedForSnapshot {
                settingsCardsStack
                    .padding(.horizontal, QPLayout.outerPadding)
                    .padding(.vertical, 12)
            } else {
                ScrollView(.vertical, showsIndicators: false) {
                    settingsCardsStack
                        .padding(.horizontal, QPLayout.outerPadding)
                        .padding(.vertical, 12)
                }
                .frame(maxHeight: QPLayout.settingsMaxHeight)
            }
        }
        .alert(L10n.resetConfirmTitle, isPresented: $showResetConfirm) {
            Button(L10n.cancel, role: .cancel) {}
            Button(L10n.resetConfirmAction, role: .destructive) {
                viewModel.resetDefaults()
            }
        } message: {
            Text(L10n.resetConfirmBody)
        }
    }

    private var settingsCardsStack: some View {
        VStack(alignment: .leading, spacing: QPLayout.cardSpacing) {
            // 1. 通用 (General)
            sectionHeader(L10n.sectionGeneral)
            InsetGroupedCard(horizontalPadding: 14, verticalPadding: 10) {
                VStack(spacing: 0) {
                    // Appearance
                    HStack(spacing: 8) {
                        rowLabel(L10n.appearanceLabel)
                        Spacer(minLength: 6)
                        HStack(spacing: 4) {
                            ForEach(AppearanceMode.allCases) { item in
                                SelectableOptionPill(
                                    title: item.label,
                                    isSelected: viewModel.appearance == item,
                                    accentColor: QPColor.brandPrimary,
                                    accentSurface: QPColor.brandSurface,
                                    height: 26,
                                    fontSize: 11
                                ) {
                                    withAnimation(QPAnimation.hover) {
                                        viewModel.appearance = item
                                    }
                                }
                                .frame(width: 54)
                            }
                        }
                    }
                    .padding(.vertical, 4)

                    InsetGroupedDivider(verticalPadding: 8)

                    // Language (Auto + Global 8 Languages machined keycap dropdown)
                    HStack(spacing: 8) {
                        rowLabel(L10n.languageLabel)
                        Spacer(minLength: 6)
                        Menu {
                            ForEach(AppLanguage.allCases) { lang in
                                Button(action: {
                                    withAnimation(QPAnimation.hover) {
                                        viewModel.appLanguage = lang
                                    }
                                }) {
                                    HStack {
                                        Text(lang.label)
                                        if viewModel.appLanguage == lang {
                                            Image(systemName: "checkmark")
                                        }
                                    }
                                }
                            }
                        } label: {
                            HStack(spacing: 6) {
                                Text(viewModel.appLanguage.label)
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .foregroundColor(QPColor.textPrimary)
                                    .lineLimit(1)
                                Image(systemName: "chevron.up.chevron.down")
                                    .font(.system(size: 9.5, weight: .semibold))
                                    .foregroundColor(QPColor.textMuted)
                            }
                            .padding(.horizontal, 10)
                            .frame(height: 27)
                            .background(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(QPColor.keycapBg)
                                    .shadow(color: QPColor.cardShadow, radius: 0.6, x: 0, y: 0.7)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .stroke(QPColor.keycapBorder, lineWidth: 0.85)
                            )
                        }
                        .menuStyle(.borderlessButton)
                        .menuIndicator(.hidden)
                        .fixedSize()
                    }
                    .padding(.vertical, 4)

                    InsetGroupedDivider(verticalPadding: 8)

                    VStack(alignment: .leading, spacing: 4) {
                        toggleRow(L10n.launchAtLoginLabel, isOn: $viewModel.launchAtLogin, tint: QPColor.brandPrimary)
                        if viewModel.launchAtLoginRequiresApproval {
                            Button(action: { LaunchAtLoginManager.openLoginItemsSettings() }) {
                                HStack(spacing: 4) {
                                    Image(systemName: "exclamationmark.circle")
                                        .font(.system(size: 10.5, weight: .semibold))
                                    Text(L10n.launchAtLoginNeedsApproval)
                                        .font(.system(size: 11, weight: .semibold))
                                    Image(systemName: "arrow.up.right")
                                        .font(.system(size: 9.5, weight: .semibold))
                                }
                                .foregroundColor(QPColor.warning)
                            }
                            .buttonStyle(.plain)
                            .padding(.bottom, 2)
                        } else if viewModel.launchAtLogin {
                            Text(L10n.launchAtLoginEnabledSub)
                                .font(.system(size: 10.5, weight: .regular))
                                .foregroundColor(QPColor.textMuted)
                                .padding(.bottom, 2)
                        }
                    }

                    InsetGroupedDivider(verticalPadding: 8)

                    toggleRow(L10n.hideDockIconLabel, isOn: $viewModel.hideDockIcon, tint: QPColor.brandPrimary)

                    InsetGroupedDivider(verticalPadding: 8)

                    // Menu Bar Display
                    HStack(spacing: 8) {
                        rowLabel(L10n.menuBarDisplayLabel)
                        Spacer(minLength: 6)
                        HStack(spacing: 4) {
                            ForEach(MenuBarDisplayMode.allCases) { mode in
                                SelectableOptionPill(
                                    title: mode.label,
                                    isSelected: viewModel.menuBarDisplayMode == mode,
                                    accentColor: QPColor.brandPrimary,
                                    accentSurface: QPColor.brandSurface,
                                    height: 26,
                                    fontSize: 11
                                ) {
                                    withAnimation(QPAnimation.hover) {
                                        viewModel.menuBarDisplayMode = mode
                                    }
                                }
                                .frame(width: 78)
                            }
                        }
                    }
                    .padding(.vertical, 4)

                    InsetGroupedDivider(verticalPadding: 8)

                    // User-Customizable Global Shortcut: Start Cleaning (default ⌃⌥⌘C, avoids common shortcuts)
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 8) {
                            rowLabel(L10n.globalShortcutCleanLabel)
                            ShortcutRecorderKeycap(
                                shortcut: $viewModel.cleanShortcut,
                                accentColor: QPColor.accentClean,
                                onRecordingStateChanged: { recording in
                                    viewModel.onShortcutRecordingChanged?(recording)
                                },
                                onShortcutCommitted: { _ in
                                    if !viewModel.cleanShortcutEnabled {
                                        viewModel.cleanShortcutEnabled = true
                                    }
                                },
                                onValidationError: { msg in
                                    withAnimation(QPAnimation.hover) {
                                        cleanShortcutError = msg
                                    }
                                }
                            )
                            Spacer(minLength: 6)
                            QuietSwitch(isOn: $viewModel.cleanShortcutEnabled, tint: QPColor.accentClean)
                        }
                        .padding(.vertical, 4)

                        if let err = cleanShortcutError {
                            Text(err)
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundColor(QPColor.warning)
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(.bottom, 2)
                        } else {
                            Text(L10n.shortcutClickToRecordHint)
                                .font(.system(size: 10.5, weight: .regular))
                                .foregroundColor(QPColor.textMuted)
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(.bottom, 2)
                        }
                    }

                    InsetGroupedDivider(verticalPadding: 8)

                    // Global Shortcut: Panel (⌥⌘K)
                    shortcutToggleRow(
                        label: L10n.globalShortcutPanelLabel,
                        badge: GlobalHotKeyManager.panelDisplayShortcut,
                        isOn: $viewModel.globalShortcutEnabled,
                        tint: QPColor.brandPrimary
                    )

                    InsetGroupedDivider(verticalPadding: 8)

                    // Global Shortcut: Focus Start/Pause (⌥⌘P)
                    shortcutToggleRow(
                        label: L10n.globalShortcutFocusLabel,
                        badge: GlobalHotKeyManager.focusDisplayShortcut,
                        isOn: $viewModel.focusShortcutEnabled,
                        tint: QPColor.accentFocus
                    )

                    InsetGroupedDivider(verticalPadding: 8)

                    // Global Shortcut: End Focus (⌥⌘E)
                    shortcutToggleRow(
                        label: L10n.globalShortcutEndFocusLabel,
                        badge: GlobalHotKeyManager.endFocusDisplayShortcut,
                        isOn: $viewModel.endFocusShortcutEnabled,
                        tint: QPColor.accentFocus
                    )

                    InsetGroupedDivider(verticalPadding: 8)

                    // Periodic Cleaning Reminder (Off / 7d / 14d / 30d)
                    VStack(alignment: .leading, spacing: 6) {
                        rowLabel(L10n.cleaningReminderLabel)
                        HStack(spacing: 5) {
                            ForEach([0, 7, 14, 30], id: \.self) { days in
                                SelectableOptionPill(
                                    title: days == 0 ? L10n.cleaningReminderOff : L10n.cleaningReminderDaysLabel(days),
                                    isSelected: viewModel.cleaningReminderDays == days,
                                    accentColor: QPColor.accentClean,
                                    accentSurface: QPColor.cleanSurface,
                                    height: 26,
                                    fontSize: 11
                                ) {
                                    withAnimation(QPAnimation.hover) {
                                        viewModel.cleaningReminderDays = days
                                    }
                                }
                            }
                        }
                    }
                    .padding(.vertical, 2)

                    InsetGroupedDivider(verticalPadding: 8)

                    // macOS Focus / Do Not Disturb via Shortcuts
                    VStack(alignment: .leading, spacing: 3) {
                        toggleRow(L10n.dndIntegrationLabel, isOn: $viewModel.dndIntegrationEnabled, tint: QPColor.accentFocus)
                        Text(L10n.dndIntegrationHint)
                            .font(.system(size: 10.5, weight: .regular))
                            .foregroundColor(QPColor.textMuted)
                            .lineLimit(1)
                            .minimumScaleFactor(0.84)
                            .padding(.bottom, 2)
                    }
                }
            }

            // 2. 专注 (Focus)
            sectionHeader(L10n.sectionFocus)
            InsetGroupedCard(horizontalPadding: 14, verticalPadding: 10) {
                VStack(spacing: 0) {
                    stepperRow(
                        label: L10n.focusDurationLabel,
                        valueText: L10n.minutesText(focusViewModel.customFocusMinutes),
                        canDecrement: focusViewModel.customFocusMinutes > 5,
                        canIncrement: focusViewModel.customFocusMinutes < 120,
                        onDecrement: {
                            focusViewModel.selectedPreset = .custom
                            focusViewModel.customFocusMinutes -= 5
                        },
                        onIncrement: {
                            focusViewModel.selectedPreset = .custom
                            focusViewModel.customFocusMinutes += 5
                        }
                    )

                    InsetGroupedDivider(verticalPadding: 8)

                    stepperRow(
                        label: L10n.shortBreakDurationLabel,
                        valueText: L10n.minutesText(focusViewModel.customShortBreakMinutes),
                        canDecrement: focusViewModel.customShortBreakMinutes > 1,
                        canIncrement: focusViewModel.customShortBreakMinutes < 30,
                        onDecrement: {
                            focusViewModel.selectedPreset = .custom
                            focusViewModel.customShortBreakMinutes -= 1
                        },
                        onIncrement: {
                            focusViewModel.selectedPreset = .custom
                            focusViewModel.customShortBreakMinutes += 1
                        }
                    )

                    InsetGroupedDivider(verticalPadding: 8)

                    stepperRow(
                        label: L10n.longBreakDurationLabel,
                        valueText: L10n.minutesText(focusViewModel.longBreakMinutes),
                        canDecrement: focusViewModel.longBreakMinutes > 5,
                        canIncrement: focusViewModel.longBreakMinutes < 60,
                        onDecrement: { focusViewModel.longBreakMinutes -= 5 },
                        onIncrement: { focusViewModel.longBreakMinutes += 5 }
                    )

                    InsetGroupedDivider(verticalPadding: 8)

                    stepperRow(
                        label: L10n.longBreakIntervalLabel,
                        valueText: L10n.roundsText(focusViewModel.longBreakInterval),
                        canDecrement: focusViewModel.longBreakInterval > 2,
                        canIncrement: focusViewModel.longBreakInterval < 8,
                        onDecrement: { focusViewModel.longBreakInterval -= 1 },
                        onIncrement: { focusViewModel.longBreakInterval += 1 }
                    )

                    InsetGroupedDivider(verticalPadding: 8)

                    toggleRow(L10n.autoStartNextLabel, isOn: $focusViewModel.autoStartNextRound, tint: QPColor.accentFocus)

                    InsetGroupedDivider(verticalPadding: 8)

                    toggleRow(L10n.notificationsLabel, isOn: $viewModel.notificationsEnabled, tint: QPColor.accentFocus)

                    InsetGroupedDivider(verticalPadding: 8)

                    toggleRow(L10n.floatingPillToggleLabel, isOn: $focusViewModel.showFloatingFocusPill, tint: QPColor.accentFocus)

                    InsetGroupedDivider(verticalPadding: 8)

                    // Idle Auto-Pause (Off / 5m / 10m / 15m)
                    VStack(alignment: .leading, spacing: 6) {
                        rowLabel(L10n.idleAutoPauseLabel)
                        HStack(spacing: 5) {
                            ForEach([0, 5, 10, 15], id: \.self) { mins in
                                SelectableOptionPill(
                                    title: mins == 0 ? L10n.idleAutoPauseOff : L10n.idleMinutesLabel(mins),
                                    isSelected: focusViewModel.idleAutoPauseMinutes == mins,
                                    accentColor: QPColor.accentFocus,
                                    accentSurface: QPColor.focusSurface,
                                    height: 26,
                                    fontSize: 11
                                ) {
                                    withAnimation(QPAnimation.hover) {
                                        focusViewModel.idleAutoPauseMinutes = mins
                                    }
                                }
                            }
                        }
                    }
                    .padding(.vertical, 2)

                    InsetGroupedDivider(verticalPadding: 8)

                    VStack(alignment: .leading, spacing: 8) {
                        rowLabel(L10n.defaultBreakBehaviorLabel)
                        HStack(spacing: 6) {
                            ForEach(BreakBehavior.allCases) { behavior in
                                SelectableOptionPill(
                                    title: behavior.label,
                                    isSelected: focusViewModel.breakBehavior == behavior,
                                    accentColor: QPColor.accentFocus,
                                    accentSurface: QPColor.focusSurface,
                                    height: 28,
                                    fontSize: 11
                                ) {
                                    withAnimation(QPAnimation.hover) {
                                        focusViewModel.breakBehavior = behavior
                                    }
                                }
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }
            }

            // 3. 音效与背景音 (Sounds & Ambience)
            sectionHeader(L10n.sectionAudio)
            InsetGroupedCard(horizontalPadding: 14, verticalPadding: 10) {
                VStack(spacing: 0) {
                    toggleRow(L10n.soundMasterLabel, isOn: $viewModel.soundEnabled, tint: QPColor.accentFocus)

                    InsetGroupedDivider(verticalPadding: 8)

                    // Master Volume Slider
                    HStack(spacing: 10) {
                        rowLabel(L10n.soundVolumeLabel)
                        Slider(value: $focusViewModel.soundVolume, in: 0.1...1.0)
                            .tint(QPColor.accentFocus)
                        Text("\(Int(round(focusViewModel.soundVolume * 100)))%")
                            .font(.system(size: 11, weight: .semibold).monospacedDigit())
                            .foregroundColor(QPColor.textMuted)
                            .frame(width: 34, alignment: .trailing)
                    }
                    .padding(.vertical, 4)
                    .disabled(!viewModel.soundEnabled)
                    .opacity(viewModel.soundEnabled ? 1.0 : 0.45)

                    InsetGroupedDivider(verticalPadding: 8)

                    // Start Focus Sound (3-choice + live Preview button)
                    soundChoiceRow(
                        label: L10n.startFocusSoundLabel,
                        options: StartFocusSoundOption.allCases,
                        selected: focusViewModel.startFocusSound,
                        titleFor: { $0.label },
                        onSelect: { opt in
                            focusViewModel.startFocusSound = opt
                            focusViewModel.previewSound(.startFocus(opt))
                        },
                        onPreview: {
                            focusViewModel.previewSound(.startFocus(focusViewModel.startFocusSound))
                        }
                    )

                    InsetGroupedDivider(verticalPadding: 8)

                    // Focus End Sound (3-choice + live Preview button)
                    soundChoiceRow(
                        label: L10n.focusEndSoundLabel,
                        options: FocusEndSoundOption.allCases,
                        selected: focusViewModel.focusEndSound,
                        titleFor: { $0.label },
                        onSelect: { opt in
                            focusViewModel.focusEndSound = opt
                            focusViewModel.previewSound(.focusComplete(opt))
                        },
                        onPreview: {
                            focusViewModel.previewSound(.focusComplete(focusViewModel.focusEndSound))
                        }
                    )

                    InsetGroupedDivider(verticalPadding: 8)

                    // Break End Sound (3-choice + live Preview button)
                    soundChoiceRow(
                        label: L10n.breakEndSoundLabel,
                        options: BreakEndSoundOption.allCases,
                        selected: focusViewModel.breakEndSound,
                        titleFor: { $0.label },
                        onSelect: { opt in
                            focusViewModel.breakEndSound = opt
                            focusViewModel.previewSound(.breakComplete(opt))
                        },
                        onPreview: {
                            focusViewModel.previewSound(.breakComplete(focusViewModel.breakEndSound))
                        }
                    )

                    InsetGroupedDivider(verticalPadding: 8)

                    toggleRow(L10n.lastTenSecTickLabel, isOn: $focusViewModel.lastTenSecondsTick, tint: QPColor.accentFocus)

                    InsetGroupedDivider(verticalPadding: 8)

                    // Ambient Background Sound (Off / Brown / Rain / Cafe)
                    VStack(alignment: .leading, spacing: 8) {
                        rowLabel(L10n.ambientSoundLabel)
                        HStack(spacing: 5) {
                            ForEach(AmbientSoundOption.allCases) { opt in
                                SelectableOptionPill(
                                    title: opt.label,
                                    isSelected: focusViewModel.ambientSound == opt,
                                    accentColor: QPColor.accentFocus,
                                    accentSurface: QPColor.focusSurface,
                                    height: 27,
                                    fontSize: 11
                                ) {
                                    withAnimation(QPAnimation.hover) {
                                        focusViewModel.ambientSound = opt
                                    }
                                }
                            }
                        }

                        if focusViewModel.ambientSound != .off {
                            HStack(spacing: 10) {
                                Text(L10n.ambientVolumeLabel)
                                    .font(.system(size: 11.5, weight: .medium))
                                    .foregroundColor(QPColor.textSecondary)
                                Slider(value: $focusViewModel.ambientVolume, in: 0.05...1.0)
                                    .tint(QPColor.accentFocus)
                                Text("\(Int(round(focusViewModel.ambientVolume * 100)))%")
                                    .font(.system(size: 11, weight: .semibold).monospacedDigit())
                                    .foregroundColor(QPColor.textMuted)
                                    .frame(width: 34, alignment: .trailing)
                            }
                            .padding(.top, 2)
                        }
                    }
                    .padding(.vertical, 4)

                    InsetGroupedDivider(verticalPadding: 8)

                    toggleRow(L10n.quietHoursLabel, isOn: $focusViewModel.quietHoursEnabled, tint: QPColor.accentFocus)
                }
            }

            // 4. 权限 (Permissions)
            sectionHeader(L10n.sectionPermissions)
            InsetGroupedCard(horizontalPadding: 14, verticalPadding: 10) {
                VStack(spacing: 0) {
                    permissionRow(
                        title: L10n.accessibilityRow,
                        isGranted: viewModel.isAccessibilityTrusted,
                        statusText: viewModel.isAccessibilityTrusted ? L10n.statusGranted : L10n.statusNotGranted,
                        dotColor: viewModel.isAccessibilityTrusted ? QPColor.brandPrimary : QPColor.warning
                    ) {
                        if viewModel.isAccessibilityTrusted {
                            viewModel.manualRecheckPermissions()
                        } else {
                            viewModel.openAccessibilitySettings()
                        }
                    }

                    InsetGroupedDivider(verticalPadding: 8)

                    permissionRow(
                        title: L10n.inputMonitoringRow,
                        isGranted: viewModel.hasInputMonitoring,
                        statusText: viewModel.hasInputMonitoring ? L10n.statusGranted : L10n.statusOptionalNotGranted,
                        dotColor: viewModel.hasInputMonitoring ? QPColor.brandPrimary : QPColor.textMuted
                    ) {
                        if viewModel.hasInputMonitoring {
                            viewModel.manualRecheckPermissions()
                        } else {
                            viewModel.openInputMonitoringSettings()
                        }
                    }
                }
            }

            // 5. 关于 (About)
            sectionHeader(L10n.sectionAbout)
            InsetGroupedCard(horizontalPadding: 14, verticalPadding: 10) {
                VStack(spacing: 0) {
                    HStack {
                        rowLabel(L10n.versionRow)
                        Spacer()
                        Text(viewModel.appVersionString)
                            .font(.system(size: 12, weight: .medium).monospacedDigit())
                            .foregroundColor(QPColor.textMuted)
                    }
                    .padding(.vertical, 4)

                    InsetGroupedDivider(verticalPadding: 8)

                    updateCheckRow

                    InsetGroupedDivider(verticalPadding: 8)

                    Button(action: {
                        if let url = URL(string: "https://17nas.com/keyboard-clean.php") {
                            NSWorkspace.shared.open(url)
                        }
                    }) {
                        HStack {
                            rowLabel(L10n.officialWebsiteRow)
                            Spacer()
                            HStack(spacing: 3) {
                                Text(L10n.websiteDisplay)
                                Image(systemName: "arrow.up.right")
                                    .font(.system(size: 10, weight: .medium))
                            }
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(QPColor.textSecondary)
                        }
                        .padding(.vertical, 4)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    InsetGroupedDivider(verticalPadding: 8)

                    Button(action: {
                        if let url = URL(string: AppUpdateChecker.githubRepoURLString) {
                            NSWorkspace.shared.open(url)
                        }
                    }) {
                        HStack {
                            rowLabel(L10n.githubRepoRow)
                            Spacer()
                            HStack(spacing: 3) {
                                Text("AmigaMeow/keynap")
                                Image(systemName: "arrow.up.right")
                                    .font(.system(size: 10, weight: .medium))
                            }
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(QPColor.textSecondary)
                        }
                        .padding(.vertical, 4)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    InsetGroupedDivider(verticalPadding: 8)

                    Button(action: {
                        withAnimation(QPAnimation.stateTransition) {
                            viewModel.isShowingSafetyDetail = true
                        }
                    }) {
                        HStack {
                            rowLabel(L10n.safetyAndHelp)
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(QPColor.textMuted)
                        }
                        .padding(.vertical, 4)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    InsetGroupedDivider(verticalPadding: 8)

                    Button(action: { showResetConfirm = true }) {
                        HStack {
                            Text(L10n.resetDefaultsBtn)
                                .font(.system(size: 12.5, weight: .medium))
                                .foregroundColor(QPColor.textSecondary)
                            Spacer()
                            Image(systemName: "arrow.counterclockwise")
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundColor(QPColor.textMuted)
                        }
                        .padding(.vertical, 4)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }

            // Bottom centered red text Quit button
            HStack {
                Spacer()
                Button(action: { viewModel.requestQuit() }) {
                    Text(L10n.quitAppBtn)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(QPColor.danger)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.plain)
                Spacer()
            }
            .padding(.top, 2)
            .padding(.bottom, 2)
        }
    }

    // MARK: - Helpers

    private var updateCheckRow: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                rowLabel(L10n.checkUpdateBtn)
                Spacer()
                switch updateChecker.status {
                case .idle:
                    Button(action: { updateChecker.checkNow() }) {
                        Text(L10n.checkShortBtn)
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundColor(QPColor.brandPrimary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(QPColor.brandSurface))
                    }
                    .buttonStyle(.plain)
                case .checking:
                    Text(L10n.checkingUpdateText)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(QPColor.textMuted)
                case .upToDate:
                    HStack(spacing: 6) {
                        Text(L10n.updateUpToDate)
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundColor(QPColor.brandPrimary)
                        Button(action: { updateChecker.checkNow() }) {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(QPColor.textMuted)
                        }
                        .buttonStyle(.plain)
                    }
                case .available(let manifest):
                    Button(action: { updateChecker.openDownload(manifest) }) {
                        Text("\(L10n.updateAvailableBadge(manifest.version)) · \(L10n.updateDownloadBtn)")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(QPColor.brandOnPrimary)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(RoundedRectangle(cornerRadius: 7, style: .continuous).fill(QPColor.brandPrimary))
                    }
                    .buttonStyle(.plain)
                case .failed:
                    Button(action: { updateChecker.checkNow() }) {
                        Text("\(L10n.updateCheckFailed) · \(L10n.checkShortBtn)")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(QPColor.warning)
                    }
                    .buttonStyle(.plain)
                }
            }
            if case .available(let manifest) = updateChecker.status,
               let notes = manifest.notes, !notes.isEmpty {
                Text(notes)
                    .font(.system(size: 11, weight: .regular))
                    .foregroundColor(QPColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, 4)
    }

    private func sectionHeader(_ text: String) -> some View {
        HardwareSectionHeader(title: text)
    }

    private func rowLabel(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 12.5, weight: .medium))
            .foregroundColor(QPColor.textPrimary)
            .lineLimit(1)
    }

    private func toggleRow(_ label: String, isOn: Binding<Bool>, tint: Color) -> some View {
        HStack(spacing: 8) {
            rowLabel(label)
            Spacer(minLength: 8)
            QuietSwitch(isOn: isOn, tint: tint)
        }
        .padding(.vertical, 4)
    }

    private func shortcutToggleRow(label: String, badge: String, isOn: Binding<Bool>, tint: Color) -> some View {
        HStack(spacing: 8) {
            rowLabel(label)
            HardwareKeycapBadge(text: badge)
            Spacer(minLength: 6)
            QuietSwitch(isOn: isOn, tint: tint)
        }
        .padding(.vertical, 4)
    }

    private func soundChoiceRow<T: Identifiable & Equatable>(
        label: String,
        options: [T],
        selected: T,
        titleFor: @escaping (T) -> String,
        onSelect: @escaping (T) -> Void,
        onPreview: @escaping () -> Void
    ) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                rowLabel(label)
                Spacer()
                Button(action: onPreview) {
                    HStack(spacing: 3) {
                        Image(systemName: "speaker.wave.2")
                            .font(.system(size: 10.5, weight: .semibold))
                        Text(L10n.t("试听", "Preview"))
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .foregroundColor(QPColor.accentFocus)
                }
                .buttonStyle(.plain)
            }

            HStack(spacing: 6) {
                ForEach(options) { opt in
                    SelectableOptionPill(
                        title: titleFor(opt),
                        isSelected: selected == opt,
                        accentColor: QPColor.accentFocus,
                        accentSurface: QPColor.focusSurface,
                        height: 27,
                        fontSize: 11
                    ) {
                        withAnimation(QPAnimation.hover) {
                            onSelect(opt)
                        }
                    }
                }
            }
        }
        .padding(.vertical, 4)
    }

    private func stepperRow(
        label: String,
        valueText: String,
        canDecrement: Bool,
        canIncrement: Bool,
        onDecrement: @escaping () -> Void,
        onIncrement: @escaping () -> Void
    ) -> some View {
        HStack(spacing: 8) {
            rowLabel(label)
            Spacer(minLength: 6)
            HStack(spacing: 6) {
                stepperButton("minus", enabled: canDecrement, action: onDecrement)
                Text(valueText)
                    .font(.system(size: 12, weight: .semibold).monospacedDigit())
                    .foregroundColor(QPColor.textPrimary)
                    .frame(minWidth: 52, alignment: .center)
                    .lineLimit(1)
                stepperButton("plus", enabled: canIncrement, action: onIncrement)
            }
        }
        .padding(.vertical, 4)
    }

    private func stepperButton(_ icon: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundColor(enabled ? QPColor.textPrimary : QPColor.textMuted)
                .frame(width: 24, height: 24)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(QPColor.keycapBg)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .stroke(QPColor.keycapBorder, lineWidth: 0.8)
                )
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.45)
    }

    private func permissionRow(
        title: String,
        isGranted: Bool,
        statusText: String,
        dotColor: Color,
        onCheck: @escaping () -> Void
    ) -> some View {
        HStack(spacing: 8) {
            Circle()
                .fill(dotColor)
                .frame(width: 7, height: 7)

            rowLabel(title)

            Spacer(minLength: 6)

            Text(statusText)
                .font(.system(size: 11.5, weight: .regular))
                .foregroundColor(isGranted ? QPColor.textMuted : dotColor)
                .lineLimit(1)

            Button(action: onCheck) {
                Text(L10n.checkShortBtn)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundColor(QPColor.brandPrimary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(QPColor.brandSurface)
                    )
            }
            .buttonStyle(.plain)
        }
        .padding(.vertical, 4)
    }
}

/// Compact Safety & Help detail subpage opened from Settings or Main Footer.
struct SafetyHelpDetailView: View {
    let onBack: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SubPageHeaderView(title: L10n.safetyNoticeTitle, isEdgeToEdgeChrome: true, onBack: onBack)

            InsetGroupedCard(horizontalPadding: 14, verticalPadding: 14) {
                VStack(alignment: .leading, spacing: 0) {
                    safetyItem(
                        icon: "escape",
                        title: L10n.safetyBullet1Title,
                        body: L10n.safetyBullet1Body
                    )
                    InsetGroupedDivider(verticalPadding: 12)
                    safetyItem(
                        icon: "touchid",
                        title: L10n.safetyBullet2Title,
                        body: L10n.safetyBullet2Body
                    )
                    InsetGroupedDivider(verticalPadding: 12)
                    safetyItem(
                        icon: "shield.lefthalf.filled",
                        title: L10n.safetyBullet3Title,
                        body: L10n.safetyBullet3Body
                    )
                }
            }
            .padding(.horizontal, QPLayout.outerPadding)
            .padding(.vertical, 12)
        }
    }

    private func safetyItem(icon: String, title: String, body: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .medium))
                .foregroundColor(QPColor.brandPrimary)
                .frame(width: 22, alignment: .center)
                .padding(.top, 1)

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundColor(QPColor.textPrimary)
                Text(body)
                    .font(.system(size: 11.5, weight: .regular))
                    .foregroundColor(QPColor.textSecondary)
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
