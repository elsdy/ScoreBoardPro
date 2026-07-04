import XCTest
@testable import ScoreCore

final class SessionSyncTests: XCTestCase {
    private let hostID = UUID()
    private let guestID = UUID()

    private func makeMatch() -> Match {
        Match(config: MatchConfig(
            presetID: "table_tennis",
            scoringSystem: .pointBased(TestRules.tableTennis),
            players: SidePair(
                a: PlayerInfo(name: "Host", colorHex: "#0A84FF"),
                b: PlayerInfo(name: "Guest", colorHex: "#FF375F")
            ),
            skinID: "classic_dark"
        ))
    }

    // MARK: - Host: sequencing & authorization

    func testHostAssignsMonotonicSequenceNumbers() {
        var host = HostSessionModel(hostDeviceID: hostID, match: makeMatch())
        let first = host.confirm(EventEnvelope(
            sessionID: host.sessionID, seq: nil, senderID: hostID, event: .pointScored(side: .a)
        ))
        let second = host.confirm(EventEnvelope(
            sessionID: host.sessionID, seq: nil, senderID: hostID, event: .pointScored(side: .b)
        ))
        XCTAssertEqual(first?.seq, 0)
        XCTAssertEqual(second?.seq, 1)
        XCTAssertEqual(host.match.state.points.a, 1)
        XCTAssertEqual(host.match.state.points.b, 1)
    }

    func testHostRejectsWrongSession() {
        var host = HostSessionModel(hostDeviceID: hostID, match: makeMatch())
        let foreign = EventEnvelope(
            sessionID: UUID(), seq: nil, senderID: hostID, event: .pointScored(side: .a)
        )
        XCTAssertNil(host.confirm(foreign))
    }

    func testParticipantCanOnlyScoreClaimedSide() {
        var host = HostSessionModel(hostDeviceID: hostID, match: makeMatch())
        host.claimSlot(deviceID: guestID, side: .b)

        let forOwnSide = EventEnvelope(
            sessionID: host.sessionID, seq: nil, senderID: guestID, event: .pointScored(side: .b)
        )
        XCTAssertNotNil(host.confirm(forOwnSide))

        let forOtherSide = EventEnvelope(
            sessionID: host.sessionID, seq: nil, senderID: guestID, event: .pointScored(side: .a)
        )
        XCTAssertNil(host.confirm(forOtherSide), "participants cannot score for the opponent")
    }

    func testHostCanScoreAnySideRefereeMode() {
        var host = HostSessionModel(hostDeviceID: hostID, match: makeMatch())
        host.claimSlot(deviceID: guestID, side: .b)
        let envelope = EventEnvelope(
            sessionID: host.sessionID, seq: nil, senderID: hostID, event: .pointScored(side: .b)
        )
        XCTAssertNotNil(host.confirm(envelope))
    }

    func testSlotCannotBeStolen() {
        var host = HostSessionModel(hostDeviceID: hostID, match: makeMatch())
        XCTAssertTrue(host.claimSlot(deviceID: guestID, side: .b))
        XCTAssertFalse(host.claimSlot(deviceID: UUID(), side: .b), "side B is taken")
        XCTAssertTrue(host.claimSlot(deviceID: guestID, side: .a), "the owner may move sides")
    }

    func testParticipantUndoOnlyForOwnLastPoint() {
        var host = HostSessionModel(hostDeviceID: hostID, match: makeMatch())
        host.claimSlot(deviceID: guestID, side: .b)

        // Host (side A) scores — guest must not be able to undo it.
        _ = host.confirm(EventEnvelope(
            sessionID: host.sessionID, seq: nil, senderID: hostID, event: .pointScored(side: .a)
        ))
        let undo = EventEnvelope(
            sessionID: host.sessionID, seq: nil, senderID: guestID, event: .undo
        )
        XCTAssertNil(host.confirm(undo), "guest cannot undo the host's point")

        // Guest scores; now the guest may undo its own last point.
        _ = host.confirm(EventEnvelope(
            sessionID: host.sessionID, seq: nil, senderID: guestID, event: .pointScored(side: .b)
        ))
        XCTAssertNotNil(host.confirm(EventEnvelope(
            sessionID: host.sessionID, seq: nil, senderID: guestID, event: .undo
        )))
        XCTAssertEqual(host.match.state.points.b, 0)
        XCTAssertEqual(host.match.state.points.a, 1)
    }

    // MARK: - Participant: optimistic updates & reconciliation

    func testParticipantOptimisticUpdateThenConfirmation() {
        var host = HostSessionModel(hostDeviceID: hostID, match: makeMatch())
        host.claimSlot(deviceID: guestID, side: .b)
        var participant = ParticipantSessionModel(snapshot: host.snapshot, deviceID: guestID)

        let proposal = participant.propose(.pointScored(side: .b))
        XCTAssertEqual(participant.match.state.points.b, 1, "optimistic update applies immediately")

        guard let confirmed = host.confirm(proposal) else {
            return XCTFail("host should confirm the proposal")
        }
        participant.receiveConfirmation(confirmed)
        XCTAssertEqual(participant.match.state.points.b, 1, "no double count after confirmation")
        XCTAssertEqual(participant.match.state, host.match.state)
    }

    func testParticipantReordersAroundHostConfirmations() {
        var host = HostSessionModel(hostDeviceID: hostID, match: makeMatch())
        host.claimSlot(deviceID: guestID, side: .b)
        var participant = ParticipantSessionModel(snapshot: host.snapshot, deviceID: guestID)

        // Participant proposes optimistically while the host confirms its own
        // point first — the host's ordering must win everywhere.
        let guestProposal = participant.propose(.pointScored(side: .b))
        guard let hostPoint = host.confirm(EventEnvelope(
            sessionID: host.sessionID, seq: nil, senderID: hostID, event: .pointScored(side: .a)
        )) else { return XCTFail("host point must confirm") }
        guard let guestConfirmed = host.confirm(guestProposal) else {
            return XCTFail("guest point must confirm")
        }

        participant.receiveConfirmation(hostPoint)
        participant.receiveConfirmation(guestConfirmed)

        XCTAssertEqual(participant.match.state, host.match.state)
        XCTAssertEqual(participant.match.events, host.match.events)
    }

    func testSnapshotRecoveryAfterDisconnect() {
        var host = HostSessionModel(hostDeviceID: hostID, match: makeMatch())
        host.claimSlot(deviceID: guestID, side: .b)
        var participant = ParticipantSessionModel(snapshot: host.snapshot, deviceID: guestID)

        // Events happen while the participant is offline.
        for _ in 0..<5 {
            _ = host.confirm(EventEnvelope(
                sessionID: host.sessionID, seq: nil, senderID: hostID, event: .pointScored(side: .a)
            ))
        }
        XCTAssertNotEqual(participant.match.state, host.match.state)

        // Reconnect: the host resends the full snapshot.
        participant.apply(snapshot: host.snapshot)
        XCTAssertEqual(participant.match.state, host.match.state)
        XCTAssertEqual(participant.claimedSide, .b)
    }

    // MARK: - Wire format

    func testSyncMessageRoundTrip() throws {
        let envelope = EventEnvelope(
            sessionID: UUID(), seq: 7, senderID: guestID, event: .pointScored(side: .b)
        )
        let messages: [SyncMessage] = [
            .hello(device: DeviceIdentity(id: guestID, name: "Guest iPhone")),
            .propose(envelope),
            .confirm(envelope),
            .requestSnapshot(deviceID: guestID),
            .claimSlot(deviceID: guestID, side: .a),
            .slots([SlotAssignment(deviceID: guestID, side: .a)]),
            .sessionEnded,
        ]
        for message in messages {
            let data = try message.encodedData()
            let decoded = try SyncMessage.decode(from: data)
            XCTAssertEqual(decoded, message)
        }
    }

    func testMatchEventCodableRoundTrip() throws {
        let events: [MatchEvent] = [.pointScored(side: .a), .undo, .timeout(side: .b)]
        let data = try JSONEncoder().encode(events)
        let decoded = try JSONDecoder().decode([MatchEvent].self, from: data)
        XCTAssertEqual(decoded, events)
    }
}
