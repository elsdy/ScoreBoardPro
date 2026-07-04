import Foundation

/// Messages a watch sends to its own paired iPhone. The watch never talks to
/// other devices directly — the phone relays into the multipeer session.
public enum WatchCommand: Codable, Equatable, Sendable {
    /// Tap = +1. `side == nil` means "my claimed side".
    case scorePoint(side: TeamSide?)
    case undo
    /// Ask the phone to resend the latest state (watch app relaunch).
    case requestState

    private enum CodingKeys: String, CodingKey {
        case type, side
    }

    private enum Kind: String, Codable {
        case scorePoint, undo, requestState
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        switch try container.decode(Kind.self, forKey: .type) {
        case .scorePoint:
            self = .scorePoint(side: try container.decodeIfPresent(TeamSide.self, forKey: .side))
        case .undo:
            self = .undo
        case .requestState:
            self = .requestState
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .scorePoint(let side):
            try container.encode(Kind.scorePoint, forKey: .type)
            try container.encodeIfPresent(side, forKey: .side)
        case .undo:
            try container.encode(Kind.undo, forKey: .type)
        case .requestState:
            try container.encode(Kind.requestState, forKey: .type)
        }
    }
}

/// Compact state the phone pushes to the watch. Sent via `sendMessage` when
/// reachable and always mirrored into `updateApplicationContext` so the watch
/// recovers the latest score after its screen sleeps or the app relaunches.
public struct WatchStateUpdate: Codable, Equatable, Sendable {
    public var isMatchActive: Bool
    public var mySide: TeamSide
    public var playerNames: SidePair<String>
    public var accentHexes: SidePair<String>
    /// Display strings for the current game score (tennis needs "40"/"Ad").
    public var pointDisplays: SidePair<String>
    public var gamesWon: SidePair<Int>
    public var server: TeamSide
    public var isFinished: Bool
    public var winner: TeamSide?
    public var canUndo: Bool
    /// Bumps every time a game/set completes so the watch can play a
    /// distinct haptic exactly once.
    public var completedGamesCount: Int
    public var sportName: String

    public init(
        isMatchActive: Bool,
        mySide: TeamSide,
        playerNames: SidePair<String>,
        accentHexes: SidePair<String>,
        pointDisplays: SidePair<String>,
        gamesWon: SidePair<Int>,
        server: TeamSide,
        isFinished: Bool,
        winner: TeamSide?,
        canUndo: Bool,
        completedGamesCount: Int,
        sportName: String
    ) {
        self.isMatchActive = isMatchActive
        self.mySide = mySide
        self.playerNames = playerNames
        self.accentHexes = accentHexes
        self.pointDisplays = pointDisplays
        self.gamesWon = gamesWon
        self.server = server
        self.isFinished = isFinished
        self.winner = winner
        self.canUndo = canUndo
        self.completedGamesCount = completedGamesCount
        self.sportName = sportName
    }

    public static var idle: WatchStateUpdate {
        WatchStateUpdate(
            isMatchActive: false,
            mySide: .a,
            playerNames: SidePair(a: "", b: ""),
            accentHexes: SidePair(a: "#0A84FF", b: "#FF375F"),
            pointDisplays: SidePair(a: "0", b: "0"),
            gamesWon: .zero,
            server: .a,
            isFinished: false,
            winner: nil,
            canUndo: false,
            completedGamesCount: 0,
            sportName: ""
        )
    }
}

/// Helpers to move Codable payloads through WatchConnectivity's
/// `[String: Any]` dictionaries.
public enum WatchLinkCoding {
    public static let payloadKey = "payload"
    public static let kindKey = "kind"
    public static let commandKind = "command"
    public static let stateKind = "state"

    public static func dictionary(for command: WatchCommand) throws -> [String: Any] {
        [kindKey: commandKind, payloadKey: try JSONEncoder().encode(command)]
    }

    public static func dictionary(for state: WatchStateUpdate) throws -> [String: Any] {
        [kindKey: stateKind, payloadKey: try JSONEncoder().encode(state)]
    }

    public static func command(from dictionary: [String: Any]) -> WatchCommand? {
        guard dictionary[kindKey] as? String == commandKind,
              let data = dictionary[payloadKey] as? Data else { return nil }
        return try? JSONDecoder().decode(WatchCommand.self, from: data)
    }

    public static func state(from dictionary: [String: Any]) -> WatchStateUpdate? {
        guard dictionary[kindKey] as? String == stateKind,
              let data = dictionary[payloadKey] as? Data else { return nil }
        return try? JSONDecoder().decode(WatchStateUpdate.self, from: data)
    }
}
