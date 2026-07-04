import Foundation

/// Opaque identifier for a connected peer on a given transport.
public struct SyncPeer: Hashable, Sendable {
    public let id: String

    public init(id: String) {
        self.id = id
    }
}

/// Transport abstraction. `MultipeerTransport` (iPhone ↔ iPhone) and
/// `WatchTransport` (iPhone ↔ paired watch) implement this; a future
/// WebSocket/CloudKit backend can slot in without touching session logic.
public protocol SyncTransport: AnyObject {
    /// Called on an arbitrary queue whenever a message arrives.
    var onMessage: ((SyncMessage, SyncPeer) -> Void)? { get set }
    /// Called when peers connect/disconnect.
    var onPeersChanged: (([SyncPeer]) -> Void)? { get set }

    var connectedPeers: [SyncPeer] { get }

    func send(_ message: SyncMessage, to peer: SyncPeer)
    func broadcast(_ message: SyncMessage)
    func stop()
}
