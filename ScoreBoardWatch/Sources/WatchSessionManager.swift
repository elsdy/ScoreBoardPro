import Foundation
import Combine
import WatchConnectivity
import WatchKit
import ScoreCore

/// Watch side of the link. Talks ONLY to its own paired iPhone; the phone
/// relays into the multipeer session (MultipeerConnectivity is unavailable
/// on watchOS).
@MainActor
final class WatchSessionManager: NSObject, ObservableObject {
    @Published private(set) var state: WatchStateUpdate = .idle
    @Published private(set) var isReachable = false

    private var lastCompletedGamesCount = 0
    private var lastFinished = false

    override init() {
        super.init()
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        session.delegate = self
        session.activate()
        // Recover the latest score pushed while the app was inactive.
        if let restored = WatchLinkCoding.state(from: session.receivedApplicationContext) {
            apply(restored)
        }
    }

    // MARK: - Outgoing commands

    func scoreMyPoint() {
        send(.scorePoint(side: nil))
        WKInterfaceDevice.current().play(.success)
    }

    func undo() {
        send(.undo)
        WKInterfaceDevice.current().play(.retry)
    }

    func requestLatestState() {
        // The application context always holds the newest state (the phone
        // mirrors every update into it), so re-read it before asking.
        if let restored = WatchLinkCoding.state(from: WCSession.default.receivedApplicationContext) {
            apply(restored)
        }
        send(.requestState)
    }

    private func send(_ command: WatchCommand) {
        guard WCSession.default.activationState == .activated else { return }
        guard let dictionary = try? WatchLinkCoding.dictionary(for: command) else { return }
        if WCSession.default.isReachable {
            WCSession.default.sendMessage(dictionary, replyHandler: nil) { _ in
                // sendMessage fails regularly on device; transferUserInfo
                // queues the command for delivery when the phone wakes.
                WCSession.default.transferUserInfo(dictionary)
            }
        } else {
            WCSession.default.transferUserInfo(dictionary)
        }
    }

    // MARK: - Incoming state

    private func apply(_ update: WatchStateUpdate) {
        let previousGames = lastCompletedGamesCount
        let wasFinished = lastFinished
        state = update
        lastCompletedGamesCount = update.completedGamesCount
        lastFinished = update.isFinished

        // Distinct haptic patterns for game and match completion.
        if update.isFinished && !wasFinished {
            WKInterfaceDevice.current().play(.notification)
        } else if update.completedGamesCount > previousGames {
            WKInterfaceDevice.current().play(.directionUp)
        }
    }
}

extension WatchSessionManager: WCSessionDelegate {
    nonisolated func session(
        _ session: WCSession,
        activationDidCompleteWith activationState: WCSessionActivationState,
        error: Error?
    ) {
        Task { @MainActor in
            self.isReachable = session.isReachable
            self.requestLatestState()
        }
    }

    nonisolated func sessionReachabilityDidChange(_ session: WCSession) {
        let reachable = session.isReachable
        Task { @MainActor in
            self.isReachable = reachable
        }
    }

    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        guard let update = WatchLinkCoding.state(from: message) else { return }
        Task { @MainActor in
            self.apply(update)
        }
    }

    nonisolated func session(
        _ session: WCSession,
        didReceiveApplicationContext applicationContext: [String: Any]
    ) {
        guard let update = WatchLinkCoding.state(from: applicationContext) else { return }
        Task { @MainActor in
            self.apply(update)
        }
    }
}
