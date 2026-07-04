import XCTest
@testable import ScoreCore

final class UndoTests: XCTestCase {
    private var engine: ScoreEngine {
        ScoreEngine(system: .pointBased(TestRules.tableTennis), firstServer: .a)
    }

    func testUndoRemovesLastPoint() {
        let engine = self.engine
        let events: [MatchEvent] = [
            .pointScored(side: .a),
            .pointScored(side: .b),
            .pointScored(side: .a),
            .undo,
        ]
        let state = engine.replay(events)
        XCTAssertEqual(state.points.a, 1)
        XCTAssertEqual(state.points.b, 1)
    }

    func testUndoOnEmptyLogIsNoOp() {
        let state = engine.replay([.undo])
        XCTAssertEqual(state, engine.initialState())
    }

    func testUndoRestoresServeRotation() {
        let engine = self.engine
        var events: [MatchEvent] = [.pointScored(side: .a), .pointScored(side: .a)]
        // After 2 points the serve moved to B.
        XCTAssertEqual(engine.replay(events).server, .b)
        events.append(.undo)
        XCTAssertEqual(engine.replay(events).server, .a, "undo must roll the serve back")
    }

    func testUndoRevertsGameCompletion() {
        let engine = self.engine
        var events = engine.gameSweep(winner: .a, points: 11)
        var state = engine.replay(events)
        XCTAssertEqual(state.gamesWon.a, 1)
        XCTAssertTrue(state.sidesSwapped)

        events.append(.undo)
        state = engine.replay(events)
        XCTAssertEqual(state.gamesWon.a, 0, "undo reopens the finished game")
        XCTAssertEqual(state.points.a, 10)
        XCTAssertTrue(state.completedGames.isEmpty)
        XCTAssertFalse(state.sidesSwapped, "the between-games side switch is rolled back too")
    }

    func testUndoRevertsMatchCompletion() {
        let engine = self.engine
        var events: [MatchEvent] = []
        for _ in 0..<3 {
            events += engine.gameSweep(winner: .a, points: 11)
        }
        XCTAssertTrue(engine.replay(events).phase.isFinished)
        events.append(.undo)
        let state = engine.replay(events)
        XCTAssertEqual(state.phase, .playing)
        XCTAssertEqual(state.gamesWon.a, 2)
        XCTAssertEqual(state.points.a, 10)
    }

    func testUndoSkipsNonPointEvents() {
        let engine = self.engine
        let events: [MatchEvent] = [
            .pointScored(side: .a),
            .timeout(side: .b),
            .undo,
        ]
        let state = engine.replay(events)
        XCTAssertEqual(state.points.a, 0, "undo reverts the last point, not the timeout")
        XCTAssertEqual(state.timeoutsTaken.b, 1)
    }

    func testMultipleUndosStack() {
        let engine = self.engine
        let events: [MatchEvent] = [
            .pointScored(side: .a),
            .pointScored(side: .b),
            .undo,
            .undo,
            .undo,
        ]
        XCTAssertEqual(engine.replay(events), engine.initialState())
    }

    func testCanUndoReflectsRemainingPoints() {
        let config = MatchConfig(
            presetID: "table_tennis",
            scoringSystem: .pointBased(TestRules.tableTennis),
            players: SidePair(
                a: PlayerInfo(name: "A", colorHex: "#0A84FF"),
                b: PlayerInfo(name: "B", colorHex: "#FF375F")
            ),
            skinID: "classic_dark"
        )
        var match = Match(config: config)
        XCTAssertFalse(match.canUndo)
        match.append(.pointScored(side: .a))
        XCTAssertTrue(match.canUndo)
        match.append(.undo)
        XCTAssertFalse(match.canUndo)
    }
}
