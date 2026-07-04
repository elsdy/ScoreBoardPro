import SwiftUI

@main
struct ScoreBoardWatchApp: App {
    @StateObject private var link = WatchSessionManager()

    var body: some Scene {
        WindowGroup {
            WatchRootView()
                .environmentObject(link)
        }
    }
}

struct WatchRootView: View {
    @EnvironmentObject private var link: WatchSessionManager

    var body: some View {
        Group {
            if link.state.isMatchActive {
                WatchScoreView()
            } else {
                WatchIdleView()
            }
        }
        .onAppear {
            link.requestLatestState()
        }
    }
}

struct WatchIdleView: View {
    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: "sportscourt.fill")
                .font(.system(size: 34, weight: .bold))
                .foregroundStyle(.blue)
            Text("ScoreBoard Pro")
                .font(.system(.headline, design: .rounded, weight: .bold))
            Text("Start a match on your iPhone")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding()
    }
}

#Preview {
    WatchRootView()
        .environmentObject(WatchSessionManager())
}
