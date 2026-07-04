import XCTest
@testable import ScoreCore

enum TestRules {
    static var tableTennis: PointRules {
        PointRules(
            pointsToWinGame: 11,
            mustWinBy: 2,
            gamesToWinMatch: 3,
            serveRotation: .everyNPoints(2),
            switchSidesRule: SwitchSidesRule(betweenGames: true, decidingGameAtPoints: 5),
            nextGameServePolicy: .alternate
        )
    }

    static var badminton: PointRules {
        PointRules(
            pointsToWinGame: 21,
            mustWinBy: 2,
            gamesToWinMatch: 2,
            maxPointCap: 30,
            serveRotation: .winnerServes,
            switchSidesRule: SwitchSidesRule(betweenGames: true, decidingGameAtPoints: 11),
            nextGameServePolicy: .gameWinner
        )
    }

    static var volleyball: PointRules {
        PointRules(
            pointsToWinGame: 25,
            mustWinBy: 2,
            gamesToWinMatch: 3,
            decidingGamePointsToWin: 15,
            serveRotation: .winnerServes,
            switchSidesRule: SwitchSidesRule(betweenGames: true, decidingGameAtPoints: 8),
            nextGameServePolicy: .alternate
        )
    }

    static var tennis: TennisRules {
        TennisRules(gamesPerSet: 6, setsToWinMatch: 2, tiebreakAtGamesAll: 6, tiebreakPoints: 7)
    }
}

extension ScoreEngine {
    /// Replays `a` points for side A and `b` points for side B, interleaved
    /// A-first (order matters only for serve assertions, not for scores).
    func stateAfter(a: Int, b: Int, prior: [MatchEvent] = []) -> MatchState {
        replay(prior + events(a: a, b: b))
    }

    func events(a: Int, b: Int) -> [MatchEvent] {
        var events: [MatchEvent] = []
        var remainingA = a
        var remainingB = b
        while remainingA > 0 || remainingB > 0 {
            if remainingA > 0 {
                events.append(.pointScored(side: .a))
                remainingA -= 1
            }
            if remainingB > 0 {
                events.append(.pointScored(side: .b))
                remainingB -= 1
            }
        }
        return events
    }

    /// Events that make side `winner` take a whole game/set cleanly.
    func gameSweep(winner: TeamSide, points: Int) -> [MatchEvent] {
        Array(repeating: .pointScored(side: winner), count: points)
    }
}

/// Events for one side to win a single tennis game to love (4 points).
func tennisGame(_ side: TeamSide) -> [MatchEvent] {
    Array(repeating: .pointScored(side: side), count: 4)
}

/// Events for `side` to win `count` tennis games to love.
func tennisGames(_ side: TeamSide, _ count: Int) -> [MatchEvent] {
    Array(repeating: MatchEvent.pointScored(side: side), count: 4 * count)
}
