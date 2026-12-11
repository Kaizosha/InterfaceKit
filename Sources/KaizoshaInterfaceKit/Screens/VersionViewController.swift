import UIKit

/// App Version: what each release added, searchable. The title is the release
/// and opens a menu of the others.
///
/// Present it with `presentInterfaceSheet(root:)`.
public final class VersionViewController: SearchablePageViewController {
    private let content: VersionContent
    private var selectedRelease: VersionContent.Release?
    private var expandedFeatures: Set<String>

    public override var searchPrompt: String { content.searchPrompt }
    public override var searchFieldIdentifier: String? { "version.search" }
    public override var emptyViewIdentifier: String? { "version.emptySearch" }

    public init(content: VersionContent) {
        self.content = content
        selectedRelease = content.releases.first
        expandedFeatures = content.expandedFeatureIDs
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    public override func viewDidLoad() {
        super.viewDidLoad()
        view.accessibilityIdentifier = "version.sheet"
        scrollView.accessibilityIdentifier = "version.content"
        title = selectedRelease?.title
        navigationItem.subtitle = content.subtitle
        let close = UIBarButtonItem(systemItem: .close, primaryAction: UIAction { [weak self] _ in self?.dismissInterfaceSheet() })
        close.accessibilityIdentifier = "version.close"
        navigationItem.leftBarButtonItem = close
        navigationItem.titleMenuProvider = { [weak self] _ in
            guard let self else { return nil }
            return UIMenu(title: self.content.menuTitle, children: self.content.releases.map { release in
                let action = UIAction(
                    title: release.title,
                    state: release.id == self.selectedRelease?.id ? .on : .off
                ) { [weak self] _ in
                    self?.select(release)
                }
                action.accessibilityIdentifier = "version.option.\(release.version)"
                return action
            })
        }
    }

    private func select(_ release: VersionContent.Release) {
        selectedRelease = release
        title = release.title
        refreshContent()
    }

    public override func rebuildContent() -> Bool {
        var hasResults = false
        for section in selectedRelease?.sections ?? [] {
            let features = section.features.filter { matches(section.title + " " + $0.title + " " + $0.detail) }
            guard !features.isEmpty else { continue }
            hasResults = true
            contentStack.addArrangedSubview(SettingsSectionView(title: section.title, rows: features.map { feature in
                let row = DisclosureRowView(
                    title: feature.title,
                    detail: feature.detail,
                    detailFont: InterfaceFont.scaled(.subheadline),
                    isExpanded: expandedFeatures.contains(feature.id),
                    identifier: "version.feature.\(feature.id)",
                    detailIdentifier: "version.detail.\(feature.id)"
                )
                row.onToggle = { [weak self] expanded in
                    if expanded { self?.expandedFeatures.insert(feature.id) } else { self?.expandedFeatures.remove(feature.id) }
                }
                return row
            }))
        }
        if hasResults {
            let build = SupportingTextView(Strings.localized("Installed build \(InstalledVersion.build)"))
            build.label.accessibilityIdentifier = "version.build"
            let inset = UIStackView(arrangedSubviews: [build])
            inset.isLayoutMarginsRelativeArrangement = true
            inset.directionalLayoutMargins = NSDirectionalEdgeInsets(
                top: 0, leading: InterfaceLayout.groupedContentInset, bottom: 0, trailing: InterfaceLayout.groupedContentInset
            )
            contentStack.addArrangedSubview(inset)
        }
        return hasResults
    }
}
