import Foundation
import MultipeerConnectivity
import ScoreCore

/// iPhone ↔ iPhone transport over MultipeerConnectivity.
///
/// Not available on watchOS by design — watch traffic is always relayed
/// through the paired iPhone (`PhoneWatchBridge`).
final class MultipeerTransport: NSObject, SyncTransport {
    /// Bonjour service type — must match NSBonjourServices in Info.plist.
    private static let serviceType = "scorebrd"
    private static let sportNameKey = "sport"

    var onMessage: ((SyncMessage, SyncPeer) -> Void)?
    var onPeersChanged: (([SyncPeer]) -> Void)?
    var onDiscoveredChanged: (([DiscoveredSession]) -> Void)?

    private let myPeerID: MCPeerID
    private let session: MCSession
    private var advertiser: MCNearbyServiceAdvertiser?
    private var browser: MCNearbyServiceBrowser?
    /// Peers found while browsing, keyed by display name.
    private var foundPeers: [String: (peer: MCPeerID, sportName: String)] = [:]
    /// The host peer once connected (participant side).
    private var hostPeer: MCPeerID?
    private var isHost = false

    init(displayName: String) {
        self.myPeerID = MCPeerID(displayName: displayName)
        self.session = MCSession(peer: myPeerID, securityIdentity: nil, encryptionPreference: .required)
        super.init()
        session.delegate = self
    }

    // MARK: - Roles

    func startHosting(sportName: String) {
        isHost = true
        let advertiser = MCNearbyServiceAdvertiser(
            peer: myPeerID,
            discoveryInfo: [Self.sportNameKey: sportName],
            serviceType: Self.serviceType
        )
        advertiser.delegate = self
        advertiser.startAdvertisingPeer()
        self.advertiser = advertiser
    }

    func startBrowsing() {
        let browser = MCNearbyServiceBrowser(peer: myPeerID, serviceType: Self.serviceType)
        browser.delegate = self
        browser.startBrowsingForPeers()
        self.browser = browser
    }

    func stopBrowsing() {
        browser?.stopBrowsingForPeers()
        browser = nil
        foundPeers = [:]
        notifyDiscovered()
    }

    func invite(peerWithID id: String) {
        guard let browser, let found = foundPeers[id] else { return }
        hostPeer = found.peer
        browser.invitePeer(found.peer, to: session, withContext: nil, timeout: 20)
    }

    func stop() {
        advertiser?.stopAdvertisingPeer()
        advertiser = nil
        stopBrowsing()
        session.disconnect()
        hostPeer = nil
        isHost = false
    }

    // MARK: - SyncTransport

    var connectedPeers: [SyncPeer] {
        session.connectedPeers.map { SyncPeer(id: $0.displayName) }
    }

    func send(_ message: SyncMessage, to peer: SyncPeer) {
        guard let target = session.connectedPeers.first(where: { $0.displayName == peer.id }) else {
            return
        }
        sendData(message, to: [target])
    }

    func broadcast(_ message: SyncMessage) {
        guard !session.connectedPeers.isEmpty else { return }
        sendData(message, to: session.connectedPeers)
    }

    /// Participant convenience: route to the session host.
    func sendToHost(_ message: SyncMessage) {
        if let hostPeer, session.connectedPeers.contains(hostPeer) {
            sendData(message, to: [hostPeer])
        } else {
            broadcast(message)
        }
    }

    private func sendData(_ message: SyncMessage, to peers: [MCPeerID]) {
        do {
            let data = try message.encodedData()
            try session.send(data, toPeers: peers, with: .reliable)
        } catch {
            // Reliable-mode send failures surface as disconnects; the
            // snapshot resync path recovers state on reconnect.
        }
    }

    private func notifyDiscovered() {
        let sessions = foundPeers.map { key, value in
            DiscoveredSession(id: key, hostName: key, sportName: value.sportName)
        }.sorted { $0.hostName < $1.hostName }
        onDiscoveredChanged?(sessions)
    }
}

// MARK: - MCSessionDelegate

extension MultipeerTransport: MCSessionDelegate {
    func session(_ session: MCSession, peer peerID: MCPeerID, didChange state: MCSessionState) {
        onPeersChanged?(connectedPeers)
    }

    func session(_ session: MCSession, didReceive data: Data, fromPeer peerID: MCPeerID) {
        guard let message = try? SyncMessage.decode(from: data) else { return }
        onMessage?(message, SyncPeer(id: peerID.displayName))
    }

    func session(_ session: MCSession, didReceive stream: InputStream, withName streamName: String, fromPeer peerID: MCPeerID) {}

    func session(_ session: MCSession, didStartReceivingResourceWithName resourceName: String, fromPeer peerID: MCPeerID, with progress: Progress) {}

    func session(_ session: MCSession, didFinishReceivingResourceWithName resourceName: String, fromPeer peerID: MCPeerID, at localURL: URL?, withError error: Error?) {}
}

// MARK: - MCNearbyServiceAdvertiserDelegate (host)

extension MultipeerTransport: MCNearbyServiceAdvertiserDelegate {
    func advertiser(
        _ advertiser: MCNearbyServiceAdvertiser,
        didReceiveInvitationFromPeer peerID: MCPeerID,
        withContext context: Data?,
        invitationHandler: @escaping (Bool, MCSession?) -> Void
    ) {
        // Host accepts everyone; slot claims control who can score.
        invitationHandler(true, session)
    }
}

// MARK: - MCNearbyServiceBrowserDelegate (participant)

extension MultipeerTransport: MCNearbyServiceBrowserDelegate {
    func browser(_ browser: MCNearbyServiceBrowser, foundPeer peerID: MCPeerID, withDiscoveryInfo info: [String: String]?) {
        let sportName = info?[Self.sportNameKey] ?? ""
        foundPeers[peerID.displayName] = (peerID, sportName)
        notifyDiscovered()
    }

    func browser(_ browser: MCNearbyServiceBrowser, lostPeer peerID: MCPeerID) {
        foundPeers[peerID.displayName] = nil
        notifyDiscovered()
    }
}
