import KaizoshaInterfaceKit
import UIKit

/// The example opens the way a Kaizōsha app does: the launch arrows, then the
/// mark above the Start sheet. Start's two actions lead to the catalog of
/// components and to Preferences.
final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options: UIScene.ConnectionOptions) {
        guard let scene = scene as? UIWindowScene else { return }
        attach(to: scene)
    }

    /// Shows the opening in a scene, once.
    func attach(to scene: UIWindowScene) {
        guard window == nil else { return }
        let launch = LaunchViewController(
            content: KaizoshaExample.start,
            opening: .arrows(accessibilityLabel: KaizoshaExample.productName)
        )
        launch.credits = KaizoshaExample.credits
        launch.onPrimaryAction = { start in
            start.presentInterfaceSheet(root: CatalogViewController())
        }
        launch.onSecondaryAction = { start in
            start.presentInterfaceSheet(root: PreferencesViewController(content: KaizoshaExample.preferences()))
        }

        let window = UIWindow(windowScene: scene)
        window.rootViewController = launch
        self.window = window
        window.makeKeyAndVisible()
        InterfacePreferences.synchronizeWithSystemSettings()
    }

    /// Picks up anything changed on the app's page in the Settings app.
    func sceneDidBecomeActive(_ scene: UIScene) {
        InterfacePreferences.synchronizeWithSystemSettings()
    }
}
