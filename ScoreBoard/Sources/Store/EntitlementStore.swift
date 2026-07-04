import Foundation
import StoreKit

enum StoreCatalog {
    static let allPresetsBundleID = "preset.all"

    /// Every purchasable product, used to fetch from App Store Connect /
    /// the local .storekit configuration.
    static let allProductIDs: [String] = [
        "preset.table_tennis",
        "preset.tennis",
        "preset.badminton",
        "preset.volleyball",
        "preset.squash",
        allPresetsBundleID,
        "skin.stadium_night",
        "skin.retro_led",
    ]
}

/// Watches StoreKit 2 entitlements and handles purchases/restores.
actor EntitlementStore {
    private(set) var unlockedProductIDs: Set<String> = []
    private(set) var products: [Product] = []

    private var updatesTask: Task<Void, Never>?
    private var continuations: [UUID: AsyncStream<Set<String>>.Continuation] = [:]

    func start() async {
        await refreshEntitlements()
        await loadProducts()
        listenForTransactions()
    }

    /// Stream of the unlocked-product set; emits current value immediately.
    func unlockedProductsStream() -> AsyncStream<Set<String>> {
        AsyncStream { continuation in
            let id = UUID()
            continuations[id] = continuation
            continuation.yield(unlockedProductIDs)
            continuation.onTermination = { [weak self] _ in
                Task { await self?.removeContinuation(id) }
            }
        }
    }

    private func removeContinuation(_ id: UUID) {
        continuations[id] = nil
    }

    private func notify() {
        for continuation in continuations.values {
            continuation.yield(unlockedProductIDs)
        }
    }

    func loadProducts() async {
        do {
            products = try await Product.products(for: StoreCatalog.allProductIDs)
                .sorted { $0.id < $1.id }
        } catch {
            products = []
        }
    }

    func product(for id: String) -> Product? {
        products.first { $0.id == id }
    }

    enum PurchaseOutcome {
        case success
        case pending
        case cancelled
        case failed(Error)
    }

    func purchase(_ product: Product) async -> PurchaseOutcome {
        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                guard case .verified(let transaction) = verification else {
                    return .failed(StoreError.unverifiedTransaction)
                }
                unlockedProductIDs.insert(transaction.productID)
                await transaction.finish()
                notify()
                return .success
            case .pending:
                return .pending
            case .userCancelled:
                return .cancelled
            @unknown default:
                return .cancelled
            }
        } catch {
            return .failed(error)
        }
    }

    func restorePurchases() async {
        try? await AppStore.sync()
        await refreshEntitlements()
    }

    private func refreshEntitlements() async {
        var unlocked: Set<String> = []
        for await entitlement in Transaction.currentEntitlements {
            if case .verified(let transaction) = entitlement,
               transaction.revocationDate == nil {
                unlocked.insert(transaction.productID)
            }
        }
        unlockedProductIDs = unlocked
        notify()
    }

    private func listenForTransactions() {
        updatesTask?.cancel()
        updatesTask = Task { [weak self] in
            for await update in Transaction.updates {
                guard let self else { return }
                if case .verified(let transaction) = update {
                    await transaction.finish()
                    await self.refreshEntitlements()
                }
            }
        }
    }

    enum StoreError: Error {
        case unverifiedTransaction
    }
}
