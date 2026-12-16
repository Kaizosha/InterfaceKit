import UIKit

/// Stands over a screen while a kit sheet is open above it, in place of the
/// system's dimming. Dimming behind a sheet shows through the sheet's glass and
/// turns its rows and buttons flat gray, so kit sheets are never dimmed. This
/// keeps the rest of what dimming does: what is behind the sheet takes no
/// touches and is skipped by VoiceOver, and a tap there closes the sheet.
final class SheetShield: UIView {
    private weak var covered: UIView?
    private weak var sheet: UIViewController?

    /// Off while the sheet leaves what is behind it in use.
    var isActive = true {
        didSet {
            guard isActive != oldValue else { return }
            isHidden = !isActive
            covered?.accessibilityElementsHidden = isActive
        }
    }

    /// On its side, an iPhone's sheet leaves a strip of the screen at each side, where the screen's own
    /// buttons would stand cut in half. There the screen gives way to its plain background.
    var hidesScreenInCompactHeight = false {
        didSet { updateBackground() }
    }

    private func updateBackground() {
        let hides = hidesScreenInCompactHeight && traitCollection.verticalSizeClass == .compact
        backgroundColor = hides ? .systemBackground : .clear
    }

    init(over covered: UIView, below sheet: UIViewController) {
        self.covered = covered
        self.sheet = sheet
        super.init(frame: covered.bounds)
        autoresizingMask = [.flexibleWidth, .flexibleHeight]
        addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(close)))
        covered.addSubview(self)
        registerForTraitChanges([UITraitVerticalSizeClass.self]) { (shield: SheetShield, _) in
            shield.updateBackground()
            shield.sheet?.sheetPresentationController?.neverDim(inCompactHeight: shield.traitCollection.verticalSizeClass == .compact)
        }
        covered.accessibilityElementsHidden = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    func remove() {
        if isActive { covered?.accessibilityElementsHidden = false }
        removeFromSuperview()
    }

    @objc private func close() {
        guard let sheet, !sheet.isModalInPresentation, !sheet.isBeingDismissed, !sheet.isBeingPresented,
              sheet.presentedViewController == nil else { return }
        sheet.dismiss(animated: true)
    }
}
