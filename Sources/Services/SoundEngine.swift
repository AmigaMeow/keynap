import Foundation
import AppKit
import AVFoundation

// MARK: - Selectable Sound & Ambient Options

enum StartFocusSoundOption: String, CaseIterable, Identifiable, Equatable {
    case woodblock
    case softTap
    case bamboo

    var id: String { rawValue }

    var resourceName: String {
        switch self {
        case .woodblock: return "start_woodblock"
        case .softTap: return "start_softtap"
        case .bamboo: return "start_bamboo"
        }
    }

    var label: String {
        switch self {
        case .woodblock: return L10n.t("木鱼", "Woodblock")
        case .softTap: return L10n.t("轻敲", "Soft Tap")
        case .bamboo: return L10n.t("竹韵", "Bamboo")
        }
    }
}

enum FocusEndSoundOption: String, CaseIterable, Identifiable, Equatable {
    case singingBowl
    case softBell
    case triadChime

    var id: String { rawValue }

    var resourceName: String {
        switch self {
        case .singingBowl: return "focus_end_bowl"
        case .softBell: return "focus_end_bell"
        case .triadChime: return "focus_end_triad"
        }
    }

    var label: String {
        switch self {
        case .singingBowl: return L10n.t("颂钵", "Singing Bowl")
        case .softBell: return L10n.t("柔和钟声", "Soft Bell")
        case .triadChime: return L10n.t("三音风铃", "Triad Chime")
        }
    }
}

enum BreakEndSoundOption: String, CaseIterable, Identifiable, Equatable {
    case brightDuo
    case marimba
    case glassBell

    var id: String { rawValue }

    var resourceName: String {
        switch self {
        case .brightDuo: return "break_end_duo"
        case .marimba: return "break_end_marimba"
        case .glassBell: return "break_end_glass"
        }
    }

    var label: String {
        switch self {
        case .brightDuo: return L10n.t("明亮双音", "Bright Duo")
        case .marimba: return L10n.t("马林巴", "Marimba")
        case .glassBell: return L10n.t("清脆玻璃", "Glass Bell")
        }
    }
}

enum AmbientSoundOption: String, CaseIterable, Identifiable, Equatable {
    case off
    case brownNoise
    case rain
    case cafe

    var id: String { rawValue }

    var resourceName: String? {
        switch self {
        case .off: return nil
        case .brownNoise: return "ambient_brown"
        case .rain: return "ambient_rain"
        case .cafe: return "ambient_cafe"
        }
    }

    var label: String {
        switch self {
        case .off: return L10n.t("关闭", "Off")
        case .brownNoise: return L10n.t("棕噪声", "Brown")
        case .rain: return L10n.t("雨声", "Rain")
        case .cafe: return L10n.t("咖啡馆", "Cafe")
        }
    }
}

enum SoundCueEvent {
    case startFocus(StartFocusSoundOption)
    case focusComplete(FocusEndSoundOption)
    case breakComplete(BreakEndSoundOption)
    case pauseOrResume
    case lastTenSecondsTick
    case cleaningLock
    case cleaningUnlock
}

// MARK: - AVAudioPlayer Sound Engine

@MainActor
protocol SoundEngineServing: AnyObject {
    func playCue(_ event: SoundCueEvent, forcePreview: Bool)
    func startAmbient(_ option: AmbientSoundOption)
    func stopAmbient(fadeOut: Bool)
    func updateAmbientVolume(_ volume: Double)
    func syncConfig(
        masterEnabled: Bool,
        masterVolume: Double,
        ambientVolume: Double,
        quietHoursEnabled: Bool
    )
}

@MainActor
final class MacSoundEngine: SoundEngineServing {
    private var masterEnabled: Bool = true
    private var masterVolume: Float = 0.72
    private var ambientVolume: Float = 0.35
    private var quietHoursEnabled: Bool = false

    private var activeCuePlayers: [AVAudioPlayer] = []
    private var ambientPlayer: AVAudioPlayer?
    private var currentAmbientOption: AmbientSoundOption = .off
    private var fadeTimer: Timer?

    func syncConfig(
        masterEnabled: Bool,
        masterVolume: Double,
        ambientVolume: Double,
        quietHoursEnabled: Bool
    ) {
        self.masterEnabled = masterEnabled
        self.masterVolume = Float(min(1.0, max(0.0, masterVolume)))
        self.ambientVolume = Float(min(1.0, max(0.0, ambientVolume)))
        self.quietHoursEnabled = quietHoursEnabled

        if !masterEnabled || isInQuietHours() {
            stopAmbient(fadeOut: true)
        } else if let player = ambientPlayer, player.isPlaying {
            player.volume = self.ambientVolume * self.masterVolume
        }
    }

    func updateAmbientVolume(_ volume: Double) {
        ambientVolume = Float(min(1.0, max(0.0, volume)))
        if let player = ambientPlayer, player.isPlaying, fadeTimer == nil {
            player.volume = ambientVolume * masterVolume
        }
    }

    func playCue(_ event: SoundCueEvent, forcePreview: Bool = false) {
        if !forcePreview {
            guard masterEnabled, !isInQuietHours() else { return }
        }
        let (resource, relativeGain, fallbackSystemSound) = cueSpec(for: event)
        let targetVolume = max(0.08, min(1.0, masterVolume * relativeGain))

        if let url = locateAudioResource(named: resource, ext: "caf"),
           let player = try? AVAudioPlayer(contentsOf: url) {
            player.volume = targetVolume
            player.prepareToPlay()
            player.play()
            activeCuePlayers.removeAll { !$0.isPlaying }
            activeCuePlayers.append(player)
        } else if let fallback = fallbackSystemSound, let sys = NSSound(named: NSSound.Name(fallback)) {
            sys.volume = targetVolume * 0.7
            sys.play()
        }
    }

    func startAmbient(_ option: AmbientSoundOption) {
        guard masterEnabled, !isInQuietHours(), option != .off, let resName = option.resourceName else {
            stopAmbient(fadeOut: true)
            return
        }

        if currentAmbientOption == option, let existing = ambientPlayer, existing.isPlaying {
            return
        }

        stopAmbient(fadeOut: false)
        guard let url = locateAudioResource(named: resName, ext: "m4a"),
              let player = try? AVAudioPlayer(contentsOf: url) else {
            return
        }

        currentAmbientOption = option
        player.numberOfLoops = -1
        player.volume = 0.0
        player.prepareToPlay()
        player.play()
        ambientPlayer = player

        animateAmbientVolume(toZero: false, duration: 0.9, stopOnComplete: false)
    }

    func stopAmbient(fadeOut: Bool = true) {
        fadeTimer?.invalidate()
        fadeTimer = nil
        guard let player = ambientPlayer else {
            currentAmbientOption = .off
            return
        }
        if !fadeOut || !player.isPlaying {
            player.stop()
            ambientPlayer = nil
            currentAmbientOption = .off
            return
        }
        animateAmbientVolume(toZero: true, duration: 0.85, stopOnComplete: true)
    }

    // MARK: - Internals

    private func animateAmbientVolume(toZero: Bool, duration: TimeInterval, stopOnComplete: Bool) {
        fadeTimer?.invalidate()
        guard let player = ambientPlayer else { return }
        let startVol = player.volume
        let steps = max(1, Int(duration / 0.04))
        var step = 0

        fadeTimer = Timer.scheduledTimer(withTimeInterval: 0.04, repeats: true) { [weak self] timer in
            Task { @MainActor [weak self] in
                guard let self, let p = self.ambientPlayer else {
                    timer.invalidate()
                    return
                }
                step += 1
                let frac = min(1.0, Float(step) / Float(steps))
                let liveTarget: Float = toZero ? 0.0 : max(0.04, self.ambientVolume * self.masterVolume)
                p.volume = startVol + (liveTarget - startVol) * frac
                if step >= steps {
                    timer.invalidate()
                    self.fadeTimer = nil
                    if stopOnComplete {
                        p.stop()
                        self.ambientPlayer = nil
                        self.currentAmbientOption = .off
                    }
                }
            }
        }
    }

    private func isInQuietHours(now: Date = Date()) -> Bool {
        guard quietHoursEnabled else { return false }
        let hour = Calendar.current.component(.hour, from: now)
        // Default late-night quiet hours: 23:00 – 07:00
        return hour >= 23 || hour < 7
    }

    private func cueSpec(for event: SoundCueEvent) -> (String, Float, String?) {
        switch event {
        case .startFocus(let opt): return (opt.resourceName, 0.72, "Tink")
        case .focusComplete(let opt): return (opt.resourceName, 0.95, "Glass")
        case .breakComplete(let opt): return (opt.resourceName, 0.90, "Hero")
        case .pauseOrResume: return ("ui_pause_click", 0.45, nil)
        case .lastTenSecondsTick: return ("tick_pendulum", 0.36, nil)
        case .cleaningLock: return ("clean_lock", 0.65, "Pop")
        case .cleaningUnlock: return ("clean_unlock", 0.75, "Glass")
        }
    }

    private func locateAudioResource(named name: String, ext: String) -> URL? {
        if let u = Bundle.main.url(forResource: name, withExtension: ext, subdirectory: "Audio") {
            return u
        }
        return Bundle.main.url(forResource: name, withExtension: ext)
    }
}
