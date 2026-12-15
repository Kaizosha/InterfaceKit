import UIKit

/// Keeps the logo's device-motion lighting running only while it can be seen.
@MainActor
final class KaizoshaLogoEnvironment: NSObject {
    let lighting = KaizoshaLogoLightingState()
    /// Called when Reduce Motion, Reduce Transparency or app activity changes.
    var onChange: (() -> Void)?
    /// Whether the mark is on screen; lighting stops when it is not.
    var isVisible = false { didSet { if isVisible != oldValue { synchronize() } } }

    private(set) var reduceMotion = UIAccessibility.isReduceMotionEnabled
    private(set) var reduceTransparency = UIAccessibility.isReduceTransparencyEnabled

    public override init() {
        super.init()
        let center = NotificationCenter.default
        for name in [
            UIAccessibility.reduceMotionStatusDidChangeNotification,
            UIAccessibility.reduceTransparencyStatusDidChangeNotification,
            UIApplication.didBecomeActiveNotification,
            UIApplication.willResignActiveNotification,
        ] {
            center.addObserver(self, selector: #selector(environmentChanged), name: name, object: nil)
        }
    }

    deinit { NotificationCenter.default.removeObserver(self) }

    func stop() {
        isVisible = false
        lighting.stop()
    }

    @objc private func environmentChanged() {
        reduceMotion = UIAccessibility.isReduceMotionEnabled
        reduceTransparency = UIAccessibility.isReduceTransparencyEnabled
        synchronize()
        onChange?()
    }

    private func synchronize() {
        let shouldRun = isVisible
            && UIApplication.shared.applicationState == .active
            && !reduceMotion
            && !reduceTransparency
        if shouldRun { lighting.start() } else { lighting.stop() }
    }
}
