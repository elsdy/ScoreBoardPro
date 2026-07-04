import Foundation

/// Everything that can happen in a match. State is never mutated directly —
/// events are appended to a log and the current state is derived by replay.
public enum MatchEvent: Codable, Equatable, Sendable {
    case pointScored(side: TeamSide)
    /// Reverts the most recent `pointScored` in the log (event-sourced undo).
    case undo
    case timeout(side: TeamSide)

    private enum CodingKeys: String, CodingKey {
        case type
        case side
    }

    private enum Kind: String, Codable {
        case pointScored
        case undo
        case timeout
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        switch try container.decode(Kind.self, forKey: .type) {
        case .pointScored:
            self = .pointScored(side: try container.decode(TeamSide.self, forKey: .side))
        case .undo:
            self = .undo
        case .timeout:
            self = .timeout(side: try container.decode(TeamSide.self, forKey: .side))
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .pointScored(let side):
            try container.encode(Kind.pointScored, forKey: .type)
            try container.encode(side, forKey: .side)
        case .undo:
            try container.encode(Kind.undo, forKey: .type)
        case .timeout(let side):
            try container.encode(Kind.timeout, forKey: .type)
            try container.encode(side, forKey: .side)
        }
    }
}
