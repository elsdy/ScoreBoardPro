import SwiftUI
import ScoreCore

/// Configure players, rule overrides, and skin; then start locally or host
/// a nearby session.
struct MatchSetupView: View {
    let preset: SportPreset
    let onStart: () -> Void

    @EnvironmentObject private var appModel: AppModel
    @EnvironmentObject private var session: MatchSessionController
    @Environment(\.dismiss) private var dismiss

    @State private var playerAName = "Player 1"
    @State private var playerBName = "Player 2"
    @State private var playerAColor = Color(hex: "#0A84FF")
    @State private var playerBColor = Color(hex: "#FF375F")
    @State private var firstServer: TeamSide = .a
    @State private var gamesToWin: Int = 0
    @State private var selectedSkinID = ""
    @State private var hostNearby = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Players") {
                    HStack {
                        ColorPicker("", selection: $playerAColor, supportsOpacity: false)
                            .labelsHidden()
                        TextField("Player 1", text: $playerAName)
                    }
                    HStack {
                        ColorPicker("", selection: $playerBColor, supportsOpacity: false)
                            .labelsHidden()
                        TextField("Player 2", text: $playerBName)
                    }
                    Picker("First serve", selection: $firstServer) {
                        Text(playerAName).tag(TeamSide.a)
                        Text(playerBName).tag(TeamSide.b)
                    }
                }

                Section("Rules") {
                    rulesSummary
                    Stepper(value: $gamesToWin, in: 1...5) {
                        LabeledContent(
                            "\(preset.gameUnitName.resolved())s to win",
                            value: "\(gamesToWin) (best of \(gamesToWin * 2 - 1))"
                        )
                    }
                }

                Section("Skin") {
                    skinPicker
                }

                Section("Session") {
                    Toggle(isOn: $hostNearby) {
                        Label("Host nearby session", systemImage: "wifi")
                    }
                    if hostNearby {
                        Text("Other iPhones can join from “Join Nearby Match” and claim a player slot. Their watches update their own score.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle(preset.displayName.resolved())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Start") { start() }
                        .font(.headline)
                }
            }
            .onAppear(perform: seedDefaults)
        }
    }

    @ViewBuilder
    private var rulesSummary: some View {
        switch preset.scoringSystem {
        case .pointBased(let rules):
            LabeledContent("Points per \(preset.gameUnitName.resolved().lowercased())", value: "\(rules.pointsToWinGame)")
            LabeledContent("Win by", value: "\(rules.mustWinBy)")
            if let cap = rules.maxPointCap {
                LabeledContent("Point cap", value: "\(cap)")
            }
            if let deciding = rules.decidingGamePointsToWin {
                LabeledContent("Deciding \(preset.gameUnitName.resolved().lowercased())", value: "to \(deciding)")
            }
        case .tennisStyle(let rules):
            LabeledContent("Games per set", value: "\(rules.gamesPerSet)")
            LabeledContent("Tiebreak", value: rules.tiebreakAtGamesAll.map { "at \($0)-\($0)" } ?? "off")
        }
    }

    private var skinPicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 12) {
                ForEach(appModel.skins) { skinDefinition in
                    skinSwatch(skinDefinition)
                }
            }
            .padding(.vertical, 4)
        }
    }

    private func skinSwatch(_ definition: SkinDefinition) -> some View {
        let unlocked = appModel.isUnlocked(definition)
        let runtime = definition.runtime
        let isSelected = definition.id == selectedSkinID
        return Button {
            if unlocked {
                selectedSkinID = definition.id
            }
        } label: {
            VStack(spacing: 6) {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: definition.background.gradientColors.map { Color(hex: $0) },
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: 84, height: 56)
                    .overlay {
                        Text("21")
                            .font(.system(size: 24, weight: runtime.scoreWeight, design: runtime.fontDesign))
                            .foregroundStyle(runtime.accentA)
                    }
                    .overlay(alignment: .topTrailing) {
                        if !unlocked {
                            LockBadge().padding(2)
                        }
                    }
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(
                                isSelected ? Color.accentColor : .clear,
                                lineWidth: 2
                            )
                    )
                Text(definition.displayName.resolved())
                    .font(.caption2)
                    .foregroundStyle(unlocked ? .primary : .secondary)
            }
        }
        .buttonStyle(.plain)
    }

    private func seedDefaults() {
        guard selectedSkinID.isEmpty else { return }
        let defaultSkin = preset.defaultSkinID
        selectedSkinID = appModel.skin(id: defaultSkin).flatMap { skin in
            appModel.isUnlocked(skin) ? skin.id : nil
        } ?? "classic_dark"
        gamesToWin = defaultGamesToWin
    }

    private var defaultGamesToWin: Int {
        switch preset.scoringSystem {
        case .pointBased(let rules): return rules.gamesToWinMatch
        case .tennisStyle(let rules): return rules.setsToWinMatch
        }
    }

    private func start() {
        var system = preset.scoringSystem
        switch system {
        case .pointBased(var rules):
            rules.gamesToWinMatch = gamesToWin
            system = .pointBased(rules)
        case .tennisStyle(var rules):
            rules.setsToWinMatch = gamesToWin
            system = .tennisStyle(rules)
        }

        let config = MatchConfig(
            presetID: preset.id,
            scoringSystem: system,
            players: SidePair(
                a: PlayerInfo(name: playerAName, colorHex: playerAColor.hexString),
                b: PlayerInfo(name: playerBName, colorHex: playerBColor.hexString)
            ),
            skinID: selectedSkinID,
            firstServer: firstServer
        )
        let skin = appModel.skin(id: selectedSkinID)
        if hostNearby {
            session.hostSession(config: config, preset: preset, skin: skin)
        } else {
            session.startLocalMatch(config: config, preset: preset, skin: skin)
        }
        session.onMatchFinished = { [weak appModel] match in
            appModel?.recordFinishedMatch(match)
        }
        onStart()
    }
}

extension Color {
    /// "#RRGGBB" representation (sRGB).
    var hexString: String {
        let components = UIColor(self).cgColor.components ?? [0, 0, 0, 1]
        let red = components.indices.contains(0) ? components[0] : 0
        let green = components.indices.contains(1) ? components[1] : red
        let blue = components.indices.contains(2) ? components[2] : red
        func clamp(_ value: CGFloat) -> Int {
            Int((max(0, min(1, value)) * 255).rounded())
        }
        return String(format: "#%02X%02X%02X", clamp(red), clamp(green), clamp(blue))
    }
}

#Preview {
    MatchSetupView(
        preset: SportPreset(
            id: "table_tennis",
            displayName: LocalizedName(en: "Table Tennis", ko: "탁구"),
            scoringSystem: .pointBased(PointRules(
                pointsToWinGame: 11,
                mustWinBy: 2,
                gamesToWinMatch: 3,
                serveRotation: .everyNPoints(2)
            )),
            productID: nil,
            defaultSkinID: "classic_dark",
            symbolName: "figure.table.tennis",
            gameUnitName: LocalizedName(en: "Game", ko: "세트")
        ),
        onStart: {}
    )
    .environmentObject(AppModel())
    .environmentObject(MatchSessionController.shared)
    .preferredColorScheme(.dark)
}
