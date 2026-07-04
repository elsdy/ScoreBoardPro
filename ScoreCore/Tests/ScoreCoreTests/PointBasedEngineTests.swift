import XCTest
@testable import ScoreCore

final class PointBasedEngineTests: XCTestCase {
    private var tableTennis: ScoreEngine {
        ScoreEngine(system: .pointBased(TestRules.tableTennis), firstServer: .a)
    }

    // MARK: - Basic scoring

    func testPointIncrementsScore() {
        let state = tableTennis.replay([.pointScored(side: .a)])
        XCTAssertEqual(state.points.a, 1)
        XCTAssertEqual(state.points.b, 0)
        XCTAssertEqual(state.phase, .playing)
    }

    func testGameWonAtElevenWithTwoPointLead() {
        let engine = tableTennis
        let state = engine.stateAfter(a: 11, b: 5)
        XCTAssertEqual(state.gamesWon.a, 1)
        XCTAssertEqual(state.points, .zero)
        XCTAssertEqual(state.completedGames.count, 1)
        XCTAssertEqual(state.completedGames[0].score.a, 11)
        XCTAssertEqual(state.completedGames[0].score.b, 5)
        XCTAssertEqual(state.completedGames[0].winner, .a)
        XCTAssertTrue(state.gameJustEnded)
    }

    // MARK: - Deuce

    func testDeuceRequiresTwoPointLead() {
        let engine = tableTennis
        // 10-10, then A scores: 11-10 is NOT a win.
        var events = engine.events(a: 10, b: 10)
        events.append(.pointScored(side: .a))
        var state = engine.replay(events)
        XCTAssertEqual(state.points.a, 11)
        XCTAssertEqual(state.gamesWon.a, 0)
        XCTAssertEqual(state.phase, .playing)

        // 12-10 wins.
        events.append(.pointScored(side: .a))
        state = engine.replay(events)
        XCTAssertEqual(state.gamesWon.a, 1)
        XCTAssertEqual(state.completedGames[0].score.a, 12)
        XCTAssertEqual(state.completedGames[0].score.b, 10)
    }

    func testLongDeuceContinuesUntilTwoPointLead() {
        let engine = tableTennis
        // 15-15 → 16-15 no win → 17-15 win.
        var events = engine.events(a: 15, b: 15)
        events.append(.pointScored(side: .a))
        XCTAssertEqual(engine.replay(events).gamesWon.a, 0)
        events.append(.pointScored(side: .a))
        XCTAssertEqual(engine.replay(events).gamesWon.a, 1)
    }

    // MARK: - Serve rotation (table tennis: every 2, every 1 after deuce)

    func testServeChangesEveryTwoPoints() {
        let engine = tableTennis
        XCTAssertEqual(engine.replay([]).server, .a)

        var events: [MatchEvent] = [.pointScored(side: .a)]
        XCTAssertEqual(engine.replay(events).server, .a, "A serves points 1-2")

        events.append(.pointScored(side: .b))
        XCTAssertEqual(engine.replay(events).server, .b, "B serves points 3-4")

        events.append(.pointScored(side: .a))
        XCTAssertEqual(engine.replay(events).server, .b)

        events.append(.pointScored(side: .a))
        XCTAssertEqual(engine.replay(events).server, .a, "back to A for points 5-6")
    }

    func testServeChangesEveryPointAfterTen() {
        let engine = tableTennis
        var events = engine.events(a: 10, b: 10)
        // 20 points played; the deuce zone begins — serve alternates each rally.
        let serverAtDeuce = engine.replay(events).server
        events.append(.pointScored(side: .a))
        let next = engine.replay(events).server
        XCTAssertEqual(next, serverAtDeuce.opponent, "serve must flip every point from 10-10")

        events.append(.pointScored(side: .b))
        XCTAssertEqual(engine.replay(events).server, serverAtDeuce)
    }

    func testFirstServerAlternatesEachGame() {
        let engine = tableTennis
        // A wins game 1 to love; B should serve first in game 2.
        let state = engine.replay(engine.gameSweep(winner: .a, points: 11))
        XCTAssertEqual(state.server, .b)
        XCTAssertEqual(state.currentGameFirstServer, .b)
    }

    func testWinnerServesRotation() {
        let engine = ScoreEngine(system: .pointBased(TestRules.badminton), firstServer: .a)
        var events: [MatchEvent] = [.pointScored(side: .b)]
        XCTAssertEqual(engine.replay(events).server, .b)
        events.append(.pointScored(side: .a))
        XCTAssertEqual(engine.replay(events).server, .a)
        events.append(.pointScored(side: .a))
        XCTAssertEqual(engine.replay(events).server, .a)
    }

    // MARK: - Badminton point cap

    func testBadmintonThirtyPointCapWinsWithoutMargin() {
        let engine = ScoreEngine(system: .pointBased(TestRules.badminton), firstServer: .a)
        var events = engine.events(a: 29, b: 29)
        events.append(.pointScored(side: .a))
        let state = engine.replay(events)
        XCTAssertEqual(state.gamesWon.a, 1, "30-29 ends the game at the cap")
        XCTAssertEqual(state.completedGames[0].score.a, 30)
        XCTAssertEqual(state.completedGames[0].score.b, 29)
    }

    // MARK: - Volleyball deciding set

    func testVolleyballDecidingSetPlaysToFifteen() {
        let engine = ScoreEngine(system: .pointBased(TestRules.volleyball), firstServer: .a)
        // A wins sets 1-2, B wins sets 3-4 → deciding 5th set.
        var events: [MatchEvent] = []
        events += engine.gameSweep(winner: .a, points: 25)
        events += engine.gameSweep(winner: .a, points: 25)
        events += engine.gameSweep(winner: .b, points: 25)
        events += engine.gameSweep(winner: .b, points: 25)
        // 15-13 wins the deciding set (not 25).
        events += engine.events(a: 14, b: 13)
        events.append(.pointScored(side: .a))
        let state = engine.replay(events)
        XCTAssertEqual(state.phase, .finished(winner: .a))
        XCTAssertEqual(state.completedGames.last?.score.a, 15)
    }

    func testVolleyballNonDecidingSetStillPlaysToTwentyFive() {
        let engine = ScoreEngine(system: .pointBased(TestRules.volleyball), firstServer: .a)
        let state = engine.stateAfter(a: 15, b: 10)
        XCTAssertEqual(state.gamesWon.a, 0, "15 points must not win a regular set")
    }

    // MARK: - Match completion

    func testMatchFinishesAtRequiredGames() {
        let engine = tableTennis
        var events: [MatchEvent] = []
        for _ in 0..<3 {
            events += engine.gameSweep(winner: .a, points: 11)
        }
        let state = engine.replay(events)
        XCTAssertEqual(state.phase, .finished(winner: .a))
        XCTAssertEqual(state.gamesWon.a, 3)
    }

    func testPointsIgnoredAfterMatchFinished() {
        let engine = tableTennis
        var events: [MatchEvent] = []
        for _ in 0..<3 {
            events += engine.gameSweep(winner: .a, points: 11)
        }
        let finished = engine.replay(events)
        events.append(.pointScored(side: .b))
        XCTAssertEqual(engine.replay(events), finished, "events after match end are no-ops")
    }

    // MARK: - Side switching

    func testSidesSwitchBetweenGames() {
        let engine = tableTennis
        let state = engine.replay(engine.gameSweep(winner: .a, points: 11))
        XCTAssertTrue(state.sidesSwapped)
        XCTAssertTrue(state.sidesJustSwitched)
    }

    func testSidesSwitchMidDecidingGameAtFive() {
        let engine = tableTennis
        var events: [MatchEvent] = []
        events += engine.gameSweep(winner: .a, points: 11)
        events += engine.gameSweep(winner: .b, points: 11)
        events += engine.gameSweep(winner: .a, points: 11)
        events += engine.gameSweep(winner: .b, points: 11)
        // Deciding game. Two switches happened between games 1-2, 2-3, 3-4, 4-5 (4 total).
        let beforeDeciding = engine.replay(events).sidesSwapped
        events += engine.events(a: 4, b: 3)
        XCTAssertEqual(engine.replay(events).sidesSwapped, beforeDeciding)
        events.append(.pointScored(side: .a))
        let state = engine.replay(events)
        XCTAssertEqual(state.sidesSwapped, !beforeDeciding, "switch when leader reaches 5 in the deciding game")
        XCTAssertTrue(state.sidesJustSwitched)

        // B reaching 5 afterwards must not switch again.
        var after = events
        after.append(contentsOf: [.pointScored(side: .b), .pointScored(side: .b)])
        XCTAssertEqual(engine.replay(after).sidesSwapped, !beforeDeciding)
    }

    // MARK: - Timeouts

    func testTimeoutOnlyIncrementsCounter() {
        let engine = tableTennis
        let events: [MatchEvent] = [.pointScored(side: .a), .timeout(side: .b)]
        let state = engine.replay(events)
        XCTAssertEqual(state.timeoutsTaken.b, 1)
        XCTAssertEqual(state.points.a, 1)
        XCTAssertEqual(state.points.b, 0)
    }
}
