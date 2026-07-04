import SwiftUI
import ScoreCore

/// Runtime skin interface: everything the scoreboard renderers (iPhone,
/// watch, external display) need to draw a themed board.
protocol Skin {
    var id: String { get }
    var primaryText: Color { get }
    var secondaryText: Color { get }
    var accentA: Color { get }
    var accentB: Color { get }
    var serveIndicator: Color { get }
    var cardStroke: Color { get }
    var backgroundGradient: LinearGradient { get }
    var backgroundPattern: SkinPattern { get }
    var fontDesign: Font.Design { get }
    var scoreWeight: Font.Weight { get }
    var cardCornerRadius: CGFloat { get }
    var cardFillOpacity: Double { get }
    var cardStrokeWidth: CGFloat { get }
    var glowRadius: CGFloat { get }
    var scoreSpring: Animation { get }
    var scoreScalePunch: CGFloat { get }

    func accent(for side: TeamSide) -> Color
}

enum SkinPattern: String {
    case none
    case scanlines
    case grid
}

/// Data-driven `Skin` backed by a bundled `SkinDefinition` JSON.
struct JSONSkin: Skin {
    let definition: SkinDefinition

    var id: String { definition.id }
    var primaryText: Color { Color(hex: definition.palette.primaryText) }
    var secondaryText: Color { Color(hex: definition.palette.secondaryText) }
    var accentA: Color { Color(hex: definition.palette.accentA) }
    var accentB: Color { Color(hex: definition.palette.accentB) }
    var serveIndicator: Color { Color(hex: definition.palette.serveIndicator) }
    var cardStroke: Color { Color(hex: definition.palette.cardStroke) }

    var backgroundGradient: LinearGradient {
        LinearGradient(
            colors: definition.background.gradientColors.map { Color(hex: $0) },
            startPoint: .top,
            endPoint: .bottom
        )
    }

    var backgroundPattern: SkinPattern {
        SkinPattern(rawValue: definition.background.pattern ?? "none") ?? .none
    }

    var fontDesign: Font.Design {
        switch definition.typography.fontDesign {
        case "rounded": return .rounded
        case "monospaced": return .monospaced
        case "serif": return .serif
        default: return .default
        }
    }

    var scoreWeight: Font.Weight {
        switch definition.typography.scoreWeight {
        case "black": return .black
        case "heavy": return .heavy
        case "bold": return .bold
        case "semibold": return .semibold
        default: return .heavy
        }
    }

    var cardCornerRadius: CGFloat { definition.scoreCard.cornerRadius }
    var cardFillOpacity: Double { definition.scoreCard.fillOpacity }
    var cardStrokeWidth: CGFloat { definition.scoreCard.strokeWidth }
    var glowRadius: CGFloat { definition.scoreCard.glowRadius }

    var scoreSpring: Animation {
        .spring(
            response: definition.animation.springResponse,
            dampingFraction: definition.animation.springDamping
        )
    }

    var scoreScalePunch: CGFloat { definition.animation.scoreScalePunch }

    func accent(for side: TeamSide) -> Color {
        side == .a ? accentA : accentB
    }
}

extension Color {
    /// Parses "#RRGGBB" or "#RRGGBBAA".
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var value: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&value)
        let red, green, blue, alpha: Double
        if cleaned.count == 8 {
            red = Double((value >> 24) & 0xFF) / 255
            green = Double((value >> 16) & 0xFF) / 255
            blue = Double((value >> 8) & 0xFF) / 255
            alpha = Double(value & 0xFF) / 255
        } else {
            red = Double((value >> 16) & 0xFF) / 255
            green = Double((value >> 8) & 0xFF) / 255
            blue = Double(value & 0xFF) / 255
            alpha = 1
        }
        self.init(.sRGB, red: red, green: green, blue: blue, opacity: alpha)
    }
}

/// Background view applying a skin's gradient plus optional pattern overlay.
struct SkinBackgroundView: View {
    let skin: Skin

    var body: some View {
        skin.backgroundGradient
            .overlay(patternOverlay)
            .ignoresSafeArea()
    }

    @ViewBuilder
    private var patternOverlay: some View {
        switch skin.backgroundPattern {
        case .none:
            EmptyView()
        case .scanlines:
            ScanlinesPattern()
                .opacity(0.14)
        case .grid:
            GridPattern()
                .opacity(0.08)
        }
    }
}

private struct ScanlinesPattern: View {
    private static let lineSpacing: CGFloat = 4

    var body: some View {
        Canvas { context, size in
            var y: CGFloat = 0
            while y < size.height {
                let rect = CGRect(x: 0, y: y, width: size.width, height: 1)
                context.fill(Path(rect), with: .color(.black))
                y += Self.lineSpacing
            }
        }
        .allowsHitTesting(false)
    }
}

private struct GridPattern: View {
    private static let cellSize: CGFloat = 36

    var body: some View {
        Canvas { context, size in
            var path = Path()
            var x: CGFloat = 0
            while x < size.width {
                path.move(to: CGPoint(x: x, y: 0))
                path.addLine(to: CGPoint(x: x, y: size.height))
                x += Self.cellSize
            }
            var y: CGFloat = 0
            while y < size.height {
                path.move(to: CGPoint(x: 0, y: y))
                path.addLine(to: CGPoint(x: size.width, y: y))
                y += Self.cellSize
            }
            context.stroke(path, with: .color(.white), lineWidth: 0.5)
        }
        .allowsHitTesting(false)
    }
}

extension SkinDefinition {
    var runtime: JSONSkin { JSONSkin(definition: self) }
}
