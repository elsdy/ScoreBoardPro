import Foundation

public enum MatchPhase: Codable, Equatable, Sendable {
    case playing
    case finished(winner: TeamSide)

    public var isFinished: Bool {
        if case .finished = self { return true }
        return false
    }

    private enum CodingKeys: String, CodingKey {
        case type
        case winner
    }

    private enum Kind: String, Codable {
        case playing
        case finished
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        switch try container.decode(Kind.self, forKey: .type) {
        case .playing:
            self = .playing
        case .finished:
            self = .finished(winner: try container.decode(TeamSide.self, forKey: .winner))
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .playing:
            try container.encode(Kind.playing, forKey: .type)
        case .finished(let winner):
            try container.encode(Kind.finished, forKey: .type)
            try container.encode(winner, forKey: .winner)
        }
    }
}

/// A completed game (point-based sports) or completed set (tennis: games per side).
public struct CompletedGame: Codable, Equatable, Sendable {
    public let score: SidePair<Int>
    public let winner: TeamSide

    public init(score: SidePair<Int>, winner: TeamSide) {
        self.score = score
        self.winner = winner
    }
}

/// The full derived state of a match. Produced only by replaying events —
/// never mutated by UI code.
public struct MatchState: Codable, Equatable, Sendable {
    /// Points in the game currently being played. Tennis: raw point counts
    /// within the current game (use `tennisCallout` for 0/15/30/40/Ad display).
    public var points: SidePair<Int>
    /// Tennis only: games won inside the current set.
    public var gamesInCurrentSet: SidePair<Int>
    /// Games won (point-based) or sets won (tennis).
    public var gamesWon: SidePair<Int>
    /// History of finished games/sets, in order.
    public var completedGames: [CompletedGame]
    /// The side serving the next rally.
    public var server: TeamSide
    /// Tennis: whether the current game is a tiebreak.
    public var isTiebreak: Bool
    public var phase: MatchPhase
    /// Toggles whenever the players switch ends; UI mirrors the layout.
    public var sidesSwapped: Bool
    /// Winner of the most recently completed game — drives "set won" banners.
    public var lastCompletedGameWinner: TeamSide?
    /// Set when the last applied event ended a game (cleared on the next point).
    public var gameJustEnded: Bool
    /// Set when the last applied event triggered an end change.
    public var sidesJustSwitched: Bool
    /// Timeouts taken per side (informational).
    public var timeoutsTaken: SidePair<Int>
    /// Total points played in the current game (serves derivation for table tennis).
    public var pointsPlayedInCurrentGame: Int
    /// The side that served first in the current game.
    public var currentGameFirstServer: TeamSide
    /// Tennis: total games completed in the current set (side switching).
    public var totalGamesInCurrentSet: Int

    public init(firstServer: TeamSide) {
        self.points = .zero
        self.gamesInCurrentSet = .zero
        self.gamesWon = .zero
        self.completedGames = []
        self.server = firstServer
        self.isTiebreak = false
        self.phase = .playing
        self.sidesSwapped = false
        self.lastCompletedGameWinner = nil
        self.gameJustEnded = false
        self.sidesJustSwitched = false
        self.timeoutsTaken = .zero
        self.pointsPlayedInCurrentGame = 0
        self.currentGameFirstServer = firstServer
        self.totalGamesInCurrentSet = 0
    }
}

extension MatchState {
    /// Tennis score callout for a side within the current game ("0", "15",
    /// "30", "40", "Ad"). Tiebreaks use plain numbers.
    public func tennisCallout(for side: TeamSide, advantageScoring: Bool) -> String {
        if isTiebreak {
            return String(points[side])
        }
        let mine = points[side]
        let theirs = points[side.opponent]
        let ladder = ["0", "15", "30", "40"]
        if mine >= 3 && theirs >= 3 && advantageScoring {
            if mine == theirs { return "40" }
            return mine > theirs ? "Ad" : "40"
        }
        return ladder[min(mine, ladder.count - 1)]
    }
}
