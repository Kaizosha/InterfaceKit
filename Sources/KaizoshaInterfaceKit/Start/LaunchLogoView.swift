import UIKit

/// Shows the Kaizōsha mark above or beside the Start sheet, and draws it into
/// the camera or Dynamic Island as the sheet is pulled away.
final class LaunchLogoView: UIView {
    /// The room the mark stands in while Start is beside it rather than
    /// beneath it. `nil` puts the mark back above the sheet.
    var roomBesideSheet: CGRect? {
        didSet {
            guard roomBesideSheet != oldValue else { return }
            let changesPlace = (roomBesideSheet == nil) != (oldValue == nil)
            guard changesPlace, window != nil, !mark.isHidden, !environment.reduceMotion else { update(); return }
            // The mark glides between its two places as the device turns or unfolds.
            UIView.animate(springDuration: 0.5, bounce: 0.12, options: [.allowUserInteraction]) { self.update() }
        }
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
        mark.addGestureRecognizer(pan)

        motionState.onChange = { [weak self] in self?.sheetChanged() }
        environment.lighting.body = mark
        environment.lighting.onChange = { [weak self] _ in self?.update() }
        environment.onChange = { [weak self] in
            guard let self else { return }
            if self.environment.reduceMotion { self.cancelDirectInteraction() }
            self.update()
        }
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    /// Whether a sheet hides the mark. Its light rests then, so nothing is
    /// drawn beneath a screen the person cannot see through.
    var isHiddenBySheet = false {
        didSet { if isHiddenBySheet != oldValue { environment.isVisible = window != nil && !isHiddenBySheet } }
    }

    /// Where the mark is drawn, in the window.
    var markFrameInWindow: CGRect { mark.convert(mark.bounds, to: nil) }

    public override func didMoveToWindow() {
        super.didMoveToWindow()
        environment.isVisible = window != nil && !isHiddenBySheet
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

    // MARK: Turning

    /// While the window turns or unfolds, the sheet is reported all over the
    /// window. The mark ignores it and glides to its next place instead.
    private var isTurning = false

    func beginTurn() {
        cancelDirectInteraction()
        isTurning = true
    }

    /// Call inside the transition's animation.
    func turn(to center: CGPoint) {
        mark.center = center
        mark.pose = KaizoshaMarkView.Pose()
    }

    func endTurn() {
        isTurning = false
        update()
    }

    // MARK: Presentation

    private func update() {
        guard !isTurning else { return }
        guard let sheetTop = motionState.sheetTop,
              let restingSheetTop = motionState.restingSheetTop else {
            mark.isHidden = true
            sheetIsAway = false
            return
        }
        let isAway = sheetTop - restingSheetTop >= 0.5
        if isAway, !sheetIsAway { destination = findDestination() }
        sheetIsAway = isAway
        let reduceMotion = environment.reduceMotion
        let presentation = KaizoshaLaunchLogoMotionPolicy.presentation(
            sheetTop: sheetTop,
            restingSheetTop: restingSheetTop,
            windowHeight: motionState.windowHeight,
            restingCenter: restingCenter(restingSheetTop: restingSheetTop),
            destination: destination,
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
            x: presentation.center.x + offset.width,
            y: presentation.center.y + offset.height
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

    private func restingCenter(restingSheetTop: CGFloat) -> CGPoint {
        if let room = roomBesideSheet { return CGPoint(x: room.midX, y: room.midY) }
        return KaizoshaLaunchLogoMotionPolicy.restingCenter(
            aboveSheetAt: restingSheetTop, windowWidth: bounds.width
        )
    }

    /// Looked up each time the sheet starts to move, so it is right for the
    /// way the device is held and the display it is showing on.
    private var destination = KaizoshaLaunchLogoDestination.fade
    private var sheetIsAway = false

    private func findDestination() -> KaizoshaLaunchLogoDestination {
        let room = roomBesideSheet ?? CGRect(x: 0, y: 0, width: bounds.width, height: bounds.height / 2)
        guard #available(iOS 27.1, *) else {
            guard roomBesideSheet == nil,
                  let safeAreaTop = motionState.logoViewport?.cameraSafeAreaTop else { return .fade }
            return .sensor(KaizoshaLaunchLogoMotionPolicy.assumedSensor(safeAreaTop: safeAreaTop, windowWidth: bounds.width))
        }
        // Only a camera that is showing counts, and only where the sheet does not cover it.
        let camera = KaizoshaLaunchLogoMotionPolicy.sensor(
            among: reservedRegions(kind: .occlusion).map(\.frame), in: bounds.size
        )
        guard let camera, room.contains(CGPoint(x: camera.midX, y: camera.midY)) else { return .fade }
        return .sensor(camera)
    }

    private var canDirectlyInteract: Bool {
        guard let sheetTop = motionState.sheetTop,
              let restingSheetTop = motionState.restingSheetTop else { return false }
        return motionState.isSettled
            && !motionState.isCompletingHandoff
            && abs(sheetTop - restingSheetTop) < 2.5
    }

    private func sheetChanged() {
        guard !isTurning else { return }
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
