import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var appModel: AppModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("Feedback") {
                    Toggle("Haptics", isOn: appModel.$hapticsEnabled)
                    Toggle("Sounds", isOn: appModel.$soundEnabled)
                }

                Section("Purchases") {
                    Button("Restore Purchases") {
                        Task { await appModel.entitlements.restorePurchases() }
                    }
                }

                Section("About") {
                    LabeledContent("Version", value: appVersion)
                    LabeledContent("Free sport", value: freeSportName)
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
    }

    private var freeSportName: String {
        appModel.preset(id: appModel.freePresetID)?.displayName.resolved() ?? "—"
    }
}

#Preview {
    SettingsView()
        .environmentObject(AppModel())
        .preferredColorScheme(.dark)
}
