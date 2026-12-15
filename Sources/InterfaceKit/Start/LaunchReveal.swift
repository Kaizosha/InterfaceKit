import UIKit

/// How far along the opening is as it plays backward, and what it still covers.
nonisolated enum LaunchRevealMotion {
    static let duration = 0.8
    static let reducedMotionDuration = 0.25

    /// The marks go before the screen behind them does, so they never cross the app's content.
    static func markOpacity(at fraction: Double) -> CGFloat { 1 - ramp(fraction, from: 0.5, to: 0.8) }
    static func curtainOpacity(at fraction: Double) -> CGFloat { 1 - ramp(fraction, from: 0.65, to: 1) }

    private static func ramp(_ value: Double, from start: Double, to end: Double) -> CGFloat {
        let clamped = min(1, max(0, (value - start) / (end - start)))
        return CGFloat(clamped * clamped * (3 - 2 * clamped))
    }
}

/// The launch screen, standing above the app's first screen while the opening
/// plays backward: the marks go out the way they came, and it clears.
final class LaunchRevealView: UIView {
    private let opening: any LaunchOpeningView
    private var animation: FrameAnimation?

    init(opening: any LaunchOpeningView, frame: CGRect) {
        self.opening = opening
        super.init(frame: frame)
        backgroundColor = .systemBackground
        autoresizingMask = [.flexibleWidth, .flexibleHeight]
        isUserInteractionEnabled = false
        accessibilityElementsHidden = true
        // Above a sheet the new screen opens at once, as from a Home Screen quick action.
        layer.zPosition = 1_000
        opening.frame = bounds
        opening.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        opening.isHidden = false
        addSubview(opening)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    /// Plays once, leaves the window and calls `completion`.
    func play(completion: @escaping () -> Void) {
        let reduceMotion = UIAccessibility.isReduceMotionEnabled
        let duration = reduceMotion ? LaunchRevealMotion.reducedMotionDuration : LaunchRevealMotion.duration
        let animation = FrameAnimation { [weak self] elapsed in
            guard let self else { completion(); return true }
            let fraction = min(elapsed / duration, 1)
            if reduceMotion {
                self.alpha = 1 - fraction
            } else {
                self.opening.showReversed(CGFloat(fraction))
                self.opening.alpha = LaunchRevealMotion.markOpacity(at: fraction)
                self.alpha = LaunchRevealMotion.curtainOpacity(at: fraction)
            }
            guard fraction >= 1 else { return false }
            self.animation = nil
            self.removeFromSuperview()
            completion()
            return true
        }
        self.animation = animation
        animation.start()
    }
}
