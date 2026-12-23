import InterfaceKit
import UIKit

/// The example opens the way a Kaizōsha app does: its own opening, where the
/// mark glides up from below into the camera, then the mark above the Start sheet. Start's two actions lead to the catalog of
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
            opening: .mark(accessibilityLabel: KaizoshaExample.productName)
        )
        // Launch with `-KeepStatusBarHidden YES` to see an app that never shows the status bar.
        launch.keepsStatusBarHidden = UserDefaults.standard.bool(forKey: "KeepStatusBarHidden")
        // Where sheets stand above Start, as chosen in Components > Sheet Placement.
        // UI tests launch with `-ResetPlacement YES` to start from the standard.
        if UserDefaults.standard.bool(forKey: "ResetPlacement") {
            ExamplePlacement.sheets = .standard
            ExampleSheetStyle.chosen = .standard
        }
        ExamplePlacement.apply(to: launch)
        launch.onPrimaryAction = { start in
            start.presentInterfaceSheet(root: CatalogViewController())
        }
        // Preferences opens in the style chosen in Preferences > Sheet Style.
        launch.onSecondaryAction = { start in ExampleSheetStyle.presentPreferences(from: start) }

        // Runs each time Start has risen: at launch, and after each replay of the opening.
        // Launch with `-OpenAtLaunch preferences` or `catalog` to open that sheet the first time.
        var openings = 0
        launch.onStartShown = { [weak launch] start in
            openings += 1
            var preferences = KaizoshaExample.start.secondaryAction
            preferences.value = "Opened \(openings)"
            launch?.setSecondaryAction(preferences)
            guard openings == 1 else { return }
            switch UserDefaults.standard.string(forKey: "OpenAtLaunch") {
            case "preferences": launch?.onSecondaryAction?(start)
            case "catalog": launch?.onPrimaryAction?(start)
            default: break
            }
        }

        let window = UIWindow(windowScene: scene)
        // Shows for a moment past the edge of a screen that is turned. Without a color it is black.
        window.backgroundColor = .systemBackground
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
