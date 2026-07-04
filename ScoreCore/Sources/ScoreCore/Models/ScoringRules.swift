import Foundation

// MARK: - Scoring system

/// The scoring model a sport uses. Declared as data so presets stay declarative.
public enum ScoringSystem: Codable, Equatable, Sendable {
    /// Rally-point sports: table tennis, badminton, volleyball, squash.
    case pointBased(PointRules)
    /// Tennis: 0-15-30-40, deuce/advantage, games and sets, tiebreaks.
    case tennisStyle(TennisRules)

    private enum CodingKeys: String, CodingKey {
        case type
        case rules
    }

    private enum Kind: String, Codable {
        case pointBased
        case tennisStyle
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        switch try container.decode(Kind.self, forKey: .type) {
        case .pointBased:
            self = .pointBased(try container.decode(PointRules.self, forKey: .rules))
        case .tennisStyle:
            self = .tennisStyle(try container.decode(TennisRules.self, forKey: .rules))
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .pointBased(let rules):
            try container.encode(Kind.pointBased, forKey: .type)
            try container.encode(rules, forKey: .rules)
        case .tennisStyle(let rules):
            try container.encode(Kind.tennisStyle, forKey: .type)
            try container.encode(rules, forKey: .rules)
        }
    }
}

// MARK: - Point-based rules

public struct PointRules: Codable, Equatable, Sendable {
    /// Points required to win a game (table tennis 11, badminton 21, volleyball 25).
    public var pointsToWinGame: Int
    /// Required winning margin — deuce continues until this lead is reached.
    public var mustWinBy: Int
    /// Games required to win the match (best of 5 → 3).
    public var gamesToWinMatch: Int
    /// Hard cap where the game ends regardless of margin (badminton 30).
    public var maxPointCap: Int?
    /// Override for the deciding game's target (volleyball 5th set → 15).
    public var decidingGamePointsToWin: Int?
    /// How the serve rotates between rallies.
    public var serveRotation: ServeRotation
    /// When the sides physically switch ends. `nil` means never.
    public var switchSidesRule: SwitchSidesRule?
    /// Who serves first in the next game. `nil` defaults to `.alternate`.
    public var nextGameServePolicy: NextGameServePolicy?

    public init(
        pointsToWinGame: Int,
        mustWinBy: Int,
        gamesToWinMatch: Int,
        maxPointCap: Int? = nil,
        decidingGamePointsToWin: Int? = nil,
        serveRotation: ServeRotation,
        switchSidesRule: SwitchSidesRule? = nil,
        nextGameServePolicy: NextGameServePolicy? = nil
    ) {
        self.pointsToWinGame = pointsToWinGame
        self.mustWinBy = mustWinBy
        self.gamesToWinMatch = gamesToWinMatch
        self.maxPointCap = maxPointCap
        self.decidingGamePointsToWin = decidingGamePointsToWin
        self.serveRotation = serveRotation
        self.switchSidesRule = switchSidesRule
        self.nextGameServePolicy = nextGameServePolicy
    }

    /// The target score for a given zero-based game index.
    public func pointsToWin(gameIndex: Int, gamesWonSoFar: SidePair<Int>) -> Int {
        if let decidingGamePointsToWin,
           gamesWonSoFar.a == gamesToWinMatch - 1,
           gamesWonSoFar.b == gamesToWinMatch - 1 {
            return decidingGamePointsToWin
        }
        return pointsToWinGame
    }
}

/// Who serves first in the game following a completed game.
public enum NextGameServePolicy: String, Codable, Equatable, Sendable {
    /// First serve alternates between sides each game (table tennis, volleyball).
    case alternate
    /// The winner of the previous game serves first (badminton, squash).
    case gameWinner
}

public enum ServeRotation: Codable, Equatable, Sendable {
    /// Serve changes every `n` rallies; once both sides are one point from the
    /// target (deuce zone) it changes every rally. Table tennis: n = 2.
    case everyNPoints(Int)
    /// The side that won the previous rally serves next (badminton, squash, volleyball).
    case winnerServes

    private enum CodingKeys: String, CodingKey {
        case type
        case n
    }

    private enum Kind: String, Codable {
        case everyNPoints
        case winnerServes
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        switch try container.decode(Kind.self, forKey: .type) {
        case .everyNPoints:
            self = .everyNPoints(try container.decode(Int.self, forKey: .n))
        case .winnerServes:
            self = .winnerServes
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .everyNPoints(let n):
            try container.encode(Kind.everyNPoints, forKey: .type)
            try container.encode(n, forKey: .n)
        case .winnerServes:
            try container.encode(Kind.winnerServes, forKey: .type)
        }
    }
}

public struct SwitchSidesRule: Codable, Equatable, Sendable {
    /// Switch ends after every completed game.
    public var betweenGames: Bool
    /// In the deciding game, switch when the leading side first reaches this
    /// score (table tennis 5, volleyball 8).
    public var decidingGameAtPoints: Int?

    public init(betweenGames: Bool, decidingGameAtPoints: Int? = nil) {
        self.betweenGames = betweenGames
        self.decidingGameAtPoints = decidingGameAtPoints
    }
}

// MARK: - Tennis rules

public struct TennisRules: Codable, Equatable, Sendable {
    /// Games required to win a set (typically 6, with a 2-game margin).
    public var gamesPerSet: Int
    /// Sets required to win the match (best of 3 → 2).
    public var setsToWinMatch: Int
    /// Games-all score that triggers a tiebreak (6-6). `nil` disables tiebreaks.
    public var tiebreakAtGamesAll: Int?
    /// Points required to win a tiebreak (7, win by 2).
    public var tiebreakPoints: Int
    /// `true` for deuce/advantage scoring, `false` for no-ad (deciding point at deuce).
    public var advantageScoring: Bool

    public init(
        gamesPerSet: Int,
        setsToWinMatch: Int,
        tiebreakAtGamesAll: Int? = 6,
        tiebreakPoints: Int = 7,
        advantageScoring: Bool = true
    ) {
        self.gamesPerSet = gamesPerSet
        self.setsToWinMatch = setsToWinMatch
        self.tiebreakAtGamesAll = tiebreakAtGamesAll
        self.tiebreakPoints = tiebreakPoints
        self.advantageScoring = advantageScoring
    }
}
