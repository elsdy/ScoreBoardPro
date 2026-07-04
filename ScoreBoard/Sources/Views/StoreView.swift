import SwiftUI
import StoreKit
import ScoreCore

/// Presets and skins storefront. Locked content stays visible as a preview
/// with a purchase call to action.
struct StoreView: View {
    @EnvironmentObject private var appModel: AppModel
    @Environment(\.dismiss) private var dismiss

    @State private var products: [Product] = []
    @State private var purchasingID: String?
    @State private var message: String?

    var body: some View {
        NavigationStack {
            List {
                presetSection
                bundleSection
                skinSection
                restoreSection
            }
            .navigationTitle("Store")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .task { await loadProducts() }
            .overlay {
                if let message {
                    Text(message)
                        .font(.footnote)
                        .padding(12)
                        .background(.ultraThinMaterial, in: Capsule())
                        .frame(maxHeight: .infinity, alignment: .bottom)
                        .padding(.bottom, 20)
                        .task {
                            try? await Task.sleep(for: .seconds(2.5))
                            self.message = nil
                        }
                }
            }
        }
    }

    // MARK: - Sections

    private var presetSection: some View {
        Section("Sports") {
            ForEach(appModel.presets) { preset in
                if let productID = preset.productID {
                    productRow(
                        title: preset.displayName.resolved(),
                        symbol: preset.symbolName,
                        productID: productID,
                        unlocked: appModel.isUnlocked(preset),
                        freeBadge: preset.id == appModel.freePresetID
                    )
                }
            }
        }
    }

    private var bundleSection: some View {
        Section("Bundle") {
            productRow(
                title: "All Sports Bundle",
                symbol: "square.grid.2x2.fill",
                productID: StoreCatalog.allPresetsBundleID,
                unlocked: appModel.unlockedProductIDs.contains(StoreCatalog.allPresetsBundleID),
                freeBadge: false
            )
        }
    }

    private var skinSection: some View {
        Section("Skins") {
            ForEach(appModel.skins) { skin in
                if let productID = skin.productID {
                    skinRow(skin: skin, productID: productID)
                } else {
                    HStack {
                        skinPreviewThumb(skin)
                        Text(skin.displayName.resolved())
                        Spacer()
                        Text("Free")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    private var restoreSection: some View {
        Section {
            Button("Restore Purchases") {
                Task {
                    await appModel.entitlements.restorePurchases()
                    message = "Purchases restored."
                }
            }
        }
    }

    // MARK: - Rows

    private func skinRow(skin: SkinDefinition, productID: String) -> some View {
        HStack {
            skinPreviewThumb(skin)
            Text(skin.displayName.resolved())
            Spacer()
            purchaseButton(productID: productID, unlocked: appModel.isUnlocked(skin))
        }
    }

    private func skinPreviewThumb(_ skin: SkinDefinition) -> some View {
        RoundedRectangle(cornerRadius: 8, style: .continuous)
            .fill(
                LinearGradient(
                    colors: skin.background.gradientColors.map { Color(hex: $0) },
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .frame(width: 46, height: 32)
            .overlay {
                Text("7")
                    .font(.system(size: 15, weight: .heavy, design: .rounded))
                    .foregroundStyle(Color(hex: skin.palette.accentA))
            }
    }

    private func productRow(
        title: String,
        symbol: String,
        productID: String,
        unlocked: Bool,
        freeBadge: Bool
    ) -> some View {
        HStack {
            Image(systemName: symbol)
                .font(.title3)
                .frame(width: 34)
                .foregroundStyle(Color.accentColor)
            Text(title)
            Spacer()
            if freeBadge {
                Text("Free pick")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.green)
            } else {
                purchaseButton(productID: productID, unlocked: unlocked)
            }
        }
    }

    @ViewBuilder
    private func purchaseButton(productID: String, unlocked: Bool) -> some View {
        if unlocked {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(.green)
        } else if let product = products.first(where: { $0.id == productID }) {
            Button {
                Task { await purchase(product) }
            } label: {
                if purchasingID == productID {
                    ProgressView()
                } else {
                    Text(product.displayPrice)
                        .font(.subheadline.weight(.bold))
                }
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
            .disabled(purchasingID != nil)
        } else {
            Image(systemName: "lock.fill")
                .foregroundStyle(.secondary)
        }
    }

    // MARK: - StoreKit

    private func loadProducts() async {
        await appModel.entitlements.loadProducts()
        products = await appModel.entitlements.products
    }

    private func purchase(_ product: Product) async {
        purchasingID = product.id
        defer { purchasingID = nil }
        switch await appModel.entitlements.purchase(product) {
        case .success:
            message = "Unlocked \(product.displayName)!"
        case .pending:
            message = "Purchase pending approval."
        case .cancelled:
            break
        case .failed:
            message = "Purchase failed. Please try again."
        }
    }
}

#Preview {
    StoreView()
        .environmentObject(AppModel())
        .preferredColorScheme(.dark)
}
