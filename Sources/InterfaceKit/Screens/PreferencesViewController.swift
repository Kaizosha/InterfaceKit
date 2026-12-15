import UIKit

/// Preferences: sections of glass rows, with the Kaizōsha mark beneath them.
/// Press and hold the mark to open Credits.
///
/// Present it with `presentInterfaceSheet(root:)`.
public final class PreferencesViewController: SearchablePageViewController {
    /// Assign new content to rebuild the page, for example when a status changes.
    public var content: PreferencesContent {
        didSet { if isViewLoaded { refreshContent() } }
    }

    /// Called each time Preferences is about to show, also when a page pushed
    /// from it is popped. Assign `content` here to show values that changed
    /// while it was covered.
    public var onWillAppear: ((PreferencesViewController) -> Void)?

    public override var searchPrompt: String { content.searchPrompt ?? "" }
    public override var searchFieldIdentifier: String? { "preferences.search" }
    public override var emptyViewIdentifier: String? { "preferences.emptySearch" }
    public override var showsSearch: Bool { searchable }
    /// Decided once, when the page is made: the search field cannot come and go.
    private let searchable: Bool

    private var logo: KaizoshaLogoView?
    private var refreshers: [() -> Void] = []

    public override var verticalInset: CGFloat { 20 }

    public init(content: PreferencesContent) {
        self.content = content
        searchable = content.searchPrompt != nil
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    deinit { NotificationCenter.default.removeObserver(self) }

    public override func viewDidLoad() {
        super.viewDidLoad()
        navigationItem.largeTitleDisplayMode = .never
        view.accessibilityIdentifier = "preferences.sheet"
        scrollView.accessibilityIdentifier = "preferences.content"

        let close = UIBarButtonItem(systemItem: .close, primaryAction: UIAction { [weak self] _ in self?.dismissInterfaceSheet() })
        close.accessibilityIdentifier = "preferences.close"
        navigationItem.leftBarButtonItem = close

        let center = NotificationCenter.default
        for name in [
            UIApplication.didBecomeActiveNotification,
            InterfacePreferences.didReset,
            InterfaceAppearance.didChange,
            InterfaceHaptics.didChange,
        ] {
            center.addObserver(self, selector: #selector(refresh), name: name, object: nil)
        }
    }

    public override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        onWillAppear?(self)
        refresh()
    }

    public override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        logo?.updateVisibility(in: scrollView)
    }

    public override func scrollViewDidScroll(_ scrollView: UIScrollView) {
        logo?.updateVisibility(in: scrollView)
    }

    // MARK: Content

    public override func rebuildContent() -> Bool {
        title = content.title
        refreshers = []
        logo = nil
        var hasResults = false
        for section in content.sections {
            let rows = visibleRows(in: section)
            guard !rows.isEmpty else { continue }
            hasResults = true
            contentStack.addArrangedSubview(SettingsSectionView(
                title: section.title,
                footer: query.isEmpty ? section.footer : nil,
                rows: rows.map(view(for:))
            ))
        }
        // The mark belongs to the whole page, not to a search's results.
        if content.showsLogo, query.isEmpty {
            let logo = KaizoshaLogoView()
            logo.mark.accessibilityIdentifier = "preferences.logo"
            if let credits = content.credits {
                logo.onOpenCredits = { [weak self] mark in
                    self?.presentInterfaceSheet(root: CreditsViewController(content: credits, from: mark))
                }
            }
            // Equal room above and below, so the mark is centered in the space after the last row.
            if let last = contentStack.arrangedSubviews.last { contentStack.setCustomSpacing(verticalInset, after: last) }
            contentStack.addArrangedSubview(logo)
            self.logo = logo
        }
        refresh()
        return hasResults || query.isEmpty
    }

    /// The rows a search keeps: those whose words hold everything typed, each
    /// followed by the notes written beneath it.
    private func visibleRows(in section: PreferencesSection) -> [PreferencesRow] {
        guard !query.isEmpty else { return section.rows }
        var kept: [PreferencesRow] = []
        var keepsNotes = false
        for row in section.rows {
            if case .note = row.unwrapped {
                if keepsNotes { kept.append(row) }
                continue
            }
            keepsNotes = matches(section.title + " " + row.searchText)
            if keepsNotes { kept.append(row) }
        }
        return kept
    }

    private func view(for row: PreferencesRow) -> UIView {
        switch row {
        case .keywords(_, let row):
            return view(for: row)
        case .status(let symbol, let title, let detail, let identifier):
            return statusRow(symbol: symbol, title: title, detail: detail, identifier: identifier)
        case .link(let title, let value, let destination, let identifier, let action):
            return GlassRowButton(title: title, value: value, destination: destination, identifier: identifier) { [weak self] in
                guard let self else { return }
                action(self)
            }
        case .note(let text):
            return SupportingTextView(text)
        case .appearance(let identifier):
            return appearanceRow(identifier: identifier)
        case .toggle(let title, let identifier, let isEnabled, let isOn, let onChange):
            let row = GlassSwitchRow(title: title, identifier: identifier, onChange: onChange)
            refreshers.append { [weak row] in
                row?.isOn = isOn()
                if let isEnabled { row?.isEnabled = isEnabled() }
            }
            return row
        case .value(let title, let identifier, let value):
            let row = GlassValueRow(title: title, value: value(), identifier: identifier)
            refreshers.append { [weak row] in row?.value = value() }
            return row
        case .menu(let title, let identifier, let value, let menu):
            let row = GlassRowButton(title: title, value: value(), destination: .menu, identifier: identifier)
            // Built as it opens, so the checkmark is on the choice saved now.
            row.rowMenu = UIMenu(children: [UIDeferredMenuElement.uncached { [weak self] done in
                done(menu().children)
                // The row shows the new choice once the menu has closed.
                DispatchQueue.main.async { self?.refresh() }
            }])
            refreshers.append { [weak row] in row?.rowValue = value() }
            return row
        case .custom(let make):
            return make()
        }
    }

    private func statusRow(symbol: String, title: String, detail: String, identifier: String) -> UIView {
        let image = UIImageView(image: UIImage(
            systemName: symbol,
            withConfiguration: UIImage.SymbolConfiguration(font: InterfaceFont.scaled(.title3))
        ))
        image.tintColor = .label
        image.setContentHuggingPriority(.required, for: .horizontal)
        let line = UIStackView(arrangedSubviews: [image, UILabel.interface(title)])
        line.spacing = 12
        line.alignment = .center
        line.translatesAutoresizingMaskIntoConstraints = false

        let panel = GlassPanel()
        panel.contentView.addSubview(line)
        NSLayoutConstraint.activate([
            line.leadingAnchor.constraint(equalTo: panel.contentView.leadingAnchor, constant: InterfaceLayout.rowContentHorizontalInset),
            line.trailingAnchor.constraint(equalTo: panel.contentView.trailingAnchor, constant: -InterfaceLayout.rowContentHorizontalInset),
            line.topAnchor.constraint(equalTo: panel.contentView.topAnchor, constant: InterfaceLayout.rowVerticalPadding),
            line.bottomAnchor.constraint(equalTo: panel.contentView.bottomAnchor, constant: -InterfaceLayout.rowVerticalPadding),
            panel.heightAnchor.constraint(greaterThanOrEqualToConstant: InterfaceLayout.rowMinimumHeight),
        ])

        let element = UIStackView(arrangedSubviews: [panel, SupportingTextView(detail)])
        element.axis = .vertical
        element.spacing = InterfaceLayout.supportingTextSpacing
        element.isAccessibilityElement = true
        element.accessibilityIdentifier = identifier
        element.accessibilityLabel = [title, detail].joined(separator: ", ")
        element.accessibilityValue = title
        return element
    }

    private func appearanceRow(identifier: String) -> UIView {
        let choices = AppearancePreference.allCases
        let row = GlassSegmentedRow(titles: choices.map(\.title), identifier: identifier) { index in
            InterfaceAppearance.set(choices[index])
        }
        refreshers.append { [weak row] in
            row?.selectedIndex = choices.firstIndex(of: InterfaceAppearance.current) ?? 0
        }
        return row
    }

    /// Reads every switch, value and menu again.
    @objc public func refresh() {
        guard isViewLoaded else { return }
        refreshers.forEach { $0() }
    }
}

extension PreferencesRow {
    /// The row itself, without the words added for search.
    var unwrapped: PreferencesRow {
        if case .keywords(_, let row) = self { return row.unwrapped }
        return self
    }

    /// Everything search can find this row by.
    @MainActor
    var searchText: String {
        switch self {
        case .keywords(let words, let row): row.searchText + " " + words
        case .status(_, let title, let detail, _): title + " " + detail
        case .link(let title, let value, _, _, _): title + " " + (value ?? "")
        case .note(let text): text
        case .appearance: AppearancePreference.allCases.map(\.title).joined(separator: " ")
        case .toggle(let title, _, _, _, _): title
        case .value(let title, _, let value): title + " " + value()
        case .menu(let title, _, let value, _): title + " " + value()
        case .custom: ""
        }
    }
}
