import SwiftUI
import ScoreCore

/// The TV "jumbotron" layout: giant score, player names, set scores and
/// serve indicator, fully skinned. Read-only — control stays on the phone.
struct ScoreboardDisplayView: View {
    @EnvironmentObject private var session: MatchSessionController

    private var skin: Skin {
        session.skin?.runtime ?? previewSkin
    }

    var body: some View {
        ZStack {
            SkinBackgroundView(skin: skin)
            if let match = session.match, let state = session.state {
                board(match: match, state: state)
            } else {
                idle
            }
        }
    }

    private var idle: some View {
        VStack(spacing: 20) {
            Image(systemName: "sportscourt.fill")
                .font(.system(size: 90, weight: .bold))
                .foregroundStyle(skin.secondaryText)
            Text("ScoreBoard Pro")
                .font(.system(size: 52, weight: .black, design: skin.fontDesign))
                .foregroundStyle(skin.primaryText)
            Text("Start a match on your iPhone")
                .font(.system(size: 24, design: skin.fontDesign))
                .foregroundStyle(skin.secondaryText)
        }
    }

    private func board(match: Match, state: MatchState) -> some View {
        let leftSide: TeamSide = state.sidesSwapped ? .b : .a
        let rightSide = leftSide.opponent

        return GeometryReader { proxy in
            VStack(spacing: proxy.size.height * 0.03) {
                header(state: state)

                HStack(spacing: proxy.size.width * 0.03) {
                    displayCard(side: leftSide, match: match, state: state, height: proxy.size.height)
                    VStack {
                        Text(session.preset?.gameUnitName.resolved().uppercased() ?? "GAMES")
                            .font(.system(size: 20, weight: .bold, design: skin.fontDesign))
                            .foregroundStyle(skin.secondaryText)
                        Text("\(state.gamesWon[leftSide]) – \(state.gamesWon[rightSide])")
                            .font(.system(size: 64, weight: .black, design: skin.fontDesign))
                            .monospacedDigit()
                            .foregroundStyle(skin.primaryText)
                    }
                    displayCard(side: rightSide, match: match, state: state, height: proxy.size.height)
                }
                .frame(maxHeight: .infinity)

                footer(match: match, state: state, leftSide: leftSide)
            }
            .padding(proxy.size.width * 0.04)
        }
    }

    private func header(state: MatchState) -> some View {
        HStack {
            Text(session.preset?.displayName.resolved().uppercased() ?? "")
                .font(.system(size: 26, weight: .heavy, design: skin.fontDesign))
                .foregroundStyle(skin.secondaryText)
                .tracking(4)
            Spacer()
            if case .finished = state.phase {
                Text("MATCH OVER")
                    .font(.system(size: 26, weight: .black, design: skin.fontDesign))
                    .foregroundStyle(skin.serveIndicator)
                    .tracking(4)
            }
        }
    }

    private func displayCard(side: TeamSide, match: Match, state: MatchState, height: CGFloat) -> some View {
        let player = match.config.players[side]
        return ScoreCardView(
            playerName: player.name,
            scoreText: scoreText(for: side, match: match, state: state),
            gamesWon: state.gamesWon[side],
            gamesNeeded: gamesNeeded(match: match),
            isServing: state.server == side && !state.phase.isFinished,
            accent: Color(hex: player.colorHex),
            skin: skin
        )
    }

    private func footer(match: Match, state: MatchState, leftSide: TeamSide) -> some View {
        HStack {
            CompletedGamesStrip(games: state.completedGames, skin: skin, leftSide: leftSide)
            Spacer()
            if !state.phase.isFinished {
                HStack(spacing: 10) {
                    ServeDot(isServing: true, skin: skin, size: 16)
                    Text("SERVE · \(match.config.players[state.server].name.uppercased())")
                        .font(.system(size: 20, weight: .bold, design: skin.fontDesign))
                        .foregroundStyle(skin.secondaryText)
                        .tracking(2)
                }
            }
        }
    }

    private func scoreText(for side: TeamSide, match: Match, state: MatchState) -> String {
        switch match.config.scoringSystem {
        case .pointBased:
            return String(state.points[side])
        case .tennisStyle(let rules):
            return state.tennisCallout(for: side, advantageScoring: rules.advantageScoring)
        }
    }

    private func gamesNeeded(match: Match) -> Int {
        switch match.config.scoringSystem {
        case .pointBased(let rules): return rules.gamesToWinMatch
        case .tennisStyle(let rules): return rules.setsToWinMatch
        }
    }
}

#Preview(traits: .landscapeLeft) {
    ScoreboardDisplayView()
        .environmentObject(MatchSessionController.shared)
}
