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

    public override var prefersStatusBarHidden: Bool { true }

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
        presentInterfaceSheet(start, configure: { sheet in
            sheet.detents = [.medium()]
            sheet.largestUndimmedDetentIdentifier = .medium
            sheet.prefersScrollingExpandsWhenScrolledToEdge = false
        }, onDismiss: { [weak self] in self?.replayOpening() })
        self.start = start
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

    private func replayOpening() {
        logo.onOpenCredits = nil
        motionState.finishDismissal(reduceMotion: UIAccessibility.isReduceMotionEnabled) { [weak self] in
            self?.playOpening()
        }
    }
}
