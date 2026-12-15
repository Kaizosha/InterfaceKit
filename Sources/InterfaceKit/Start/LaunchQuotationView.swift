import UIKit

/// What plays before Start rises. The opening calls `play` each time it runs.
@MainActor
protocol LaunchOpeningView: UIView {
    /// Plays once and calls `completion` when it has finished.
    func play(completion: @escaping () -> Void)
    func cancel()
    /// Draws the opening going back out: 0 as it finished, 1 as it began.
    func showReversed(_ fraction: CGFloat)
}

extension LaunchArrowsView: LaunchOpeningView {}

/// Two quotation marks circle in on opposite sides of one orbit, land as a
/// pair and beat twice, with a tap at each beat.
final class LaunchQuotationView: UIView, LaunchOpeningView {
    private let pair = CALayer()
    private let marks: [(QuotationMark, CAShapeLayer)] = QuotationMark.allCases.map { ($0, CAShapeLayer()) }
    private var animation: FrameAnimation?
    private var progress: CGFloat = 0
    private var contact: UIImpactFeedbackGenerator?
    private var echo: UIImpactFeedbackGenerator?

    override init(frame: CGRect) {
        super.init(frame: frame)
        clipsToBounds = true
        isUserInteractionEnabled = false
        isAccessibilityElement = true
        accessibilityIdentifier = "launch.quotes"
        layer.addSublayer(pair)
        for (_, mark) in marks {
            // Each mark turns and moves from the artwork's top leading corner.
            mark.anchorPoint = .zero
            pair.addSublayer(mark)
        }
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (view: LaunchQuotationView, _) in view.colorMarks() }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    func play(completion: @escaping () -> Void) {
        cancel()
        let reduceMotion = UIAccessibility.isReduceMotionEnabled
        let duration = reduceMotion ? 0.12 : LaunchQuotationMotion.duration
        progress = reduceMotion ? 1 : 0
        apply()
        if !reduceMotion, InterfaceHaptics.isEnabled(.launch) {
            contact = UIImpactFeedbackGenerator(style: .medium, view: self)
            echo = UIImpactFeedbackGenerator(style: .light, view: self)
            contact?.prepare()
            echo?.prepare()
        }
        let animation = FrameAnimation { [weak self] elapsed in
            guard let self else { return true }
            if !reduceMotion {
                self.progress = CGFloat(min(elapsed / duration, 1))
                self.apply()
                self.playBeats(at: elapsed)
            }
            guard elapsed >= duration else { return false }
            self.animation = nil
            self.endBeats()
            completion()
            return true
        }
        self.animation = animation
        animation.start()
    }

    func cancel() {
        animation?.cancel()
        animation = nil
        endBeats()
    }

    func showReversed(_ fraction: CGFloat) {
        progress = LaunchQuotationMotion.reversedProgress(fraction)
        apply()
    }

    /// A beat is felt only while the app is on screen, and only once.
    private func playBeats(at elapsed: TimeInterval) {
        guard UIApplication.shared.applicationState == .active, InterfaceHaptics.isEnabled(.launch) else {
            endBeats()
            return
        }
        if elapsed >= LaunchQuotationMotion.contactTime, let contact {
            contact.impactOccurred()
            self.contact = nil
        }
        if elapsed >= LaunchQuotationMotion.echoTime, let echo {
            echo.impactOccurred()
            self.echo = nil
        }
    }

    private func endBeats() {
        contact = nil
        echo = nil
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        apply()
    }

    private func colorMarks() {
        let color = UIColor.label.resolvedColor(with: traitCollection).cgColor
        for (_, mark) in marks { mark.fillColor = color }
    }

    private func apply() {
        let side = LaunchQuotationMotion.side(in: bounds.size)
        let artwork = CGSize(width: side, height: side)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        pair.bounds = CGRect(origin: .zero, size: artwork)
        pair.position = CGPoint(x: bounds.midX, y: bounds.midY)
        let scale = LaunchQuotationMotion.pairScale(progress: progress)
        pair.setAffineTransform(CGAffineTransform(scaleX: scale, y: scale))
        pair.opacity = LaunchQuotationMotion.opacity(
            progress: progress, reduceTransparency: UIAccessibility.isReduceTransparencyEnabled
        )
        var fit = CGAffineTransform(
            scaleX: side / LaunchQuotationGeometry.canvas, y: side / LaunchQuotationGeometry.canvas
        )
        for (kind, mark) in marks {
            mark.setAffineTransform(.identity)
            mark.bounds = CGRect(origin: .zero, size: artwork)
            mark.position = .zero
            mark.path = LaunchQuotationGeometry.path(for: kind).copy(using: &fit)
            mark.setAffineTransform(LaunchQuotationMotion.pose(
                for: kind, progress: progress, artworkSize: artwork, viewportSize: bounds.size
            ).transform)
        }
        CATransaction.commit()
        colorMarks()
    }
}
