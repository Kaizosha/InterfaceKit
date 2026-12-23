import InterfaceKit
import UIKit

/// Every component in the kit, each on its own.
final class CatalogViewController: SettingsPageViewController {
    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Components"
        navigationItem.largeTitleDisplayMode = .never
        view.accessibilityIdentifier = "catalog.sheet"
        scrollView.accessibilityIdentifier = "catalog.content"
        let close = UIBarButtonItem(systemItem: .close, primaryAction: UIAction { [weak self] _ in self?.dismissInterfaceSheet() })
        close.accessibilityIdentifier = "catalog.close"
        navigationItem.leftBarButtonItem = close

        contentStack.addArrangedSubview(SettingsSectionView(title: "The Mark", rows: [
            GlassRowButton(title: "Kaizōsha Logo", destination: .pushedPage, identifier: "catalog.logo") { [weak self] in
                self?.navigationController?.pushViewController(LogoViewController(), animated: true)
            },
            SupportingTextView("The Metal mark on its own. Drag it, tilt your device, and press and hold it."),
        ]))
        contentStack.addArrangedSubview(SettingsSectionView(title: "The Opening", rows: [
            GlassRowButton(title: "Start", destination: .sheet, identifier: "catalog.start") { [weak self] in
                // Closing Start replays the opening: the mark glides up into the camera, then the sheet rises again.
                self?.view.window?.rootViewController?.dismiss(animated: true)
            },
            SupportingTextView("Closes everything and plays the opening again: the mark glides up from below into the camera, then comes back down above the Start sheet."),
            GlassRowButton(title: "Sheet Placement", destination: .pushedPage, identifier: "catalog.placement") { [weak self] in
                self?.navigationController?.pushViewController(PlacementViewController(), animated: true)
            },
            SupportingTextView("Where sheets stand above Start in each kind of window."),
        ]))
        contentStack.addArrangedSubview(SettingsSectionView(title: "Sheets", rows: [
            GlassRowButton(title: "Preferences", destination: .sheet, identifier: "catalog.preferences") { [weak self] in
                self?.presentInterfaceSheet(root: PreferencesViewController(content: KaizoshaExample.preferences()))
            },
            GlassRowButton(title: "Made by Kaizōsha", destination: .sheet, identifier: "catalog.credits") { [weak self] in
                self?.presentInterfaceSheet(root: CreditsViewController(content: KaizoshaExample.credits))
            },
            GlassRowButton(title: "How to Use", destination: .sheet, identifier: "catalog.help") { [weak self] in
                self?.presentInterfaceSheet(root: HelpViewController(content: KaizoshaExample.help))
            },
            GlassRowButton(
                title: "App Version", value: InstalledVersion.description, destination: .sheet, identifier: "catalog.version"
            ) { [weak self] in
                self?.presentInterfaceSheet(root: VersionViewController(content: KaizoshaExample.version))
            },
            GlassRowButton(title: "Subscription", destination: .sheet, identifier: "catalog.subscription") { [weak self] in
                self?.presentInterfaceSheet(InterfaceHostingController { SubscriptionExample() })
            },
            SupportingTextView("Plans above a mark that travels with them. Pull the plans up to see each feature play. Its prices are made up, and nothing is bought."),
        ]))
        contentStack.addArrangedSubview(SettingsSectionView(title: "Building Blocks", rows: [
            GlassRowButton(title: "Rows and Controls", destination: .pushedPage, identifier: "catalog.elements") { [weak self] in
                self?.navigationController?.pushViewController(ElementsViewController(), animated: true)
            },
            SupportingTextView("The glass rows, switches, menus and links the sheets are built from."),
        ]))
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        navigationController?.setToolbarHidden(true, animated: animated)
    }
}
