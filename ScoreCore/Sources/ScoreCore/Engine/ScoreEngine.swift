import Foundation

/// Pure, UI-framework-free scoring engine shared by iOS and watchOS.
///
/// The engine is event-sourced: state is never mutated in place. The current
/// `MatchState` is always derived by replaying the event log, which makes
/// undo trivial and multi-device event merging deterministic.
public struct ScoreEngine: Sendable, Equatable {
    public let system: ScoringSystem
    public let firstServer: TeamSide

    public init(system: ScoringSystem, firstServer: TeamSide = .a) {
        self.system = system
        self.firstServer = firstServer
    }

    public func initialState() -> MatchState {
        MatchState(firstServer: firstServer)
    }

    /// Resolves `.undo` events: each undo removes the most recent
    /// `.pointScored` still in the effective list.
    public static func effectiveEvents(from events: [MatchEvent]) -> [MatchEvent] {
        var effective: [MatchEvent] = []
        for event in events {
            if case .undo = event {
                if let lastPoint = effective.lastIndex(where: { candidate in
                    if case .pointScored = candidate { return true }
                    return false
                }) {
                    effective.remove(at: lastPoint)
                }
            } else {
                effective.append(event)
            }
        }
        return effective
    }

    /// Derives the current state from a raw event log (undos included).
    public func replay(_ events: [MatchEvent]) -> MatchState {
        Self.effectiveEvents(from: events).reduce(initialState()) { state, event in
            apply(event, to: state)
        }
    }

    /// Applies a single (non-undo) event. Pure function: returns a new state.
    public func apply(_ event: MatchEvent, to state: MatchState) -> MatchState {
        switch event {
        case .undo:
            // Undo is resolved at the log level (see `effectiveEvents`).
            return state
        case .timeout(let side):
            var next = state
            next.timeoutsTaken[side] += 1
            return next
        case .pointScored(let side):
            guard !state.phase.isFinished else { return state }
            switch system {
            case .pointBased(let rules):
                return applyPoint(side: side, rules: rules, to: state)
            case .tennisStyle(let rules):
                return applyTennisPoint(side: side, rules: rules, to: state)
            }
        }
    }

    // MARK: - Point-based sports

    private func applyPoint(side: TeamSide, rules: PointRules, to state: MatchState) -> MatchState {
        var next = state
        next.gameJustEnded = false
        next.sidesJustSwitched = false
        next.points[side] += 1
        next.pointsPlayedInCurrentGame += 1

        let target = rules.pointsToWin(
            gameIndex: next.completedGames.count,
            gamesWonSoFar: next.gamesWon
        )
        let mine = next.points[side]
        let theirs = next.points[side.opponent]
        let reachedCap = rules.maxPointCap.map { mine >= $0 } ?? false
        let gameWon = reachedCap || (mine >= target && mine - theirs >= rules.mustWinBy)

        if gameWon {
            finishGame(winner: side, rules: rules, state: &next)
        } else {
            if let switchRule = rules.switchSidesRule,
               let switchAt = switchRule.decidingGameAtPoints,
               isDecidingGame(gamesWon: next.gamesWon, rules: rules),
               mine == switchAt, theirs < switchAt {
                next.sidesSwapped.toggle()
                next.sidesJustSwitched = true
            }
            next.server = nextServer(
                afterPointWonBy: side,
                rules: rules,
                target: target,
                state: next
            )
        }
        return next
    }

    private func isDecidingGame(gamesWon: SidePair<Int>, rules: PointRules) -> Bool {
        gamesWon.a == rules.gamesToWinMatch - 1 && gamesWon.b == rules.gamesToWinMatch - 1
    }

    private func nextServer(
        afterPointWonBy winner: TeamSide,
        rules: PointRules,
        target: Int,
        state: MatchState
    ) -> TeamSide {
        switch rules.serveRotation {
        case .winnerServes:
            return winner
        case .everyNPoints(let n):
            // Before the deuce zone the serve changes every `n` rallies;
            // once both sides are one point from the target it changes
            // every rally (table tennis: from 10-10, every point).
            let deuceThreshold = 2 * (target - 1)
            let played = state.pointsPlayedInCurrentGame
            let serveIndex: Int
            if played < deuceThreshold {
                serveIndex = played / n
            } else {
                serveIndex = deuceThreshold / n + (played - deuceThreshold)
            }
            return serveIndex.isMultiple(of: 2)
                ? state.currentGameFirstServer
                : state.currentGameFirstServer.opponent
        }
    }

    private func finishGame(winner: TeamSide, rules: PointRules, state: inout MatchState) {
        state.completedGames.append(CompletedGame(score: state.points, winner: winner))
        state.gamesWon[winner] += 1
        state.gameJustEnded = true
        state.lastCompletedGameWinner = winner

        if state.gamesWon[winner] >= rules.gamesToWinMatch {
            state.phase = .finished(winner: winner)
            return
        }

        state.points = .zero
        state.pointsPlayedInCurrentGame = 0

        switch rules.nextGameServePolicy ?? .alternate {
        case .alternate:
            let gameIndex = state.completedGames.count
            state.currentGameFirstServer = gameIndex.isMultiple(of: 2)
                ? firstServer
                : firstServer.opponent
        case .gameWinner:
            state.currentGameFirstServer = winner
        }
        state.server = state.currentGameFirstServer

        if let switchRule = rules.switchSidesRule, switchRule.betweenGames {
            state.sidesSwapped.toggle()
            state.sidesJustSwitched = true
        }
    }

    // MARK: - Tennis

    private func applyTennisPoint(side: TeamSide, rules: TennisRules, to state: MatchState) -> MatchState {
        var next = state
        next.gameJustEnded = false
        next.sidesJustSwitched = false
        next.points[side] += 1
        next.pointsPlayedInCurrentGame += 1

        let mine = next.points[side]
        let theirs = next.points[side.opponent]

        if next.isTiebreak {
            if mine >= rules.tiebreakPoints && mine - theirs >= 2 {
                finishTennisGame(winner: side, rules: rules, state: &next)
            } else {
                let played = next.pointsPlayedInCurrentGame
                // First server serves 1 point, then sides alternate every 2.
                let serveIndex = (played + 1) / 2
                next.server = serveIndex.isMultiple(of: 2)
                    ? next.currentGameFirstServer
                    : next.currentGameFirstServer.opponent
                // Ends change every 6 points of a tiebreak.
                if played.isMultiple(of: 6) {
                    next.sidesSwapped.toggle()
                    next.sidesJustSwitched = true
                }
            }
        } else {
            let requiredLead = rules.advantageScoring ? 2 : 1
            if mine >= 4 && mine - theirs >= requiredLead {
                finishTennisGame(winner: side, rules: rules, state: &next)
            }
        }
        return next
    }

    private func finishTennisGame(winner: TeamSide, rules: TennisRules, state: inout MatchState) {
        let wasTiebreak = state.isTiebreak
        state.isTiebreak = false
        state.gamesInCurrentSet[winner] += 1
        state.totalGamesInCurrentSet += 1
        state.points = .zero
        state.pointsPlayedInCurrentGame = 0

        // Serve alternates every game; a tiebreak counts as one game, which
        // also yields the correct first server for the following set.
        state.currentGameFirstServer = state.currentGameFirstServer.opponent
        state.server = state.currentGameFirstServer

        // Players change ends after odd-numbered games within a set.
        if state.totalGamesInCurrentSet % 2 == 1 {
            state.sidesSwapped.toggle()
            state.sidesJustSwitched = true
        }

        let mine = state.gamesInCurrentSet[winner]
        let theirs = state.gamesInCurrentSet[winner.opponent]

        var setWon = false
        if wasTiebreak {
            setWon = true
        } else if mine >= rules.gamesPerSet && mine - theirs >= 2 {
            setWon = true
        } else if let tiebreakAt = rules.tiebreakAtGamesAll,
                  mine == tiebreakAt, theirs == tiebreakAt {
            state.isTiebreak = true
        }

        guard setWon else { return }

        state.completedGames.append(
            CompletedGame(score: state.gamesInCurrentSet, winner: winner)
        )
        state.gamesWon[winner] += 1
        state.gameJustEnded = true
        state.lastCompletedGameWinner = winner

        if state.gamesWon[winner] >= rules.setsToWinMatch {
            state.phase = .finished(winner: winner)
        } else {
            state.gamesInCurrentSet = .zero
            state.totalGamesInCurrentSet = 0
        }
    }
}
