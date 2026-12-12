import UIKit

/// Who made the app, opened by pressing and holding the Kaizōsha mark: the
/// mark, a serif title, and justified monospaced paragraphs.
///
/// Present it with `presentInterfaceSheet(root:)`.
public final class CreditsViewController: UIViewController {
    private let content: CreditsContent
    private var paragraphViews: [UITextView] = []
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
        let paragraphs = UIStackView(arrangedSubviews: paragraphViews)
        paragraphs.axis = .vertical
        paragraphs.spacing = 12

        let stack = UIStackView(arrangedSubviews: [mark, title, paragraphs])
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 20
        stack.translatesAutoresizingMaskIntoConstraints = false

        let scrollView = UIScrollView()
        scrollView.alwaysBounceVertical = false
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
            stack.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -24),
            stack.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: inset),
            stack.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -inset),
            mark.widthAnchor.constraint(equalToConstant: KaizoshaMarkView.artworkSize.width),
            mark.heightAnchor.constraint(equalToConstant: KaizoshaMarkView.artworkSize.height),
            title.widthAnchor.constraint(lessThanOrEqualTo: stack.widthAnchor),
            paragraphs.widthAnchor.constraint(lessThanOrEqualToConstant: 520),
            paragraphs.widthAnchor.constraint(lessThanOrEqualTo: stack.widthAnchor),
            fill,
        ])

        registerForTraitChanges([UITraitPreferredContentSizeCategory.self]) { (controller: CreditsViewController, _) in
            controller.applyText()
        }
        applyText()
    }

    public override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        if animated, (navigationController ?? self).isBeingPresented { handoff?.open(to: mark) }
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
            view.attributedText = CreditsMarkup.attributedText(for: source, compatibleWith: traitCollection)
            view.accessibilityLabel = CreditsMarkup.plainText(source)
        }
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

    /// The paragraph without its markers, as VoiceOver should read it.
    static func plainText(_ source: String) -> String {
        runs(in: source).map(\.text).joined()
    }

    /// Justified, monospaced, secondary-colored body text with bold and italic carried into font traits.
    @MainActor
    static func attributedText(for source: String, compatibleWith traits: UITraitCollection) -> NSAttributedString {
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
        return result
    }
}
