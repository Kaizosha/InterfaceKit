import UIKit

/// How to Use: questions that open to their answers, searchable.
///
/// Present it with `presentInterfaceSheet(root:)`.
public final class HelpViewController: SearchablePageViewController {
    private let content: HelpContent
    private var expandedTopics: Set<String>

    public override var searchPrompt: String { content.searchPrompt }
    public override var searchFieldIdentifier: String? { "help.search" }
    public override var emptyViewIdentifier: String? { "help.emptySearch" }

    public init(content: HelpContent) {
        self.content = content
        expandedTopics = content.expandedTopicIDs
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    public override func viewDidLoad() {
        super.viewDidLoad()
        title = content.title
        view.accessibilityIdentifier = "help.sheet"
        scrollView.accessibilityIdentifier = "help.content"
        let close = UIBarButtonItem(systemItem: .close, primaryAction: UIAction { [weak self] _ in self?.dismissInterfaceSheet() })
        close.accessibilityIdentifier = "help.close"
        navigationItem.leftBarButtonItem = close
    }

    public override func rebuildContent() -> Bool {
        var hasResults = false
        for section in content.sections {
            let topics = section.topics.filter { matches($0.question + " " + $0.answer) }
            guard !topics.isEmpty else { continue }
            hasResults = true
            contentStack.addArrangedSubview(SettingsSectionView(title: section.title, rows: topics.map { topic in
                let row = DisclosureRowView(
                    title: topic.question,
                    detail: topic.answer,
                    isExpanded: expandedTopics.contains(topic.id),
                    identifier: "help.topic.\(topic.id)",
                    detailIdentifier: "help.answer.\(topic.id)"
                )
                row.onToggle = { [weak self] expanded in
                    if expanded { self?.expandedTopics.insert(topic.id) } else { self?.expandedTopics.remove(topic.id) }
                }
                return row
            }))
        }
        return hasResults
    }
}
