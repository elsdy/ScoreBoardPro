import SwiftUI
import ScoreCore

/// App-wide state: bundled content, entitlements, onboarding, match history.
@MainActor
final class AppModel: ObservableObject {
    @Published private(set) var presets: [SportPreset] = []
    @Published private(set) var skins: [SkinDefinition] = []
    @Published private(set) var unlockedProductIDs: Set<String> = []
    @Published private(set) var recentMatches: [FinishedMatch] = []

    @AppStorage("hasCompletedOnboarding") var hasCompletedOnboarding = false
    /// The preset the user picked for free during onboarding.
    @AppStorage("freePresetID") var freePresetID = ""
    @AppStorage("hapticsEnabled") var hapticsEnabled = true
    @AppStorage("soundEnabled") var soundEnabled = false

    let entitlements = EntitlementStore()
    private let historyStore = MatchHistoryStore()
    private var entitlementTask: Task<Void, Never>?

    init() {
        do {
            presets = try ContentLibrary.loadPresets()
            skins = try ContentLibrary.loadSkins()
        } catch {
            assertionFailure("Bundled content failed to load: \(error)")
        }
    }

    func start() async {
        recentMatches = await historyStore.load()
        entitlementTask?.cancel()
        entitlementTask = Task { [weak self] in
            guard let self else { return }
            await self.entitlements.start()
            for await unlocked in await self.entitlements.unlockedProductsStream() {
                self.unlockedProductIDs = unlocked
            }
        }
    }

    // MARK: - Entitlement queries

    func isUnlocked(_ preset: SportPreset) -> Bool {
        guard let productID = preset.productID else { return true }
        return preset.id == freePresetID
            || unlockedProductIDs.contains(productID)
            || unlockedProductIDs.contains(StoreCatalog.allPresetsBundleID)
    }

    func isUnlocked(_ skin: SkinDefinition) -> Bool {
        guard let productID = skin.productID else { return true }
        return unlockedProductIDs.contains(productID)
    }

    func skin(id: String) -> SkinDefinition? {
        skins.first { $0.id == id }
    }

    func preset(id: String) -> SportPreset? {
        presets.first { $0.id == id }
    }

    func chooseFreePreset(_ preset: SportPreset) {
        freePresetID = preset.id
        hasCompletedOnboarding = true
    }

    // MARK: - History

    func recordFinishedMatch(_ match: Match) {
        guard case .finished(let winner) = match.state.phase else { return }
        let finished = FinishedMatch(match: match, winner: winner)
        recentMatches.insert(finished, at: 0)
        let snapshotToSave = recentMatches
        Task { await historyStore.save(snapshotToSave) }
    }
}

/// A completed match kept in local history.
struct FinishedMatch: Codable, Identifiable, Equatable {
    let id: UUID
    let presetID: String
    let playerA: String
    let playerB: String
    let winner: TeamSide
    let gameScores: [CompletedGame]
    let finishedAt: Date

    init(match: Match, winner: TeamSide) {
        self.id = match.id
        self.presetID = match.config.presetID
        self.playerA = match.config.players.a.name
        self.playerB = match.config.players.b.name
        self.winner = winner
        self.gameScores = match.state.completedGames
        self.finishedAt = Date()
    }
}

/// Persists finished matches as JSON in the app's documents directory.
actor MatchHistoryStore {
    private static let maxEntries = 50

    private var fileURL: URL {
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return documents.appendingPathComponent("match_history.json")
    }

    func load() -> [FinishedMatch] {
        guard let data = try? Data(contentsOf: fileURL) else { return [] }
        return (try? JSONDecoder().decode([FinishedMatch].self, from: data)) ?? []
    }

    func save(_ matches: [FinishedMatch]) {
        let trimmed = Array(matches.prefix(Self.maxEntries))
        guard let data = try? JSONEncoder().encode(trimmed) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }
}
