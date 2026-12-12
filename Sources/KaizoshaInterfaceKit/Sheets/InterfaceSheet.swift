import UIKit

/// What every kit sheet shares: page sizing, a light tap as it opens and
/// closes, travel haptics while it is dragged, and a callback once it is gone.
@MainActor
public final class SheetBehavior: NSObject {
    var onDismissed: (() -> Void)?
    /// Called when another sheet covers this one, and again when it is uncovered.
    var onCoveredChange: ((Bool) -> Void)?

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

    /// A sheet covered by another sheet stops answering drags until it is
    /// uncovered. VoiceOver skips it too: the sheet above leaves it undimmed.
    func setCovered(_ covered: Bool) {
        travelObserver.setCovered(covered)
        controller?.viewIfLoaded?.accessibilityElementsHidden = covered
        onCoveredChange?(covered)
    }

    /// A sheet shows the status bar only when the controller beneath it does,
    /// so an app that keeps it hidden keeps it hidden in every sheet, also in
    /// the side bar an iPhone Duo gives sheets on its outer display.
    var prefersStatusBarHidden: Bool {
        controller?.presentingViewController?.prefersStatusBarHidden ?? false
    }

    @objc private func updateTravelObservation() {
        travelObserver.isEnabled = !UIAccessibility.isReduceMotionEnabled
            && InterfaceHaptics.isEnabled(.sheets)
            && UIApplication.shared.applicationState == .active
    }

    static func playTransitionFeedback() {
        guard !UIAccessibility.isReduceMotionEnabled, InterfaceHaptics.isEnabled(.sheets) else { return }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }
}

@MainActor
public protocol InterfaceSheet: UIViewController {
    var sheetBehavior: SheetBehavior { get }
}

/// A sheet with a single screen and no navigation bar.
open class SheetViewController: UIViewController, InterfaceSheet {
    public private(set) lazy var sheetBehavior = SheetBehavior(controller: self)

    open override var prefersStatusBarHidden: Bool { sheetBehavior.prefersStatusBarHidden }

    open override func viewDidLoad() {
        super.viewDidLoad()
        sheetBehavior.install()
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

    public override func viewDidLoad() {
        super.viewDidLoad()
        sheetBehavior.install()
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

    /// Presents a page-sized sheet. `configure` can change detents and dimming.
    ///
    /// Opened from another kit sheet, it leaves that sheet at its size and
    /// stands as `LaunchViewController.sheetPlacement` says for the window:
    /// by default a normal sheet, rising where Start does on an iPhone and a
    /// centered page on an iPad, and at the right with Start while the device
    /// is partly folded.
    func presentInterfaceSheet(
        _ sheet: InterfaceSheet,
        configure: (UISheetPresentationController) -> Void = { _ in },
        onDismiss: (() -> Void)? = nil
    ) {
        guard presentedViewController == nil else { return }
        sheet.modalPresentationStyle = .pageSheet
        sheet.modalPresentationCapturesStatusBarAppearance = true
        if let presentation = sheet.sheetPresentationController {
            presentation.prefersPageSizing = true
            presentation.detents = [.large()]
            presentation.prefersGrabberVisible = false
            if let below = enclosingInterfaceSheet?.sheetPresentationController {
                if let launch = presentingLaunch {
                    launch.stand(presentation, over: below)
                } else {
                    let window = SheetWindow(view: viewIfLoaded)
                    presentation.stand(over: below, as: SheetPlacement.standard.style(in: window), in: window)
                }
            }
            configure(presentation)
        }
        let presenter = enclosingInterfaceSheet
        presenter?.sheetBehavior.setCovered(true)
        sheet.sheetBehavior.onDismissed = { [weak presenter] in
            SheetBehavior.playTransitionFeedback()
            presenter?.sheetBehavior.setCovered(false)
            onDismiss?()
        }
        SheetBehavior.playTransitionFeedback()
        present(sheet, animated: true)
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
