import UIKit

/// The Kaizōsha mark glides from below the window, through the middle and on up into the camera or Dynamic Island,
/// slowing as it passes the middle but never stopping. Where no camera shows, it goes up into the top of the window.
final class LaunchMarkView: UIView, LaunchOpeningView {
    private let mark = KaizoshaMarkView()
    private var animation: FrameAnimation?
    private var elapsed: CFTimeInterval = 0
    private var reducesMotion = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        isAccessibilityElement = true
        accessibilityIdentifier = "launch.mark"
        mark.isHidden = true
        mark.isAccessibilityElement = false
        addSubview(mark)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    func play(completion: @escaping () -> Void) {
        cancel()
        reducesMotion = UIAccessibility.isReduceMotionEnabled
        elapsed = 0
        mark.isHidden = false
        apply()
        let duration = reducesMotion ? Self.reducedMotionDuration : LaunchMarkMotion.duration
        let animation = FrameAnimation { [weak self] elapsed in
            guard let self else { return true }
            self.elapsed = min(elapsed, duration)
            self.apply()
            guard elapsed >= duration else { return false }
            self.animation = nil
            self.mark.isHidden = true
            completion()
            return true
        }
        self.animation = animation
        animation.start()
    }

    func cancel() {
        animation?.cancel()
        animation = nil
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        apply()
    }

    // MARK: Presentation

    /// With Reduce Motion the mark only fades in and out in the middle.
    private static let reducedMotionDuration = 0.7

    private func apply() {
        let size = bounds.size
        guard size.width > 0, size.height > 0 else { return }
        let middle = CGPoint(x: bounds.midX, y: bounds.midY + KaizoshaLogoArtworkLayout.opticalCenterOffsetY)
        var material = mark.material
        material.reduceMotion = reducesMotion
        material.reduceTransparency = UIAccessibility.isReduceTransparencyEnabled
        // The glass holds still: the mark travels without bending.
        material.sheetProgress = 0
        material.sheetVelocity = 0
        var center = middle
        var pose = KaizoshaMarkView.Pose()

        if reducesMotion {
            let fraction = elapsed / Self.reducedMotionDuration
            pose.scaleX = LaunchMarkMotion.middleScale
            pose.scaleY = LaunchMarkMotion.middleScale
            pose.opacity = min(1, min(fraction, 1 - fraction) * 5)
        } else {
            let below = LaunchMarkMotion.startDistance(in: size, artworkHeight: KaizoshaMarkView.artworkSize.height)
            let camera = camera(in: size)
            let journey = LaunchMarkMotion.Journey(
                from: CGPoint(x: middle.x, y: middle.y + below),
                through: middle,
                to: CGPoint(x: camera.midX, y: camera.midY)
            )
            let distance = LaunchMarkMotion.distance(at: elapsed, middle: journey.middle)
            center = journey.point(at: distance)
            let scale = LaunchMarkMotion.scale(at: distance, middle: journey.middle)
            pose.scaleX = scale
            pose.scaleY = scale
            pose.opacity = LaunchMarkMotion.opacity(at: elapsed, middle: journey.middle)
        }

        mark.material = material
        mark.bounds = CGRect(origin: .zero, size: KaizoshaMarkView.artworkSize)
        mark.center = center
        mark.pose = pose
    }

    /// The camera or Dynamic Island when one shows in the top half of the window, or else the top middle.
    private func camera(in size: CGSize) -> CGRect {
        if #available(iOS 27.1, *),
           let camera = KaizoshaLaunchLogoMotionPolicy.sensor(
               among: reservedRegions(kind: .occlusion).map(\.frame), in: size
           ),
           camera.midY < size.height / 2 {
            return camera
        }
        return KaizoshaLaunchLogoMotionPolicy.assumedSensor(safeAreaTop: safeAreaInsets.top, windowWidth: size.width)
    }
}
