import UIKit
import SwiftUI

/// Hosts the read-only scoreboard on an external screen (AirPlay/HDMI).
/// The iPhone keeps its interactive control UI; this scene only displays.
final class ExternalDisplaySceneDelegate: NSObject, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(
        _ scene: UIScene,
        willConnectTo session: UISceneSession,
        options connectionOptions: UIScene.ConnectionOptions
    ) {
        guard let windowScene = scene as? UIWindowScene else { return }
        let window = UIWindow(windowScene: windowScene)
        let root = ScoreboardDisplayView()
            .environmentObject(MatchSessionController.shared)
        let controller = UIHostingController(rootView: root)
        controller.view.backgroundColor = .black
        window.rootViewController = controller
        window.isHidden = false
        self.window = window
    }

    func sceneDidDisconnect(_ scene: UIScene) {
        window = nil
    }
}
