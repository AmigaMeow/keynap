import Foundation
import AppKit

/// Manifest returned by static `https://17nas.com/downloads/keynap/latest.json`
/// OR parsed automatically from GitHub Releases API (`AmigaMeow/keynap`).
struct AppUpdateManifest: Codable, Equatable {
    let version: String
    let downloadURL: String
    let notes: String?
    let sha256: String?
}

enum UpdateCheckStatus: Equatable {
    case idle
    case checking
    case upToDate
    case available(AppUpdateManifest)
    case failed
}

/// Lightweight, privacy-friendly dual-source update checker (17nas.com static JSON + GitHub Releases fallback):
/// - Zero telemetry, zero backend cost
/// - Quiet startup background check throttled to once per 24h (notifies each remote version at most once)
/// - Instant manual check from Settings -> About
@MainActor
final class AppUpdateChecker: ObservableObject {
    nonisolated static let defaultSiteManifestURL = URL(string: "https://17nas.com/downloads/keynap/latest.json")!
    nonisolated static let githubRepoURLString = "https://github.com/AmigaMeow/keynap"
    nonisolated static let githubLatestReleaseAPIURL = URL(string: "https://api.github.com/repos/AmigaMeow/keynap/releases/latest")!

    @Published private(set) var status: UpdateCheckStatus = .idle

    let manifestURL: URL
    let githubFallbackURL: URL
    let currentVersion: String
    private let defaults: UserDefaults

    /// Fired once per newly discovered remote version so AppDelegate can post a macOS System Notification.
    var onUpdateDiscovered: ((AppUpdateManifest) -> Void)?

    private static let lastBgCheckKey = "keynap.update.lastBackgroundCheckAt"
    private static let lastNotifiedVersionKey = "keynap.update.lastNotifiedVersion"
    private static let bgCheckInterval: TimeInterval = 24 * 60 * 60

    var hasAvailableUpdate: Bool {
        if case .available = status { return true }
        return false
    }

    init(
        manifestURL: URL = AppUpdateChecker.defaultSiteManifestURL,
        githubFallbackURL: URL = AppUpdateChecker.githubLatestReleaseAPIURL,
        currentVersion: String = (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "2.3.0",
        defaults: UserDefaults = .standard
    ) {
        self.manifestURL = manifestURL
        self.githubFallbackURL = githubFallbackURL
        self.currentVersion = currentVersion
        self.defaults = defaults
    }

    /// Quietly checks for updates at most once every 24h after app launch without disturbing the user on network error.
    func checkInBackgroundIfNeeded(now: Date = Date()) {
        let lastTs = defaults.double(forKey: Self.lastBgCheckKey)
        if lastTs > 0, now.timeIntervalSince1970 - lastTs < Self.bgCheckInterval {
            return
        }
        defaults.set(now.timeIntervalSince1970, forKey: Self.lastBgCheckKey)
        performCheck(isBackground: true)
    }

    func checkNow() {
        performCheck(isBackground: false)
    }

    private func performCheck(isBackground: Bool) {
        guard status != .checking else { return }
        if !isBackground {
            status = .checking
        }

        let primaryURL = manifestURL
        let fallbackURL = githubFallbackURL
        let current = currentVersion

        Task {
            let manifest = await Self.fetchManifest(primary: primaryURL, githubFallback: fallbackURL, currentVersion: current)
            await MainActor.run {
                guard let manifest else {
                    if !isBackground {
                        self.status = .failed
                    }
                    return
                }
                let newer = Self.isRemoteVersion(manifest.version, newerThan: current)
                if newer {
                    self.status = .available(manifest)
                    let lastNotified = self.defaults.string(forKey: Self.lastNotifiedVersionKey)
                    if lastNotified != manifest.version {
                        self.defaults.set(manifest.version, forKey: Self.lastNotifiedVersionKey)
                        self.onUpdateDiscovered?(manifest)
                    }
                } else {
                    self.status = .upToDate
                }
            }
        }
    }

    func openDownload(_ manifest: AppUpdateManifest) {
        if let url = URL(string: manifest.downloadURL) {
            NSWorkspace.shared.open(url)
        }
    }

    // MARK: - Dual-Source Network & Parsers

    private static func fetchManifest(
        primary: URL,
        githubFallback: URL,
        currentVersion: String
    ) async -> AppUpdateManifest? {
        // 1. Try 17nas.com static latest.json first
        if let data = await fetchData(url: primary, userAgent: "Keynap/\(currentVersion)"),
           let decoded = try? JSONDecoder().decode(AppUpdateManifest.self, from: data) {
            return decoded
        }
        // 2. Fallback seamlessly to GitHub Releases API (AmigaMeow/keynap)
        if let data = await fetchData(url: githubFallback, userAgent: "Keynap/\(currentVersion)", acceptGitHub: true),
           let parsed = parseGitHubRelease(data: data) {
            return parsed
        }
        return nil
    }

    private static func fetchData(url: URL, userAgent: String, acceptGitHub: Bool = false) async -> Data? {
        var req = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 8.0)
        req.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        if acceptGitHub {
            req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        }
        do {
            let (data, response) = try await URLSession.shared.data(for: req)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                return nil
            }
            return data
        } catch {
            return nil
        }
    }

    /// Parses GitHub `/releases/latest` JSON payload into `AppUpdateManifest`, preferring any `.dmg` asset URL.
    nonisolated static func parseGitHubRelease(data: Data) -> AppUpdateManifest? {
        struct GHAsset: Decodable {
            let name: String
            let browser_download_url: String
        }
        struct GHRelease: Decodable {
            let tag_name: String
            let html_url: String
            let body: String?
            let assets: [GHAsset]?
        }
        guard let rel = try? JSONDecoder().decode(GHRelease.self, from: data) else {
            return nil
        }
        let cleanVer = rel.tag_name
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "vV"))
        guard !cleanVer.isEmpty else { return nil }

        let dmgAsset = rel.assets?.first { $0.name.lowercased().hasSuffix(".dmg") }
        let download = dmgAsset?.browser_download_url ?? rel.html_url
        let trimmedNotes = rel.body?
            .split(separator: "\n")
            .prefix(3)
            .joined(separator: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        return AppUpdateManifest(
            version: cleanVer,
            downloadURL: download,
            notes: (trimmedNotes?.isEmpty == false) ? trimmedNotes : nil,
            sha256: nil
        )
    }

    /// SemVer numeric comparison ("2.3.1" > "2.3.0", "2.10.0" > "2.9.9").
    nonisolated static func isRemoteVersion(_ remote: String, newerThan local: String) -> Bool {
        func parts(_ s: String) -> [Int] {
            let clean = s.trimmingCharacters(in: .whitespacesAndNewlines)
                .trimmingCharacters(in: CharacterSet(charactersIn: "vV"))
            return clean.split(separator: ".").map { Int($0) ?? 0 }
        }
        let r = parts(remote)
        let l = parts(local)
        let maxLen = max(r.count, l.count)
        for i in 0..<maxLen {
            let rv = i < r.count ? r[i] : 0
            let lv = i < l.count ? l[i] : 0
            if rv != lv { return rv > lv }
        }
        return false
    }
}
