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
    /// What long-pressing the mark above the sheet opens. `nil` turns that off.
    public var credits: CreditsContent?

    public private(set) var content: StartContent
    /// Called after each layout pass, so the launch screen can place the mark beside the sheet.
    var onLayout: (() -> Void)?
    /// In a tall sheet beside the mark, the headline and actions sit in the
    /// middle of the sheet instead of at its top.
    var centersContent = false {
        didSet {
            guard centersContent != oldValue, isViewLoaded else { return }
            isScrolling = nil
            view.setNeedsLayout()
        }
    }
    /// The sheet height that shows everything without scrolling.
    var fittingHeight: CGFloat {
        guard isViewLoaded, let width = contentWidth else { return 0 }
        return neededHeight(forWidth: width)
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
    private var centeringGuide: UILayoutGuide?

    private var sectionSpacing: CGFloat { UIFontMetrics(forTextStyle: .title3).scaledValue(for: 45) }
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
    /// height beside the mark, and returns while another sheet is open above it.
    public override var prefersStatusBarHidden: Bool { !isCovered }
    public override var preferredStatusBarUpdateAnimation: UIStatusBarAnimation { .fade }
    var isCovered = false {
        didSet { if isCovered != oldValue { setNeedsStatusBarAppearanceUpdate() } }
    }

    /// Start keeps its full width: a bar of status items at the side would narrow the actions.
    @available(iOS 27.1, *)
    public override var preferredVerticalBarBehavior: UIVerticalBarBehavior { .disabled }

    public override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        arrange()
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

    func showCredits(from mark: KaizoshaMarkView) {
        guard let credits else { return }
        presentInterfaceSheet(root: CreditsViewController(content: credits, from: mark))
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
                windowSafeAreaTop: window.safeAreaInsets.top,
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
        topContent.spacing = sectionSpacing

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

    /// Pins the legal links to the bottom while everything fits, and scrolls the whole sheet when it does not.
    private var fittedWidth: CGFloat?
    private var contentWidth: CGFloat? {
        // An unfolded iPhone keeps its status items in a bar at the side, inside the safe area.
        let safeArea = view.safeAreaInsets
        let width = view.bounds.width - safeArea.left - safeArea.right - InterfaceLayout.contentInset * 2
        return width > 0 ? width : nil
    }

    private func neededHeight(forWidth width: CGFloat) -> CGFloat {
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
        return InterfaceLayout.contentInset * 2 + height(topContent) + sectionSpacing + height(footer)
    }

    private func arrange() {
        let inset = InterfaceLayout.contentInset
        guard let width = contentWidth else { return }
        let needed = neededHeight(forWidth: width)
        let scrolls = needed > view.bounds.height + 0.5
        guard scrolls != isScrolling else { return }
        isScrolling = scrolls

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
                scrollView.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
                scrollView.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor),
                content.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor),
                topContent.topAnchor.constraint(equalTo: content.topAnchor, constant: inset),
                topContent.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: inset),
                topContent.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -inset),
                footer.topAnchor.constraint(equalTo: topContent.bottomAnchor, constant: sectionSpacing),
                footer.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: inset),
                footer.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -inset),
                footer.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -inset),
            ]
        } else {
            view.addSubview(topContent)
            view.addSubview(footer)
            let top = topContent.topAnchor.constraint(equalTo: view.topAnchor, constant: inset)
            var vertical = [top]
            if centersContent {
                // Centered in the room above the legal links, and never closer to an edge than the inset.
                top.priority = .defaultLow
                // Without this the legal links' stack stretches up to meet the headline.
                let footerHeight = footer.heightAnchor.constraint(equalToConstant: 0)
                footerHeight.priority = .defaultLow
                let room = UILayoutGuide()
                view.addLayoutGuide(room)
                centeringGuide.map(view.removeLayoutGuide)
                centeringGuide = room
                vertical += [
                    room.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
                    room.bottomAnchor.constraint(equalTo: footer.topAnchor),
                    footer.topAnchor.constraint(greaterThanOrEqualTo: topContent.bottomAnchor, constant: sectionSpacing),
                    footerHeight,
                    topContent.centerYAnchor.constraint(equalTo: room.centerYAnchor),
                    topContent.topAnchor.constraint(greaterThanOrEqualTo: view.topAnchor, constant: inset),
                ]
            }
            layoutConstraints = vertical + [
                topContent.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: inset),
                topContent.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -inset),
                footer.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: inset),
                footer.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -inset),
                footer.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -inset),
            ]
        }
        NSLayoutConstraint.activate(layoutConstraints)
    }
}
