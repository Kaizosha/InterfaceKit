import UIKit

/// Preferences: sections of glass rows, with the Kaizōsha mark beneath them.
/// Press and hold the mark to open Credits.
///
/// Present it with `presentInterfaceSheet(root:)`.
public final class PreferencesViewController: SettingsPageViewController {
    /// Assign new content to rebuild the page, for example when a status changes.
    public var content: PreferencesContent {
        didSet { if isViewLoaded { rebuild() } }
    }

    private var logo: KaizoshaLogoView?
    private var refreshers: [() -> Void] = []

    public override var verticalInset: CGFloat { 20 }

    public init(content: PreferencesContent) {
        self.content = content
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
        ] {
            center.addObserver(self, selector: #selector(refresh), name: name, object: nil)
        }
        rebuild()
    }

    public override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setToolbarHidden(true, animated: animated)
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

    private func rebuild() {
        title = content.title
        refreshers = []
        logo = nil
        contentStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        for section in content.sections {
            contentStack.addArrangedSubview(SettingsSectionView(
                title: section.title,
                footer: section.footer,
                rows: section.rows.map(view(for:))
            ))
        }
        if content.showsLogo {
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
    }

    private func view(for row: PreferencesRow) -> UIView {
        switch row {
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
        case .toggle(let title, let identifier, let isOn, let onChange):
            let row = GlassSwitchRow(title: title, identifier: identifier, onChange: onChange)
            refreshers.append { [weak row] in row?.isOn = isOn() }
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
        let control = UISegmentedControl(items: choices.map(\.title))
        control.accessibilityIdentifier = identifier
        control.addAction(UIAction { [weak control] _ in
            guard let control, choices.indices.contains(control.selectedSegmentIndex) else { return }
            InterfaceAppearance.set(choices[control.selectedSegmentIndex])
        }, for: .valueChanged)
        control.translatesAutoresizingMaskIntoConstraints = false
        let panel = GlassPanel()
        panel.contentView.addSubview(control)
        NSLayoutConstraint.activate([
            control.leadingAnchor.constraint(equalTo: panel.contentView.leadingAnchor, constant: 6),
            control.trailingAnchor.constraint(equalTo: panel.contentView.trailingAnchor, constant: -6),
            control.topAnchor.constraint(equalTo: panel.contentView.topAnchor, constant: 6),
            control.bottomAnchor.constraint(equalTo: panel.contentView.bottomAnchor, constant: -6),
        ])
        refreshers.append { [weak control] in
            control?.selectedSegmentIndex = choices.firstIndex(of: InterfaceAppearance.current) ?? 0
        }
        return panel
    }

    @objc private func refresh() {
        guard isViewLoaded else { return }
        refreshers.forEach { $0() }
    }
}
