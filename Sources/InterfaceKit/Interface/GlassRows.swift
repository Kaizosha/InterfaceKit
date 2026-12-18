import UIKit

/// A glass surface that holds content but does not react to touches itself. Its ends are round while it is a line tall,
/// and its corners stay clear of its words when it is taller.
public final class GlassPanel: UIVisualEffectView {
    public init(corners: UICornerConfiguration = .capsule(maximumRadius: InterfaceLayout.rowMaximumCornerRadius)) {
        super.init(effect: UIGlassEffect())
        cornerConfiguration = corners
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }
}

/// Supporting copy placed below a row or group, outside its glass surface,
/// using the same alignment as the row's text.
public final class SupportingTextView: UIView {
    public let label = UILabel.interface(font: InterfaceFont.scaled(.footnote), color: .secondaryLabel)

    public init(_ text: String) {
        super.init(frame: .zero)
        label.text = text
        label.translatesAutoresizingMaskIntoConstraints = false
        addSubview(label)
        NSLayoutConstraint.activate([
            label.topAnchor.constraint(equalTo: topAnchor, constant: InterfaceLayout.supportingTextTopPadding),
            label.bottomAnchor.constraint(equalTo: bottomAnchor),
            label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: InterfaceLayout.rowContentHorizontalInset),
            label.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -InterfaceLayout.rowContentHorizontalInset),
        ])
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }
}

/// A titled group of rows with optional supporting copy beneath it.
public final class SettingsSectionView: UIStackView {
    public let rows = UIStackView()

    public init(title: String, footer: String? = nil, rows content: [UIView] = []) {
        super.init(frame: .zero)
        axis = .vertical
        spacing = InterfaceLayout.rowSpacing
        isLayoutMarginsRelativeArrangement = true
        directionalLayoutMargins = NSDirectionalEdgeInsets(
            top: 0,
            leading: InterfaceLayout.groupedContentInset,
            bottom: footer == nil ? 0 : InterfaceLayout.supportingTextBottomPadding,
            trailing: InterfaceLayout.groupedContentInset
        )

        let header = UILabel.interface(title, font: InterfaceFont.scaled(.headline, weight: .semibold), color: .secondaryLabel)
        header.accessibilityTraits = .header
        let headerInset = UIStackView(arrangedSubviews: [header])
        headerInset.isLayoutMarginsRelativeArrangement = true
        headerInset.directionalLayoutMargins = NSDirectionalEdgeInsets(
            top: 0, leading: InterfaceLayout.rowContentHorizontalInset,
            bottom: 0, trailing: InterfaceLayout.rowContentHorizontalInset
        )
        addArrangedSubview(headerInset)

        rows.axis = .vertical
        rows.spacing = InterfaceLayout.rowSpacing
        content.forEach(rows.addArrangedSubview)
        addArrangedSubview(rows)

        if let footer { addArrangedSubview(SupportingTextView(footer)) }
    }

    @available(*, unavailable)
    public required init(coder: NSCoder) { fatalError("init(coder:) is not supported") }
}

/// What a full-width row does when tapped, shown as a quiet trailing symbol.
public enum RowDestination: Sendable {
    case pushedPage
    case sheet
    case webPage
    case appStore
    case externalApplication
    case menu
    case disclosure

    public var systemImage: String {
        switch self {
        case .pushedPage: "chevron.forward"
        case .sheet: "rectangle.portrait.bottomhalf.inset.filled"
        case .webPage: "safari"
        case .appStore: "storefront"
        case .externalApplication: "arrow.up.right"
        case .menu: "chevron.up.chevron.down"
        case .disclosure: "chevron.down"
        }
    }
}

/// How a row's title and value share its width. The title keeps the width its words need, up to most of the row, so a
/// long value never pushes it aside. The value takes what is left. Both stay on one line, as `RowLines` keeps them. At
/// the accessibility text sizes there is no room for two side by side, so the value stands beneath the title.
@MainActor
enum RowProportions {
    static let longestTitle: CGFloat = 0.66

    /// The title and the value together, to stand at the start of a row.
    static func words(title: UILabel, value: UILabel) -> UIStackView {
        let words = UIStackView(arrangedSubviews: [title, value])
        title.setContentCompressionResistancePriority(.defaultHigh + 1, for: .horizontal)
        value.setContentCompressionResistancePriority(.defaultHigh, for: .horizontal)
        RowLines.keep([title, value], toOneLineIn: words)
        let limit = title.widthAnchor.constraint(lessThanOrEqualTo: words.widthAnchor, multiplier: longestTitle)
        // Gives way when there is no value, and the title has the row to itself.
        limit.priority = .defaultHigh + 2

        func apply(_ traits: UITraitCollection) {
            let stacks = traits.preferredContentSizeCategory.isAccessibilityCategory
            limit.isActive = !stacks
            words.axis = stacks ? .vertical : .horizontal
            words.alignment = stacks ? .fill : .center
            words.spacing = stacks ? 2 : 12
            value.textAlignment = stacks ? .natural : .right
            // Beneath the title it must not hold the row to the width of its own words.
            value.setContentHuggingPriority(stacks ? .defaultLow : .required, for: .horizontal)
        }
        apply(words.traitCollection)
        words.registerForTraitChanges([UITraitPreferredContentSizeCategory.self]) { (view: UIView, _) in
            apply(view.traitCollection)
        }
        return words
    }
}

/// A row's words stay on one line, as in Settings, and end in an ellipsis when the row is too narrow for them. At the
/// accessibility text sizes they wrap instead, so nothing is cut short of a reader who needs the larger text: each word
/// may have a line to itself, and one too long for the row is set smaller rather than broken in two.
@MainActor
enum RowLines {
    static let smallestScale: CGFloat = 0.5

    static func keep(_ labels: [UILabel], toOneLineIn view: UIView) {
        update(labels, for: view.traitCollection)
        view.registerForTraitChanges([UITraitPreferredContentSizeCategory.self]) { (view: UIView, _) in
            update(labels, for: view.traitCollection)
        }
    }

    /// Call it again when the words change.
    static func update(_ labels: [UILabel], for traits: UITraitCollection) {
        let wraps = traits.preferredContentSizeCategory.isAccessibilityCategory
        for label in labels {
            label.numberOfLines = wraps ? max(1, wordCount(in: label.text ?? "")) : 1
            label.adjustsFontSizeToFitWidth = wraps
            label.minimumScaleFactor = wraps ? smallestScale : 0
            label.lineBreakMode = .byTruncatingTail
        }
    }

    private static func wordCount(in text: String) -> Int {
        var count = 0
        text.enumerateSubstrings(in: text.startIndex..., options: [.byWords, .substringNotRequired]) { _, _, _, _ in count += 1 }
        return count
    }
}

extension UIButton {
    /// Gives a glass row the corners `GlassPanel` has. Call it from `layoutSubviews`: a glass button draws its own
    /// shape, which can't be told how round it may get.
    func roundRowCorners() {
        guard var configuration else { return }
        let style: UIButton.Configuration.CornerStyle =
            bounds.height > InterfaceLayout.rowMaximumCornerRadius * 2 ? .fixed : .capsule
        guard configuration.cornerStyle != style else { return }
        configuration.cornerStyle = style
        configuration.background.cornerRadius = InterfaceLayout.rowMaximumCornerRadius
        self.configuration = configuration
    }
}

/// One independently actionable glass row: a title, an optional value, and a
/// symbol for where the row leads.
public final class GlassRowButton: UIButton {
    /// Owns the menu and says when it has closed.
    private final class MenuAnchorButton: UIButton {
        var onMenuClosed: (() -> Void)?

        override func contextMenuInteraction(
            _ interaction: UIContextMenuInteraction,
            willEndFor configuration: UIContextMenuConfiguration,
            animator: (any UIContextMenuInteractionAnimating)?
        ) {
            super.contextMenuInteraction(interaction, willEndFor: configuration, animator: animator)
            // The choice is made as the menu closes, so read it once that is done.
            if let animator { animator.addCompletion { [weak self] in self?.onMenuClosed?() } } else { onMenuClosed?() }
        }
    }

    public let accessoryView = UIImageView()
    private let titleView = UILabel.interface()
    private let valueView = UILabel.interface(color: .secondaryLabel, alignment: .right)

    public var rowTitle: String { didSet { refresh() } }
    public var rowValue: String? { didSet { refresh() } }
    /// The choices a `.menu` row opens.
    public var rowMenu: UIMenu? {
        get { menuAnchor.menu }
        set { menuAnchor.menu = newValue }
    }
    /// Called as a `.menu` row's menu closes, with or without a new choice.
    public var onMenuClosed: (() -> Void)? {
        get { menuAnchor.onMenuClosed }
        set { menuAnchor.onMenuClosed = newValue }
    }
    private let menuAnchor = MenuAnchorButton(type: .system)
    private let opensMenu: Bool

    public init(
        title: String,
        value: String? = nil,
        destination: RowDestination,
        identifier: String,
        action: (() -> Void)? = nil
    ) {
        rowTitle = title
        rowValue = value
        opensMenu = destination == .menu
        super.init(frame: .zero)
        if opensMenu {
            // A button that owns a menu turns itself into that menu. The row
            // stays a plain button on a still glass surface, and the menu
            // belongs to a point-sized anchor beside the row's symbol, so it
            // simply opens there.
            configuration = .plain()
            let surface = GlassPanel()
            surface.isUserInteractionEnabled = false
            surface.translatesAutoresizingMaskIntoConstraints = false
            addSubview(surface)
            menuAnchor.configuration = .plain()
            menuAnchor.showsMenuAsPrimaryAction = true
            menuAnchor.isAccessibilityElement = false
            menuAnchor.translatesAutoresizingMaskIntoConstraints = false
            addSubview(menuAnchor)
            NSLayoutConstraint.activate([
                surface.topAnchor.constraint(equalTo: topAnchor),
                surface.bottomAnchor.constraint(equalTo: bottomAnchor),
                surface.leadingAnchor.constraint(equalTo: leadingAnchor),
                surface.trailingAnchor.constraint(equalTo: trailingAnchor),
                menuAnchor.widthAnchor.constraint(equalToConstant: 1),
                menuAnchor.heightAnchor.constraint(equalToConstant: 1),
                menuAnchor.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -(InterfaceLayout.rowContentHorizontalInset + 6)),
                menuAnchor.centerYAnchor.constraint(equalTo: centerYAnchor),
            ])
            addAction(UIAction { [weak self] _ in self?.menuAnchor.performPrimaryAction() }, for: .primaryActionTriggered)
        } else {
            var configuration = UIButton.Configuration.glass()
            configuration.cornerStyle = .capsule
            self.configuration = configuration
        }
        accessibilityIdentifier = identifier
        if let action {
            addAction(UIAction { _ in action() }, for: .primaryActionTriggered)
        }

        let secondaryValue = destination != .menu
        valueView.font = InterfaceFont.scaled(secondaryValue ? .subheadline : .body)
        valueView.setContentHuggingPriority(.required, for: .horizontal)

        let symbol = UIImage.SymbolConfiguration(
            font: InterfaceFont.scaled(destination == .menu ? .caption1 : .footnote, weight: .semibold)
        )
        accessoryView.image = UIImage(systemName: destination.systemImage, withConfiguration: symbol)
        accessoryView.tintColor = destination == .menu || destination == .disclosure ? .secondaryLabel : .tertiaryLabel
        accessoryView.contentMode = .center
        accessoryView.setContentHuggingPriority(.required, for: .horizontal)
        accessoryView.setContentCompressionResistancePriority(.required, for: .horizontal)

        let content = UIStackView(arrangedSubviews: [RowProportions.words(title: titleView, value: valueView), accessoryView])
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
        // A menu's row stands on a panel of its own, which rounds itself.
        if !opensMenu { roundRowCorners() }
    }

    private func refresh() {
        titleView.text = rowTitle
        valueView.text = rowValue
        valueView.isHidden = rowValue == nil
        RowLines.update([titleView, valueView], for: traitCollection)
        accessibilityLabel = [rowTitle, rowValue].compactMap { $0 }.joined(separator: ", ")
    }
}

/// A glass row that reveals an answer beneath it, used by Help and What's New.
public final class DisclosureRowView: UIStackView {
    private let button: GlassRowButton
    private let detail = UITextView()
    private let detailContainer = UIView()
    public var onToggle: ((Bool) -> Void)?

    public private(set) var isExpanded: Bool

    public init(
        title: String,
        detail text: String,
        detailFont: UIFont = InterfaceFont.scaled(.body),
        isExpanded: Bool,
        identifier: String,
        detailIdentifier: String
    ) {
        self.isExpanded = isExpanded
        button = GlassRowButton(title: title, destination: .disclosure, identifier: identifier)
        super.init(frame: .zero)
        // A read-only text view, so an answer can be selected and copied.
        detail.text = text
        detail.font = detailFont
        detail.textColor = .secondaryLabel
        detail.adjustsFontForContentSizeCategory = true
        detail.isEditable = false
        detail.isScrollEnabled = false
        detail.backgroundColor = .clear
        detail.textContainerInset = .zero
        detail.textContainer.lineFragmentPadding = 0
        axis = .vertical
        spacing = InterfaceLayout.supportingTextSpacing

        detail.accessibilityIdentifier = detailIdentifier
        detail.translatesAutoresizingMaskIntoConstraints = false
        detailContainer.addSubview(detail)
        NSLayoutConstraint.activate([
            detail.topAnchor.constraint(equalTo: detailContainer.topAnchor, constant: InterfaceLayout.supportingTextTopPadding),
            detail.bottomAnchor.constraint(equalTo: detailContainer.bottomAnchor, constant: -InterfaceLayout.supportingTextBottomPadding),
            detail.leadingAnchor.constraint(equalTo: detailContainer.leadingAnchor, constant: InterfaceLayout.rowContentHorizontalInset),
            detail.trailingAnchor.constraint(equalTo: detailContainer.trailingAnchor, constant: -InterfaceLayout.rowContentHorizontalInset),
        ])

        button.addAction(UIAction { [weak self] _ in self?.toggle() }, for: .primaryActionTriggered)
        addArrangedSubview(button)
        addArrangedSubview(detailContainer)
        apply(animated: false)
    }

    @available(*, unavailable)
    public required init(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    private func toggle() {
        isExpanded.toggle()
        onToggle?(isExpanded)
        apply(animated: !UIAccessibility.isReduceMotionEnabled)
    }

    private func apply(animated: Bool) {
        button.accessibilityValue = isExpanded ? Strings.localized("Expanded") : Strings.localized("Collapsed")
        let changes = { [self] in
            detailContainer.isHidden = !isExpanded
            detailContainer.alpha = isExpanded ? 1 : 0
            button.accessoryView.transform = isExpanded ? CGAffineTransform(rotationAngle: -.pi) : .identity
            // The page relayouts with the row so neighbours slide rather than jump.
            var ancestor = superview
            while let view = ancestor, !(view is UIScrollView) { ancestor = view.superview }
            (ancestor ?? superview)?.layoutIfNeeded()
        }
        if animated {
            UIView.animate(springDuration: 0.24, bounce: 0, options: [.allowUserInteraction], animations: changes)
        } else {
            changes()
        }
    }
}

/// A glass row with a title and a switch.
public final class GlassSwitchRow: UIView {
    private let control = UISwitch()

    public var isOn: Bool {
        get { control.isOn }
        set { control.isOn = newValue }
    }

    /// A switch that cannot be used now is dimmed and does not answer touches.
    public var isEnabled: Bool {
        get { control.isEnabled }
        set {
            control.isEnabled = newValue
            label.alpha = newValue ? 1 : 0.5
        }
    }

    private let label = UILabel.interface()

    public init(title: String, identifier: String, onChange: @escaping (Bool) -> Void) {
        super.init(frame: .zero)
        label.text = title
        label.isAccessibilityElement = false
        control.accessibilityLabel = title
        control.accessibilityIdentifier = identifier
        control.onTintColor = .interfaceSwitchOn
        control.setContentHuggingPriority(.required, for: .horizontal)
        control.setContentCompressionResistancePriority(.required, for: .horizontal)
        control.addAction(UIAction { [weak control] _ in onChange(control?.isOn ?? true) }, for: .valueChanged)

        let line = UIStackView(arrangedSubviews: [label, control])
        RowLines.keep([label], toOneLineIn: line)
        line.spacing = 12
        line.alignment = .center
        line.translatesAutoresizingMaskIntoConstraints = false
        let panel = GlassPanel()
        panel.translatesAutoresizingMaskIntoConstraints = false
        panel.contentView.addSubview(line)
        addSubview(panel)
        NSLayoutConstraint.activate([
            panel.topAnchor.constraint(equalTo: topAnchor),
            panel.bottomAnchor.constraint(equalTo: bottomAnchor),
            panel.leadingAnchor.constraint(equalTo: leadingAnchor),
            panel.trailingAnchor.constraint(equalTo: trailingAnchor),
            line.leadingAnchor.constraint(equalTo: panel.contentView.leadingAnchor, constant: InterfaceLayout.rowContentHorizontalInset),
            line.trailingAnchor.constraint(equalTo: panel.contentView.trailingAnchor, constant: -12),
            line.topAnchor.constraint(equalTo: panel.contentView.topAnchor, constant: InterfaceLayout.rowVerticalPadding),
            line.bottomAnchor.constraint(equalTo: panel.contentView.bottomAnchor, constant: -InterfaceLayout.rowVerticalPadding),
            panel.heightAnchor.constraint(greaterThanOrEqualToConstant: InterfaceLayout.rowMinimumHeight),
        ])
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }
}

/// A still glass row that shows a fact: a title and its value, such as a
/// count. VoiceOver reads the two as one element.
public final class GlassValueRow: UIView {
    private let titleView = UILabel.interface()
    private let valueView = UILabel.interface(
        font: InterfaceFont.scaled(.subheadline), color: .secondaryLabel, alignment: .right
    )

    public var title: String { didSet { refresh() } }
    public var value: String { didSet { refresh() } }

    public init(title: String, value: String, identifier: String) {
        self.title = title
        self.value = value
        super.init(frame: .zero)
        isAccessibilityElement = true
        accessibilityIdentifier = identifier
        valueView.font = UIFontMetrics(forTextStyle: .subheadline).scaledFont(
            for: .monospacedDigitSystemFont(ofSize: 15, weight: .regular)
        )
        valueView.setContentHuggingPriority(.required, for: .horizontal)

        let line = RowProportions.words(title: titleView, value: valueView)
        line.translatesAutoresizingMaskIntoConstraints = false
        let panel = GlassPanel()
        panel.translatesAutoresizingMaskIntoConstraints = false
        panel.contentView.addSubview(line)
        addSubview(panel)
        NSLayoutConstraint.activate([
            panel.topAnchor.constraint(equalTo: topAnchor),
            panel.bottomAnchor.constraint(equalTo: bottomAnchor),
            panel.leadingAnchor.constraint(equalTo: leadingAnchor),
            panel.trailingAnchor.constraint(equalTo: trailingAnchor),
            line.leadingAnchor.constraint(equalTo: panel.contentView.leadingAnchor, constant: InterfaceLayout.rowContentHorizontalInset),
            line.trailingAnchor.constraint(equalTo: panel.contentView.trailingAnchor, constant: -InterfaceLayout.rowContentHorizontalInset),
            line.topAnchor.constraint(equalTo: panel.contentView.topAnchor, constant: InterfaceLayout.rowVerticalPadding),
            line.bottomAnchor.constraint(equalTo: panel.contentView.bottomAnchor, constant: -InterfaceLayout.rowVerticalPadding),
            panel.heightAnchor.constraint(greaterThanOrEqualToConstant: InterfaceLayout.rowMinimumHeight),
        ])
        refresh()
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    private func refresh() {
        titleView.text = title
        valueView.text = value
        RowLines.update([titleView, valueView], for: traitCollection)
        accessibilityLabel = title
        accessibilityValue = value
    }
}

public extension UIColor {
    /// A switch that is on, in the kit's one color: black in light, and a
    /// gray in dark that its white knob still shows against.
    static let interfaceSwitchOn = UIColor { traits in
        traits.userInterfaceStyle == .dark ? UIColor(white: 0.62, alpha: 1) : .black
    }
}
