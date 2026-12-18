import UIKit

/// One choice among several: a glass row with a title, and a checkmark while
/// it is the choice. Use it for more choices, or longer ones, than a
/// `GlassSegmentedRow` can hold; `SelectionPageViewController` lays out a page of them.
public final class GlassSelectionRow: UIButton {
    private let titleView = UILabel.interface()
    private let checkmark = UIImageView()

    /// Whether this row is the choice. VoiceOver reads it as selected.
    public var isChosen = false { didSet { refresh() } }

    public init(title: String, identifier: String, action: @escaping () -> Void) {
        super.init(frame: .zero)
        var configuration = UIButton.Configuration.glass()
        configuration.cornerStyle = .capsule
        self.configuration = configuration
        accessibilityIdentifier = identifier
        accessibilityLabel = title
        addAction(UIAction { _ in action() }, for: .primaryActionTriggered)

        titleView.text = title
        checkmark.image = UIImage(
            systemName: "checkmark",
            withConfiguration: UIImage.SymbolConfiguration(font: InterfaceFont.scaled(.body, weight: .semibold))
        )
        checkmark.tintColor = .label
        checkmark.contentMode = .center
        checkmark.setContentHuggingPriority(.required, for: .horizontal)
        checkmark.setContentCompressionResistancePriority(.required, for: .horizontal)

        let content = UIStackView(arrangedSubviews: [titleView, checkmark])
        RowLines.keep([titleView], toOneLineIn: content)
        content.spacing = 12
        content.alignment = .center
        content.isUserInteractionEnabled = false
        content.translatesAutoresizingMaskIntoConstraints = false
        addSubview(content)
        NSLayoutConstraint.activate([
            content.leadingAnchor.constraint(equalTo: leadingAnchor, constant: InterfaceLayout.rowContentHorizontalInset),
            content.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -InterfaceLayout.rowContentHorizontalInset),
            content.centerYAnchor.constraint(equalTo: centerYAnchor),
            content.topAnchor.constraint(greaterThanOrEqualTo: topAnchor, constant: InterfaceLayout.rowVerticalPadding),
            content.bottomAnchor.constraint(lessThanOrEqualTo: bottomAnchor, constant: -InterfaceLayout.rowVerticalPadding),
            heightAnchor.constraint(greaterThanOrEqualToConstant: InterfaceLayout.rowMinimumHeight),
        ])
        let snug = heightAnchor.constraint(equalToConstant: InterfaceLayout.rowMinimumHeight)
        snug.priority = .defaultLow
        snug.isActive = true
        refresh()
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    public override func layoutSubviews() {
        super.layoutSubviews()
        roundRowCorners()
    }

    private func refresh() {
        // Hidden with alpha, so the title keeps its width as the checkmark moves.
        checkmark.alpha = isChosen ? 1 : 0
        if isChosen { accessibilityTraits.insert(.selected) } else { accessibilityTraits.remove(.selected) }
    }
}

/// One choice on a `SelectionPageViewController`.
public struct SelectionOption<Value: Hashable> {
    public var value: Value
    public var title: String
    /// A sentence beneath the row that says what the choice does.
    public var detail: String?
    /// The last part of the row's identifier, after the page's own.
    public var identifier: String

    public init(value: Value, title: String, detail: String? = nil, identifier: String) {
        self.value = value
        self.title = title
        self.detail = detail
        self.identifier = identifier
    }
}

/// A page of choices, one of them chosen: each a glass row with a checkmark,
/// and a sentence beneath it. Push it from Preferences or from a page of your own.
public final class SelectionPageViewController<Value: Hashable>: SettingsPageViewController {
    private let sectionTitle: String
    private let footer: String?
    private let options: [SelectionOption<Value>]
    private let identifier: String
    private let selection: () -> Value
    private let onSelect: (Value) -> Void
    private var rows: [(Value, GlassSelectionRow)] = []

    /// - Parameters:
    ///   - title: The navigation title, and the title above the rows.
    ///   - identifier: The page's identifier, such as `preferences.languageFormat`.
    ///     Each row's is this, a period and the option's own.
    ///   - selection: Read each time the page shows, and after each choice.
    ///   - onSelect: Saves a choice.
    public init(
        title: String,
        footer: String? = nil,
        options: [SelectionOption<Value>],
        identifier: String,
        selection: @escaping () -> Value,
        onSelect: @escaping (Value) -> Void
    ) {
        sectionTitle = title
        self.footer = footer
        self.options = options
        self.identifier = identifier
        self.selection = selection
        self.onSelect = onSelect
        super.init(nibName: nil, bundle: nil)
        self.title = title
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    public override func viewDidLoad() {
        super.viewDidLoad()
        navigationItem.largeTitleDisplayMode = .never
        scrollView.accessibilityIdentifier = identifier
        var views: [UIView] = []
        for option in options {
            let row = GlassSelectionRow(title: option.title, identifier: "\(identifier).\(option.identifier)") { [weak self] in
                self?.choose(option.value)
            }
            rows.append((option.value, row))
            views.append(row)
            if let detail = option.detail { views.append(SupportingTextView(detail)) }
        }
        contentStack.addArrangedSubview(SettingsSectionView(title: sectionTitle, footer: footer, rows: views))
        refresh()
    }

    public override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        refresh()
    }

    private func choose(_ value: Value) {
        guard value != selection() else { return }
        onSelect(value)
        if InterfaceHaptics.isEnabled(.sheets) { UISelectionFeedbackGenerator(view: view).selectionChanged() }
        refresh()
    }

    private func refresh() {
        let chosen = selection()
        for (value, row) in rows { row.isChosen = value == chosen }
    }
}
