import XCTest
@testable import ScoreCore

final class TennisEngineTests: XCTestCase {
    private var engine: ScoreEngine {
        ScoreEngine(system: .tennisStyle(TestRules.tennis), firstServer: .a)
    }

    // MARK: - Game scoring & callouts

    func testCalloutLadder() {
        let engine = self.engine
        var events: [MatchEvent] = []
        var state = engine.replay(events)
        XCTAssertEqual(state.tennisCallout(for: .a, advantageScoring: true), "0")

        events.append(.pointScored(side: .a))
        state = engine.replay(events)
        XCTAssertEqual(state.tennisCallout(for: .a, advantageScoring: true), "15")

        events.append(.pointScored(side: .a))
        state = engine.replay(events)
        XCTAssertEqual(state.tennisCallout(for: .a, advantageScoring: true), "30")

        events.append(.pointScored(side: .a))
        state = engine.replay(events)
        XCTAssertEqual(state.tennisCallout(for: .a, advantageScoring: true), "40")
    }

    func testGameToLoveWinsFourPoints() {
        let state = engine.replay(tennisGame(.a))
        XCTAssertEqual(state.gamesInCurrentSet.a, 1)
        XCTAssertEqual(state.points, .zero)
    }

    // MARK: - Deuce / advantage

    func testDeuceAndAdvantage() {
        let engine = self.engine
        // 40-40 (3-3 raw).
        var events = engine.events(a: 3, b: 3)
        var state = engine.replay(events)
        XCTAssertEqual(state.tennisCallout(for: .a, advantageScoring: true), "40")
        XCTAssertEqual(state.tennisCallout(for: .b, advantageScoring: true), "40")

        // A takes advantage — not a game win.
        events.append(.pointScored(side: .a))
        state = engine.replay(events)
        XCTAssertEqual(state.gamesInCurrentSet.a, 0)
        XCTAssertEqual(state.tennisCallout(for: .a, advantageScoring: true), "Ad")
        XCTAssertEqual(state.tennisCallout(for: .b, advantageScoring: true), "40")

        // B levels back to deuce.
        events.append(.pointScored(side: .b))
        state = engine.replay(events)
        XCTAssertEqual(state.tennisCallout(for: .a, advantageScoring: true), "40")
        XCTAssertEqual(state.tennisCallout(for: .b, advantageScoring: true), "40")

        // B advantage → B wins the game.
        events.append(.pointScored(side: .b))
        events.append(.pointScored(side: .b))
        state = engine.replay(events)
        XCTAssertEqual(state.gamesInCurrentSet.b, 1)
        XCTAssertEqual(state.points, .zero)
    }

    func testNoAdScoringDecidingPoint() {
        var rules = TestRules.tennis
        rules.advantageScoring = false
        let engine = ScoreEngine(system: .tennisStyle(rules), firstServer: .a)
        var events = engine.events(a: 3, b: 3)
        events.append(.pointScored(side: .b))
        let state = engine.replay(events)
        XCTAssertEqual(state.gamesInCurrentSet.b, 1, "no-ad: deuce is a deciding point")
    }

    // MARK: - Serve rotation

    func testServeAlternatesEachGame() {
        let engine = self.engine
        XCTAssertEqual(engine.replay([]).server, .a)
        XCTAssertEqual(engine.replay(tennisGames(.a, 1)).server, .b)
        XCTAssertEqual(engine.replay(tennisGames(.a, 2)).server, .a)
    }

    // MARK: - Set & tiebreak

    func testSetWonAtSixGamesWithTwoGameLead() {
        let state = engine.replay(tennisGames(.a, 6))
        XCTAssertEqual(state.gamesWon.a, 1)
        XCTAssertEqual(state.completedGames.count, 1)
        XCTAssertEqual(state.completedGames[0].score.a, 6)
        XCTAssertEqual(state.gamesInCurrentSet, .zero)
    }

    func testFiveAllRequiresSevenFive() {
        let engine = self.engine
        var events = tennisGames(.a, 5) + tennisGames(.b, 5)
        events += tennisGames(.a, 1)
        var state = engine.replay(events)
        XCTAssertEqual(state.gamesWon.a, 0, "6-5 is not a set")
        events += tennisGames(.a, 1)
        state = engine.replay(events)
        XCTAssertEqual(state.gamesWon.a, 1, "7-5 wins the set")
    }

    func testTiebreakStartsAtSixAll() {
        let engine = self.engine
        var events = tennisGames(.a, 5) + tennisGames(.b, 5)
        events += tennisGames(.a, 1) + tennisGames(.b, 1)
        let state = engine.replay(events)
        XCTAssertTrue(state.isTiebreak)
        XCTAssertEqual(state.gamesInCurrentSet.a, 6)
        XCTAssertEqual(state.gamesInCurrentSet.b, 6)
    }

    func testTiebreakWonAtSevenByTwo() {
        let engine = self.engine
        var events = tennisGames(.a, 5) + tennisGames(.b, 5)
        events += tennisGames(.a, 1) + tennisGames(.b, 1)
        events += engine.events(a: 7, b: 5)
        let state = engine.replay(events)
        XCTAssertFalse(state.isTiebreak)
        XCTAssertEqual(state.gamesWon.a, 1, "tiebreak decides the set 7-6")
        XCTAssertEqual(state.completedGames[0].score.a, 7)
        XCTAssertEqual(state.completedGames[0].score.b, 6)
    }

    func testTiebreakRequiresTwoPointMargin() {
        let engine = self.engine
        var events = tennisGames(.a, 5) + tennisGames(.b, 5)
        events += tennisGames(.a, 1) + tennisGames(.b, 1)
        events += engine.events(a: 7, b: 6)
        var state = engine.replay(events)
        XCTAssertTrue(state.isTiebreak, "7-6 in the tiebreak continues play")
        events.append(.pointScored(side: .a))
        state = engine.replay(events)
        XCTAssertEqual(state.gamesWon.a, 1, "8-6 ends the tiebreak")
    }

    func testTiebreakServePattern() {
        let engine = self.engine
        var events = tennisGames(.a, 5) + tennisGames(.b, 5)
        events += tennisGames(.a, 1) + tennisGames(.b, 1)
        // 12 games played → first server of the tiebreak follows rotation: .a.
        let tiebreakStart = engine.replay(events)
        XCTAssertTrue(tiebreakStart.isTiebreak)
        let first = tiebreakStart.server

        // After 1 point the serve flips, then changes every 2 points.
        events.append(.pointScored(side: .a))
        XCTAssertEqual(engine.replay(events).server, first.opponent)
        events.append(.pointScored(side: .b))
        XCTAssertEqual(engine.replay(events).server, first.opponent)
        events.append(.pointScored(side: .b))
        XCTAssertEqual(engine.replay(events).server, first)
    }

    // MARK: - Match

    func testMatchWonAtTwoSets() {
        let state = engine.replay(tennisGames(.a, 12))
        XCTAssertEqual(state.phase, .finished(winner: .a))
        XCTAssertEqual(state.gamesWon.a, 2)
        XCTAssertEqual(state.completedGames.count, 2)
    }

    // MARK: - Side switching

    func testSidesSwitchAfterOddGames() {
        let engine = self.engine
        var state = engine.replay(tennisGames(.a, 1))
        XCTAssertTrue(state.sidesSwapped, "switch after game 1")
        state = engine.replay(tennisGames(.a, 2))
        XCTAssertTrue(state.sidesSwapped, "no switch after game 2 (still swapped from game 1)")
        state = engine.replay(tennisGames(.a, 3))
        XCTAssertFalse(state.sidesSwapped, "switch again after game 3")
    }
}
