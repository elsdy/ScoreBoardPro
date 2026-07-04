import Foundation

/// A device participating in a session.
public struct DeviceIdentity: Codable, Equatable, Sendable, Hashable {
    public let id: UUID
    public let name: String

    public init(id: UUID, name: String) {
        self.id = id
        self.name = name
    }
}

/// The envelope every match event travels in. The host assigns `seq`;
/// proposals from participants carry `seq == nil` until confirmed.
public struct EventEnvelope: Codable, Equatable, Sendable {
    public let sessionID: UUID
    public let seq: Int?
    public let senderID: UUID
    /// Stable per-event identity — lets the proposer recognize its own event
    /// when the confirmation comes back (Date survives JSON imprecisely).
    public let eventID: UUID
    public let event: MatchEvent
    public let timestamp: Date

    public init(
        sessionID: UUID,
        seq: Int?,
        senderID: UUID,
        event: MatchEvent,
        eventID: UUID = UUID(),
        timestamp: Date = Date()
    ) {
        self.sessionID = sessionID
        self.seq = seq
        self.senderID = senderID
        self.eventID = eventID
        self.event = event
        self.timestamp = timestamp
    }

    /// A copy of this envelope with a host-confirmed sequence number.
    public func confirmed(seq: Int) -> EventEnvelope {
        EventEnvelope(
            sessionID: sessionID,
            seq: seq,
            senderID: senderID,
            event: event,
            eventID: eventID,
            timestamp: timestamp
        )
    }
}

/// Which side (if any) a device has claimed. The host device can always
/// score for both sides (referee mode).
public struct SlotAssignment: Codable, Equatable, Sendable {
    public let deviceID: UUID
    public let side: TeamSide

    public init(deviceID: UUID, side: TeamSide) {
        self.deviceID = deviceID
        self.side = side
    }
}

/// Full session state used for late joins and reconnect recovery.
public struct SessionSnapshot: Codable, Equatable, Sendable {
    public let sessionID: UUID
    public let matchID: UUID
    public let config: MatchConfig
    public let confirmedEvents: [EventEnvelope]
    public let slots: [SlotAssignment]

    public init(
        sessionID: UUID,
        matchID: UUID,
        config: MatchConfig,
        confirmedEvents: [EventEnvelope],
        slots: [SlotAssignment]
    ) {
        self.sessionID = sessionID
        self.matchID = matchID
        self.config = config
        self.confirmedEvents = confirmedEvents
        self.slots = slots
    }
}

/// Wire protocol between devices. Transport-agnostic and fully Codable so the
/// same messages flow over MultipeerConnectivity, WatchConnectivity, or a
/// future WebSocket/CloudKit backend.
public enum SyncMessage: Codable, Equatable, Sendable {
    /// Sent by a participant when it connects.
    case hello(device: DeviceIdentity)
    /// Participant → host: an event awaiting sequence confirmation.
    case propose(EventEnvelope)
    /// Host → everyone: the confirmed, ordered event.
    case confirm(EventEnvelope)
    /// Participant → host: please resend the full log (reconnect path).
    case requestSnapshot(deviceID: UUID)
    /// Host → participant: authoritative session state.
    case snapshot(SessionSnapshot)
    /// Participant → host: claim a player slot.
    case claimSlot(deviceID: UUID, side: TeamSide)
    /// Host → everyone: current slot assignments.
    case slots([SlotAssignment])
    /// Host → everyone: the session ended.
    case sessionEnded

    private enum CodingKeys: String, CodingKey {
        case type, device, envelope, deviceID, side, snapshot, slots
    }

    private enum Kind: String, Codable {
        case hello, propose, confirm, requestSnapshot, snapshot, claimSlot, slots, sessionEnded
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        switch try container.decode(Kind.self, forKey: .type) {
        case .hello:
            self = .hello(device: try container.decode(DeviceIdentity.self, forKey: .device))
        case .propose:
            self = .propose(try container.decode(EventEnvelope.self, forKey: .envelope))
        case .confirm:
            self = .confirm(try container.decode(EventEnvelope.self, forKey: .envelope))
        case .requestSnapshot:
            self = .requestSnapshot(deviceID: try container.decode(UUID.self, forKey: .deviceID))
        case .snapshot:
            self = .snapshot(try container.decode(SessionSnapshot.self, forKey: .snapshot))
        case .claimSlot:
            self = .claimSlot(
                deviceID: try container.decode(UUID.self, forKey: .deviceID),
                side: try container.decode(TeamSide.self, forKey: .side)
            )
        case .slots:
            self = .slots(try container.decode([SlotAssignment].self, forKey: .slots))
        case .sessionEnded:
            self = .sessionEnded
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .hello(let device):
            try container.encode(Kind.hello, forKey: .type)
            try container.encode(device, forKey: .device)
        case .propose(let envelope):
            try container.encode(Kind.propose, forKey: .type)
            try container.encode(envelope, forKey: .envelope)
        case .confirm(let envelope):
            try container.encode(Kind.confirm, forKey: .type)
            try container.encode(envelope, forKey: .envelope)
        case .requestSnapshot(let deviceID):
            try container.encode(Kind.requestSnapshot, forKey: .type)
            try container.encode(deviceID, forKey: .deviceID)
        case .snapshot(let snapshot):
            try container.encode(Kind.snapshot, forKey: .type)
            try container.encode(snapshot, forKey: .snapshot)
        case .claimSlot(let deviceID, let side):
            try container.encode(Kind.claimSlot, forKey: .type)
            try container.encode(deviceID, forKey: .deviceID)
            try container.encode(side, forKey: .side)
        case .slots(let slots):
            try container.encode(Kind.slots, forKey: .type)
            try container.encode(slots, forKey: .slots)
        case .sessionEnded:
            try container.encode(Kind.sessionEnded, forKey: .type)
        }
    }
}

extension SyncMessage {
    private static let encoder = JSONEncoder()
    private static let decoder = JSONDecoder()

    public func encodedData() throws -> Data {
        try Self.encoder.encode(self)
    }

    public static func decode(from data: Data) throws -> SyncMessage {
        try decoder.decode(SyncMessage.self, from: data)
    }
}
