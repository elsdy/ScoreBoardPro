import SwiftUI
import ScoreCore

@main
struct ScoreBoardApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    @StateObject private var appModel = AppModel()
    @StateObject private var session = MatchSessionController.shared

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(appModel)
                .environmentObject(session)
                .preferredColorScheme(.dark)
                .task {
                    await appModel.start()
                }
        }
    }
}

struct RootView: View {
    @EnvironmentObject private var appModel: AppModel

    var body: some View {
        if appModel.hasCompletedOnboarding {
            HomeView()
        } else {
            OnboardingView()
        }
    }
}

#Preview {
    RootView()
        .environmentObject(AppModel())
        .environmentObject(MatchSessionController.shared)
        .preferredColorScheme(.dark)
}
