import Foundation
import AppKit

/// Observes macOS sleep, wake, fast-user-switch, app activation, and display topology changes
/// so active cleaning sessions never leave a stuck keyboard and Pomodoro sessions can measure sleep duration.
@MainActor
final class SystemSafetyObserver {
    var onSystemSleepOrResign: (() -> Void)?
    var onSystemWillSleep: (() -> Void)?
    var onSystemDidWake: ((TimeInterval) -> Void)?
    var onAppDidBecomeActive: (() -> Void)?
    var onScreenParametersChanged: (() -> Void)?

    private var workspaceTokens: [NSObjectProtocol] = []
    private var appTokens: [NSObjectProtocol] = []
    private var lastSleepTimestamp: Date?

    func startObserving() {
        stopObserving()

        let wsCenter = NSWorkspace.shared.notificationCenter

        // Sleep / Screen Sleep: record timestamp for Focus wake calculation AND release cleaning locks
        let willSleepNames: [NSNotification.Name] = [
            NSWorkspace.willSleepNotification,
            NSWorkspace.screensDidSleepNotification
        ]
        for name in willSleepNames {
            let token = wsCenter.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    if self.lastSleepTimestamp == nil {
                        self.lastSleepTimestamp = Date()
                    }
                    self.onSystemWillSleep?()
                    self.onSystemSleepOrResign?()
                }
            }
            workspaceTokens.append(token)
        }

        // Session resign active (Fast User Switch / Lock Screen)
        let resignToken = wsCenter.addObserver(
            forName: NSWorkspace.sessionDidResignActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.onSystemSleepOrResign?()
            }
        }
        workspaceTokens.append(resignToken)

        // Wake: compute elapsed sleep duration for Focus (>5 min prompt vs auto-unlock) + safety check
        let wakeNames: [NSNotification.Name] = [
            NSWorkspace.didWakeNotification,
            NSWorkspace.screensDidWakeNotification
        ]
        for name in wakeNames {
            let token = wsCenter.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    let slept = self.lastSleepTimestamp.map { max(0, Date().timeIntervalSince($0)) } ?? 0
                    self.lastSleepTimestamp = nil
                    self.onSystemSleepOrResign?()
                    self.onSystemDidWake?(slept)
                }
            }
            workspaceTokens.append(token)
        }

        let appCenter = NotificationCenter.default
        let activeToken = appCenter.addObserver(
            forName: NSApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.onAppDidBecomeActive?()
            }
        }
        appTokens.append(activeToken)

        let screenToken = appCenter.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.onScreenParametersChanged?()
            }
        }
        appTokens.append(screenToken)
    }

    func stopObserving() {
        let wsCenter = NSWorkspace.shared.notificationCenter
        for token in workspaceTokens { wsCenter.removeObserver(token) }
        workspaceTokens.removeAll()

        let appCenter = NotificationCenter.default
        for token in appTokens { appCenter.removeObserver(token) }
        appTokens.removeAll()
    }
}
