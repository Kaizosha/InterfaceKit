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
    /// Opened from another kit sheet, it stands where that sheet stands and
    /// leaves it at its size: beside the Kaizōsha mark it takes Start's place.
    func presentInterfaceSheet(
        _ sheet: InterfaceSheet,
        configure: (UISheetPresentationController) -> Void = { _ in },
        onDismiss: (() -> Void)? = nil
    ) {
        guard presentedViewController == nil else { return }
        sheet.modalPresentationStyle = .pageSheet
        if let presentation = sheet.sheetPresentationController {
            presentation.prefersPageSizing = true
            presentation.detents = [.large()]
            presentation.prefersGrabberVisible = false
            if let below = enclosingInterfaceSheet?.sheetPresentationController {
                presentation.stand(over: below)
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

extension UISheetPresentationController {
    /// Stands where `below` stands, at the same edge and width, the full height
    /// of the window. The sheet beneath stays its size instead of shrinking back.
    func stand(over below: UISheetPresentationController) {
        if #available(iOS 27.0, *) { preferredPlacement = below.preferredPlacement }
        prefersPageSizing = below.prefersPageSizing
        prefersEdgeAttachedInCompactHeight = below.prefersEdgeAttachedInCompactHeight
        widthFollowsPreferredContentSizeWhenEdgeAttached = below.widthFollowsPreferredContentSizeWhenEdgeAttached
        presentedViewController.preferredContentSize = below.widthFollowsPreferredContentSizeWhenEdgeAttached
            ? below.presentedViewController.preferredContentSize
            : .zero
        largestUndimmedDetentIdentifier = .large
    }
}
