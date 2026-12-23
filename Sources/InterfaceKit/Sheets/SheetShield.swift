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
///
/// The system moves a sheet back when another reaches full height above it, but
/// leaves the screen at the window's root where it is. The shield moves that
/// screen back the same way, so it gives way like any sheet.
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

    /// Whether what is behind the sheet is a screen, not another sheet, and moves back as the sheet reaches full
    /// height. The system moves sheets back itself.
    var recedes = false {
        didSet {
            shade.backgroundColor = Self.shadeColor(overScreen: recedes)
            followSheet()
        }
    }

    /// Set above another sheet. In a window as wide as an iPad's, a sheet stands a little lower than the one it covers,
    /// and the tops of that sheet's bar buttons would show in the strip between. Its bar fades as it is covered.
    var fadesBarBeneath = false

    /// How far the screen has moved back, from 0 to 1.
    private(set) var recession: CGFloat = 0
    /// The screen that moved back, and the window's color before the sheet stood on black.
    private weak var receded: UIView?
    private var windowColor: UIColor?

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
        shade.backgroundColor = Self.shadeColor(overScreen: false)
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
        settle(0)
        fadeBarBeneath(to: 1)
        finishReturning()
        if isActive { covered?.accessibilityElementsHidden = false }
        removeFromSuperview()
    }

    /// Darkens as far as the sheet's height asks. Called in the layout pass of
    /// a sheet that is dragged or settling, it moves with the sheet.
    func followSheet() {
        guard let sheet, !sheet.isBeingPresented, !sheet.isBeingDismissed else { return }
        settle(strength)
        fadeBarBeneath(to: barStrength)
        let animation = UIView.inheritedAnimationDuration
        guard animation > 0 else { return finishReturning() }
        // Turning the phone lays the sheet out once, inside the turn. Without this the screen would keep its round
        // corners and stand on black afterwards.
        guard recession == 0, receded != nil, !awaitsReturn else { return }
        awaitsReturn = true
        DispatchQueue.main.asyncAfter(deadline: .now() + animation) { [weak self] in
            self?.awaitsReturn = false
            self?.finishReturning()
        }
    }

    private var awaitsReturn = false

    /// Call right after presenting the sheet.
    func darkenAsSheetOpens() {
        guard let transition = sheet?.transitionCoordinator else { return followSheet() }
        transition.animate { [self] _ in
            settle(strength)
            fadeBarBeneath(to: barStrength)
        } completion: { [weak self] _ in self?.followSheet() }
    }

    /// Call as the sheet starts to leave.
    func lightenAsSheetCloses() {
        guard let transition = sheet?.transitionCoordinator else { return }
        transition.animate { [self] _ in
            settle(0)
            fadeBarBeneath(to: 1)
        } completion: { [weak self] context in
            if context.isCancelled { self?.followSheet() }
        }
    }

    /// How much of the bar beneath still shows: all of it while the sheet stands below it, none at the sheet's full height.
    private var barStrength: CGFloat {
        guard fadesBarBeneath, traitCollection.horizontalSizeClass == .regular, traitCollection.verticalSizeClass == .regular,
              let covered, let view = sheet?.viewIfLoaded, view.window != nil, let bar = barBeneath else { return 1 }
        let gap = view.convert(view.bounds, to: nil).minY - covered.convert(covered.bounds, to: nil).minY
        return Self.barStrength(sheetBelow: gap, barHeight: bar.bounds.height)
    }

    static func barStrength(sheetBelow gap: CGFloat, barHeight: CGFloat) -> CGFloat {
        min(max((gap - stackedOffset) / max(barHeight, 1), 0), 1)
    }

    private var barBeneath: UINavigationBar? {
        func first(in view: UIView) -> UINavigationBar? {
            if let bar = view as? UINavigationBar { return bar }
            for child in view.subviews where child !== self { if let bar = first(in: child) { return bar } }
            return nil
        }
        return covered.flatMap(first)
    }

    private func fadeBarBeneath(to strength: CGFloat) {
        guard fadesBarBeneath, let bar = barBeneath, bar.alpha != strength else { return }
        bar.alpha = strength
    }

    private func settle(_ strength: CGFloat) {
        shade.alpha = strength
        recede(by: recedes && !UIAccessibility.isReduceMotionEnabled ? strength : 0)
    }

    /// Moves the screen back as the system moves a sheet back: narrower by the same inset on each side, its top edge
    /// just above the sheet's, its corners round, on black.
    private func recede(by amount: CGFloat) {
        guard amount > 0 || recession > 0 else { return }
        guard let screen = receded ?? sheet?.presentingViewController?.viewIfLoaded, let stage = screen.superview,
              let window = screen.window, screen.bounds.width > 0 else { return }
        let amount = Self.reachesSides(sheetWidth: sheet?.viewIfLoaded?.bounds.width ?? 0, of: window.bounds.width) ? amount : 0
        guard amount > 0 || recession > 0 else { return }
        if receded == nil {
            receded = screen
            windowColor = window.backgroundColor
            window.backgroundColor = .black
            screen.layer.cornerRadius = Self.recededCornerRadius
            screen.layer.cornerCurve = .continuous
            screen.layer.masksToBounds = true
        }
        let wasLight = prefersLightStatusBar
        recession = amount
        let size = screen.bounds.size
        // Beneath a sheet that has itself moved back, it stands narrower than that sheet.
        let above = sheet?.viewIfLoaded.map { $0.convert($0.bounds, to: nil).width / max($0.bounds.width, 1) } ?? 1
        let place = Self.place(of: size, movedBack: amount, below: window.safeAreaInsets.top, sheetScale: above)
        // On the layer it stands in, not on the screen: a screen with a transform of its own is given other safe areas,
        // and would lay itself out again as it moves.
        stage.layer.sublayerTransform = amount == 0 ? CATransform3DIdentity : CATransform3DConcat(
            CATransform3DMakeScale(place.scale, place.scale, 1), CATransform3DMakeTranslation(0, place.offset, 0))
        if wasLight != prefersLightStatusBar { sheet?.setNeedsStatusBarAppearanceUpdate() }
    }

    /// A folded iPhone Duo leaves a margin at each side of a full-height sheet. The screen stays where it is there, as
    /// black would show down both sides of the sheet.
    static func reachesSides(sheetWidth: CGFloat, of windowWidth: CGFloat) -> Bool {
        sheetWidth >= windowWidth - 1
    }

    /// How much smaller a screen is drawn, and how far its middle moves down.
    static func place(of size: CGSize, movedBack amount: CGFloat, below statusBar: CGFloat,
                      sheetScale: CGFloat) -> (scale: CGFloat, offset: CGFloat) {
        let scale = (1 - recededInset * 2 / size.width * amount) * (1 - (1 - min(sheetScale, 1)) * amount)
        return (scale, max(statusBar - recededPeek, 0) * amount - size.height * (1 - scale) / 2)
    }

    /// The status bar stands on black once the screen has moved out from under it. Where it stands beside the page
    /// instead of above it, as on a folded iPhone Duo, it stays on the sheet.
    var prefersLightStatusBar: Bool {
        Self.prefersLightStatusBar(movedBack: recession, topInset: receded?.window?.safeAreaInsets.top ?? 0)
    }

    static func prefersLightStatusBar(movedBack recession: CGFloat, topInset: CGFloat) -> Bool {
        recession > 0.5 && topInset >= statusBarHeight
    }

    /// Takes back what a screen at its full size has no use for.
    private func finishReturning() {
        guard recession == 0, let screen = receded else { return }
        receded = nil
        screen.layer.cornerRadius = 0
        screen.layer.masksToBounds = false
        screen.window?.backgroundColor = windowColor
    }

    /// The system's own two strengths. A screen that moves back stands on black, so in dark mode, where it is black
    /// itself, its shade is the gray that a sheet has there.
    private static func shadeColor(overScreen: Bool) -> UIColor {
        UIColor {
            $0.userInterfaceStyle == .dark
                ? UIColor(white: overScreen ? 0.12 : 0, alpha: 0.48) : UIColor.black.withAlphaComponent(0.2)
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
    /// The least room a status bar takes above a page.
    private static let statusBarHeight: CGFloat = 20
    /// What the system leaves at each side of a sheet it moves back, and above the sheet that covers it.
    private static let recededInset: CGFloat = 16
    private static let recededPeek: CGFloat = 10
    private static let recededCornerRadius: CGFloat = 44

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
