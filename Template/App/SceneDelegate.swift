import InterfaceKit
import UIKit

/// The app opens the way every Kaizōsha app does: the launch arrows, then the
/// mark above the Start sheet. Everything on screen comes from
/// InterfaceKit; this file only says what Start's two buttons open.
final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options: UIScene.ConnectionOptions) {
        guard let scene = scene as? UIWindowScene else { return }
        let launch = LaunchViewController(
            content: AppContent.start,
            opening: .arrows(accessibilityLabel: AppContent.name)
        )
        // One switch for the status bar: statusBarHidden in app.json sets
        // UIStatusBarHidden, and the kit then keeps it hidden in every sheet too.
        launch.keepsStatusBarHidden = Bundle.main.object(forInfoDictionaryKey: "UIStatusBarHidden") as? Bool ?? false
        // The kit's defaults decide everything else: every device turns, Start
        // beside the mark on its side, and sheets open normally.
        launch.onPrimaryAction = { start in
            // The app's main action. How to Use stands in until there is one.
            start.presentInterfaceSheet(root: HelpViewController(content: AppContent.help))
        }
        launch.onSecondaryAction = { start in
            start.presentInterfaceSheet(root: PreferencesViewController(content: AppContent.preferences()))
        }

        let window = UIWindow(windowScene: scene)
        // Shows for a moment past the edge of a screen that is turned. Without a color it is black.
        window.backgroundColor = .systemBackground
        window.rootViewController = launch
        self.window = window
        window.makeKeyAndVisible()
    }

    /// Picks up anything changed on the app's page in the Settings app.
    func sceneDidBecomeActive(_ scene: UIScene) {
        InterfacePreferences.synchronizeWithSystemSettings()
    }
}
