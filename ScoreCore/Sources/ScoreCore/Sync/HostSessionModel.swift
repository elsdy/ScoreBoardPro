import Foundation

/// Pure, testable core of the host's session logic: the host is the source
/// of truth and the only party that assigns sequence numbers.
public struct HostSessionModel: Sendable {
    public let sessionID: UUID
    public let hostDeviceID: UUID
    public private(set) var match: Match
    public private(set) var confirmedEvents: [EventEnvelope]
    public private(set) var slots: [UUID: TeamSide]

    private var nextSeq: Int

    public init(sessionID: UUID = UUID(), hostDeviceID: UUID, match: Match) {
        self.sessionID = sessionID
        self.hostDeviceID = hostDeviceID
        self.match = match
        self.confirmedEvents = []
        self.slots = [:]
        self.nextSeq = 0
    }

    public var snapshot: SessionSnapshot {
        SessionSnapshot(
            sessionID: sessionID,
            matchID: match.id,
            config: match.config,
            confirmedEvents: confirmedEvents,
            slots: slots.map { SlotAssignment(deviceID: $0.key, side: $0.value) }
        )
    }

    public var slotAssignments: [SlotAssignment] {
        slots.map { SlotAssignment(deviceID: $0.key, side: $0.value) }
    }

    /// Registers a slot claim. A side can only be held by one device;
    /// re-claiming moves the device to the new side. Returns `false` when the
    /// side is already taken by another device.
    @discardableResult
    public mutating func claimSlot(deviceID: UUID, side: TeamSide) -> Bool {
        if let owner = slots.first(where: { $0.value == side })?.key, owner != deviceID {
            return false
        }
        slots[deviceID] = side
        return true
    }

    public mutating func releaseSlot(deviceID: UUID) {
        slots[deviceID] = nil
    }

    /// Whether `deviceID` is allowed to submit `event`. The host itself can
    /// score for anyone (referee mode); participants only for their claimed
    /// side. A participant may undo only when the last effective point was
    /// scored by its own side.
    public func isAuthorized(deviceID: UUID, event: MatchEvent) -> Bool {
        if deviceID == hostDeviceID { return true }
        switch event {
        case .pointScored(let side), .timeout(let side):
            return slots[deviceID] == side
        case .undo:
            guard let claimedSide = slots[deviceID] else { return false }
            let effective = ScoreEngine.effectiveEvents(from: match.events)
            guard let lastPoint = effective.reversed().compactMap({ event -> TeamSide? in
                if case .pointScored(let side) = event { return side }
                return nil
            }).first else { return false }
            return lastPoint == claimedSide
        }
    }

    /// Validates and confirms a proposed event. Returns the confirmed
    /// envelope (with an assigned seq) to broadcast, or `nil` if rejected.
    public mutating func confirm(_ proposal: EventEnvelope) -> EventEnvelope? {
        guard proposal.sessionID == sessionID else { return nil }
        guard isAuthorized(deviceID: proposal.senderID, event: proposal.event) else { return nil }
        guard !match.state.phase.isFinished || isUndo(proposal.event) else { return nil }

        let confirmed = proposal.confirmed(seq: nextSeq)
        nextSeq += 1
        confirmedEvents.append(confirmed)
        match.append(confirmed.event)
        return confirmed
    }

    private func isUndo(_ event: MatchEvent) -> Bool {
        if case .undo = event { return true }
        return false
    }
}

/// Pure participant-side log: applies optimistic local events immediately and
/// reconciles when host confirmations arrive.
public struct ParticipantSessionModel: Sendable {
    public let sessionID: UUID
    public let deviceID: UUID
    public private(set) var match: Match
    public private(set) var claimedSide: TeamSide?

    /// Host-confirmed envelopes ordered by seq.
    private var confirmed: [EventEnvelope]
    /// Local events sent to the host but not yet confirmed.
    private var pending: [EventEnvelope]

    public init(snapshot: SessionSnapshot, deviceID: UUID) {
        self.sessionID = snapshot.sessionID
        self.deviceID = deviceID
        self.claimedSide = snapshot.slots.first(where: { $0.deviceID == deviceID })?.side
        self.confirmed = snapshot.confirmedEvents.sorted { ($0.seq ?? 0) < ($1.seq ?? 0) }
        var match = Match(id: snapshot.matchID, config: snapshot.config)
        match.replaceEvents(self.confirmed.map(\.event))
        self.match = match
        self.pending = []
        rebuildMatchEvents()
    }

    /// Optimistically applies a local event; returns the proposal envelope to
    /// send to the host.
    public mutating func propose(_ event: MatchEvent) -> EventEnvelope {
        let envelope = EventEnvelope(sessionID: sessionID, seq: nil, senderID: deviceID, event: event)
        pending.append(envelope)
        rebuildMatchEvents()
        return envelope
    }

    /// Applies a host confirmation. Drops the matching pending proposal (if
    /// this device sent it) and re-derives state from the confirmed order.
    public mutating func receiveConfirmation(_ envelope: EventEnvelope) {
        guard envelope.sessionID == sessionID, envelope.seq != nil else { return }
        guard !confirmed.contains(where: { $0.seq == envelope.seq }) else { return }
        confirmed.append(envelope)
        confirmed.sort { ($0.seq ?? 0) < ($1.seq ?? 0) }
        if envelope.senderID == deviceID,
           let index = pending.firstIndex(where: { $0.eventID == envelope.eventID }) {
            pending.remove(at: index)
        }
        rebuildMatchEvents()
    }

    /// Replaces all local state with the host's snapshot (reconnect path).
    public mutating func apply(snapshot: SessionSnapshot) {
        guard snapshot.sessionID == sessionID else { return }
        confirmed = snapshot.confirmedEvents.sorted { ($0.seq ?? 0) < ($1.seq ?? 0) }
        claimedSide = snapshot.slots.first(where: { $0.deviceID == deviceID })?.side
        pending.removeAll()
        rebuildMatchEvents()
    }

    public mutating func apply(slots: [SlotAssignment]) {
        claimedSide = slots.first(where: { $0.deviceID == deviceID })?.side
    }

    /// Confirmed events first (host order), then optimistic pending events.
    private mutating func rebuildMatchEvents() {
        match.replaceEvents(confirmed.map(\.event) + pending.map(\.event))
    }
}
