import StoreKit
import UIKit

/// Decides when an app may ask for an App Store rating: only after it has
/// proved useful over several days, once for each app version, and never more
/// than a few times a year. The system still makes the final call.
///
/// The app counts its own uses, since only it knows what a use is, and passes
/// the totals in.
public struct ReviewPrompt: Sendable {
    public var minimumUses: Int
    public var minimumActiveDays: Int
    public var minimumDaysBetweenRequests: Double

    public init(minimumUses: Int = 5, minimumActiveDays: Int = 3, minimumDaysBetweenRequests: Double = 120) {
        self.minimumUses = minimumUses
        self.minimumActiveDays = minimumActiveDays
        self.minimumDaysBetweenRequests = minimumDaysBetweenRequests
    }

    enum Keys {
        static let lastRequestedVersion = "org.kaizosha.interfacekit.review.lastRequestedVersion.v1"
        static let lastRequestedDate = "org.kaizosha.interfacekit.review.lastRequestedDate.v1"
    }

    public func shouldRequest(uses: Int, activeDays: Int, version: String, defaults: UserDefaults, now: Date = Date()) -> Bool {
        guard uses >= minimumUses, activeDays >= minimumActiveDays,
              defaults.string(forKey: Keys.lastRequestedVersion) != version else { return false }
        guard let last = defaults.object(forKey: Keys.lastRequestedDate) as? Double else { return true }
        return (now.timeIntervalSinceReferenceDate - last) / 86_400 >= minimumDaysBetweenRequests
    }

    public func markRequested(version: String, defaults: UserDefaults, now: Date = Date()) {
        defaults.set(version, forKey: Keys.lastRequestedVersion)
        defaults.set(now.timeIntervalSinceReferenceDate, forKey: Keys.lastRequestedDate)
    }
}

/// Asks for a rating from a screen once it has been idle for a moment: the
/// app is active, nothing is presented above the screen, and the person has
/// had time to do what they came for.
@MainActor
public final class ReviewRequester {
    private let prompt: ReviewPrompt
    private let usage: @MainActor () -> (uses: Int, activeDays: Int)
    private var pending: Task<Void, Never>?

    /// - Parameter usage: The app's running totals, read each time a request is considered.
    public init(prompt: ReviewPrompt = ReviewPrompt(), usage: @escaping @MainActor () -> (uses: Int, activeDays: Int)) {
        self.prompt = prompt
        self.usage = usage
    }

    /// Call when `screen` appears and when the app becomes active.
    public func schedule(from screen: UIViewController, after delay: Duration = .seconds(2)) {
        guard isDue else { return }
        pending?.cancel()
        pending = Task { [weak self, weak screen] in
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled, let self, let screen,
                  let scene = screen.view.window?.windowScene, scene.activationState == .foregroundActive,
                  screen.presentedViewController == nil, !screen.isBeingDismissed, self.isDue else { return }
            self.prompt.markRequested(version: InstalledVersion.version, defaults: InterfacePreferences.defaults)
            AppStore.requestReview(in: scene)
        }
    }

    /// Call when the screen goes away.
    public func cancel() {
        pending?.cancel()
        pending = nil
    }

    private var isDue: Bool {
        let totals = usage()
        return prompt.shouldRequest(
            uses: totals.uses, activeDays: totals.activeDays,
            version: InstalledVersion.version, defaults: InterfacePreferences.defaults
        )
    }
}
