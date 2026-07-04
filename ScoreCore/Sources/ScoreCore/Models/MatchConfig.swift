import Foundation

public struct PlayerInfo: Codable, Equatable, Sendable, Hashable {
    public var name: String
    /// Hex color like "#FF5A5F" used for the player's accent.
    public var colorHex: String

    public init(name: String, colorHex: String) {
        self.name = name
        self.colorHex = colorHex
    }
}

/// Everything needed to (re)start a match deterministically on every device.
public struct MatchConfig: Codable, Equatable, Sendable {
    public var presetID: String
    /// The effective scoring rules — preset rules plus any user overrides.
    public var scoringSystem: ScoringSystem
    public var players: SidePair<PlayerInfo>
    public var skinID: String
    public var firstServer: TeamSide
    public var createdAt: Date

    public init(
        presetID: String,
        scoringSystem: ScoringSystem,
        players: SidePair<PlayerInfo>,
        skinID: String,
        firstServer: TeamSide = .a,
        createdAt: Date = Date()
    ) {
        self.presetID = presetID
        self.scoringSystem = scoringSystem
        self.players = players
        self.skinID = skinID
        self.firstServer = firstServer
        self.createdAt = createdAt
    }
}

/// A match: immutable config plus an append-only event log.
/// Current state is always derived via `ScoreEngine.replay`.
public struct Match: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    public var config: MatchConfig
    public private(set) var events: [MatchEvent]

    public init(id: UUID = UUID(), config: MatchConfig, events: [MatchEvent] = []) {
        self.id = id
        self.config = config
        self.events = events
    }

    public var engine: ScoreEngine {
        ScoreEngine(system: config.scoringSystem, firstServer: config.firstServer)
    }

    public var state: MatchState {
        engine.replay(events)
    }

    public mutating func append(_ event: MatchEvent) {
        events.append(event)
    }

    public mutating func replaceEvents(_ events: [MatchEvent]) {
        self.events = events
    }

    /// Whether an undo would have any effect (there is a point to revert).
    public var canUndo: Bool {
        ScoreEngine.effectiveEvents(from: events).contains { event in
            if case .pointScored = event { return true }
            return false
        }
    }
}
