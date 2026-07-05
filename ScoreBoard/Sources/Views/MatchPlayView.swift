import SwiftUI
import ScoreCore

/// The live scoreboard: split tap zones, undo, serve indicator, set banners,
/// connected device status. The phone keeps this control UI even while the
/// external display renders the big board.
struct MatchPlayView: View {
    @EnvironmentObject private var appModel: AppModel
    @EnvironmentObject private var session: MatchSessionController
    @Environment(\.dismiss) private var dismiss
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    @State private var showResult = false
    @State private var showEndConfirmation = false

    private var skin: Skin {
        session.skin?.runtime ?? previewSkin
    }

    var body: some View {
        ZStack {
            SkinBackgroundView(skin: skin)

            if let match = session.match, let state = session.state {
                content(match: match, state: state)
            } else {
                emptyState
            }
        }
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .onChange(of: session.state?.phase.isFinished ?? false) { _, finished in
            if finished {
                showResult = true
            }
        }
        .sheet(isPresented: $showResult) {
            MatchResultView {
                showResult = false
                session.endSession()
                dismiss()
            }
        }
        .confirmationDialog("End this match?", isPresented: $showEndConfirmation) {
            Button("End Match", role: .destructive) {
                session.endSession()
                dismiss()
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            ProgressView()
            Text("Waiting for session…")
                .foregroundStyle(skin.secondaryText)
            Button("Leave") {
                session.endSession()
                dismiss()
            }
            .buttonStyle(.bordered)
        }
    }

    private func content(match: Match, state: MatchState) -> some View {
        let leftSide: TeamSide = state.sidesSwapped ? .b : .a
        let rightSide = leftSide.opponent
        let spacing = LayoutMetrics.boardSpacing(for: horizontalSizeClass)

        return VStack(spacing: spacing) {
            topBar(match: match, state: state)

            HStack(spacing: spacing) {
                tapZone(side: leftSide, match: match, state: state)
                tapZone(side: rightSide, match: match, state: state)
            }

            bottomBar(match: match, state: state)
                .frame(maxWidth: LayoutMetrics.controlBarMaxWidth)
        }
        .padding(LayoutMetrics.boardPadding(for: horizontalSizeClass))
        .overlay(alignment: .top) {
            if state.gameJustEnded, let winner = state.lastCompletedGameWinner, !state.phase.isFinished {
                gameBanner(winnerName: match.config.players[winner].name)
            }
        }
    }

    // MARK: - Pieces

    private func topBar(match: Match, state: MatchState) -> some View {
        HStack {
            Button {
                showEndConfirmation = true
            } label: {
                Image(systemName: "xmark")
                    .font(.headline)
                    .foregroundStyle(skin.secondaryText)
                    .padding(10)
                    .background(Circle().fill(.white.opacity(0.08)))
            }

            Spacer()

            VStack(spacing: 2) {
                Text(session.preset?.displayName.resolved() ?? "")
                    .font(.system(.caption, design: skin.fontDesign, weight: .bold))
                    .foregroundStyle(skin.secondaryText)
                // Long matches (volleyball 5 sets) must not push the status
                // pills off a narrow screen.
                ScrollView(.horizontal, showsIndicators: false) {
                    CompletedGamesStrip(
                        games: state.completedGames,
                        skin: skin,
                        leftSide: state.sidesSwapped ? .b : .a
                    )
                }
            }

            Spacer()

            connectionStatus
        }
    }

    private var connectionStatus: some View {
        HStack(spacing: 6) {
            if session.role == .host || session.role == .participant {
                Image(systemName: "iphone.radiowaves.left.and.right")
                    .foregroundStyle(session.connectedPeerNames.isEmpty ? skin.secondaryText : .green)
                Text("\(session.connectedPeerNames.count + 1)")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(skin.secondaryText)
            }
            Image(systemName: "applewatch")
                .foregroundStyle(session.isWatchReachable ? .green : skin.secondaryText.opacity(0.5))
        }
        .font(.subheadline)
        .padding(10)
        .background(Capsule().fill(.white.opacity(0.08)))
    }

    private func tapZone(side: TeamSide, match: Match, state: MatchState) -> some View {
        let player = match.config.players[side]
        let canScore = canScore(side: side)
        return Button {
            guard canScore else { return }
            session.scorePoint(side: side)
            if appModel.hapticsEnabled {
                Haptics.point()
            }
        } label: {
            ScoreCardView(
                playerName: player.name,
                scoreText: scoreText(for: side, match: match, state: state),
                gamesWon: state.gamesWon[side],
                gamesNeeded: gamesNeeded(match: match),
                isServing: state.server == side && !state.phase.isFinished,
                accent: Color(hex: player.colorHex),
                skin: skin
            )
        }
        .buttonStyle(TapZoneButtonStyle())
        .disabled(state.phase.isFinished)
        .opacity(canScore ? 1 : 0.75)
        .overlay(alignment: .bottom) {
            if !canScore {
                Text("Controlled by another device")
                    .font(.caption2)
                    .foregroundStyle(skin.secondaryText)
                    .padding(.bottom, 8)
            }
        }
    }

    /// Host and local play score for anyone; participants only their slot.
    private func canScore(side: TeamSide) -> Bool {
        switch session.role {
        case .host, .local, .idle: return true
        case .participant: return session.claimedSide == side
        }
    }

    private func bottomBar(match: Match, state: MatchState) -> some View {
        HStack(spacing: 16) {
            Button {
                session.undo()
                if appModel.hapticsEnabled {
                    Haptics.undo()
                }
            } label: {
                Label("Undo", systemImage: "arrow.uturn.backward")
                    .font(.system(.subheadline, design: skin.fontDesign, weight: .semibold))
                    .padding(.horizontal, 18)
                    .padding(.vertical, 10)
                    .background(Capsule().fill(.white.opacity(0.08)))
                    .foregroundStyle(match.canUndo ? skin.primaryText : skin.secondaryText.opacity(0.4))
            }
            .disabled(!match.canUndo)

            Spacer()

            serveLabel(match: match, state: state)
        }
    }

    private func serveLabel(match: Match, state: MatchState) -> some View {
        HStack(spacing: 8) {
            ServeDot(isServing: true, skin: skin)
            Text("Serve: \(match.config.players[state.server].name)")
                .font(.system(.subheadline, design: skin.fontDesign, weight: .semibold))
                .foregroundStyle(skin.secondaryText)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 10)
        .background(Capsule().fill(.white.opacity(0.08)))
    }

    private func gameBanner(winnerName: String) -> some View {
        Text("\(session.preset?.gameUnitName.resolved() ?? "Game") to \(winnerName)")
            .font(.system(.headline, design: skin.fontDesign, weight: .bold))
            .foregroundStyle(.black)
            .padding(.horizontal, 20)
            .padding(.vertical, 10)
            .background(Capsule().fill(skin.serveIndicator))
            .padding(.top, 60)
            .transition(.move(edge: .top).combined(with: .opacity))
            .animation(skin.scoreSpring, value: session.state?.completedGames.count ?? 0)
    }

    // MARK: - Helpers

    private func scoreText(for side: TeamSide, match: Match, state: MatchState) -> String {
        switch match.config.scoringSystem {
        case .pointBased:
            return String(state.points[side])
        case .tennisStyle(let rules):
            let callout = state.tennisCallout(for: side, advantageScoring: rules.advantageScoring)
            return "\(state.gamesInCurrentSet[side])·\(callout)"
        }
    }

    private func gamesNeeded(match: Match) -> Int {
        switch match.config.scoringSystem {
        case .pointBased(let rules): return rules.gamesToWinMatch
        case .tennisStyle(let rules): return rules.setsToWinMatch
        }
    }
}

/// Slight press-down feedback for the giant tap zones.
struct TapZoneButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(response: 0.2, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

enum Haptics {
    static func point() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }

    static func undo() {
        UIImpactFeedbackGenerator(style: .rigid).impactOccurred()
    }
}

#Preview {
    MatchPlayView()
        .environmentObject(AppModel())
        .environmentObject(MatchSessionController.shared)
        .preferredColorScheme(.dark)
}
