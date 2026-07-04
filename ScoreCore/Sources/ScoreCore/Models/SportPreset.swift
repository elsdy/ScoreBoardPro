import Foundation

/// A declarative sport definition loaded from bundled JSON.
public struct SportPreset: Codable, Identifiable, Equatable, Sendable {
    public let id: String
    public let displayName: LocalizedName
    public let scoringSystem: ScoringSystem
    /// StoreKit product identifier. `nil` marks a free-candidate preset.
    public let productID: String?
    public let defaultSkinID: String
    /// SF Symbol used across sport pickers.
    public let symbolName: String
    /// Word used for a "game" unit in this sport ("set", "game").
    public let gameUnitName: LocalizedName

    public init(
        id: String,
        displayName: LocalizedName,
        scoringSystem: ScoringSystem,
        productID: String?,
        defaultSkinID: String,
        symbolName: String,
        gameUnitName: LocalizedName
    ) {
        self.id = id
        self.displayName = displayName
        self.scoringSystem = scoringSystem
        self.productID = productID
        self.defaultSkinID = defaultSkinID
        self.symbolName = symbolName
        self.gameUnitName = gameUnitName
    }
}
