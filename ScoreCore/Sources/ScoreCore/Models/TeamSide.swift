import Foundation

/// One of the two competing sides in a match.
public enum TeamSide: Int, Codable, Sendable, Hashable, CaseIterable {
    case a = 0
    case b = 1

    public var opponent: TeamSide {
        self == .a ? .b : .a
    }

    public var index: Int { rawValue }
}

/// A pair of values indexed by `TeamSide`. Convenience for per-side scores.
public struct SidePair<Value: Codable & Equatable & Sendable>: Codable, Equatable, Sendable {
    public var a: Value
    public var b: Value

    public init(a: Value, b: Value) {
        self.a = a
        self.b = b
    }

    public init(repeating value: Value) {
        self.a = value
        self.b = value
    }

    public subscript(side: TeamSide) -> Value {
        get { side == .a ? a : b }
        set {
            if side == .a { a = newValue } else { b = newValue }
        }
    }
}

extension SidePair where Value == Int {
    public static var zero: SidePair<Int> { SidePair(a: 0, b: 0) }
}
