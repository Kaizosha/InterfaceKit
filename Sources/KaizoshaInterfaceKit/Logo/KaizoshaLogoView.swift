import UIKit

/// The Kaizōsha mark you can play with. It stays centered in layout, follows
/// a direct drag with elastic resistance, springs back on release, and moves
/// its light as the device tilts.
///
/// Add `NSMotionUsageDescription` to the app's Info.plist for the lighting.
public final class KaizoshaLogoView: UIView, UIGestureRecognizerDelegate {
    /// Called when the mark is pressed and held. The mark is passed along so
    /// `CreditsViewController` can carry it into its sheet.
    public var onOpenCredits: ((KaizoshaMarkView) -> Void)? {
        didSet { refreshAccessibilityActions() }
    }

    /// The mark itself, for accessibility identifiers and for Credits.
    public let mark = KaizoshaMarkView()

    /// The height the view asks for: the mark with room to be pulled about.
    public static let preferredHeight: CGFloat = 236

    private let environment = KaizoshaLogoEnvironment()
    private let haptics = KaizoshaLogoHapticDriver()
    private var dragTranslation = CGSize.zero
    private var dragVelocity = CGSize.zero
    private var animation: FrameAnimation?

    public override init(frame: CGRect) {
        super.init(frame: frame)
        mark.isAccessibilityElement = true
        mark.accessibilityLabel = "Kaizōsha"
        mark.accessibilityTraits = .image
        mark.accessibilityIdentifier = "kaizosha.logo"
        addSubview(mark)
        let height = heightAnchor.constraint(equalToConstant: Self.preferredHeight)
        height.priority = .defaultHigh
        height.isActive = true

        let pan = ImmediatePanGestureRecognizer(target: self, action: #selector(dragged(_:)))
        pan.delegate = self
        mark.addGestureRecognizer(pan)
        let press = UILongPressGestureRecognizer(target: self, action: #selector(pressed(_:)))
        press.minimumPressDuration = 0.6
        press.allowableMovement = 10
        press.delegate = self
        mark.addGestureRecognizer(press)

        environment.lighting.body = mark
        environment.lighting.onChange = { [weak self] _ in self?.update() }
        environment.onChange = { [weak self] in self?.update() }
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    /// Call as a scroll view containing the mark scrolls, so lighting runs
    /// only while at least a fifth of the mark is on screen.
    public func updateVisibility(in scrollView: UIScrollView) {
        guard window != nil else { environment.isVisible = false; return }
        let frame = convert(bounds, to: scrollView)
        let visible = frame.intersection(scrollView.bounds)
        environment.isVisible = !visible.isNull && visible.height >= frame.height * 0.2
    }

    public override func didMoveToWindow() {
        super.didMoveToWindow()
        environment.isVisible = window != nil
        if window == nil {
            environment.stop()
            animation?.cancel()
            haptics.invalidate()
        }
    }

    public override func layoutSubviews() {
        super.layoutSubviews()
        update()
    }

    public func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer
    ) -> Bool {
        other.view === mark
    }

    /// A drag that starts on the mark moves the mark, not the page behind it.
    public func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldBeRequiredToFailBy other: UIGestureRecognizer
    ) -> Bool {
        gestureRecognizer is UIPanGestureRecognizer && other.view is UIScrollView
    }

    /// VoiceOver offers Credits only while pressing the mark would open it.
    private func refreshAccessibilityActions() {
        guard onOpenCredits != nil else { mark.accessibilityCustomActions = nil; return }
        mark.accessibilityCustomActions = [
            UIAccessibilityCustomAction(name: Strings.localized("Open Credits")) { [weak self] _ in
                guard let self, let onOpenCredits = self.onOpenCredits else { return false }
                onOpenCredits(self.mark)
                return true
            }
        ]
    }

    private func update() {
        let presentation = KaizoshaLogoInteractionPolicy.presentation(
            translation: dragTranslation,
            velocity: dragVelocity,
            reduceMotion: environment.reduceMotion
        )
        var material = mark.material
        material.lightDirection = environment.lighting.direction
        material.interaction = presentation
        material.reduceMotion = environment.reduceMotion
        material.reduceTransparency = environment.reduceTransparency
        mark.material = material

        mark.bounds = CGRect(origin: .zero, size: KaizoshaMarkView.artworkSize)
        mark.center = CGPoint(
            x: bounds.midX + presentation.offset.width,
            y: bounds.midY + KaizoshaLogoArtworkLayout.opticalCenterOffsetY + presentation.offset.height
        )
        mark.pose = KaizoshaMarkView.Pose(
            scaleX: presentation.scaleX,
            scaleY: presentation.scaleY,
            interactionPerspective: 0.32
        )
    }

    @objc private func pressed(_ recognizer: UILongPressGestureRecognizer) {
        guard recognizer.state == .began, let onOpenCredits else { return }
        haptics.creditsOpened()
        onOpenCredits(mark)
    }

    @objc private func dragged(_ recognizer: UIPanGestureRecognizer) {
        let point = recognizer.translation(in: window)
        let speed = recognizer.velocity(in: window)
        let translation = CGSize(width: point.x, height: point.y)
        let velocity = CGSize(width: speed.x, height: speed.y)
        let location = recognizer.location(in: window)
        switch recognizer.state {
        case .began, .changed:
            animation?.cancel()
            animation = nil
            haptics.dragChanged(translation: translation, velocity: velocity, location: location)
            dragTranslation = translation
            dragVelocity = velocity
            update()
        case .ended, .cancelled, .failed:
            let releaseDistance = KaizoshaLogoDragPolicy.magnitude(of: translation)
            haptics.dragEnded(
                translation: translation,
                velocity: velocity,
                location: location,
                completion: recognizer.state == .ended
                    && releaseDistance >= KaizoshaLogoInteractionPolicy.minimumReleaseFeedbackDistance
                    ? .returnedToAnchor
                    : .cancelled
            )
            springBack(translation: dragTranslation, velocity: dragVelocity)
        default:
            break
        }
    }

    private func springBack(translation: CGSize, velocity: CGSize) {
        let progress: (Double) -> Double
        let duration: Double
        if environment.reduceMotion {
            duration = 0.16
            progress = { MotionCurve.easeOut($0 / 0.16) }
        } else {
            let spring = MotionCurve.spring(
                stiffness: 155,
                damping: 12.5,
                initialVelocity: Double(KaizoshaLogoDragPolicy.springInitialVelocity(
                    translation: translation, velocity: velocity
                ))
            )
            progress = spring.progress
            duration = spring.settlingDuration
        }
        animation?.cancel()
        let animation = FrameAnimation { [weak self] elapsed in
            guard let self else { return true }
            let finished = elapsed >= duration
            let remaining = finished ? 0 : CGFloat(1 - progress(elapsed))
            self.dragTranslation = CGSize(width: translation.width * remaining, height: translation.height * remaining)
            self.dragVelocity = CGSize(width: velocity.width * remaining, height: velocity.height * remaining)
            self.update()
            return finished
        }
        self.animation = animation
        animation.start()
    }
}
