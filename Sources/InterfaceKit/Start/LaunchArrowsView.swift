import UIKit

/// Two arrows travel in from opposite corners and meet.
final class LaunchArrowsView: UIView {
    private let upper = UIImageView(image: UIImage(systemName: "arrow.down.left"))
    private let lower = UIImageView(image: UIImage(systemName: "arrow.up.right"))
    private let haptics = LaunchArrowHaptics()
    private var animation: FrameAnimation?
    private var progress: CGFloat = 0

    public override init(frame: CGRect) {
        super.init(frame: frame)
        clipsToBounds = true
        isUserInteractionEnabled = false
        isAccessibilityElement = true
        accessibilityIdentifier = "launch.arrows"
        for arrow in [upper, lower] {
            arrow.tintColor = .label
            arrow.contentMode = .scaleToFill
            addSubview(arrow)
        }
        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(becameActive), name: UIApplication.didBecomeActiveNotification, object: nil)
        center.addObserver(self, selector: #selector(resignedActive), name: UIApplication.willResignActiveNotification, object: nil)
        center.addObserver(self, selector: #selector(enteredBackground), name: UIApplication.didEnterBackgroundNotification, object: nil)
        center.addObserver(self, selector: #selector(reduceMotionChanged), name: UIAccessibility.reduceMotionStatusDidChangeNotification, object: nil)
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    deinit { NotificationCenter.default.removeObserver(self) }

    /// Plays the arrows once and calls `completion` when they have met.
    func play(completion: @escaping () -> Void) {
        cancel()
        progress = 0
        setNeedsLayout()
        layoutIfNeeded()
        let reduceMotion = UIAccessibility.isReduceMotionEnabled
        let duration = reduceMotion ? 0.2 : 1.0
        if reduceMotion {
            progress = 1
            setNeedsLayout()
        } else {
            haptics.begin(startedAt: .now, duration: duration, activity: activity)
        }
        let animation = FrameAnimation { [weak self] elapsed in
            guard let self else { return true }
            if !reduceMotion {
                self.progress = CGFloat(MotionCurve.easeOut(min(elapsed / duration, 1)))
                self.setNeedsLayout()
            }
            guard elapsed >= duration else { return false }
            self.haptics.cancel()
            self.animation = nil
            completion()
            return true
        }
        self.animation = animation
        animation.start()
    }

    func cancel() {
        animation?.cancel()
        animation = nil
        haptics.cancel()
    }

    func showReversed(_ fraction: CGFloat) {
        progress = CGFloat(MotionCurve.easeOut(Double(1 - fraction)))
        setNeedsLayout()
    }

    public override func layoutSubviews() {
        super.layoutSubviews()
        let title = UIFontMetrics(forTextStyle: .title2)
        let size = UIFontMetrics(forTextStyle: .largeTitle).scaledValue(for: LaunchArrowGeometry.arrowSize)
        for (arrow, direction) in [(upper, CGFloat(1)), (lower, CGFloat(-1))] {
            let placement = LaunchArrowGeometry.placement(
                direction: direction,
                progress: progress,
                viewport: bounds.size,
                arrowSize: size,
                meetDistance: title.scaledValue(for: LaunchArrowGeometry.meetDistance)
            )
            arrow.transform = .identity
            arrow.bounds = CGRect(x: 0, y: 0, width: size, height: size)
            arrow.center = CGPoint(x: bounds.midX + placement.x, y: bounds.midY + placement.y)
            arrow.transform = CGAffineTransform(rotationAngle: placement.rotation)
        }
    }

    private var activity: LaunchActivity {
        switch UIApplication.shared.applicationState {
        case .active: .active
        case .inactive: .inactive
        default: .background
        }
    }

    @objc private func becameActive() { haptics.activityChanged(to: .active) }
    @objc private func resignedActive() { haptics.activityChanged(to: .inactive) }
    @objc private func enteredBackground() { haptics.activityChanged(to: .background) }
    @objc private func reduceMotionChanged() {
        if UIAccessibility.isReduceMotionEnabled { haptics.cancel() }
    }
}
