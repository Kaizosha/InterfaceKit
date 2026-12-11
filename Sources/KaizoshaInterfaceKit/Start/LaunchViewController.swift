import UIKit

/// The opening of a Kaizōsha app, meant to be a window's root: the launch
/// arrows, then the Kaizōsha mark above the half-height Start sheet.
///
/// Pulling the Start sheet down draws the mark up into the sensor housing, and
/// the opening plays again. Dragging the mark stretches it; pressing and
/// holding it opens Credits when `credits` is set.
///
/// Add `NSMotionUsageDescription` to the app's Info.plist: the mark's light
/// follows the tilt of the device.
public final class LaunchViewController: UIViewController {
    /// Called when Start's wide action is tapped.
    public var onPrimaryAction: ((StartViewController) -> Void)?
    /// Called when Start's square action is tapped.
    public var onSecondaryAction: ((StartViewController) -> Void)?
    /// What pressing and holding the mark opens. `nil` turns that off.
    public var credits: CreditsContent? {
        didSet { start?.credits = credits }
    }
    /// The Start sheet while it is on screen.
    public private(set) weak var start: StartViewController?
    /// Called each time the Start sheet has risen: at launch, and again after
    /// each replay of the opening. Refresh what Start shows from here.
    public var onStartShown: ((StartViewController) -> Void)?

    /// What Start says. The opening builds a new Start sheet from this each time it plays.
    public private(set) var content: StartContent
    private let opening: LaunchOpening
    private let motionState = StartSheetMotionState()
    private let arrows = LaunchArrowsView()
    private lazy var logo = LaunchLogoView(motionState: motionState)
    private var hasStarted = false
    private var pendingWork: ((StartViewController) -> Void)?

    public init(content: StartContent, opening: LaunchOpening = .none) {
        self.content = content
        self.opening = opening
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    /// The status bar stays out of the way of the opening and of Start, and
    /// returns while any other sheet is open above Start.
    public override var prefersStatusBarHidden: Bool { !startIsCovered }
    public override var preferredStatusBarUpdateAnimation: UIStatusBarAnimation { .fade }
    /// An unfolded or folded iPhone can stand its status items in a bar at the
    /// side, which narrows everything beside it. The opening keeps the full width.
    @available(iOS 27.1, *)
    public override var preferredVerticalBarBehavior: UIVerticalBarBehavior { .disabled }
    private var startIsCovered = false

    func setStartCovered(_ covered: Bool) {
        guard covered != startIsCovered else { return }
        startIsCovered = covered
        UIView.animate(withDuration: UIAccessibility.isReduceMotionEnabled ? 0 : 0.25) {
            self.start?.isCovered = covered
            self.setNeedsStatusBarAppearanceUpdate()
        }
    }

    public override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        if case .arrows(let label) = opening { arrows.accessibilityLabel = label }
        arrows.isHidden = true
        if #available(iOS 27.1, *) {
            // Folding and unfolding change the room there is; lay out again when the hinge moves.
            view.addInteraction(UIHingeInteraction { [weak self] _, _ in self?.view.setNeedsLayout() })
        }
        for subview in [arrows, logo] {
            subview.frame = view.bounds
            subview.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            view.addSubview(subview)
        }
    }

    public override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        guard !hasStarted else { return }
        hasStarted = true
        playOpening()
    }

    /// Changes the wide action, on the Start sheet now and each time it rises again.
    public func setPrimaryAction(_ action: StartContent.Action) {
        content.primaryAction = action
        start?.setPrimaryAction(action)
    }

    /// Changes the square action, on the Start sheet now and each time it rises again.
    public func setSecondaryAction(_ action: StartContent.Action) {
        content.secondaryAction = action
        start?.setSecondaryAction(action)
    }

    /// Runs `work` with the Start sheet now, or as soon as it is on screen.
    /// Use it for Home Screen quick actions and links that open the app.
    public func whenStartIsReady(_ work: @escaping (StartViewController) -> Void) {
        if let start, !start.isBeingPresented, !start.isBeingDismissed {
            work(start)
        } else {
            pendingWork = work
        }
    }

    private func playOpening() {
        guard case .arrows = opening else { showStart(); return }
        arrows.isHidden = false
        arrows.play { [weak self] in self?.showStart() }
    }

    private func showStart() {
        arrows.isHidden = true
        let start = StartViewController(content: content, motionState: motionState)
        start.credits = credits
        start.onPrimaryAction = { [weak self] start in self?.onPrimaryAction?(start) }
        start.onSecondaryAction = { [weak self] start in self?.onSecondaryAction?(start) }
        logo.onOpenCredits = { [weak start] mark in start?.showCredits(from: mark) }
        start.sheetBehavior.onCoveredChange = { [weak self] covered in self?.setStartCovered(covered) }
        start.onLayout = { [weak self] in self?.placeLogo() }
        presentInterfaceSheet(start, configure: { sheet in
            sheet.prefersScrollingExpandsWhenScrolledToEdge = false
            configure(sheet, for: start)
        }, onDismiss: { [weak self] in self?.replayOpening() })
        self.start = start
        placeLogo()
        let performPending = { [weak self] in
            guard let self, let start = self.start else { return }
            self.onStartShown?(start)
            guard let work = self.pendingWork else { return }
            self.pendingWork = nil
            work(start)
        }
        if let coordinator = start.transitionCoordinator {
            coordinator.animate(alongsideTransition: nil) { _ in performPending() }
        } else {
            performPending()
        }
    }

    // MARK: Wide windows

    /// Wide windows (an iPad or an unfolded iPhone in landscape) show Start
    /// beside the mark instead of beneath it.
    private var isWide: Bool {
        guard #available(iOS 27.0, *) else { return false }
        let size = view.bounds.size
        return size.width > size.height && size.width >= Self.wideWidth
    }

    private static let wideWidth: CGFloat = 600
    private static let startDetent = UISheetPresentationController.Detent.Identifier("org.kaizosha.interfacekit.start")
    private var laidOutWide: Bool?
    private var allowsLandscape = false

    /// A phone turns to landscape only while its window is large enough for
    /// the side-by-side layout, as an unfolded iPhone's is. List every
    /// orientation in the app's Info.plist; this narrows them.
    public override var supportedInterfaceOrientations: UIInterfaceOrientationMask {
        guard traitCollection.userInterfaceIdiom == .phone else { return .all }
        return allowsLandscape ? .allButUpsideDown : .portrait
    }

    public override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let size = view.bounds.size
        let roomy = min(size.width, size.height) >= Self.wideWidth
        if roomy != allowsLandscape {
            allowsLandscape = roomy
            setNeedsUpdateOfSupportedInterfaceOrientations()
        }
        if let start, laidOutWide != isWide, let sheet = start.sheetPresentationController {
            sheet.animateChanges { configure(sheet, for: start) }
        }
        placeLogo()
    }

    /// Start rests at half height, or taller when its words need the room, as
    /// on a folded iPhone's short screen. In a wide window it stands at the
    /// trailing edge at full height.
    private func configure(_ sheet: UISheetPresentationController, for start: StartViewController) {
        let wide = isWide
        laidOutWide = wide
        start.centersContent = wide
        if #available(iOS 27.0, *) {
            sheet.preferredPlacement = wide ? .trailing : .automatic
        }
        // Beside the mark, Start takes half the window: on an unfolded iPhone that is one side of the fold.
        sheet.prefersPageSizing = !wide
        start.preferredContentSize = wide ? CGSize(width: view.bounds.width / 2, height: view.bounds.height) : .zero
        if wide {
            sheet.detents = [.large()]
            sheet.largestUndimmedDetentIdentifier = .large
        } else {
            sheet.detents = [.custom(identifier: Self.startDetent) { [weak start] context in
                let half = context.maximumDetentValue * 0.5
                guard let start else { return half }
                return min(max(half, start.fittingHeight), context.maximumDetentValue)
            }]
            sheet.largestUndimmedDetentIdentifier = Self.startDetent
        }
    }

    /// Beside a trailing Start sheet the mark sits in the middle of the room left over.
    private func placeLogo() {
        guard isWide, let start, start.viewIfLoaded?.window != nil else {
            logo.sideCenter = nil
            return
        }
        let sheet = start.view.convert(start.view.bounds, to: view)
        let leftToRight = view.effectiveUserInterfaceLayoutDirection == .leftToRight
        let room = leftToRight
            ? CGRect(x: 0, y: 0, width: sheet.minX, height: view.bounds.height)
            : CGRect(x: sheet.maxX, y: 0, width: view.bounds.width - sheet.maxX, height: view.bounds.height)
        logo.sideCenter = room.width > KaizoshaMarkView.artworkSize.width ? CGPoint(x: room.midX, y: room.midY) : nil
    }

    private func replayOpening() {
        logo.sideCenter = nil
        setStartCovered(false)
        logo.onOpenCredits = nil
        motionState.finishDismissal(reduceMotion: UIAccessibility.isReduceMotionEnabled) { [weak self] in
            self?.playOpening()
        }
    }
}
