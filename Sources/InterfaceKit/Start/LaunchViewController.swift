import UIKit

/// The opening of a Kaizōsha app, meant to be a window's root: the launch
/// opening, then the Kaizōsha mark with the Start sheet beneath it, or beside it
/// in a window that is wider than it is tall. Beside it, the mark stands on the
/// side where the camera or Dynamic Island is showing, and Start on the other.
///
/// Pulling the Start sheet down draws the mark into the camera or Dynamic
/// Island when one is showing, and the opening plays again. Dragging the mark
/// stretches it.
///
/// Add `NSMotionUsageDescription` to the app's Info.plist: the mark's light
/// follows the tilt of the device.
public final class LaunchViewController: UIViewController {
    /// Called when Start's wide action is tapped.
    public var onPrimaryAction: ((StartViewController) -> Void)?
    /// Called when Start's square action is tapped.
    public var onSecondaryAction: ((StartViewController) -> Void)?
    /// The Start sheet while it is on screen.
    public private(set) weak var start: StartViewController?
    /// Called each time the Start sheet has risen: at launch, and again after
    /// each replay of the opening. Refresh what Start shows from here.
    public var onStartShown: ((StartViewController) -> Void)?

    /// Called when the opening has played, in place of raising Start. Set it
    /// in an app that shows Start once: from then on the opening leads to the
    /// app's own first screen, and the mark and Start are not shown. Call
    /// `reveal` for a whole screen, or `presentInterfaceSheet` for a sheet.
    /// Clear it to raise Start as usual.
    public var onOpeningFinished: ((LaunchViewController) -> Void)?

    /// What Start says. The opening builds a new Start sheet from this each time it plays.
    public private(set) var content: StartContent
    private let opening: LaunchOpening
    private let motionState = StartSheetMotionState()
    private lazy var openingView: (any LaunchOpeningView)? = switch opening {
    case .arrows(let label): Self.labeled(LaunchArrowsView(), label)
    case .quotation(let label): Self.labeled(LaunchQuotationView(), label)
    case .mark(let label): Self.labeled(LaunchMarkView(), label)
    case .none: nil
    }

    private static func labeled(_ view: any LaunchOpeningView, _ label: String) -> any LaunchOpeningView {
        view.accessibilityLabel = label
        return view
    }
    private lazy var logo = LaunchLogoView(motionState: motionState)
    private var hasStarted = false
    private var isRevealing = false
    private var pendingWork: ((StartViewController) -> Void)?

    public init(content: StartContent, opening: LaunchOpening = .none) {
        self.content = content
        self.opening = opening
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    /// Keeps the status bar hidden while other sheets are open above Start
    /// too, so it never shows in the app. Off by default: the status bar then
    /// returns while any sheet other than Start is open.
    public var keepsStatusBarHidden = false {
        didSet {
            guard keepsStatusBarHidden != oldValue else { return }
            start?.keepsStatusBarHidden = keepsStatusBarHidden
            setNeedsStatusBarAppearanceUpdate()
        }
    }

    /// Whether Start rises into place. Turn it off, with no opening, for an
    /// app that opens with a sheet of its own already standing above Start:
    /// Start is then in place at once, and `whenStartIsReady` runs before the
    /// window is first shown. On again by the time the opening replays.
    public var startRisesAnimated = true

    /// Where the sheets opened above Start stand, in each kind of window.
    /// `.standard` by default: a normal sheet, rising where Start does on an
    /// iPhone and a centered page on an iPad, and at the right with Start
    /// while the device is partly folded. Sheets already open move when it
    /// changes.
    public var sheetPlacement = SheetPlacement.standard {
        didSet {
            guard sheetPlacement != oldValue, let start else { return }
            standSheetsAbove(start)
        }
    }

    /// Start turns with every device from iOS 27, iPhone included, and stands
    /// beside the mark on its side. This no longer changes anything.
    @available(*, deprecated, message: "Start turns with every device from iOS 27; this does nothing.")
    public var keepsPhonesUpright: Bool {
        get { false }
        set {}
    }

    /// The status bar stays out of the way of the opening and of Start, and
    /// returns while any other sheet is open above Start, unless
    /// `keepsStatusBarHidden` is on.
    ///
    /// Only visibility is changed, never the layout of bars: an iPhone Duo
    /// keeps its status items and camera in a bar at the side, which leaves
    /// the top of the window free for Start.
    public override var prefersStatusBarHidden: Bool { keepsStatusBarHidden || !startIsCovered }
    public override var preferredStatusBarUpdateAnimation: UIStatusBarAnimation { .fade }
    private var startIsCovered = false

    func setStartCovered(_ covered: Bool) {
        guard covered != startIsCovered else { return }
        startIsCovered = covered
        UIView.animate(withDuration: UIAccessibility.isReduceMotionEnabled ? 0 : 0.25) {
            self.start?.isCovered = covered
            self.setNeedsStatusBarAppearanceUpdate()
        }
        // Before iOS 27 an iPhone turns only while a sheet is open above Start.
        if #unavailable(iOS 27.0) { setNeedsUpdateOfSupportedInterfaceOrientations() }
        restLogoWhileHidden()
    }

    /// Rests the mark's light once the sheet above Start has settled over it.
    private func restLogoWhileHidden() {
        guard startIsCovered else { logo.isHiddenBySheet = false; return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { [weak self] in
            guard let self, self.startIsCovered, let window = self.viewIfLoaded?.window else { return }
            var top: UIViewController = self
            while let next = top.presentedViewController, !next.isBeingDismissed { top = next }
            guard top !== self, let cover = top.viewIfLoaded, cover.window === window else { return }
            self.logo.isHiddenBySheet = cover.convert(cover.bounds, to: nil).contains(self.logo.markFrameInWindow)
        }
    }

    public override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        openingView?.isHidden = true
        let layers: [UIView] = (openingView.map { [$0 as UIView] } ?? []) + [logo]
        for subview in layers {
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
        guard let openingView else { showStart(); return }
        openingView.isHidden = false
        openingView.play { [weak self] in self?.showStart() }
    }

    private func showStart() {
        openingView?.isHidden = true
        if let onOpeningFinished { onOpeningFinished(self); return }
        let start = StartViewController(content: content, motionState: motionState)
        start.keepsStatusBarHidden = keepsStatusBarHidden
        start.onPrimaryAction = { [weak self] start in self?.onPrimaryAction?(start) }
        start.onSecondaryAction = { [weak self] start in self?.onSecondaryAction?(start) }
        start.sheetBehavior.onCoveredChange = { [weak self] covered in self?.setStartCovered(covered) }
        start.onLayout = { [weak self] in self?.placeLogo() }
        let animated = startRisesAnimated
        startRisesAnimated = true
        presentInterfaceSheet(start, animated: animated, configure: { sheet in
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
        if animated, let coordinator = start.transitionCoordinator {
            coordinator.animate(alongsideTransition: nil) { _ in performPending() }
        } else {
            performPending()
        }
    }

    /// Puts `viewController` in this controller's place in the window, as the
    /// whole screen. While Start is up, it swipes down and the new screen is
    /// standing behind it. From `onOpeningFinished`, the marks shrink away
    /// above the new screen and the launch screen clears. With no opening, the change is made at once.
    /// - Parameter completion: Called when nothing stands above the new screen.
    public func reveal(_ viewController: UIViewController, completion: (() -> Void)? = nil) {
        guard !isRevealing, let window = viewIfLoaded?.window else { return }
        isRevealing = true
        if let start, start.presentingViewController != nil {
            reveal(viewController, behind: start, in: window, completion: completion)
            return
        }
        guard let openingView else {
            window.rootViewController = viewController
            completion?()
            return
        }
        openingView.cancel()
        let curtain = LaunchRevealView(opening: openingView, frame: window.bounds)
        UIView.performWithoutAnimation {
            window.rootViewController = viewController
            window.addSubview(curtain)
            // The new screen is laid out while the marks are still at rest.
            window.layoutIfNeeded()
        }
        curtain.play { completion?() }
    }

    /// The new screen stands in this one, under the sheet, until Start has gone.
    private func reveal(
        _ viewController: UIViewController, behind start: StartViewController,
        in window: UIWindow, completion: (() -> Void)?
    ) {
        let screen: UIView = viewController.view
        addChild(viewController)
        screen.frame = view.bounds
        screen.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        screen.alpha = 0
        view.addSubview(screen)
        viewController.didMove(toParent: self)
        view.layoutIfNeeded()
        UIView.animate(withDuration: 0.2) { screen.alpha = 1 }
        start.dismiss(animated: true) {
            UIView.performWithoutAnimation {
                screen.layer.removeAllAnimations()
                screen.alpha = 1
                viewController.willMove(toParent: nil)
                screen.removeFromSuperview()
                viewController.removeFromParent()
                window.rootViewController = viewController
                window.layoutIfNeeded()
            }
            completion?()
        }
    }

    // MARK: Beneath or beside

    /// How Start stands in the window. A window that is wider than it is tall
    /// (an iPad, or an unfolded iPhone on its side) shows Start beside the mark
    /// instead of beneath it.
    private enum Arrangement: Equatable {
        case beneath
        /// The room for Start, at the trailing edge, or at the leading edge
        /// when the camera is at the trailing side.
        case beside(CGSize, atLeadingEdge: Bool)
    }

    private var arrangement: Arrangement {
        // Sheets can be placed at an edge from iOS 27; before that Start keeps to the bottom.
        guard #available(iOS 27.0, *) else { return .beneath }
        let size = view.bounds.size
        guard size.width > size.height, size.width >= Self.widthForTwo else { return .beneath }
        // One side of the fold each while the device is partly folded.
        if let fold {
            let width = leftToRight ? size.width - fold.maxX : fold.minX
            return .beside(CGSize(width: width, height: size.height), atLeadingEdge: false)
        }
        // Half the window each, the mark on the camera's side so it can be drawn into it.
        return .beside(CGSize(width: size.width / 2, height: size.height), atLeadingEdge: cameraIsAtTrailingSide)
    }

    /// Whether a camera or Dynamic Island showing in the window is in its trailing half,
    /// as it is on a folded iPhone Duo or an iPhone held on its side one way round.
    /// Read during layout, so the system lays out again when it moves.
    private var cameraIsAtTrailingSide: Bool {
        guard #available(iOS 27.1, *) else { return false }
        let size = view.bounds.size
        guard let camera = KaizoshaLaunchLogoMotionPolicy.sensor(
            among: view.reservedRegions(kind: .occlusion).map(\.frame), in: size
        ) else { return false }
        return leftToRight ? camera.midX > size.width / 2 : camera.midX < size.width / 2
    }

    private static let widthForTwo: CGFloat = 600
    private static let startDetent = UISheetPresentationController.Detent.Identifier("org.kaizosha.interfacekit.start")
    private var laidOut: Arrangement?

    private var leftToRight: Bool { view.effectiveUserInterfaceLayoutDirection == .leftToRight }

    /// The strip a partly folded iPhone keeps clear, when it runs down the window.
    /// Read during layout, so the system lays out again when the fold changes.
    private var fold: CGRect? {
        guard #available(iOS 27.1, *) else { return nil }
        return view.reservedRegions(kind: .division).map(\.frame).first { $0.height > $0.width }
    }

    /// List every orientation in the app's Info.plist. From iOS 27 every device
    /// turns, Start beside the mark on its side. Before iOS 27, where Start
    /// cannot stand beside the mark, an iPhone turns only for a sheet above Start.
    public override var supportedInterfaceOrientations: UIInterfaceOrientationMask {
        if #unavailable(iOS 27.0) {
            if traitCollection.userInterfaceIdiom == .phone, !startIsCovered { return .portrait }
        }
        return super.supportedInterfaceOrientations
    }

    public override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        if let start, let sheet = start.sheetPresentationController {
            if let laidOut, laidOut != arrangement {
                sheet.animateChanges { configure(sheet, for: start) }
            }
            if sheetWindow != stoodIn { standSheetsAbove(start) }
        }
        placeLogo()
    }

    /// The mark and Start move to their next places together as the device turns or unfolds.
    public override func viewWillTransition(to size: CGSize, with coordinator: UIViewControllerTransitionCoordinator) {
        super.viewWillTransition(to: size, with: coordinator)
        guard let start, !start.isBeingPresented, !start.isBeingDismissed else { return }
        logo.beginTurn()
        coordinator.animate { [weak self, weak start] _ in
            guard let self, let start else { return }
            // A half turn, from one side straight over to the other, keeps the
            // window's size, so nothing would lay it out again; the camera has
            // moved to the other side all the same.
            self.view.setNeedsLayout()
            self.view.layoutIfNeeded()
            start.presentationController?.containerView?.layoutIfNeeded()
            self.placeLogo()
            self.logo.turn(to: self.logo.roomBesideSheet.map { CGPoint(x: $0.midX, y: $0.midY) }
                ?? KaizoshaLaunchLogoMotionPolicy.restingCenter(
                    aboveSheetAt: start.view.convert(start.view.bounds, to: self.view).minY,
                    windowWidth: self.view.bounds.width
                ))
        } completion: { [weak self] _ in
            self?.logo.endTurn()
            // Where the camera is may only be known once the turn is over.
            self?.view.setNeedsLayout()
        }
    }

    /// Beneath the mark, Start rests at half height, or taller when its words
    /// need the room. Beside the mark it stands the full height of the window.
    private func configure(_ sheet: UISheetPresentationController, for start: StartViewController) {
        let arrangement = arrangement
        laidOut = arrangement
        switch arrangement {
        case .beneath:
            if #available(iOS 27.0, *) { sheet.preferredPlacement = .automatic }
            sheet.prefersPageSizing = true
            sheet.prefersEdgeAttachedInCompactHeight = false
            sheet.widthFollowsPreferredContentSizeWhenEdgeAttached = false
            start.preferredContentSize = .zero
            sheet.detents = [.custom(identifier: Self.startDetent) { [weak start] context in
                let half = context.maximumDetentValue * 0.5
                guard let start else { return half }
                return min(max(half, start.fittingHeight), context.maximumDetentValue)
            }]
            sheet.largestUndimmedDetentIdentifier = Self.startDetent
            // Chosen again each time: a size kept from beside the mark is not one of these.
            sheet.selectedDetentIdentifier = Self.startDetent
        case .beside(let size, let atLeadingEdge):
            if #available(iOS 27.0, *) { sheet.preferredPlacement = atLeadingEdge ? .leading : .trailing }
            sheet.prefersPageSizing = false
            // A window short of height would otherwise fill the screen with the sheet.
            sheet.prefersEdgeAttachedInCompactHeight = true
            sheet.widthFollowsPreferredContentSizeWhenEdgeAttached = true
            start.preferredContentSize = size
            sheet.detents = [.large()]
            sheet.largestUndimmedDetentIdentifier = .large
            sheet.selectedDetentIdentifier = .large
        }
    }

    /// The window as the sheets above Start see it: compact or regular while
    /// Start is beneath the mark, or beside it, and the room at each edge.
    var sheetWindow: SheetWindow {
        let size = view.bounds.size
        var leading = CGSize(width: size.width / 2, height: size.height), trailing = leading
        if let fold {
            let left = fold.minX, right = size.width - fold.maxX
            leading.width = leftToRight ? left : right
            trailing.width = leftToRight ? right : left
        }
        let kind: SheetWindow.Kind = switch arrangement {
        case .beside: fold == nil ? .beside : .folded
        case .beneath: traitCollection.horizontalSizeClass == .regular ? .regular : .compact
        }
        return SheetWindow(kind: kind, leadingRoom: leading, trailingRoom: trailing)
    }

    /// The window the sheets above Start were last placed for.
    private var stoodIn: SheetWindow?

    /// Places a sheet opening above `below` as `sheetPlacement` says for the window now.
    func stand(_ sheet: UISheetPresentationController, over below: UISheetPresentationController) {
        let window = sheetWindow
        stoodIn = window
        sheet.stand(over: below, as: sheetPlacement.style(in: window), in: window)
    }

    /// The kit sheets open above Start move to their places for the window
    /// now, as it turns, unfolds or changes size.
    private func standSheetsAbove(_ start: StartViewController) {
        guard var below = start.sheetPresentationController else { return }
        var next = start.presentedViewController
        while let above = next as? InterfaceSheet, let sheet = above.sheetPresentationController {
            let lower = below
            sheet.animateChanges { stand(sheet, over: lower) }
            below = sheet
            next = above.presentedViewController
        }
        stoodIn = sheetWindow
    }

    /// Beside Start, the mark sits in the middle of the room left over. While
    /// Start is leaving, the mark keeps its place and fades with it.
    private func placeLogo() {
        guard let start, !start.isBeingDismissed, start.viewIfLoaded?.window != nil else { return }
        guard case .beside(_, let atLeadingEdge) = laidOut else { logo.roomBesideSheet = nil; return }
        let sheet = start.view.convert(start.view.bounds, to: view)
        let size = view.bounds.size
        var room = CGRect(origin: .zero, size: size)
        let startIsAtRight = leftToRight != atLeadingEdge
        if startIsAtRight {
            room.size.width = max(0, min(sheet.minX, fold?.minX ?? sheet.minX))
        } else {
            room.origin.x = min(size.width, max(sheet.maxX, fold?.maxX ?? sheet.maxX))
            room.size.width = size.width - room.minX
        }
        logo.roomBesideSheet = room
    }

    private func replayOpening() {
        guard !isRevealing else { return }
        setStartCovered(false)
        motionState.finishDismissal(reduceMotion: UIAccessibility.isReduceMotionEnabled) { [weak self] in
            self?.logo.roomBesideSheet = nil
            self?.playOpening()
        }
    }
}
