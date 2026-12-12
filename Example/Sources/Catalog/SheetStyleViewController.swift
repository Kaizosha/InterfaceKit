import KaizoshaInterfaceKit
import UIKit

/// Each way UIKit can open Preferences above Start, to compare them side by
/// side, most of all on iPad. Choosing one closes Preferences and opens it
/// again from Start in that style; the choice is kept for the next launch.
enum ExampleSheetStyle: String, CaseIterable {
    case standard, pageSheet, formSheet, pageAtTheRight, inStartsPlace, fullScreen, zoom, popover

    var title: String {
        switch self {
        case .standard: "Kit Standard"
        case .pageSheet: "Page Sheet"
        case .formSheet: "Form Sheet"
        case .pageAtTheRight: "Page at the Right"
        case .inStartsPlace: "In Start’s Place"
        case .fullScreen: "Full Screen"
        case .zoom: "Zoom From the Button"
        case .popover: "Popover"
        }
    }

    var detail: String {
        switch self {
        case .standard: "What launch.sheetPlacement says, with no changes: a page sheet on iPad and an unfolded iPhone Duo, from the bottom on iPhone, and in Start's place while an iPhone Duo is partly folded."
        case .pageSheet: "UIModalPresentationStyle.pageSheet. Centered and as wide as a page of text, nearly the full height, dimming what is behind it. The kit's standard on iPad."
        case .formSheet: "UIModalPresentationStyle.formSheet. A smaller card in the middle of the screen."
        case .pageAtTheRight: "A page sheet placed at the right edge, the full height of the screen, as wide as a page."
        case .inStartsPlace: "At the right edge, exactly where Start stands beside the mark. Upright, half the width of the screen."
        case .fullScreen: "UIModalPresentationStyle.fullScreen. Covers the whole screen edge to edge; closes with its button."
        case .zoom: "Full screen, growing out of the round button and shrinking back into it. Swipe down to close."
        case .popover: "UIModalPresentationStyle.popover. A small panel pointing at the round button."
        }
    }

    private static let key = "SheetStyle"

    @MainActor static var chosen: ExampleSheetStyle {
        get { UserDefaults.standard.string(forKey: key).flatMap(ExampleSheetStyle.init(rawValue:)) ?? .standard }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: key) }
    }

    /// Opens Preferences from Start in the chosen style.
    @MainActor static func presentPreferences(from start: StartViewController) {
        let preferences = SheetNavigationController(rootViewController: PreferencesViewController(content: KaizoshaExample.preferences()))
        let button = start.view.firstSubview(identifiedBy: "start.secondary") ?? start.view
        switch chosen {
        case .standard:
            start.presentInterfaceSheet(preferences)
        case .pageSheet, .formSheet, .pageAtTheRight, .inStartsPlace:
            start.presentInterfaceSheet(preferences, configure: { sheet in
                guard #available(iOS 27.0, *) else { return }
                let window = start.view.window?.bounds.size ?? start.view.bounds.size
                switch chosen {
                case .pageSheet:
                    sheet.preferredPlacement = .automatic
                    sheet.prefersPageSizing = true
                    sheet.prefersEdgeAttachedInCompactHeight = false
                    sheet.widthFollowsPreferredContentSizeWhenEdgeAttached = false
                    preferences.preferredContentSize = .zero
                    sheet.largestUndimmedDetentIdentifier = nil
                case .formSheet:
                    sheet.preferredPlacement = .automatic
                    sheet.prefersPageSizing = false
                    sheet.prefersEdgeAttachedInCompactHeight = false
                    sheet.widthFollowsPreferredContentSizeWhenEdgeAttached = false
                    preferences.preferredContentSize = .zero
                    sheet.largestUndimmedDetentIdentifier = nil
                case .pageAtTheRight:
                    sheet.preferredPlacement = .trailing
                    sheet.prefersPageSizing = true
                    sheet.prefersEdgeAttachedInCompactHeight = false
                    sheet.widthFollowsPreferredContentSizeWhenEdgeAttached = false
                    preferences.preferredContentSize = .zero
                    sheet.largestUndimmedDetentIdentifier = .large
                default:
                    sheet.preferredPlacement = .trailing
                    sheet.prefersPageSizing = false
                    sheet.prefersEdgeAttachedInCompactHeight = true
                    sheet.widthFollowsPreferredContentSizeWhenEdgeAttached = true
                    preferences.preferredContentSize = CGSize(width: window.width / 2, height: window.height)
                    sheet.largestUndimmedDetentIdentifier = .large
                }
            })
        case .fullScreen:
            preferences.modalPresentationStyle = .fullScreen
            start.present(preferences, animated: true)
        case .zoom:
            preferences.modalPresentationStyle = .fullScreen
            preferences.preferredTransition = .zoom { [weak button] _ in button }
            start.present(preferences, animated: true)
        case .popover:
            preferences.modalPresentationStyle = .popover
            preferences.preferredContentSize = CGSize(width: 420, height: 640)
            preferences.popoverPresentationController?.sourceView = button
            start.present(preferences, animated: true)
        }
    }
}

/// The list of styles, pushed inside Preferences.
final class SheetStyleViewController: SettingsPageViewController {
    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Sheet Style"
        navigationItem.largeTitleDisplayMode = .never
        scrollView.accessibilityIdentifier = "sheetStyle.content"
        contentStack.addArrangedSubview(SettingsSectionView(
            title: "Open Preferences As",
            footer: "Choosing one closes Preferences and opens it again from Start in that style. Turn the device to see each one both ways.",
            rows: ExampleSheetStyle.allCases.flatMap { style -> [UIView] in
                [
                    GlassRowButton(
                        title: style.title,
                        value: style == ExampleSheetStyle.chosen ? "Chosen" : nil,
                        destination: .sheet,
                        identifier: "sheetStyle.\(style.rawValue)"
                    ) { [weak self] in self?.choose(style) },
                    SupportingTextView(style.detail),
                ]
            }
        ))
    }

    private func choose(_ style: ExampleSheetStyle) {
        ExampleSheetStyle.chosen = style
        guard let launch = view.window?.rootViewController as? LaunchViewController, let start = launch.start else { return }
        dismissInterfaceSheet()
        // Opens again once Preferences has gone.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak start] in
            guard let start, start.presentedViewController == nil else { return }
            ExampleSheetStyle.presentPreferences(from: start)
        }
    }
}

extension UIView {
    func firstSubview(identifiedBy identifier: String) -> UIView? {
        if accessibilityIdentifier == identifier { return self }
        for subview in subviews {
            if let match = subview.firstSubview(identifiedBy: identifier) { return match }
        }
        return nil
    }
}
