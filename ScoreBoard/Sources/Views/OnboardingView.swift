import SwiftUI
import ScoreCore

/// First launch: pick one sport to unlock for free.
struct OnboardingView: View {
    @EnvironmentObject private var appModel: AppModel
    @State private var selectedPresetID: String?

    private static let gridColumns = [GridItem(.adaptive(minimum: 150), spacing: 14)]

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(hex: "#1C1C1E"), .black],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            VStack(spacing: 28) {
                Spacer()
                VStack(spacing: 10) {
                    Image(systemName: "sportscourt.fill")
                        .font(.system(size: 44, weight: .bold))
                        .foregroundStyle(.tint)
                    Text("ScoreBoard Pro")
                        .font(.system(.largeTitle, design: .rounded, weight: .black))
                    Text("Pick one sport to unlock for free.\nYou can add more from the store anytime.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }

                LazyVGrid(columns: Self.gridColumns, spacing: 14) {
                    ForEach(appModel.presets) { preset in
                        sportCard(preset)
                    }
                }
                .padding(.horizontal)
                .frame(maxWidth: LayoutMetrics.readableMaxWidth)

                Spacer()

                Button {
                    if let preset = appModel.presets.first(where: { $0.id == selectedPresetID }) {
                        appModel.chooseFreePreset(preset)
                    }
                } label: {
                    Text("Start Scoring")
                        .font(.system(.headline, design: .rounded, weight: .bold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                }
                .buttonStyle(.borderedProminent)
                .disabled(selectedPresetID == nil)
                .padding(.horizontal)
                .padding(.bottom, 24)
                .frame(maxWidth: LayoutMetrics.readableMaxWidth)
            }
        }
    }

    private func sportCard(_ preset: SportPreset) -> some View {
        let isSelected = preset.id == selectedPresetID
        return Button {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                selectedPresetID = preset.id
            }
        } label: {
            VStack(spacing: 10) {
                Image(systemName: preset.symbolName)
                    .font(.system(size: 34, weight: .semibold))
                Text(preset.displayName.resolved())
                    .font(.system(.subheadline, design: .rounded, weight: .semibold))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 22)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(isSelected ? Color.accentColor.opacity(0.25) : Color.white.opacity(0.06))
                    .overlay(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .strokeBorder(
                                isSelected ? Color.accentColor : Color.white.opacity(0.1),
                                lineWidth: isSelected ? 2 : 1
                            )
                    )
            )
            .foregroundStyle(isSelected ? Color.accentColor : .primary)
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    OnboardingView()
        .environmentObject(AppModel())
        .preferredColorScheme(.dark)
}
