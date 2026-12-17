import InterfaceKit
import SwiftUI
import UIKit

/// The rows and controls the kit's sheets are built from.
final class ElementsViewController: SettingsPageViewController {
    private enum Pace: String, CaseIterable {
        case calm = "Calm", steady = "Steady", fast = "Fast"
    }

    private var pace = Pace.steady
    private var taps = 0
    private lazy var menuRow = GlassRowButton(title: "Pace", destination: .menu, identifier: "elements.menu")
    private lazy var segmentedRow: GlassSegmentedRow = {
        let row = GlassSegmentedRow(titles: ["One", "Two", "Three"], identifier: "elements.segmented") { _ in }
        row.selectedIndex = 0
        return row
    }()

    private lazy var picker: UIHostingController<LengthPicker> = {
        let host = UIHostingController(rootView: LengthPicker())
        host.sizingOptions = .intrinsicContentSize
        host.view.backgroundColor = .clear
        return host
    }()

    private lazy var counterRow: GlassRowButton = GlassRowButton(
        title: "Tap Me", value: "0", destination: .pushedPage, identifier: "elements.counter"
    ) { [weak self] in
        guard let self else { return }
        self.taps += 1
        self.counterRow.rowValue = String(self.taps)
    }

    private lazy var actionSheetRow: GlassRowButton = GlassRowButton(
        title: "Asks First", value: "Off", destination: .sheet, identifier: "elements.ask"
    ) { [weak self] in
        self?.presentInterfaceActionSheet(InterfaceActionSheet(
            title: Text("Turn It On?"),
            message: Text("An action sheet asks before something that can’t be undone."),
            action: "Turn On", role: nil, identifier: "elements.ask.confirm"
        ) { self?.actionSheetRow.rowValue = "On" })
    }

    private lazy var nameSheetRow: GlassRowButton = GlassRowButton(
        title: "Asks for a Name", value: "Not Set", destination: .sheet, identifier: "elements.name"
    ) { [weak self] in
        self?.presentInterfaceNameSheet(InterfaceNameSheet(
            title: "Name", prompt: "Name", fieldIdentifier: "elements.name.field", saveIdentifier: "elements.name.save"
        ) { self?.nameSheetRow.rowValue = $0 })
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Rows and Controls"
        navigationItem.largeTitleDisplayMode = .never
        scrollView.accessibilityIdentifier = "elements.content"

        contentStack.addArrangedSubview(SettingsSectionView(
            title: "Glass Rows",
            footer: "The trailing symbol says where a row leads before it is tapped.",
            rows: [
                counterRow,
                GlassRowButton(title: "Opens a Sheet", destination: .sheet, identifier: "elements.sheet") { [weak self] in
                    self?.presentInterfaceSheet(root: CreditsViewController(content: KaizoshaExample.credits))
                },
                actionSheetRow,
                nameSheetRow,
                GlassRowButton(title: "Opens a Web Page", destination: .webPage, identifier: "elements.web") { [weak self] in
                    self?.presentWebPage(KaizoshaBrand.website)
                },
                GlassRowButton(title: "Opens the App Store", destination: .appStore, identifier: "elements.store"),
                GlassRowButton(title: "Opens Another App", destination: .externalApplication, identifier: "elements.external"),
            ]
        ))

        addChild(picker)
        contentStack.addArrangedSubview(SettingsSectionView(title: "Choices", rows: [
            menuRow,
            SupportingTextView("A menu row keeps its glass still and opens its choices beside the symbol."),
            GlassSwitchRow(title: "A Switch", identifier: "elements.switch") { _ in },
            segmentedRow,
            SupportingTextView("A segmented row offers a few short choices. Preferences uses it for appearance."),
            picker.view,
            SupportingTextView("InterfaceSegmentedPicker is the same in SwiftUI: the system's control, every choice as wide as the longest, with room on both sides of its words."),
            DisclosureRowView(
                title: "What is Kaizōsha?",
                detail: "A software company. \(KaizoshaBrand.tagline)",
                isExpanded: false,
                identifier: "elements.disclosure",
                detailIdentifier: "elements.disclosure.detail"
            ),
        ]))

        picker.didMove(toParent: self)

        let entry = GlassTextEntryRow(
            title: "Notes", placeholder: "e.g., Anything you want to remember.", maximumLength: 120, identifier: "elements.entry"
        )
        entry.onEditingActivity = { [weak self, weak entry] in
            guard let self, let entry else { return }
            self.reveal(entry, animated: true)
        }
        contentStack.addArrangedSubview(SettingsSectionView(title: "Text", rows: [
            entry,
            SupportingTextView("A text entry row grows from three lines to six and counts against its limit."),
        ]))

        let field = GlassTextFieldRow(placeholder: "One line of text", identifier: "elements.field")
        contentStack.addArrangedSubview(SettingsSectionView(title: "Fields and Facts", rows: [
            field,
            SupportingTextView("A text field row holds one line, or a password."),
            GlassValueRow(title: "Kit Version", value: InstalledVersion.version, identifier: "elements.value"),
            SupportingTextView("A value row shows a fact and does nothing when tapped."),
            GlassRowButton(title: "Pace", destination: .pushedPage, identifier: "elements.selection") { [weak self] in
                guard let self else { return }
                self.navigationController?.pushViewController(SelectionPageViewController(
                    title: "Pace",
                    footer: "A selection page offers one choice from a list.",
                    options: Pace.allCases.map { SelectionOption(value: $0, title: $0.rawValue, identifier: $0.rawValue) },
                    identifier: "elements.pace",
                    selection: { [weak self] in self?.pace ?? .steady },
                    onSelect: { [weak self] in
                        self?.pace = $0
                        self?.refreshMenu()
                    }
                ), animated: true)
            },
            ActionButton(title: "Main Action", symbol: "checkmark", identifier: "elements.action") {},
            SupportingTextView("An action button is a page’s main action."),
        ]))

        let primary = SegmentActionControl(identifier: "elements.segment.primary") {}
        primary.setContent(symbol: "square.grid.2x2", title: "Wide Action")
        primary.accessibilityLabel = "Wide Action"
        let secondary = SegmentActionControl(identifier: "elements.segment.secondary") {}
        secondary.setContent(symbol: "pencil.and.outline", title: nil)
        secondary.accessibilityLabel = "Square Action"
        let actions = UIStackView(arrangedSubviews: [primary, secondary])
        actions.spacing = 16
        NSLayoutConstraint.activate([
            primary.heightAnchor.constraint(equalToConstant: 54),
            secondary.heightAnchor.constraint(equalToConstant: 54),
            secondary.widthAnchor.constraint(equalToConstant: 54),
        ])

        let byline = UILabel.interface("A link, set in a line of text:", font: InterfaceFont.scaled(.caption1), color: .secondaryLabel)
        byline.numberOfLines = 1
        let link = LinkControl(title: KaizoshaBrand.name, identifier: "elements.link") { [weak self] in
            self?.presentWebPage(KaizoshaBrand.website)
        }
        let line = UIStackView(arrangedSubviews: [byline, link, UIView()])
        line.spacing = 4
        line.alignment = .firstBaseline
        line.isLayoutMarginsRelativeArrangement = true
        line.directionalLayoutMargins = NSDirectionalEdgeInsets(
            top: 8, leading: InterfaceLayout.rowContentHorizontalInset, bottom: 0, trailing: InterfaceLayout.rowContentHorizontalInset
        )

        contentStack.addArrangedSubview(SettingsSectionView(title: "Start Actions and Links", rows: [
            actions,
            SupportingTextView("The two actions on Start are single-segment controls, so the system gives them glass and a press response."),
            line,
        ]))
        refreshMenu()
    }

    private func refreshMenu() {
        menuRow.rowValue = pace.rawValue
        menuRow.rowMenu = UIMenu(children: Pace.allCases.map { choice in
            UIAction(title: choice.rawValue, state: choice == pace ? .on : .off) { [weak self] _ in
                self?.pace = choice
                self?.refreshMenu()
            }
        })
    }
}

/// Choices of different lengths, to show the room around the longest.
private struct LengthPicker: View {
    @State private var length = 1

    var body: some View {
        InterfaceSegmentedPicker(
            "Length", identifier: "elements.picker", selection: $length,
            choices: [.init("S", value: 0), .init("Medium", value: 1), .init("Extra Large", value: 2)]
        )
    }
}
