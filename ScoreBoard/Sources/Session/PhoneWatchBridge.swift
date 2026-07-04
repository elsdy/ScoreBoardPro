import Foundation
import WatchConnectivity
import ScoreCore

/// iPhone side of the watch link. Receives watch taps and relays them into
/// the match session; pushes every state change back to the watch.
///
/// `sendMessage` fails often on real devices, so the latest state is always
/// mirrored into `updateApplicationContext` as the recovery path.
final class PhoneWatchBridge: NSObject {
    private weak var controller: MatchSessionController?
    private var lastPushedState: WatchStateUpdate?

    init(controller: MatchSessionController) {
        self.controller = controller
        super.init()
    }

    func activate() {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        session.delegate = self
        session.activate()
    }

    func push(state: WatchStateUpdate) {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        guard session.activationState == .activated else {
            lastPushedState = state
            return
        }
        lastPushedState = state
        guard let dictionary = try? WatchLinkCoding.dictionary(for: state) else { return }

        // Fast path when the watch app is frontmost.
        if session.isReachable {
            session.sendMessage(dictionary, replyHandler: nil, errorHandler: nil)
        }
        // Always keep the application context current so the watch recovers
        // the latest score after screen sleep or relaunch.
        try? session.updateApplicationContext(dictionary)
    }

    private func handle(_ dictionary: [String: Any]) {
        guard let command = WatchLinkCoding.command(from: dictionary) else { return }
        Task { @MainActor [weak controller] in
            controller?.handleWatchCommand(command)
        }
    }
}

extension PhoneWatchBridge: WCSessionDelegate {
    func session(
        _ session: WCSession,
        activationDidCompleteWith activationState: WCSessionActivationState,
        error: Error?
    ) {
        if activationState == .activated, let lastPushedState {
            push(state: lastPushedState)
        }
    }

    func sessionDidBecomeInactive(_ session: WCSession) {}

    func sessionDidDeactivate(_ session: WCSession) {
        // Re-activate after a watch switch: WCSession talks to one active
        // watch at a time (by design each watch pairs with its own phone).
        session.activate()
    }

    func sessionReachabilityDidChange(_ session: WCSession) {
        let reachable = session.isReachable
        Task { @MainActor [weak controller] in
            controller?.watchReachabilityChanged(reachable)
        }
    }

    func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        handle(message)
    }

    func session(
        _ session: WCSession,
        didReceiveMessage message: [String: Any],
        replyHandler: @escaping ([String: Any]) -> Void
    ) {
        handle(message)
        replyHandler([:])
    }

    func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
        // Fallback path for watch commands queued while unreachable.
        handle(userInfo)
    }
}
