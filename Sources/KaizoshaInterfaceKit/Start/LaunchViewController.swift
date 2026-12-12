import UIKit

/// The opening of a Kaizōsha app, meant to be a window's root: the launch
/// arrows, then the Kaizōsha mark with the Start sheet beneath it, or beside it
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

    /// Keeps the opening and Start upright on an iPhone when it is turned.
    /// The sheets opened above Start still turn with it; once the last one
    /// closes, the iPhone turns Start upright again. An iPhone that folds, as
    /// iPhone Duo does, always turns, folded or open, and so does an iPad. On
    /// by default; turn it off to let Start stand beside the mark on an iPhone
    /// held on its side, from iOS 27.
    public var keepsPhonesUpright = true {
        didSet {
            guard keepsPhonesUpright != oldValue else { return }
            viewIfLoaded?.setNeedsLayout()
        }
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
        // A sheet above Start may turn when Start itself may not.
        if !turnsOnItsSide { setNeedsUpdateOfSupportedInterfaceOrientations() }
    }

    public override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        if case .arrows(let label) = opening { arrows.accessibilityLabel = label }
        arrows.isHidden = true
        for subview in [arrows, logo] {
            subview.frame = view.bounds
            subview.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            view.addSubview(subview)
        }
        if #available(iOS 27.1, *) {
            // Only an iPhone with a hinge reports one; it turns in every posture.
            view.addInteraction(UIHingeInteraction { [weak self] _, update in
                guard let self, update.hinge != nil, !self.folds else { return }
                self.folds = true
                self.view.setNeedsLayout()
            })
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
        start.keepsStatusBarHidden = keepsStatusBarHidden
        start.onPrimaryAction = { [weak self] start in self?.onPrimaryAction?(start) }
        start.onSecondaryAction = { [weak self] start in self?.onSecondaryAction?(start) }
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

    /// List every orientation in the app's Info.plist; this narrows them. With
    /// `keepsPhonesUpright` on, an iPhone keeps the opening and Start upright
    /// and turns while a sheet is open above Start; an iPhone that folds, or
    /// one with a window large both ways, always turns. Before iOS 27, where
    /// Start cannot stand beside the mark, an iPhone turns only for a sheet.
    public override var supportedInterfaceOrientations: UIInterfaceOrientationMask {
        guard traitCollection.userInterfaceIdiom == .phone else { return super.supportedInterfaceOrientations }
        return turnsOnItsSide || startIsCovered ? super.supportedInterfaceOrientations : .portrait
    }

    private var turnsOnItsSide = false
    /// Set once the window reports a hinge.
    private var folds = false

    public override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let size = view.bounds.size
        var turns = !keepsPhonesUpright || folds || min(size.width, size.height) >= Self.widthForTwo
        if #unavailable(iOS 27.0) { turns = false }
        if turns != turnsOnItsSide {
            turnsOnItsSide = turns
            setNeedsUpdateOfSupportedInterfaceOrientations()
        }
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
        case .beside(let size, let atLeadingEdge):
            if #available(iOS 27.0, *) { sheet.preferredPlacement = atLeadingEdge ? .leading : .trailing }
            sheet.prefersPageSizing = false
            // A window short of height would otherwise fill the screen with the sheet.
            sheet.prefersEdgeAttachedInCompactHeight = true
            sheet.widthFollowsPreferredContentSizeWhenEdgeAttached = true
            start.preferredContentSize = size
            sheet.detents = [.large()]
            sheet.largestUndimmedDetentIdentifier = .large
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
        setStartCovered(false)
        motionState.finishDismissal(reduceMotion: UIAccessibility.isReduceMotionEnabled) { [weak self] in
            self?.logo.roomBesideSheet = nil
            self?.playOpening()
        }
    }
}
