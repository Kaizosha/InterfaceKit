import KaizoshaInterfaceKit
import UIKit

/// Where the sheets above Start stand in each kind of window, and whether an
/// iPhone keeps Start upright. The open sheets move as soon as a choice changes, and the
/// choices are kept for the next launch.
final class PlacementViewController: SettingsPageViewController {
    private lazy var compactRow = GlassRowButton(title: "Compact Window", destination: .menu, identifier: "placement.compact")
    private lazy var regularRow = GlassRowButton(title: "Regular Window", destination: .menu, identifier: "placement.regular")
    private lazy var besideRow = GlassRowButton(title: "On Its Side", destination: .menu, identifier: "placement.beside")
    private lazy var foldedRow = GlassRowButton(title: "Partly Folded", destination: .menu, identifier: "placement.folded")
    private lazy var presetRow = GlassRowButton(title: "Use", destination: .menu, identifier: "placement.preset")
    private lazy var uprightRow = GlassSwitchRow(title: "Keep Start Upright on iPhone", identifier: "placement.upright") { [weak self] isOn in
        ExamplePlacement.keepsPhonesUpright = isOn
        self?.apply()
    }

    private var launch: LaunchViewController? {
        view.window?.windowScene?.keyWindow?.rootViewController as? LaunchViewController
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Sheet Placement"
        navigationItem.largeTitleDisplayMode = .never
        scrollView.accessibilityIdentifier = "placement.content"

        contentStack.addArrangedSubview(SettingsSectionView(
            title: "Where Sheets Stand",
            footer: "Compact: an iPhone, a folded iPhone Duo, or a narrow iPad window, held upright. Regular: an iPad or an unfolded iPhone Duo held upright. On its side: Start beside the mark, from iOS 27. Partly folded: an iPhone Duo partly open, from iOS 27.1.",
            rows: [compactRow, regularRow, besideRow, foldedRow, presetRow]
        ))
        contentStack.addArrangedSubview(SettingsSectionView(
            title: "Turning",
            footer: "On by default: an iPhone keeps the opening and Start upright, while the sheets opened above Start turn with it. An iPad and an iPhone Duo, folded or open, always turn. Turn this off to let Start stand beside the mark on an iPhone held on its side, from iOS 27.",
            rows: [uprightRow]
        ))
        contentStack.addArrangedSubview(SettingsSectionView(title: "Try It", rows: [
            GlassRowButton(title: "Open a Sheet", destination: .sheet, identifier: "placement.open") { [weak self] in
                self?.presentInterfaceSheet(root: CreditsViewController(content: KaizoshaExample.credits))
            },
            SupportingTextView("This page is a sheet above Start too, so it moves as soon as a choice changes."),
        ]))
        refresh()
    }

    private func refresh() {
        let placement = ExamplePlacement.sheets
        for (row, keyPath) in [
            (compactRow, \SheetPlacement.compact), (regularRow, \SheetPlacement.regular),
            (besideRow, \SheetPlacement.beside), (foldedRow, \SheetPlacement.folded),
        ] as [(GlassRowButton, WritableKeyPath<SheetPlacement, SheetPlacement.Style>)] {
            let current = placement[keyPath: keyPath]
            row.rowValue = ExamplePlacement.title(of: current)
            row.rowMenu = UIMenu(children: SheetPlacement.Style.allCases.map { style in
                UIAction(title: ExamplePlacement.title(of: style), state: style == current ? .on : .off) { [weak self] _ in
                    ExamplePlacement.sheets[keyPath: keyPath] = style
                    self?.apply()
                }
            })
        }
        let presets: [(String, SheetPlacement)] = [
            ("Standard", .standard),
            ("With Start Everywhere", .always(.withStart)),
            ("Pages Everywhere", .always(.page)),
        ]
        presetRow.rowValue = presets.first { $0.1 == placement }?.0 ?? "Your Own"
        presetRow.rowMenu = UIMenu(children: presets.map { title, preset in
            UIAction(title: title, state: preset == placement ? .on : .off) { [weak self] _ in
                ExamplePlacement.sheets = preset
                self?.apply()
            }
        })
        uprightRow.isOn = ExamplePlacement.keepsPhonesUpright
    }

    private func apply() {
        if let launch { ExamplePlacement.apply(to: launch) }
        refresh()
    }
}

/// The example's choices of placement, kept in user defaults. Launch
/// arguments such as `-SheetPlacement.beside trailing` set them for a test.
@MainActor
enum ExamplePlacement {
    private static var defaults: UserDefaults { .standard }

    static var sheets: SheetPlacement {
        get {
            func style(_ key: String, _ fallback: SheetPlacement.Style) -> SheetPlacement.Style {
                defaults.string(forKey: "SheetPlacement.\(key)").flatMap(SheetPlacement.Style.init(rawValue:)) ?? fallback
            }
            let standard = SheetPlacement.standard
            return SheetPlacement(
                compact: style("compact", standard.compact),
                regular: style("regular", standard.regular),
                beside: style("beside", standard.beside),
                folded: style("folded", standard.folded)
            )
        }
        set {
            defaults.set(newValue.compact.rawValue, forKey: "SheetPlacement.compact")
            defaults.set(newValue.regular.rawValue, forKey: "SheetPlacement.regular")
            defaults.set(newValue.beside.rawValue, forKey: "SheetPlacement.beside")
            defaults.set(newValue.folded.rawValue, forKey: "SheetPlacement.folded")
        }
    }

    static var keepsPhonesUpright: Bool {
        // On unless chosen otherwise; a launch argument arrives as the text YES or NO.
        get { defaults.object(forKey: "KeepPhonesUpright") == nil || defaults.bool(forKey: "KeepPhonesUpright") }
        set { defaults.set(newValue, forKey: "KeepPhonesUpright") }
    }

    static func apply(to launch: LaunchViewController) {
        launch.sheetPlacement = sheets
        launch.keepsPhonesUpright = keepsPhonesUpright
    }

    static func title(of style: SheetPlacement.Style) -> String {
        switch style {
        case .withStart: "With Start"
        case .page: "Centered Page"
        case .form: "Centered Form"
        case .leading: "Leading Edge"
        case .trailing: "Trailing Edge"
        }
    }
}
