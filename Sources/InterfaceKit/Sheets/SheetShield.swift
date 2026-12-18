import UIKit

/// Stands over a screen while a kit sheet is open above it, in place of the
/// system's dimming. While the system may dim, it draws all glass in the sheet
/// flat gray, whatever is behind it, so kit sheets never let it. This does what
/// dimming does: what is behind the sheet takes no touches and is skipped by
/// VoiceOver, a tap there closes the sheet, and on an iPhone the screen behind
/// darkens as the sheet nears full height, so the sheet stands on it like a card.
///
/// It darkens only there because a full-height sheet is opaque. A shorter one,
/// and any sheet on an iPad, is glass itself, and would turn gray.
final class SheetShield: UIView {
    private weak var covered: UIView?
    private weak var sheet: UIViewController?
    private let shade = UIView()

    /// Off while the sheet leaves what is behind it in use.
    var isActive = true {
        didSet {
            guard isActive != oldValue else { return }
            isUserInteractionEnabled = isActive
            covered?.accessibilityElementsHidden = isActive
            updateBackground()
        }
    }

    /// On its side, an iPhone's sheet leaves a strip of the screen at each side, where the screen's own
    /// buttons would stand cut in half. There the screen gives way to its plain background.
    var hidesScreenInCompactHeight = false {
        didSet { updateBackground() }
    }

    /// Off above Start, which stays as it is beneath its sheets.
    var darkens = true {
        didSet { followSheet() }
    }

    private func updateBackground() {
        let hides = isActive && hidesScreenInCompactHeight && traitCollection.verticalSizeClass == .compact
        backgroundColor = hides ? .systemBackground : .clear
    }

    init(over covered: UIView, below sheet: UIViewController) {
        self.covered = covered
        self.sheet = sheet
        super.init(frame: covered.bounds)
        autoresizingMask = [.flexibleWidth, .flexibleHeight]
        shade.frame = bounds
        shade.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        shade.isUserInteractionEnabled = false
        shade.alpha = 0
        // The system's own two strengths.
        shade.backgroundColor = UIColor { UIColor.black.withAlphaComponent($0.userInterfaceStyle == .dark ? 0.48 : 0.2) }
        addSubview(shade)
        addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(close)))
        covered.addSubview(self)
        registerForTraitChanges([UITraitVerticalSizeClass.self]) { (shield: SheetShield, _) in
            shield.updateBackground()
            shield.sheet?.sheetPresentationController?.neverDim(inCompactHeight: shield.traitCollection.verticalSizeClass == .compact)
            shield.followSheet()
        }
        covered.accessibilityElementsHidden = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    func remove() {
        if isActive { covered?.accessibilityElementsHidden = false }
        removeFromSuperview()
    }

    /// Darkens as far as the sheet's height asks. Called in the layout pass of
    /// a sheet that is dragged or settling, it moves with the sheet.
    func followSheet() {
        guard let sheet, !sheet.isBeingPresented, !sheet.isBeingDismissed else { return }
        shade.alpha = strength
    }

    /// Call right after presenting the sheet.
    func darkenAsSheetOpens() {
        guard let transition = sheet?.transitionCoordinator else { return followSheet() }
        transition.animate { [self] _ in shade.alpha = strength } completion: { [weak self] _ in self?.followSheet() }
    }

    /// Call as the sheet starts to leave.
    func lightenAsSheetCloses() {
        guard let transition = sheet?.transitionCoordinator else { return }
        transition.animate { [self] _ in shade.alpha = 0 } completion: { [weak self] context in
            if context.isCancelled { self?.followSheet() }
        }
    }

    private var strength: CGFloat {
        guard darkens, traitCollection.userInterfaceIdiom == .phone, traitCollection.horizontalSizeClass == .compact,
              traitCollection.verticalSizeClass == .regular,
              // A sheet that only stands at half height stays glass, also when the keyboard lifts it near the top.
              sheet?.sheetPresentationController?.detents.contains(where: { $0.identifier == .large }) == true,
              let view = sheet?.viewIfLoaded, let window = view.window, window.bounds.height > 0 else { return 0 }
        let top = view.convert(view.bounds, to: nil).minY
        // A sheet above a full-height sheet stands a little lower than it.
        let tallest = window.safeAreaInsets.top + Self.stackedOffset
        return 1 - min(max((top - tallest) / (window.bounds.height * Self.fadeShare), 0), 1)
    }

    private static let stackedOffset: CGFloat = 24
    private static let fadeShare: CGFloat = 0.2

    @objc private func close() {
        guard let sheet, !sheet.isModalInPresentation, !sheet.isBeingDismissed, !sheet.isBeingPresented,
              sheet.presentedViewController == nil else { return }
        sheet.dismiss(animated: true)
    }
}

/// Fills a sheet, and tells its shield when the sheet's size changes.
final class SheetHeightView: UIView {
    var onLayout: (() -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override func layoutSubviews() {
        super.layoutSubviews()
        if window != nil { onLayout?() }
    }
}
