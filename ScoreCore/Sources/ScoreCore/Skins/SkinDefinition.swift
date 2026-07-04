import Foundation

/// Data-driven skin definition. Loaded from bundled JSON so new skins ship
/// without code changes; rendering layers on each platform interpret it.
public struct SkinDefinition: Codable, Identifiable, Equatable, Sendable {
    public let id: String
    public let displayName: LocalizedName
    /// StoreKit product identifier; `nil` means the skin is free.
    public let productID: String?
    public let palette: SkinPalette
    public let background: SkinBackground
    public let typography: SkinTypography
    public let scoreCard: SkinScoreCardStyle
    public let animation: SkinAnimation

    public init(
        id: String,
        displayName: LocalizedName,
        productID: String?,
        palette: SkinPalette,
        background: SkinBackground,
        typography: SkinTypography,
        scoreCard: SkinScoreCardStyle,
        animation: SkinAnimation
    ) {
        self.id = id
        self.displayName = displayName
        self.productID = productID
        self.palette = palette
        self.background = background
        self.typography = typography
        self.scoreCard = scoreCard
        self.animation = animation
    }
}

/// All colors are hex strings ("#RRGGBB" or "#RRGGBBAA").
public struct SkinPalette: Codable, Equatable, Sendable {
    public let primaryText: String
    public let secondaryText: String
    public let accentA: String
    public let accentB: String
    public let serveIndicator: String
    public let cardStroke: String

    public init(
        primaryText: String,
        secondaryText: String,
        accentA: String,
        accentB: String,
        serveIndicator: String,
        cardStroke: String
    ) {
        self.primaryText = primaryText
        self.secondaryText = secondaryText
        self.accentA = accentA
        self.accentB = accentB
        self.serveIndicator = serveIndicator
        self.cardStroke = cardStroke
    }
}

public struct SkinBackground: Codable, Equatable, Sendable {
    /// Gradient stops from top to bottom.
    public let gradientColors: [String]
    /// Optional overlay pattern identifier interpreted by the renderer
    /// ("scanlines", "grid", "none").
    public let pattern: String?

    public init(gradientColors: [String], pattern: String?) {
        self.gradientColors = gradientColors
        self.pattern = pattern
    }
}

public struct SkinTypography: Codable, Equatable, Sendable {
    /// "rounded", "monospaced", "serif", or "default" → maps to Font.Design.
    public let fontDesign: String
    /// Weight for the giant score digits: "black", "heavy", "bold", "semibold".
    public let scoreWeight: String

    public init(fontDesign: String, scoreWeight: String) {
        self.fontDesign = fontDesign
        self.scoreWeight = scoreWeight
    }
}

public struct SkinScoreCardStyle: Codable, Equatable, Sendable {
    public let cornerRadius: Double
    public let fillOpacity: Double
    public let strokeWidth: Double
    /// Glow radius behind digits (Retro LED look). 0 disables.
    public let glowRadius: Double

    public init(cornerRadius: Double, fillOpacity: Double, strokeWidth: Double, glowRadius: Double) {
        self.cornerRadius = cornerRadius
        self.fillOpacity = fillOpacity
        self.strokeWidth = strokeWidth
        self.glowRadius = glowRadius
    }
}

public struct SkinAnimation: Codable, Equatable, Sendable {
    /// Spring parameters for the score flip/scale animation.
    public let springResponse: Double
    public let springDamping: Double
    /// Peak scale applied to a digit when it changes.
    public let scoreScalePunch: Double

    public init(springResponse: Double, springDamping: Double, scoreScalePunch: Double) {
        self.springResponse = springResponse
        self.springDamping = springDamping
        self.scoreScalePunch = scoreScalePunch
    }
}
