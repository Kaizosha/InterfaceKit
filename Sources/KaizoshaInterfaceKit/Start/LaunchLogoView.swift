import UIKit

/// Shows the centered Kaizōsha mark above the Start sheet and hands it
/// visually beneath the top sensor housing as the sheet is pulled away.
final class LaunchLogoView: UIView, UIGestureRecognizerDelegate {
    var onOpenCredits: ((KaizoshaMarkView) -> Void)? {
        didSet { refreshAccessibilityActions() }
    }

    /// Where the mark rests while Start stands beside it rather than beneath
    /// it. `nil` returns the mark to following the sheet.
    var sideCenter: CGPoint? {
        didSet { if sideCenter != oldValue { update() } }
    }

    private let motionState: StartSheetMotionState
    private let mark = KaizoshaMarkView()
    private let environment = KaizoshaLogoEnvironment()
    private let haptics = KaizoshaLogoHapticDriver()
    private var directTranslation = CGSize.zero
    private var directVelocity = CGSize.zero
    private var isDirectlyDragging = false
    private var animation: FrameAnimation?

    init(motionState: StartSheetMotionState) {
        self.motionState = motionState
        super.init(frame: .zero)
        mark.isHidden = true
        mark.isAccessibilityElement = true
        mark.accessibilityLabel = "Kaizōsha"
        mark.accessibilityTraits = .image
        mark.accessibilityIdentifier = "launch.kaizosha"
        addSubview(mark)

        let pan = ImmediatePanGestureRecognizer(target: self, action: #selector(dragged(_:)))
        pan.delegate = self
        mark.addGestureRecognizer(pan)
        let press = UILongPressGestureRecognizer(target: self, action: #selector(pressed(_:)))
        press.minimumPressDuration = 0.6
        press.allowableMovement = 10
        press.delegate = self
        mark.addGestureRecognizer(press)

        motionState.onChange = { [weak self] in self?.sheetChanged() }
        environment.lighting.onChange = { [weak self] _ in self?.update() }
        environment.onChange = { [weak self] in
            guard let self else { return }
            if self.environment.reduceMotion { self.cancelDirectInteraction() }
            self.update()
        }
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    public override func didMoveToWindow() {
        super.didMoveToWindow()
        environment.isVisible = window != nil
        if window == nil {
            cancelDirectInteraction()
            haptics.invalidate()
        }
    }

    public override func layoutSubviews() {
        super.layoutSubviews()
        update()
    }

    /// Only the mark itself takes touches; the rest of the launch screen stays inert.
    public override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        let hit = super.hitTest(point, with: event)
        return hit === self ? nil : hit
    }

    func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer
    ) -> Bool {
        other.view === mark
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

    // MARK: Presentation

    private func update() {
        if let sideCenter { updateBeside(sideCenter); return }
        guard let sheetTop = motionState.sheetTop,
              let restingSheetTop = motionState.restingSheetTop else {
            mark.isHidden = true
            return
        }
        let reduceMotion = environment.reduceMotion
        let safeAreaTop = motionState.logoViewport?.resolvedSafeAreaTop(fallback: safeAreaInsets.top)
            ?? safeAreaInsets.top
        let presentation = KaizoshaLaunchLogoMotionPolicy.presentation(
            sheetTop: sheetTop,
            restingSheetTop: restingSheetTop,
            windowHeight: motionState.windowHeight,
            safeAreaTop: safeAreaTop,
            sheetVelocity: motionState.sheetVelocity,
            reduceMotion: reduceMotion
        )
        let interaction = KaizoshaLogoInteractionPolicy.presentation(
            translation: directTranslation,
            velocity: directVelocity,
            reduceMotion: reduceMotion
        )
        let offset = interaction.offset

        var material = mark.material
        material.lightDirection = environment.lighting.direction
        material.sheetProgress = presentation.dragProgress
        material.sheetVelocity = presentation.normalizedVelocity
        material.interaction = interaction
        material.reduceMotion = reduceMotion
        material.reduceTransparency = environment.reduceTransparency
        mark.material = material

        mark.bounds = CGRect(origin: .zero, size: KaizoshaMarkView.artworkSize)
        mark.center = CGPoint(
            x: bounds.midX + offset.width,
            y: presentation.centerY + offset.height
        )
        mark.pose = KaizoshaMarkView.Pose(
            scaleX: presentation.scaleX * interaction.scaleX,
            scaleY: presentation.scaleY * interaction.scaleY,
            sheetTiltDegrees: presentation.tiltDegrees,
            blurRadius: presentation.blurRadius,
            opacity: presentation.opacity
        )
        mark.isHidden = false
        mark.isUserInteractionEnabled = canDirectlyInteract || isDirectlyDragging
    }

    /// Start stands beside the mark, so the sheet no longer moves it: it rests
    /// at `center` and still answers to being dragged.
    private func updateBeside(_ center: CGPoint) {
        let reduceMotion = environment.reduceMotion
        let interaction = KaizoshaLogoInteractionPolicy.presentation(
            translation: directTranslation,
            velocity: directVelocity,
            reduceMotion: reduceMotion
        )
        var material = mark.material
        material.lightDirection = environment.lighting.direction
        material.sheetProgress = 0
        material.sheetVelocity = 0
        material.interaction = interaction
        material.reduceMotion = reduceMotion
        material.reduceTransparency = environment.reduceTransparency
        mark.material = material
        mark.bounds = CGRect(origin: .zero, size: KaizoshaMarkView.artworkSize)
        mark.center = CGPoint(x: center.x + interaction.offset.width, y: center.y + interaction.offset.height)
        mark.pose = KaizoshaMarkView.Pose(
            scaleX: interaction.scaleX,
            scaleY: interaction.scaleY,
            sheetTiltDegrees: 0,
            blurRadius: 0,
            opacity: 1
        )
        mark.isHidden = false
        mark.isUserInteractionEnabled = true
    }

    private var canDirectlyInteract: Bool {
        if sideCenter != nil { return true }
        guard let sheetTop = motionState.sheetTop,
              let restingSheetTop = motionState.restingSheetTop else { return false }
        return motionState.isSettled
            && !motionState.isCompletingHandoff
            && abs(sheetTop - restingSheetTop) < 2.5
    }

    private func sheetChanged() {
        if sideCenter != nil { update(); return }
        if let sheetTop = motionState.sheetTop, let restingSheetTop = motionState.restingSheetTop {
            if motionState.isCompletingHandoff || abs(sheetTop - restingSheetTop) >= 2.5 {
                cancelDirectInteraction()
            }
        } else {
            cancelDirectInteraction()
        }
        update()
    }

    // MARK: Direct interaction

    @objc private func pressed(_ recognizer: UILongPressGestureRecognizer) {
        guard recognizer.state == .began, let onOpenCredits else { return }
        haptics.creditsOpened()
        onOpenCredits(mark)
    }

    @objc private func dragged(_ recognizer: UIPanGestureRecognizer) {
        let translation = size(recognizer.translation(in: window))
        let velocity = size(recognizer.velocity(in: window))
        let location = recognizer.location(in: window)
        switch recognizer.state {
        case .began, .changed:
            guard isDirectlyDragging || canDirectlyInteract else { return }
            if !isDirectlyDragging {
                animation?.cancel()
                animation = nil
                isDirectlyDragging = true
            }
            haptics.dragChanged(translation: translation, velocity: velocity, location: location)
            directTranslation = translation
            directVelocity = velocity
            update()
        case .ended:
            guard isDirectlyDragging else { return }
            let releaseDistance = KaizoshaLogoDragPolicy.magnitude(of: translation)
            haptics.dragEnded(
                translation: translation,
                velocity: velocity,
                location: location,
                completion: releaseDistance >= KaizoshaLogoInteractionPolicy.minimumReleaseFeedbackDistance
                    ? .returnedToAnchor
                    : .cancelled
            )
            returnToAnchor(translation: translation, velocity: velocity)
        case .cancelled, .failed:
            if isDirectlyDragging { cancelDirectInteraction(); update() }
        default:
            break
        }
    }

    private func size(_ point: CGPoint) -> CGSize {
        CGSize(width: point.x, height: point.y)
    }

    private func returnToAnchor(translation: CGSize, velocity: CGSize) {
        isDirectlyDragging = false
        let progress: (Double) -> Double
        let duration: Double
        if environment.reduceMotion {
            duration = 0.16
            progress = { MotionCurve.easeOut($0 / 0.16) }
        } else {
            let spring = MotionCurve.spring(
                stiffness: 132,
                damping: 11.5,
                initialVelocity: Double(KaizoshaLogoDragPolicy.springInitialVelocity(
                    translation: translation, velocity: velocity
                ))
            )
            progress = spring.progress
            duration = spring.settlingDuration
        }
        run { [weak self] elapsed in
            guard let self else { return true }
            let finished = elapsed >= duration
            let remaining = finished ? 0 : CGFloat(1 - progress(elapsed))
            self.directTranslation = CGSize(width: translation.width * remaining, height: translation.height * remaining)
            self.directVelocity = CGSize(width: velocity.width * remaining, height: velocity.height * remaining)
            self.update()
            return finished
        }
    }

    private func run(_ step: @escaping (CFTimeInterval) -> Bool) {
        animation?.cancel()
        let animation = FrameAnimation(step: step)
        self.animation = animation
        animation.start()
    }

    private func cancelDirectInteraction() {
        animation?.cancel()
        animation = nil
        haptics.cancelDrag()
        directTranslation = .zero
        directVelocity = .zero
        isDirectlyDragging = false
    }
}
