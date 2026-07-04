import SwiftUI
import ScoreCore

struct HomeView: View {
    @EnvironmentObject private var appModel: AppModel
    @EnvironmentObject private var session: MatchSessionController

    @State private var setupPreset: SportPreset?
    @State private var showJoin = false
    @State private var showStore = false
    @State private var showSettings = false
    @State private var showMatch = false

    private static let gridColumns = [GridItem(.adaptive(minimum: 110), spacing: 12)]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    quickActions
                    sportsGrid
                    recentMatches
                }
                .padding()
            }
            .background(Color(hex: "#0B0B0D").ignoresSafeArea())
            .navigationTitle("ScoreBoard Pro")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showStore = true
                    } label: {
                        Image(systemName: "bag")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showSettings = true
                    } label: {
                        Image(systemName: "gearshape")
                    }
                }
            }
            .sheet(item: $setupPreset) { preset in
                MatchSetupView(preset: preset) {
                    setupPreset = nil
                    showMatch = true
                }
            }
            .sheet(isPresented: $showJoin) {
                JoinSessionView {
                    showJoin = false
                    showMatch = true
                }
            }
            .sheet(isPresented: $showStore) {
                StoreView()
            }
            .sheet(isPresented: $showSettings) {
                SettingsView()
            }
            .fullScreenCover(isPresented: $showMatch) {
                MatchPlayView()
            }
        }
    }

    private var quickActions: some View {
        HStack(spacing: 12) {
            Button {
                showJoin = true
            } label: {
                Label("Join Nearby Match", systemImage: "person.2.wave.2")
                    .font(.system(.subheadline, design: .rounded, weight: .semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
            }
            .buttonStyle(.bordered)
        }
    }

    private var sportsGrid: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Start a Match")
                .font(.system(.title3, design: .rounded, weight: .bold))
            LazyVGrid(columns: Self.gridColumns, spacing: 12) {
                ForEach(appModel.presets) { preset in
                    sportTile(preset)
                }
            }
        }
    }

    private func sportTile(_ preset: SportPreset) -> some View {
        let unlocked = appModel.isUnlocked(preset)
        return Button {
            if unlocked {
                setupPreset = preset
            } else {
                showStore = true
            }
        } label: {
            VStack(spacing: 8) {
                Image(systemName: preset.symbolName)
                    .font(.system(size: 30, weight: .semibold))
                    .foregroundStyle(unlocked ? Color.accentColor : .secondary)
                Text(preset.displayName.resolved())
                    .font(.system(.footnote, design: .rounded, weight: .semibold))
                    .foregroundStyle(unlocked ? .primary : .secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 18)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Color.white.opacity(0.06))
            )
            .overlay(alignment: .topTrailing) {
                if !unlocked {
                    LockBadge().padding(6)
                }
            }
        }
        .buttonStyle(.plain)
    }

    private var recentMatches: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Recent Matches")
                .font(.system(.title3, design: .rounded, weight: .bold))
            if appModel.recentMatches.isEmpty {
                Text("Finished matches show up here.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 24)
            } else {
                ForEach(appModel.recentMatches.prefix(10)) { finished in
                    recentRow(finished)
                }
            }
        }
    }

    private func recentRow(_ finished: FinishedMatch) -> some View {
        let sportName = appModel.preset(id: finished.presetID)?.displayName.resolved() ?? finished.presetID
        let scoreline = finished.gameScores
            .map { "\($0.score.a)-\($0.score.b)" }
            .joined(separator: "  ")
        return HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("\(finished.playerA) vs \(finished.playerB)")
                    .font(.system(.subheadline, design: .rounded, weight: .semibold))
                Text("\(sportName) · \(scoreline)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text(finished.winner == .a ? finished.playerA : finished.playerB)
                .font(.system(.caption, design: .rounded, weight: .bold))
                .foregroundStyle(.green)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Capsule().fill(.green.opacity(0.15)))
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color.white.opacity(0.05))
        )
    }
}

#Preview {
    HomeView()
        .environmentObject(AppModel())
        .environmentObject(MatchSessionController.shared)
        .preferredColorScheme(.dark)
}
