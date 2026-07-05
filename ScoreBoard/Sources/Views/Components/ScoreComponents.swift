import SwiftUI
import ScoreCore

/// A big animated score number that punches/flips on change.
struct AnimatedScoreText: View {
    let text: String
    let skin: Skin
    let color: Color
    var fontSize: CGFloat = 96

    @State private var punch: CGFloat = 1

    var body: some View {
        Text(text)
            .font(.system(size: fontSize, weight: skin.scoreWeight, design: skin.fontDesign))
            .monospacedDigit()
            .foregroundStyle(color)
            .shadow(color: skin.glowRadius > 0 ? color.opacity(0.8) : .clear, radius: skin.glowRadius)
            .scaleEffect(punch)
            .contentTransition(.numericText())
            .onChange(of: text) {
                punch = skin.scoreScalePunch
                withAnimation(skin.scoreSpring) {
                    punch = 1
                }
            }
            .animation(skin.scoreSpring, value: text)
            .minimumScaleFactor(0.4)
            .lineLimit(1)
    }
}

/// Serve indicator dot with a subtle pulse.
struct ServeDot: View {
    let isServing: Bool
    let skin: Skin
    var size: CGFloat = 12

    var body: some View {
        Circle()
            .fill(isServing ? skin.serveIndicator : .clear)
            .frame(width: size, height: size)
            .overlay(
                Circle().strokeBorder(
                    isServing ? skin.serveIndicator : skin.cardStroke.opacity(0.6),
                    lineWidth: 1
                )
            )
            .animation(.easeInOut(duration: 0.2), value: isServing)
    }
}

/// Games/sets won, shown as filled pips.
struct GamePips: View {
    let won: Int
    let needed: Int
    let color: Color
    let skin: Skin

    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<needed, id: \.self) { index in
                Circle()
                    .fill(index < won ? color : color.opacity(0.18))
                    .frame(width: 10, height: 10)
            }
        }
    }
}

/// One side's score card: name, big score, serve dot, game pips.
/// The score digits scale with the space the card actually gets, so the same
/// card works on an iPhone SE, an iPad Pro, and an external display.
struct ScoreCardView: View {
    let playerName: String
    let scoreText: String
    let gamesWon: Int
    let gamesNeeded: Int
    let isServing: Bool
    let accent: Color
    let skin: Skin
    var isCompact = false

    private static let minScoreFontSize: CGFloat = 44
    private static let widthFontFactor: CGFloat = 0.42
    private static let heightFontFactor: CGFloat = 0.8

    var body: some View {
        VStack(spacing: isCompact ? 8 : 14) {
            HStack(spacing: 8) {
                ServeDot(isServing: isServing, skin: skin)
                Text(playerName)
                    .font(.system(.headline, design: skin.fontDesign, weight: .semibold))
                    .foregroundStyle(skin.primaryText)
                    .lineLimit(1)
            }
            GeometryReader { proxy in
                AnimatedScoreText(
                    text: scoreText,
                    skin: skin,
                    color: accent,
                    fontSize: Self.scoreFontSize(for: proxy.size)
                )
                .frame(width: proxy.size.width, height: proxy.size.height)
            }
            GamePips(won: gamesWon, needed: gamesNeeded, color: accent, skin: skin)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(isCompact ? 12 : 20)
        .background(
            RoundedRectangle(cornerRadius: skin.cardCornerRadius, style: .continuous)
                .fill(Color.black.opacity(skin.cardFillOpacity))
                .overlay(
                    RoundedRectangle(cornerRadius: skin.cardCornerRadius, style: .continuous)
                        .strokeBorder(skin.cardStroke, lineWidth: skin.cardStrokeWidth)
                )
        )
    }

    private static func scoreFontSize(for size: CGSize) -> CGFloat {
        max(minScoreFontSize, min(size.width * widthFontFactor, size.height * heightFontFactor))
    }
}

/// Completed games summary strip ("11-7  9-11  11-8").
struct CompletedGamesStrip: View {
    let games: [CompletedGame]
    let skin: Skin
    let leftSide: TeamSide

    var body: some View {
        HStack(spacing: 12) {
            ForEach(Array(games.enumerated()), id: \.offset) { _, game in
                Text("\(game.score[leftSide])–\(game.score[leftSide.opponent])")
                    .font(.system(.caption, design: skin.fontDesign, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(
                        game.winner == leftSide ? skin.accentA : skin.secondaryText
                    )
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(Color.white.opacity(0.06)))
            }
        }
    }
}

/// Lock badge overlay for paid content previews.
struct LockBadge: View {
    var body: some View {
        Image(systemName: "lock.fill")
            .font(.caption.weight(.bold))
            .foregroundStyle(.white)
            .padding(6)
            .background(Circle().fill(.black.opacity(0.55)))
    }
}

#Preview("Score card") {
    ZStack {
        Color.black.ignoresSafeArea()
        HStack {
            ScoreCardView(
                playerName: "Player 1",
                scoreText: "10",
                gamesWon: 2,
                gamesNeeded: 3,
                isServing: true,
                accent: .blue,
                skin: previewSkin,
                isCompact: false
            )
            ScoreCardView(
                playerName: "Player 2",
                scoreText: "8",
                gamesWon: 1,
                gamesNeeded: 3,
                isServing: false,
                accent: .pink,
                skin: previewSkin,
                isCompact: false
            )
        }
        .padding()
    }
}

@MainActor
var previewSkin: Skin {
    (try? ContentLibrary.loadSkin(id: "classic_dark").runtime)
        ?? JSONSkin(definition: SkinDefinition(
            id: "fallback",
            displayName: LocalizedName(en: "Fallback"),
            productID: nil,
            palette: SkinPalette(
                primaryText: "#FFFFFF", secondaryText: "#999999",
                accentA: "#0A84FF", accentB: "#FF375F",
                serveIndicator: "#FFD60A", cardStroke: "#3A3A3C"
            ),
            background: SkinBackground(gradientColors: ["#1C1C1E", "#000000"], pattern: nil),
            typography: SkinTypography(fontDesign: "rounded", scoreWeight: "heavy"),
            scoreCard: SkinScoreCardStyle(cornerRadius: 24, fillOpacity: 0.4, strokeWidth: 1, glowRadius: 0),
            animation: SkinAnimation(springResponse: 0.35, springDamping: 0.7, scoreScalePunch: 1.15)
        ))
}
