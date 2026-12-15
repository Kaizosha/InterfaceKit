import UIKit

/// Who made the app, opened by pressing and holding the Kaizōsha mark: the
/// mark, a serif title, justified monospaced paragraphs, and, when the content
/// has them, a handwritten signature and a footer in spaced capitals. A
/// contact's name in the paragraphs opens a popover of ways to reach them.
///
/// Present it with `presentInterfaceSheet(root:)`.
public final class CreditsViewController: UIViewController, UIScrollViewDelegate {
    private let content: CreditsContent
    private var paragraphViews: [UITextView] = []
    private let paragraphStack = UIStackView()
    /// Clear buttons over each place a contact's name is written, for each contact.
    private var contactButtons: [[UIButton]] = []
    private var signatureView: CreditsSignatureView?
    private var footerLabel: UILabel?
    private let scrollView = UIScrollView()
    private var scrollHaptics: ScrollHaptics?
    private let mark = KaizoshaMarkView()
    private let handoff: KaizoshaMarkHandoff?

    /// - Parameter source: The mark that was pressed. It travels into this sheet and back out again.
    public init(content: CreditsContent, from source: KaizoshaMarkView? = nil) {
        self.content = content
        handoff = source.map(KaizoshaMarkHandoff.init)
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    public override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear
        view.accessibilityIdentifier = "credits.sheet"
        navigationItem.largeTitleDisplayMode = .never
        let close = UIBarButtonItem(systemItem: .close, primaryAction: UIAction { [weak self] _ in self?.dismissInterfaceSheet() })
        close.accessibilityIdentifier = "credits.close"
        navigationItem.leftBarButtonItem = close

        mark.material.castsShadow = false
        mark.isAccessibilityElement = true
        mark.accessibilityLabel = "Kaizōsha"
        mark.accessibilityTraits = .image
        mark.accessibilityIdentifier = "credits.logo"
        mark.setContentHuggingPriority(.required, for: .vertical)

        let title = UILabel.interface(
            content.title,
            font: InterfaceFont.scaled(.largeTitle, design: .serif),
            alignment: .center
        )
        title.accessibilityIdentifier = "credits.title"

        paragraphViews = content.paragraphs.indices.map { Self.paragraph(identifier: "credits.paragraph.\($0)") }
        let paragraphs = paragraphStack
        paragraphViews.forEach(paragraphs.addArrangedSubview)
        paragraphs.axis = .vertical
        paragraphs.spacing = 12

        let stack = UIStackView(arrangedSubviews: [mark, title, paragraphs])
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 20
        stack.translatesAutoresizingMaskIntoConstraints = false

        var constraints: [NSLayoutConstraint] = []
        if let signature = self.content.signature {
            // Signed at the end of the letter, on the trailing side of the paragraphs.
            let signatureView = CreditsSignatureView(signature: signature)
            signatureView.accessibilityIdentifier = "credits.signature"
            signatureView.translatesAutoresizingMaskIntoConstraints = false
            let row = UIView()
            row.addSubview(signatureView)
            if let last = paragraphViews.last { paragraphs.setCustomSpacing(2, after: last) }
            paragraphs.addArrangedSubview(row)
            constraints += [
                signatureView.topAnchor.constraint(equalTo: row.topAnchor),
                signatureView.bottomAnchor.constraint(equalTo: row.bottomAnchor),
                signatureView.trailingAnchor.constraint(equalTo: row.trailingAnchor),
                signatureView.leadingAnchor.constraint(greaterThanOrEqualTo: row.leadingAnchor),
            ]
            self.signatureView = signatureView
        }

        scrollView.alwaysBounceVertical = false
        scrollView.delegate = self
        scrollHaptics = ScrollHaptics(scrollView)
        scrollView.topEdgeEffect.style = .soft
        scrollView.bottomEdgeEffect.style = .soft
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)
        scrollView.addSubview(stack)

        let content = scrollView.contentLayoutGuide
        let frame = scrollView.frameLayoutGuide
        let inset = InterfaceLayout.contentInset
        let fill = paragraphs.widthAnchor.constraint(equalTo: stack.widthAnchor)
        fill.priority = .defaultHigh
        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.topAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            content.widthAnchor.constraint(equalTo: frame.widthAnchor),
            stack.topAnchor.constraint(equalTo: content.topAnchor, constant: 24),
            stack.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: inset),
            stack.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -inset),
            mark.widthAnchor.constraint(equalToConstant: KaizoshaMarkView.artworkSize.width),
            mark.heightAnchor.constraint(equalToConstant: KaizoshaMarkView.artworkSize.height),
            title.widthAnchor.constraint(lessThanOrEqualTo: stack.widthAnchor),
            paragraphs.widthAnchor.constraint(lessThanOrEqualToConstant: 520),
            paragraphs.widthAnchor.constraint(lessThanOrEqualTo: stack.widthAnchor),
            fill,
        ] + constraints)

        if let footer = self.content.footer {
            // The footer rests at the foot of the sheet, or after the last line when the text runs longer.
            let label = UILabel.interface(alignment: .center)
            label.accessibilityIdentifier = "credits.footer"
            label.accessibilityLabel = footer
            label.translatesAutoresizingMaskIntoConstraints = false
            scrollView.addSubview(label)
            let fillsSheet = content.heightAnchor.constraint(equalTo: scrollView.safeAreaLayoutGuide.heightAnchor)
            fillsSheet.priority = .defaultLow
            NSLayoutConstraint.activate([
                label.topAnchor.constraint(greaterThanOrEqualTo: stack.bottomAnchor, constant: 40),
                label.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -20),
                label.centerXAnchor.constraint(equalTo: stack.centerXAnchor),
                label.widthAnchor.constraint(lessThanOrEqualTo: stack.widthAnchor),
                content.heightAnchor.constraint(greaterThanOrEqualTo: scrollView.safeAreaLayoutGuide.heightAnchor),
                fillsSheet,
            ])
            footerLabel = label
        } else {
            stack.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -24).isActive = true
        }

        registerForTraitChanges([UITraitPreferredContentSizeCategory.self]) { (controller: CreditsViewController, _) in
            controller.applyText()
        }
        applyText()
    }

    public override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        layoutContactButtons()
    }

    public override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        if animated, (navigationController ?? self).isBeingPresented { handoff?.open(to: mark) }
    }

    public override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        revealSignatureIfSeen()
    }

    public func scrollViewDidScroll(_ scrollView: UIScrollView) {
        revealSignatureIfSeen()
    }

    /// The signature writes itself in once most of it is on screen.
    private func revealSignatureIfSeen() {
        guard let signatureView, !signatureView.hasRevealed, viewIfLoaded?.window != nil else { return }
        let frame = signatureView.convert(signatureView.bounds, to: scrollView)
        let visible = scrollView.bounds.inset(by: scrollView.adjustedContentInset)
        guard frame.height > 0, visible.intersection(frame).height >= frame.height * 0.6 else { return }
        signatureView.reveal(animated: !UIAccessibility.isReduceMotionEnabled)
    }

    public override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        let sheet = navigationController ?? self
        guard sheet.isBeingDismissed else { return }
        // Dragged away, the mark follows the finger home; closed, it flies there.
        if animated, let coordinator = transitionCoordinator, coordinator.isInteractive {
            handoff?.follow(sheet.view, through: coordinator)
        } else if animated {
            handoff?.close()
        } else {
            handoff?.restore()
        }
    }

    private func applyText() {
        for (view, source) in zip(paragraphViews, content.paragraphs) {
            view.attributedText = CreditsMarkup.attributedText(
                for: source,
                naming: content.contacts.map(\.name),
                compatibleWith: traitCollection
            )
            view.accessibilityLabel = CreditsMarkup.plainText(source)
        }
        signatureView?.applyFont(compatibleWith: traitCollection)
        if let footer = content.footer {
            footerLabel?.attributedText = CreditsFooter.attributedText(for: footer, compatibleWith: traitCollection)
        }
        view.setNeedsLayout()
    }

    // MARK: Contact

    /// Lays a clear button over each line a contact's name is written on, so a
    /// tap on the name opens the popover. Only the first of each is read by VoiceOver.
    private func layoutContactButtons() {
        for (index, contact) in content.contacts.enumerated() { layoutButtons(for: contact, at: index) }
    }

    private func layoutButtons(for contact: CreditsContent.Contact, at position: Int) {
        if contactButtons.count <= position { contactButtons.append([]) }
        var frames: [CGRect] = []
        for view in paragraphViews {
            for range in CreditsMarkup.ranges(of: contact.name, in: view.attributedText.string) {
                guard let start = view.position(from: view.beginningOfDocument, offset: range.location),
                      let end = view.position(from: start, offset: range.length),
                      let name = view.textRange(from: start, to: end) else { continue }
                frames += view.selectionRects(for: name).map(\.rect)
                    .filter { $0.width > 1 && $0.height > 1 }
                    .map { view.convert($0, to: paragraphStack).insetBy(dx: -4, dy: -6) }
            }
        }
        while contactButtons[position].count < frames.count {
            let button = contactButton(for: contact)
            button.accessibilityIdentifier = position == 0 ? "credits.contact" : "credits.contact.name.\(position)"
            button.isAccessibilityElement = contactButtons[position].isEmpty
            paragraphStack.addSubview(button)
            contactButtons[position].append(button)
        }
        for (index, button) in contactButtons[position].enumerated() {
            button.isHidden = index >= frames.count
            if index < frames.count { button.frame = frames[index] }
        }
    }

    private func contactButton(for contact: CreditsContent.Contact) -> UIButton {
        var configuration = UIButton.Configuration.plain()
        configuration.background.cornerRadius = 6
        let button = UIButton(configuration: configuration)
        button.configurationUpdateHandler = { button in
            button.configuration?.background.backgroundColor = button.isHighlighted ? .tertiarySystemFill : .clear
        }
        button.addAction(UIAction { [weak self, weak button] _ in
            guard let self, let button else { return }
            self.present(CreditsContactViewController(contact: contact, from: button), animated: true)
        }, for: .primaryActionTriggered)
        button.accessibilityLabel = contact.name
        return button
    }

    /// Justified monospace body copy. One read-only text view owns the paragraph style.
    private static func paragraph(identifier: String) -> UITextView {
        let view = UITextView()
        view.isEditable = false
        view.isSelectable = false
        view.isScrollEnabled = false
        view.backgroundColor = .clear
        view.textContainerInset = .zero
        view.textContainer.lineFragmentPadding = 0
        view.accessibilityIdentifier = identifier
        return view
    }
}

/// The small markup Credits paragraphs use: `**bold**` and `*italic*`.
enum CreditsMarkup {
    /// One stretch of text that shares the same traits.
    struct Run: Equatable {
        var text: String
        var isBold = false
        var isItalic = false
    }

    static func runs(in source: String) -> [Run] {
        var runs: [Run] = []
        var remainder = source[...]
        var isBold = false
        var isItalic = false
        func append(_ text: Substring) {
            if !text.isEmpty { runs.append(Run(text: String(text), isBold: isBold, isItalic: isItalic)) }
        }
        while let marker = remainder.firstIndex(of: "*") {
            append(remainder[..<marker])
            if remainder[marker...].hasPrefix("**") {
                isBold.toggle()
                remainder = remainder[remainder.index(marker, offsetBy: 2)...]
            } else {
                isItalic.toggle()
                remainder = remainder[remainder.index(after: marker)...]
            }
        }
        append(remainder)
        return runs
    }

    /// Where a name is written in a paragraph's text.
    static func ranges(of name: String, in text: String) -> [NSRange] {
        guard !name.isEmpty else { return [] }
        let text = text as NSString
        var ranges: [NSRange] = []
        var searched = NSRange(location: 0, length: text.length)
        while case let found = text.range(of: name, range: searched), found.location != NSNotFound {
            ranges.append(found)
            searched = NSRange(location: found.upperBound, length: text.length - found.upperBound)
        }
        return ranges
    }

    /// The paragraph without its markers, as VoiceOver should read it.
    static func plainText(_ source: String) -> String {
        runs(in: source).map(\.text).joined()
    }

    /// Justified, monospaced, secondary-colored body text with bold and italic carried into font traits.
    /// Where names are given, each place it is written is set in the primary
    /// color with a dotted underline, to show it can be tapped.
    @MainActor
    static func attributedText(
        for source: String,
        naming names: [String] = [],
        compatibleWith traits: UITraitCollection
    ) -> NSAttributedString {
        let baseSize = UIFont.preferredFont(forTextStyle: .body, compatibleWith: traits).pointSize
        let baseFont = UIFont.monospacedSystemFont(ofSize: baseSize, weight: .regular)
        let paragraphStyle = NSMutableParagraphStyle()
        paragraphStyle.alignment = .justified
        let result = NSMutableAttributedString()
        for run in runs(in: source) {
            var symbolic = UIFontDescriptor.SymbolicTraits.traitMonoSpace
            if run.isBold { symbolic.insert(.traitBold) }
            if run.isItalic { symbolic.insert(.traitItalic) }
            let font = baseFont.fontDescriptor.withSymbolicTraits(symbolic)
                .map { UIFont(descriptor: $0, size: baseFont.pointSize) } ?? baseFont
            result.append(NSAttributedString(string: run.text, attributes: [
                .font: font,
                .foregroundColor: UIColor.secondaryLabel,
                .paragraphStyle: paragraphStyle,
            ]))
        }
        for range in names.flatMap({ ranges(of: $0, in: result.string) }) {
            result.addAttributes([
                .foregroundColor: UIColor.label,
                .underlineStyle: NSUnderlineStyle.single.union(.patternDot).rawValue,
            ], range: range)
        }
        return result
    }
}
