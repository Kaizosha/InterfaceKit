import UIKit

/// The half-height Start sheet: a serif headline, two actions, and the legal links.
///
/// `LaunchViewController` presents this for you beneath the Kaizōsha mark. Set
/// the two action handlers there, or here if you present the sheet yourself.
public final class StartViewController: SheetViewController {
    /// Called when the wide action is tapped.
    public var onPrimaryAction: ((StartViewController) -> Void)?
    /// Called when the square action is tapped.
    public var onSecondaryAction: ((StartViewController) -> Void)?

    public private(set) var content: StartContent
    /// Called after each layout pass, so the launch screen can place the mark beside the sheet.
    var onLayout: (() -> Void)?
    /// The sheet height that shows everything without scrolling.
    var fittingHeight: CGFloat {
        guard isViewLoaded, let width = contentWidth else { return 0 }
        return InterfaceLayout.contentInset * 2 + contentHeight(forWidth: width) + sectionSpacing * 2
    }
    private let motionState: StartSheetMotionState
    private let motionSampler = SheetMotionSamplingView()

    private let topContent = UIStackView()
    private let header = UIView()
    private let actions = UIStackView()
    private lazy var primaryButton = SegmentActionControl(identifier: "start.primary") { [weak self] in
        guard let self else { return }
        self.onPrimaryAction?(self)
    }
    private lazy var secondaryButton = SegmentActionControl(identifier: "start.secondary") { [weak self] in
        guard let self else { return }
        self.onSecondaryAction?(self)
    }
    private let footer = UIStackView()
    private let policyLinks = UIStackView()
    private let scrollView = UIScrollView()
    private var layoutConstraints: [NSLayoutConstraint] = []
    private var actionHeightConstraints: [NSLayoutConstraint] = []
    private var isScrolling: Bool?

    /// The room between the headline, the actions and the legal links. A short
    /// window, such as an iPhone's in landscape, closes it before anything scrolls.
    private var sectionSpacing: CGFloat { UIFontMetrics(forTextStyle: .title3).scaledValue(for: 45) }
    private static let tightestSpacing: CGFloat = 10
    private static let tightestInset: CGFloat = 16
    private var actionHeight: CGFloat { UIFontMetrics(forTextStyle: .body).scaledValue(for: 54) }
    private var stacksActions: Bool { traitCollection.preferredContentSizeCategory.isAccessibilityCategory }

    /// A Start sheet that stands alone, with no mark above it to move.
    public convenience init(content: StartContent) {
        self.init(content: content, motionState: StartSheetMotionState())
    }

    init(content: StartContent, motionState: StartSheetMotionState) {
        self.content = content
        self.motionState = motionState
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    public override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear
        view.accessibilityIdentifier = "start.content"
        modalPresentationCapturesStatusBarAppearance = true
        installMotionSampler()
        buildHeader()
        buildActions()
        buildFooter()

        topContent.axis = .vertical
        topContent.addArrangedSubview(header)
        topContent.addArrangedSubview(actions)
        scrollView.alwaysBounceVertical = false
        scrollView.topEdgeEffect.style = .soft
        scrollView.bottomEdgeEffect.style = .soft
        scrollView.accessibilityIdentifier = "start.full-overflow"
        for subview in [topContent, footer, scrollView] { subview.translatesAutoresizingMaskIntoConstraints = false }

        registerForTraitChanges([UITraitPreferredContentSizeCategory.self]) { (controller: StartViewController, _) in
            controller.applyTextSize()
        }
        applyTextSize()
    }

    /// The status bar stays hidden on Start, also when the sheet stands full
    /// height beside the mark, and returns while another sheet is open above it
    /// unless the app keeps it hidden throughout.
    public override var prefersStatusBarHidden: Bool { keepsStatusBarHidden || !isCovered }
    public override var preferredStatusBarUpdateAnimation: UIStatusBarAnimation { .fade }
    var isCovered = false {
        didSet {
            guard isCovered != oldValue else { return }
            setNeedsStatusBarAppearanceUpdate()
            if !isCovered { viewIfLoaded?.setNeedsLayout() }
            pauseMotionSamplingWhileCovered()
        }
    }

    /// Start cannot move while another sheet rests above it, so nothing is
    /// sampled then: a display link left running would redraw the mark on
    /// every frame for as long as the app is open.
    private func pauseMotionSamplingWhileCovered() {
        guard isCovered else { motionSampler.isSamplingEnabled = true; return }
        // The sheet above pushes Start back as it rises; sample until that settles.
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.coverSettlingTime) { [weak self] in
            guard let self, self.isCovered else { return }
            self.motionSampler.isSamplingEnabled = false
        }
    }

    private static let coverSettlingTime: TimeInterval = 0.8
    var keepsStatusBarHidden = false {
        didSet { if keepsStatusBarHidden != oldValue { setNeedsStatusBarAppearanceUpdate() } }
    }

    public override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        arrange()
        primaryButton.keepAligned()
        secondaryButton.keepAligned()
        if let width = contentWidth, width != fittedWidth {
            // The words wrap differently at a new width, so the resting height may change.
            fittedWidth = width
            sheetPresentationController?.invalidateDetents()
        }
        onLayout?()
    }

    public override func accessibilityPerformEscape() -> Bool {
        dismiss(animated: true)
        return true
    }

    /// Changes the wide action, for example once the thing it sets up is done.
    public func setPrimaryAction(_ action: StartContent.Action) {
        content.primaryAction = action
        applyActions()
    }

    /// Changes the square action.
    public func setSecondaryAction(_ action: StartContent.Action) {
        content.secondaryAction = action
        applyActions()
    }

    /// Closes whatever is open above Start, then runs `work`. Use it for Home
    /// Screen quick actions and links, which can arrive while a sheet is open.
    public func returnToStart(then work: @escaping () -> Void) {
        if presentedViewController != nil { dismiss(animated: false, completion: work) } else { work() }
    }

    // MARK: Motion

    private func installMotionSampler() {
        motionSampler.frame = view.bounds
        motionSampler.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.insertSubview(motionSampler, at: 0)
        motionSampler.onSample = { [weak self] sheetFrame, restingSheetFrame, windowBounds, timestamp in
            guard let self, let window = self.motionSampler.window else { return }
            self.motionState.record(
                sheetFrame: sheetFrame,
                restingSheetFrame: restingSheetFrame,
                windowBounds: windowBounds,
                windowSafeArea: window.safeAreaInsets,
                isPhone: window.traitCollection.userInterfaceIdiom == .phone,
                timestamp: timestamp
            )
        }
        motionSampler.onSamplingEnded = { [weak self] in
            self?.motionState.samplingDidEnd(reduceMotion: UIAccessibility.isReduceMotionEnabled)
        }
        motionSampler.onWindowChanged = { [weak self] window in
            if window == nil { self?.motionSampler.notifySamplingEnded() }
        }
    }

    // MARK: Content

    private func buildHeader() {
        let lines = content.headline
        let subtitle = content.subtitle
        let stack = UIStackView()
        stack.axis = .vertical
        stack.alignment = .leading
        for line in lines {
            stack.addArrangedSubview(UILabel.interface(line, font: InterfaceFont.scaled(.largeTitle, weight: .bold, design: .serif)))
        }
        if let last = stack.arrangedSubviews.last { stack.setCustomSpacing(8, after: last) }
        stack.addArrangedSubview(UILabel.interface(
            subtitle,
            font: InterfaceFont.scaled(.subheadline, weight: .medium, design: .monospaced),
            color: .secondaryLabel
        ))
        stack.translatesAutoresizingMaskIntoConstraints = false
        header.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: header.topAnchor),
            stack.bottomAnchor.constraint(equalTo: header.bottomAnchor),
            stack.leadingAnchor.constraint(equalTo: header.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: header.trailingAnchor),
        ])
        header.isAccessibilityElement = true
        header.accessibilityLabel = (lines + [subtitle]).joined(separator: ", ")
        header.accessibilityTraits = .staticText
        header.accessibilityIdentifier = "start.header"
    }

    private func buildActions() {
        actions.accessibilityIdentifier = "start.actions"
        actions.addArrangedSubview(primaryButton)
        actions.addArrangedSubview(secondaryButton)
    }

    private func buildFooter() {
        let caption = InterfaceFont.scaled(.caption1)
        let byline = UILabel.interface(content.byline, font: caption, color: .secondaryLabel)
        byline.numberOfLines = 1
        byline.setContentCompressionResistancePriority(.required, for: .horizontal)
        let credit = UIStackView(arrangedSubviews: [
            byline,
            link(content.studio, identifier: "start.studio"),
        ])
        credit.spacing = 4
        credit.alignment = .firstBaseline

        policyLinks.addArrangedSubview(link(content.terms, identifier: "start.terms"))
        policyLinks.addArrangedSubview(UILabel.interface(content.conjunction, font: caption, color: .secondaryLabel))
        policyLinks.addArrangedSubview(link(content.privacy, identifier: "start.privacy"))
        policyLinks.alignment = .center

        footer.axis = .vertical
        footer.alignment = .center
        footer.spacing = 8
        footer.accessibilityIdentifier = "start.legal"
        footer.addArrangedSubview(credit)
        footer.addArrangedSubview(UILabel.interface(
            content.agreement, font: caption, color: .secondaryLabel, alignment: .center
        ))
        footer.addArrangedSubview(policyLinks)
    }

    private func link(_ link: StartContent.Link, identifier: String) -> LinkControl {
        LinkControl(title: link.title, identifier: identifier) { [weak self] in self?.presentWebPage(link.url) }
    }

    /// The wide action always shows its title. The square one shows its title
    /// only when the two are stacked for very large text.
    private func applyActions() {
        primaryButton.accessibilityLabel = content.primaryAction.title
        secondaryButton.accessibilityLabel = content.secondaryAction.title
        primaryButton.accessibilityValue = content.primaryAction.value
        secondaryButton.accessibilityValue = content.secondaryAction.value
        guard isViewLoaded else { return }
        primaryButton.setContent(symbol: content.primaryAction.symbol, title: content.primaryAction.title)
        secondaryButton.setContent(
            symbol: content.secondaryAction.symbol,
            title: stacksActions ? content.secondaryAction.title : nil
        )
    }

    private func applyTextSize() {
        let stacked = stacksActions
        applyActions()

        actions.axis = stacked ? .vertical : .horizontal
        actions.spacing = stacked ? 12 : 16
        actions.alignment = .fill

        NSLayoutConstraint.deactivate(actionHeightConstraints)
        actionHeightConstraints = [
            primaryButton.heightAnchor.constraint(equalToConstant: actionHeight),
            secondaryButton.heightAnchor.constraint(equalToConstant: actionHeight),
        ]
        if !stacked {
            actionHeightConstraints.append(secondaryButton.widthAnchor.constraint(equalToConstant: actionHeight))
        }
        NSLayoutConstraint.activate(actionHeightConstraints)
        isScrolling = nil
        view.setNeedsLayout()
    }

    // MARK: Layout

    private var fittedWidth: CGFloat?
    private var contentWidth: CGFloat? {
        let sides = sideInsets
        let width = view.bounds.width - sides.left - sides.right - InterfaceLayout.contentInset * 2
        return width > 0 ? width : nil
    }

    /// The safe area at the sides, less a bar of status items at the side.
    ///
    /// An iPhone Duo stands its status items and camera in a bar along one
    /// side. Start shows no status items and no bar buttons, so its words
    /// may use that room; `contentInsets` keeps them clear of the camera itself.
    private var sideInsets: UIEdgeInsets {
        let safeArea = view.safeAreaInsets
        var sides = UIEdgeInsets(top: 0, left: safeArea.left, bottom: 0, right: safeArea.right)
        guard #available(iOS 27.1, *) else { return sides }
        let leftToRight = view.effectiveUserInterfaceLayoutDirection == .leftToRight
        switch traitCollection.verticalBarEdge {
        case .leading: if leftToRight { sides.left = 0 } else { sides.right = 0 }
        case .trailing: if leftToRight { sides.right = 0 } else { sides.left = 0 }
        default: break
        }
        return sides
    }

    /// Everything on Start at this width, with no room left between its three parts.
    private func contentHeight(forWidth width: CGFloat) -> CGFloat {
        policyLinks.axis = .horizontal
        policyLinks.spacing = 4
        if policyLinks.systemLayoutSizeFitting(UIView.layoutFittingCompressedSize).width > width {
            policyLinks.axis = .vertical
            policyLinks.spacing = 8
        }
        let fitting = CGSize(width: width, height: UIView.layoutFittingCompressedSize.height)
        func height(_ view: UIView) -> CGFloat {
            view.systemLayoutSizeFitting(
                fitting, withHorizontalFittingPriority: .required, verticalFittingPriority: .fittingSizeLevel
            ).height
        }
        return height(header) + height(actions) + height(footer)
    }

    private var laidOutInsets: UIEdgeInsets?

    /// The usual inset above and below, or more where a camera would cover the
    /// words: a folded iPhone held in landscape has its camera in a corner of
    /// the sheet. The sides are `sideInsets`.
    private func contentInsets(of inset: CGFloat, contentWidth: CGFloat) -> UIEdgeInsets {
        let sides = sideInsets
        var edges = UIEdgeInsets(top: inset, left: sides.left, bottom: inset, right: sides.right)
        guard #available(iOS 27.1, *) else { return edges }
        let links = footer.systemLayoutSizeFitting(UIView.layoutFittingCompressedSize).width
        let room = view.bounds.inset(by: UIEdgeInsets(top: 0, left: sides.left, bottom: 0, right: sides.right))
        let words = room.insetBy(dx: (room.width - contentWidth) / 2, dy: 0)
        let legal = room.insetBy(dx: (room.width - min(links, contentWidth)) / 2, dy: 0)
        for camera in view.reservedRegions(kind: .occlusion).map(\.frame) {
            if camera.midY < view.bounds.midY {
                if camera.intersects(words) { edges.top = max(edges.top, camera.maxY) }
            } else if camera.intersects(legal) {
                edges.bottom = max(edges.bottom, view.bounds.maxY - camera.minY)
            }
        }
        return edges
    }

    /// The headline and actions stand at the top and the legal links at the
    /// bottom. In a short window the room between them closes first. The whole sheet scrolls only when they cannot fit at all.
    private func arrange() {
        // Under another sheet Start keeps its place: the status bar that returns
        // there would only push the words about while they are hidden.
        guard !isCovered else { return }
        let inset = InterfaceLayout.contentInset
        guard let width = contentWidth else { return }
        let content = contentHeight(forWidth: width)
        func spacing(_ edges: UIEdgeInsets) -> CGFloat {
            (view.bounds.height - edges.top - edges.bottom - content) / 2
        }
        var edges = contentInsets(of: inset, contentWidth: width)
        var available = spacing(edges)
        if available < Self.tightestSpacing {
            edges = contentInsets(of: Self.tightestInset, contentWidth: width)
            available = spacing(edges)
        }
        let scrolls = available < Self.tightestSpacing - 0.5
        topContent.spacing = scrolls ? sectionSpacing : min(sectionSpacing, available)
        guard scrolls != isScrolling || edges != laidOutInsets else { return }
        isScrolling = scrolls
        laidOutInsets = edges

        NSLayoutConstraint.deactivate(layoutConstraints)
        topContent.removeFromSuperview()
        footer.removeFromSuperview()
        scrollView.removeFromSuperview()
        if scrolls {
            view.addSubview(scrollView)
            scrollView.addSubview(topContent)
            scrollView.addSubview(footer)
            let content = scrollView.contentLayoutGuide
            layoutConstraints = [
                scrollView.topAnchor.constraint(equalTo: view.topAnchor),
                scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
                scrollView.leftAnchor.constraint(equalTo: view.leftAnchor, constant: edges.left),
                scrollView.rightAnchor.constraint(equalTo: view.rightAnchor, constant: -edges.right),
                content.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor),
                topContent.topAnchor.constraint(equalTo: content.topAnchor, constant: edges.top),
                topContent.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: inset),
                topContent.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -inset),
                footer.topAnchor.constraint(equalTo: topContent.bottomAnchor, constant: sectionSpacing),
                footer.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: inset),
                footer.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -inset),
                footer.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -edges.bottom),
            ]
        } else {
            view.addSubview(topContent)
            view.addSubview(footer)
            // Without this the legal links' stack stretches up to meet the actions.
            let footerHeight = footer.heightAnchor.constraint(equalToConstant: 0)
            footerHeight.priority = .defaultLow
            layoutConstraints = [
                topContent.topAnchor.constraint(equalTo: view.topAnchor, constant: edges.top),
                footerHeight,
                topContent.leftAnchor.constraint(equalTo: view.leftAnchor, constant: edges.left + inset),
                topContent.rightAnchor.constraint(equalTo: view.rightAnchor, constant: -edges.right - inset),
                footer.leftAnchor.constraint(equalTo: view.leftAnchor, constant: edges.left + inset),
                footer.rightAnchor.constraint(equalTo: view.rightAnchor, constant: -edges.right - inset),
                footer.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -edges.bottom),
            ]
        }
        NSLayoutConstraint.activate(layoutConstraints)
    }
}
