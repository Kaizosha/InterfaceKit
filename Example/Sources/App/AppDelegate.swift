import InterfaceKit
import UIKit

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    /// Delegates given to scenes that the system restored without one of ours.
    private var adoptedSceneDelegates: [SceneDelegate] = []

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        InterfacePreferences.synchronizeWithSystemSettings()
        listenForSearchWithASample()
        NotificationCenter.default.addObserver(
            self, selector: #selector(sceneWillConnect(_:)), name: UIScene.willConnectNotification, object: nil
        )
        return true
    }

    func application(
        _ application: UIApplication,
        configurationForConnecting connectingSceneSession: UISceneSession,
        options: UIScene.ConnectionOptions
    ) -> UISceneConfiguration {
        let configuration = UISceneConfiguration(name: "Default", sessionRole: connectingSceneSession.role)
        configuration.delegateClass = SceneDelegate.self
        return configuration
    }

    /// The kit's search microphone asks the app to listen. This example has no
    /// speech of its own, so it types a sample, as if it were heard.
    private func listenForSearchWithASample() {
        SearchDictation.listen = {
            AsyncThrowingStream { continuation in
                let task = Task {
                    for words in ["Hap", "Haptics"] {
                        try? await Task.sleep(for: .milliseconds(400))
                        if Task.isCancelled { break }
                        continuation.yield(words)
                    }
                    continuation.finish()
                }
                continuation.onTermination = { _ in task.cancel() }
            }
        }
    }

    /// A device updating from an earlier build restores its saved window
    /// session, which names the delegate that build used. Builds 1 to 5 were
    /// SwiftUI apps, so the system brings back SwiftUI's own scene delegate:
    /// the window stays empty and the app stops when it leaves the screen.
    /// Giving every such scene our delegate fixes both.
    @objc private func sceneWillConnect(_ notification: Notification) {
        guard let scene = notification.object as? UIWindowScene, !(scene.delegate is SceneDelegate) else { return }
        let delegate = SceneDelegate()
        adoptedSceneDelegates.append(delegate)
        scene.delegate = delegate
        delegate.attach(to: scene)
    }
}
