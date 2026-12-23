import UIKit
#if DEBUG
import OSLog
#endif

/// What every kit sheet shares: page sizing, a light tap as it opens and
/// closes, travel haptics while it is dragged, and a callback once it is gone.
@MainActor
public final class SheetBehavior: NSObject {
    var onDismissed: (() -> Void)?
    /// Called when another sheet covers this one, and again when it is uncovered.
    var onCoveredChange: ((Bool) -> Void)?
    /// Whether closing the sheet plays a light tap, as every sheet opened with
    /// `presentInterfaceSheet` does.
    var tapsWhenClosing = false
    /// Over the screen or sheet this sheet was opened from.
    var shield: SheetShield?
    /// Whether a sheet of half height was given full height while the iPhone is on its side.
    var borrowedFullHeight = false
    private var tappedForClosing = false

    private let travelObserver = PresentationTravelObserver(surface: .sheet)
    private weak var controller: UIViewController?
    private var didFinish = false

    public init(controller: UIViewController) {
        self.controller = controller
        super.init()
    }

    deinit { NotificationCenter.default.removeObserver(self) }

    /// Call from `viewDidLoad`.
    public func install() {
        guard let view = controller?.view else { return }
        let sampling = travelObserver.samplingView
        sampling.frame = view.bounds
        sampling.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.insertSubview(sampling, at: 0)
        let height = SheetHeightView(frame: view.bounds)
        height.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        height.onLayout = { [weak self] in self?.followSheets() }
        view.insertSubview(height, at: 0)
        let center = NotificationCenter.default
        for name in [
            UIAccessibility.reduceMotionStatusDidChangeNotification,
            UIApplication.didBecomeActiveNotification,
            UIApplication.willResignActiveNotification,
            InterfaceHaptics.didChange,
        ] {
            center.addObserver(self, selector: #selector(updateTravelObservation), name: name, object: nil)
        }
        updateTravelObservation()
    }

    /// The screen at the window's root also gives way to a sheet above this one.
    private func followSheets() {
        var behavior: SheetBehavior? = self
        while let current = behavior {
            current.shield?.followSheet()
            behavior = (current.controller?.presentingViewController as? InterfaceSheet)?.sheetBehavior
        }
    }

    /// Call from `viewWillDisappear`. The closing tap plays as the sheet
    /// starts to leave, or, when it is dragged away, as the finger lets go of
    /// a drag that carries it off. A drag that springs back plays nothing.
    public func viewWillDisappear(animated: Bool) {
        if controller?.isBeingDismissed == true { shield?.lightenAsSheetCloses() }
        guard tapsWhenClosing, animated, !tappedForClosing, let controller, controller.isBeingDismissed else { return }
        guard let coordinator = controller.transitionCoordinator, coordinator.isInteractive else {
            tapForClosing()
            return
        }
        coordinator.notifyWhenInteractionChanges { [weak self] context in
            if !context.isCancelled { self?.tapForClosing() }
        }
    }

    private func tapForClosing() {
        guard !tappedForClosing else { return }
        tappedForClosing = true
        Self.playTransitionFeedback(in: controller?.viewIfLoaded?.window, closing: true)
    }

    /// Call from `viewDidDisappear`.
    public func viewDidDisappear() {
        guard !didFinish, let controller,
              controller.isBeingDismissed || controller.presentingViewController == nil else { return }
        didFinish = true
        travelObserver.stop()
        let onDismissed = onDismissed
        self.onDismissed = nil
        onDismissed?()
    }

    /// Whether this sheet is still in use beneath the one above it, which
    /// rests short of the top and leaves this one undimmed.
    private(set) var staysReachableWhenCovered = false
    private var isCovered = false

    /// A sheet covered by another sheet stops answering drags until it is
    /// uncovered. VoiceOver skips it too, since the sheet above leaves it
    /// undimmed, unless it is still in use beneath a short sheet.
    func setCovered(_ covered: Bool, by above: UISheetPresentationController? = nil) {
        isCovered = covered
        travelObserver.setCovered(covered)
        staysReachableWhenCovered = covered && (above?.leavesSheetBelowInUse ?? false)
        controller?.viewIfLoaded?.accessibilityElementsHidden = covered && !staysReachableWhenCovered
        onCoveredChange?(covered)
    }

    /// The sheet above came to rest at another height.
    func coveringSheetDidMove(_ above: UISheetPresentationController) {
        guard isCovered, staysReachableWhenCovered != above.leavesSheetBelowInUse else { return }
        staysReachableWhenCovered = above.leavesSheetBelowInUse
        controller?.viewIfLoaded?.accessibilityElementsHidden = !staysReachableWhenCovered
    }

    /// A sheet shows the status bar only when the controller beneath it does,
    /// so an app that keeps it hidden keeps it hidden in every sheet, also in
    /// the side bar an iPhone Duo gives sheets on its outer display.
    var prefersStatusBarHidden: Bool {
        controller?.presentingViewController?.prefersStatusBarHidden ?? false
    }

    /// Light while the screen at the window's root has moved back beneath a full-height sheet, and the status bar stands
    /// on the black it left.
    var preferredStatusBarStyle: UIStatusBarStyle {
        var behavior: SheetBehavior? = self
        while let current = behavior {
            if current.shield?.prefersLightStatusBar == true { return .lightContent }
            behavior = (current.controller?.presentingViewController as? InterfaceSheet)?.sheetBehavior
        }
        return .default
    }

    @objc private func updateTravelObservation() {
        travelObserver.isEnabled = !UIAccessibility.isReduceMotionEnabled
            && InterfaceHaptics.isEnabled(.sheets)
            && UIApplication.shared.applicationState == .active
    }

    /// A light tap as a sheet opens or closes. It comes from a generator that
    /// belongs to the window and is prepared again after every tap, so the next
    /// one plays at once; a generator made on the spot, with no view, can play
    /// late or not at all.
    static func playTransitionFeedback(in window: UIWindow?, closing: Bool) {
        guard let window, !UIAccessibility.isReduceMotionEnabled, InterfaceHaptics.isEnabled(.sheets) else { return }
        // Sheets that open or close together, as when everything above Start closes at once, tap once.
        let now = ProcessInfo.processInfo.systemUptime
        if let last = lastTap, last.window == ObjectIdentifier(window), now - last.time < 0.1 { return }
        lastTap = (ObjectIdentifier(window), now)
        let generator = tapGenerators.object(forKey: window) ?? {
            let generator = UIImpactFeedbackGenerator(style: .light, view: window)
            tapGenerators.setObject(generator, forKey: window)
            return generator
        }()
        generator.impactOccurred()
        generator.prepare()
        #if DEBUG
        if ProcessInfo.processInfo.environment["KAIZOSHA_PRESENTATION_TRAVEL_TRACE"] == "1" {
            let message = "surface=sheet event=\(closing ? "closing-tap" : "opening-tap") t=\(ProcessInfo.processInfo.systemUptime) intensity=1 x=0 y=0"
            Logger(subsystem: "org.kaizosha.InterfaceKit", category: "PresentationTravel").debug("\(message, privacy: .public)")
        }
        #endif
    }

    private static let tapGenerators = NSMapTable<UIWindow, UIImpactFeedbackGenerator>.weakToStrongObjects()
    private static var lastTap: (window: ObjectIdentifier, time: TimeInterval)?
}

@MainActor
public protocol InterfaceSheet: UIViewController {
    var sheetBehavior: SheetBehavior { get }
}

/// A sheet with a single screen and no navigation bar.
open class SheetViewController: UIViewController, InterfaceSheet {
    public private(set) lazy var sheetBehavior = SheetBehavior(controller: self)

    open override var prefersStatusBarHidden: Bool { sheetBehavior.prefersStatusBarHidden }
    open override var preferredStatusBarStyle: UIStatusBarStyle { sheetBehavior.preferredStatusBarStyle }

    open override func viewDidLoad() {
        super.viewDidLoad()
        sheetBehavior.install()
    }

    open override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        sheetBehavior.viewWillDisappear(animated: animated)
    }

    open override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        sheetBehavior.viewDidDisappear()
    }
}

/// A sheet with a navigation bar.
public final class SheetNavigationController: UINavigationController, InterfaceSheet {
    public private(set) lazy var sheetBehavior = SheetBehavior(controller: self)

    public override var prefersStatusBarHidden: Bool { sheetBehavior.prefersStatusBarHidden }
    public override var childForStatusBarHidden: UIViewController? { nil }
    public override var preferredStatusBarStyle: UIStatusBarStyle { sheetBehavior.preferredStatusBarStyle }
    public override var childForStatusBarStyle: UIViewController? { nil }

    public override func viewDidLoad() {
        super.viewDidLoad()
        sheetBehavior.install()
    }

    public override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        sheetBehavior.viewWillDisappear(animated: animated)
    }

    public override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        sheetBehavior.viewDidDisappear()
    }
}

public extension UIViewController {
    /// The kit sheet this controller is shown in, if any.
    var enclosingInterfaceSheet: InterfaceSheet? {
        var candidate: UIViewController? = self
        while let controller = candidate {
            if let sheet = controller as? InterfaceSheet { return sheet }
            candidate = controller.parent
        }
        return nil
    }

    /// Presents a page-sized sheet. `configure` can change detents. The
    /// system never dims what is behind the sheet, which keeps the sheet's glass
    /// clear; on an iPhone the kit darkens it as the sheet nears full height. It
    /// cannot be used until it closes, unless `configure` sets
    /// `largestUndimmedDetentIdentifier`.
    ///
    /// Opened from another kit sheet, it leaves that sheet at its size and
    /// stands as `LaunchViewController.sheetPlacement` says for the window:
    /// by default a normal sheet, rising where Start does on an iPhone and a
    /// centered page on an iPad, and at the right with Start while the device
    /// is partly folded.
    ///
    /// Pass `animated: false` for a sheet that is already standing when the
    /// window first shows, as an app's Home is when it opens above Start.
    func presentInterfaceSheet(
        _ sheet: InterfaceSheet,
        animated: Bool = true,
        configure: (UISheetPresentationController) -> Void = { _ in },
        onDismiss: (() -> Void)? = nil
    ) {
        presentInterfaceSheet(sheet, style: .pageSheet, animated: animated, configure: configure, onDismiss: onDismiss)
    }

    /// `style` is `.pageSheet`, or `.formSheet` for a sheet that leaves what
    /// is beneath it in use: UIKit gives a page sheet a region above it that
    /// VoiceOver activates to close it, in place of what is there.
    internal func presentInterfaceSheet(
        _ sheet: InterfaceSheet,
        style: UIModalPresentationStyle,
        animated: Bool = true,
        configure: (UISheetPresentationController) -> Void,
        onDismiss: (() -> Void)?
    ) {
        guard presentedViewController == nil else { return }
        sheet.modalPresentationStyle = style
        sheet.modalPresentationCapturesStatusBarAppearance = true
        if let presentation = sheet.sheetPresentationController {
            presentation.prefersPageSizing = true
            presentation.detents = [.large()]
            presentation.prefersGrabberVisible = false
            // On an iPhone on its side the sheet fills the screen, as a normal sheet does.
            presentation.prefersEdgeAttachedInCompactHeight = false
            if let below = enclosingInterfaceSheet?.sheetPresentationController {
                if let launch = presentingLaunch {
                    launch.stand(presentation, over: below)
                } else {
                    let window = SheetWindow(view: viewIfLoaded)
                    presentation.stand(over: below, as: SheetPlacement.standard.style(in: window), in: window)
                }
            }
            presentation.largestUndimmedDetentIdentifier = nil
            configure(presentation)
        }
        let presenter = enclosingInterfaceSheet
        if let presentation = sheet.sheetPresentationController {
            // Dimming would show through the sheet's glass; see `SheetShield`.
            let through = presentation.largestUndimmedDetentIdentifier
            presentation.neverDim(inCompactHeight: traitCollection.verticalSizeClass == .compact)
            let shield = SheetShield(over: (presenter ?? self).view, below: sheet)
            shield.hidesScreenInCompactHeight = presenter == nil
            shield.darkens = presentingLaunch == nil && !(self is LaunchViewController)
            // A sheet that leaves what is behind it in use at full height leaves it where it is, too.
            shield.recedes = presenter == nil && through != .large
            shield.fadesBarBeneath = presenter != nil
            shield.isActive = through == nil || through != .large && presentation.restsAtLarge
            sheet.sheetBehavior.shield = shield
        }
        presenter?.sheetBehavior.setCovered(true, by: sheet.sheetPresentationController)
        sheet.sheetBehavior.tapsWhenClosing = true
        sheet.sheetBehavior.onDismissed = { [weak presenter, weak shield = sheet.sheetBehavior.shield] in
            shield?.remove()
            presenter?.sheetBehavior.setCovered(false)
            onDismiss?()
        }
        if animated { SheetBehavior.playTransitionFeedback(in: viewIfLoaded?.window, closing: false) }
        present(sheet, animated: animated)
        sheet.sheetBehavior.shield?.darkenAsSheetOpens()
    }

    /// Wraps a screen in a navigation bar and presents it as a sheet.
    func presentInterfaceSheet(root: UIViewController, onDismiss: (() -> Void)? = nil) {
        presentInterfaceSheet(SheetNavigationController(rootViewController: root), onDismiss: onDismiss)
    }

    /// Shows a web page in a sheet, inside the app.
    func presentWebPage(_ url: URL) {
        presentInterfaceSheet(SafariSheetViewController(url: url))
    }

    /// Closes the sheet this controller is shown in.
    @objc func dismissInterfaceSheet() {
        (enclosingInterfaceSheet ?? self).dismiss(animated: true)
    }
}

extension UIViewController {
    /// The opening this controller's sheets were opened above, if any.
    var presentingLaunch: LaunchViewController? {
        var candidate = presentingViewController
        while let controller = candidate {
            if let launch = controller as? LaunchViewController { return launch }
            candidate = controller.presentingViewController
        }
        return nil
    }
}

extension UISheetPresentationController {
    /// Whether the sheet rests short of the top without dimming what is
    /// beneath it, so that what is beneath can still be used.
    var leavesSheetBelowInUse: Bool {
        guard let sheet = presentedViewController as? InterfaceSheet, let shield = sheet.sheetBehavior.shield else { return false }
        return !shield.isActive && !restsAtLarge
    }

    /// Leaves what is behind the sheet undimmed at every height it can rest at.
    /// A height the sheet does not have counts as none, and dims.
    func neverDim(inCompactHeight compact: Bool) {
        // On its side, an iPhone has no half height: the sheet stands at full height there, so it must have one.
        if compact, detents.last?.identifier == .medium {
            detents.append(.large())
            (presentedViewController as? InterfaceSheet)?.sheetBehavior.borrowedFullHeight = true
        } else if !compact, let behavior = (presentedViewController as? InterfaceSheet)?.sheetBehavior, behavior.borrowedFullHeight {
            behavior.borrowedFullHeight = false
            if detents.count > 1, detents.last?.identifier == .large { detents.removeLast() }
        }
        largestUndimmedDetentIdentifier = detents.last?.identifier ?? .large
    }

    var restsAtLarge: Bool { (selectedDetentIdentifier ?? detents.first?.identifier) == .large }
}
