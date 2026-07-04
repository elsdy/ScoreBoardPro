import SwiftUI
import ScoreCore

/// Post-match summary with a shareable score image.
struct MatchResultView: View {
    let onDone: () -> Void

    @EnvironmentObject private var session: MatchSessionController

    private var skin: Skin {
        session.skin?.runtime ?? previewSkin
    }

    var body: some View {
        ZStack {
            SkinBackgroundView(skin: skin)
            if let match = session.match, let state = session.state,
               case .finished(let winner) = state.phase {
                summary(match: match, state: state, winner: winner)
            } else {
                VStack {
                    Text("No finished match.")
                    Button("Close", action: onDone)
                        .buttonStyle(.bordered)
                }
            }
        }
    }

    private func summary(match: Match, state: MatchState, winner: TeamSide) -> some View {
        // Render the shareable image once per body evaluation, not once per
        // ShareLink argument.
        let shareImage = renderShareImage(match: match, state: state, winner: winner)
        return VStack(spacing: 24) {
            Spacer()

            Text("🏆")
                .font(.system(size: 64))
            Text(match.config.players[winner].name)
                .font(.system(.largeTitle, design: skin.fontDesign, weight: .black))
                .foregroundStyle(skin.primaryText)
            Text("wins the match")
                .font(.system(.headline, design: skin.fontDesign))
                .foregroundStyle(skin.secondaryText)

            resultTable(match: match, state: state, winner: winner)

            Spacer()

            HStack(spacing: 14) {
                ShareLink(
                    item: shareImage,
                    preview: SharePreview("Match result", image: shareImage)
                ) {
                    Label("Share", systemImage: "square.and.arrow.up")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                }
                .buttonStyle(.bordered)

                Button {
                    onDone()
                } label: {
                    Text("Done")
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                }
                .buttonStyle(.borderedProminent)
            }
            .padding(.horizontal)
            .padding(.bottom, 24)
        }
        .padding()
        .frame(maxWidth: LayoutMetrics.readableMaxWidth)
        .frame(maxWidth: .infinity)
    }

    private func resultTable(match: Match, state: MatchState, winner: TeamSide) -> some View {
        VStack(spacing: 10) {
            resultRow(
                name: match.config.players.a.name,
                games: state.completedGames.map { $0.score.a },
                accent: Color(hex: match.config.players.a.colorHex),
                isWinner: winner == .a
            )
            Divider().overlay(skin.cardStroke)
            resultRow(
                name: match.config.players.b.name,
                games: state.completedGames.map { $0.score.b },
                accent: Color(hex: match.config.players.b.colorHex),
                isWinner: winner == .b
            )
        }
        .padding(18)
        .background(
            RoundedRectangle(cornerRadius: skin.cardCornerRadius, style: .continuous)
                .fill(.black.opacity(skin.cardFillOpacity))
                .overlay(
                    RoundedRectangle(cornerRadius: skin.cardCornerRadius, style: .continuous)
                        .strokeBorder(skin.cardStroke, lineWidth: skin.cardStrokeWidth)
                )
        )
        .padding(.horizontal)
    }

    private func resultRow(name: String, games: [Int], accent: Color, isWinner: Bool) -> some View {
        HStack {
            Text(name)
                .font(.system(.headline, design: skin.fontDesign, weight: isWinner ? .bold : .regular))
                .foregroundStyle(skin.primaryText)
            if isWinner {
                Image(systemName: "crown.fill")
                    .font(.caption)
                    .foregroundStyle(skin.serveIndicator)
            }
            Spacer()
            HStack(spacing: 14) {
                ForEach(Array(games.enumerated()), id: \.offset) { _, score in
                    Text("\(score)")
                        .font(.system(.title3, design: skin.fontDesign, weight: .bold))
                        .monospacedDigit()
                        .foregroundStyle(accent)
                }
            }
        }
    }

    @MainActor
    private func renderShareImage(match: Match, state: MatchState, winner: TeamSide) -> Image {
        let renderer = ImageRenderer(content: shareCard(match: match, state: state, winner: winner))
        renderer.scale = 3
        if let uiImage = renderer.uiImage {
            return Image(uiImage: uiImage)
        }
        return Image(systemName: "photo")
    }

    private func shareCard(match: Match, state: MatchState, winner: TeamSide) -> some View {
        VStack(spacing: 16) {
            Text("ScoreBoard Pro")
                .font(.system(.caption, design: skin.fontDesign, weight: .bold))
                .foregroundStyle(skin.secondaryText)
            Text("\(match.config.players[winner].name) wins!")
                .font(.system(.title2, design: skin.fontDesign, weight: .black))
                .foregroundStyle(skin.primaryText)
            HStack(spacing: 10) {
                ForEach(Array(state.completedGames.enumerated()), id: \.offset) { _, game in
                    Text("\(game.score.a)-\(game.score.b)")
                        .font(.system(.headline, design: skin.fontDesign, weight: .bold))
                        .monospacedDigit()
                        .foregroundStyle(skin.accentA)
                }
            }
        }
        .padding(32)
        .background(skin.backgroundGradient)
    }
}

#Preview {
    MatchResultView(onDone: {})
        .environmentObject(MatchSessionController.shared)
        .preferredColorScheme(.dark)
}
