import SwiftUI
import ScoreCore

/// The watch scoreboard. The whole first page is effectively one big button:
/// tap = +1 for my side, long-press = undo, swipe/crown = opponent's page.
/// Score, games and serve state stay visible on every page.
struct WatchScoreView: View {
    @EnvironmentObject private var link: WatchSessionManager
    @State private var selectedPage = 0

    var body: some View {
        TabView(selection: $selectedPage) {
            myScorePage.tag(0)
            opponentPage.tag(1)
        }
        .tabViewStyle(.verticalPage)
    }

    private var state: WatchStateUpdate { link.state }
    private var mySide: TeamSide { state.mySide }
    private var theirSide: TeamSide { state.mySide.opponent }

    // MARK: - My page (giant tap target)

    private var myScorePage: some View {
        Button {
            guard !state.isFinished else { return }
            link.scoreMyPoint()
        } label: {
            scoreFace(
                side: mySide,
                title: state.playerNames[mySide].isEmpty ? "Me" : state.playerNames[mySide],
                subtitle: tapHint
            )
        }
        .buttonStyle(.plain)
        .simultaneousGesture(
            LongPressGesture(minimumDuration: 0.6).onEnded { _ in
                if state.canUndo {
                    link.undo()
                }
            }
        )
    }

    private var tapHint: String {
        if state.isFinished {
            if let winner = state.winner {
                return state.playerNames[winner].isEmpty ? "Match over" : "\(state.playerNames[winner]) wins!"
            }
            return "Match over"
        }
        return "Tap +1 · Hold to undo"
    }

    // MARK: - Opponent page (read-only)

    private var opponentPage: some View {
        scoreFace(
            side: theirSide,
            title: state.playerNames[theirSide].isEmpty ? "Opponent" : state.playerNames[theirSide],
            subtitle: state.sportName
        )
    }

    // MARK: - Shared face

    private func scoreFace(side: TeamSide, title: String, subtitle: String) -> some View {
        let accent = Color(watchHex: state.accentHexes[side])
        return VStack(spacing: 6) {
            HStack(spacing: 6) {
                if state.server == side && !state.isFinished {
                    Circle()
                        .fill(.yellow)
                        .frame(width: 8, height: 8)
                }
                Text(title)
                    .font(.system(.footnote, design: .rounded, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Text(state.pointDisplays[side])
                .font(.system(size: 74, weight: .black, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(accent)
                .contentTransition(.numericText())
                .animation(.spring(response: 0.3, dampingFraction: 0.7), value: state.pointDisplays[side])
                .minimumScaleFactor(0.5)
                .lineLimit(1)

            HStack(spacing: 12) {
                gamesLabel(for: side, accent: accent)
                Text("·")
                    .foregroundStyle(.secondary)
                Text("vs \(state.pointDisplays[side == mySide ? theirSide : mySide])")
                    .font(.system(.footnote, design: .rounded, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }

            Text(subtitle)
                .font(.system(size: 11, design: .rounded))
                .foregroundStyle(.tertiary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
    }

    private func gamesLabel(for side: TeamSide, accent: Color) -> some View {
        HStack(spacing: 4) {
            Image(systemName: "trophy.fill")
                .font(.system(size: 10))
                .foregroundStyle(accent.opacity(0.8))
            Text("\(state.gamesWon[side])–\(state.gamesWon[side.opponent])")
                .font(.system(.footnote, design: .rounded, weight: .bold))
                .monospacedDigit()
                .foregroundStyle(.primary)
        }
    }
}

extension Color {
    /// Parses "#RRGGBB" (watch-local copy to keep targets independent).
    init(watchHex hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var value: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&value)
        self.init(
            .sRGB,
            red: Double((value >> 16) & 0xFF) / 255,
            green: Double((value >> 8) & 0xFF) / 255,
            blue: Double(value & 0xFF) / 255,
            opacity: 1
        )
    }
}

#Preview {
    WatchScoreView()
        .environmentObject(WatchSessionManager())
}
