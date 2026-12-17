import UIKit

/// A page of expandable rows with search. Search sits in the bottom bar on
/// iPhone; iPad keeps it where the system places it.
open class SearchablePageViewController: SettingsPageViewController, UISearchResultsUpdating {
    private let searchController = UISearchController(searchResultsController: nil)
    private let emptyView = UIContentUnavailableView(configuration: .search())

    /// The words currently typed into search.
    public private(set) var query = ""

    open var searchPrompt: String { "" }
    open var searchFieldIdentifier: String? { nil }
    open var emptyViewIdentifier: String? { nil }
    /// Whether the page offers search. A page that turns it off is a plain
    /// page of sections, with no search field and no bottom bar.
    open var showsSearch: Bool { true }

    /// Rebuilds the visible sections for the current query and reports whether any matched.
    open func rebuildContent() -> Bool { true }

    open override func viewDidLoad() {
        super.viewDidLoad()
        navigationItem.largeTitleDisplayMode = .never

        if showsSearch {
            searchController.searchResultsUpdater = self
            searchController.obscuresBackgroundDuringPresentation = false
            searchController.hidesNavigationBarDuringPresentation = false
            searchController.searchBar.placeholder = searchPrompt
            searchController.searchBar.searchTextField.accessibilityIdentifier = searchFieldIdentifier
            navigationItem.searchController = searchController
            navigationItem.hidesSearchBarWhenScrolling = false
            navigationItem.preferredSearchBarPlacement = .integrated
            toolbarItems = [navigationItem.searchBarPlacementBarButtonItem]
            definesPresentationContext = true
        }

        emptyView.accessibilityIdentifier = emptyViewIdentifier
        emptyView.isHidden = true
        emptyView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(emptyView)
        NSLayoutConstraint.activate([
            emptyView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            emptyView.bottomAnchor.constraint(equalTo: view.keyboardLayoutGuide.topAnchor),
            emptyView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            emptyView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
        ])
        refreshContent()
    }

    open override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setToolbarHidden(!showsSearch, animated: animated)
    }

    /// The search bar empties the end of its field as it moves into the bottom bar, so this follows every layout.
    open override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        attachDictation()
    }

    open override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        attachDictation()
    }

    private func attachDictation() {
        if showsSearch { SearchDictationButton.attach(to: searchController.searchBar.searchTextField) }
    }

    /// Puts the cursor in the search field, as a Home Screen quick action might.
    public func beginSearching() {
        guard showsSearch else { return }
        searchController.isActive = true
        searchController.searchBar.searchTextField.becomeFirstResponder()
    }

    /// Ends search and clears what was typed.
    public func endSearching() {
        guard showsSearch, searchController.isActive || !query.isEmpty else { return }
        searchController.searchBar.text = ""
        searchController.isActive = false
        guard !query.isEmpty else { return }
        query = ""
        refreshContent()
    }

    public func updateSearchResults(for searchController: UISearchController) {
        let text = searchController.searchBar.text ?? ""
        guard text != query else { return }
        query = text
        refreshContent()
    }

    /// Whether every typed word appears somewhere in `content`.
    public func matches(_ content: String) -> Bool {
        query.split(whereSeparator: \.isWhitespace).allSatisfy { content.localizedStandardContains(String($0)) }
    }

    public func refreshContent() {
        contentStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        let hasResults = rebuildContent()
        emptyView.isHidden = hasResults
        if !hasResults {
            var state = UIContentUnavailableConfigurationState(traitCollection: traitCollection)
            state.searchText = query
            emptyView.configuration = UIContentUnavailableConfiguration.search().updated(for: state)
        }
    }
}
