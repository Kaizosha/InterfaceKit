import KaizoshaInterfaceKit
import UIKit

/// The example opens the way a Kaizōsha app does: the launch arrows, then the
/// mark above the Start sheet. Start's two actions lead to the catalog of
/// components and to Preferences.
final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options: UIScene.ConnectionOptions) {
        guard let scene = scene as? UIWindowScene else { return }
        let launch = LaunchViewController(
            content: KaizoshaExample.start,
            opening: .arrows(accessibilityLabel: "Kaizōsha’s InterfaceKit")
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
        InterfaceAppearance.apply()
    }

    func sceneDidBecomeActive(_ scene: UIScene) {
        InterfaceAppearance.apply()
    }
}
