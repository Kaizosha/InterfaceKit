import UIKit

/// How the opening leaves: the marks shrink away in the middle, then the screen behind them clears.
nonisolated enum LaunchRevealMotion {
    static let duration = 0.45
    static let reducedMotionDuration = 0.25

    /// Slow to start and quick at the end, down to nothing.
    static func markScale(at fraction: Double) -> CGFloat {
        let clamped = min(1, max(0, fraction / 0.7))
        return CGFloat(1 - clamped * clamped * clamped)
    }
    static func markOpacity(at fraction: Double) -> CGFloat { 1 - ramp(fraction, from: 0.4, to: 0.7) }
    static func curtainOpacity(at fraction: Double) -> CGFloat { 1 - ramp(fraction, from: 0.5, to: 1) }

    private static func ramp(_ value: Double, from start: Double, to end: Double) -> CGFloat {
        let clamped = min(1, max(0, (value - start) / (end - start)))
        return CGFloat(clamped * clamped * (3 - 2 * clamped))
    }
}

/// The launch screen, standing above the app's first screen while the marks
/// shrink away and it clears.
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
                // Never zero: a view scaled to nothing cannot be scaled back.
                let scale = max(LaunchRevealMotion.markScale(at: fraction), 0.001)
                self.opening.transform = CGAffineTransform(scaleX: scale, y: scale)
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
