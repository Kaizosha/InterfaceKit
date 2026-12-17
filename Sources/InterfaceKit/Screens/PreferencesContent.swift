import UIKit

/// What the Preferences sheet shows: titled sections of glass rows, and the
/// Kaizōsha mark beneath them.
public struct PreferencesContent {
    /// The navigation title, for example "Preferences".
    public var title: String
    public var sections: [PreferencesSection]
    /// What pressing and holding the mark at the bottom opens. `nil` leaves
    /// the mark there to play with but opens nothing.
    public var credits: CreditsContent?
    /// Whether the Kaizōsha mark sits beneath the last section.
    public var showsLogo: Bool
    /// The words in the search field, for example "Search Preferences". With
    /// a prompt, Preferences has the system's search: it keeps the rows whose
    /// title, value, section or `keywords` hold every word typed, each with
    /// the notes beneath it. `nil` leaves search out.
    public var searchPrompt: String?

    public init(
        title: String,
        sections: [PreferencesSection],
        credits: CreditsContent? = nil,
        showsLogo: Bool = true,
        searchPrompt: String? = nil
    ) {
        self.title = title
        self.sections = sections
        self.credits = credits
        self.showsLogo = showsLogo
        self.searchPrompt = searchPrompt
    }
}

public struct PreferencesSection {
    public var title: String
    /// Supporting copy beneath the whole section.
    public var footer: String?
    public var rows: [PreferencesRow]

    public init(title: String, footer: String? = nil, rows: [PreferencesRow]) {
        self.title = title
        self.footer = footer
        self.rows = rows
    }
}

public extension PreferencesSection {
    /// The Appearance section: Light, System and Dark, in the kit's own words, with System chosen until a person
    /// chooses otherwise.
    /// - Parameter footer: A line beneath the control, naming your app.
    static func appearance(footer: String? = nil) -> PreferencesSection {
        PreferencesSection(title: Strings.localized("Appearance"), footer: footer, rows: [.appearance()])
    }

    /// The System section, in the kit's own words. It holds what this device
    /// supports and leaves out what it does not: Haptics is there only on
    /// iPhone, which has the haptic engine those choices control. System
    /// Settings, which opens the app's page in the Settings app, is always last.
    ///
    /// - Parameters:
    ///   - hapticsNote: A line beneath the switches on the Haptics page.
    ///   - rows: Rows of your own, placed above System Settings.
    @MainActor
    static func system(hapticsNote: String? = nil, rows: [PreferencesRow] = []) -> PreferencesSection {
        var all: [PreferencesRow] = []
        if InterfaceHaptics.isSupported {
            all += [
                .haptics(title: Strings.localized("Haptics"), note: hapticsNote),
                .note(Strings.localized("Turn haptic feedback on or off.")),
            ]
        }
        all += rows
        all.append(.systemSettings(title: Strings.localized("System Settings")))
        return PreferencesSection(title: Strings.localized("System"), rows: all)
    }
}

/// One thing in a Preferences section.
public indirect enum PreferencesRow {
    /// A still glass row that reports a state: a symbol, a title, and a
    /// sentence beneath it. VoiceOver reads the three as one element.
    case status(symbol: String, title: String, detail: String, identifier: String)
    /// A glass row that does something when tapped. The action receives the
    /// Preferences screen, to push onto or present from.
    case link(
        title: String,
        value: String? = nil,
        destination: RowDestination,
        identifier: String,
        action: @MainActor (UIViewController) -> Void
    )
    /// Supporting copy beneath the row above it.
    case note(String)
    /// The Light, System and Dark control. It saves and applies the choice.
    case appearance(identifier: String = "preferences.appearance")
    /// A switch. `isOn` is read whenever Preferences refreshes, and so is
    /// `isEnabled`: a switch that cannot be used now is dimmed and still.
    case toggle(
        title: String,
        identifier: String,
        isEnabled: (@MainActor () -> Bool)? = nil,
        isOn: @MainActor () -> Bool,
        onChange: @MainActor (Bool) -> Void
    )
    /// A still glass row that shows a fact: a title and its value, such as a
    /// count. `value` is read whenever Preferences refreshes.
    case value(title: String, identifier: String, value: @MainActor () -> String)
    /// A glass row that opens a menu of choices where it is tapped. `value`
    /// and `menu` are read whenever Preferences refreshes.
    case menu(title: String, identifier: String, value: @MainActor () -> String, menu: @MainActor () -> UIMenu)
    /// A row with more words for search to find it by, such as what it
    /// controls or what it used to be called. They are never shown.
    case keywords(String, PreferencesRow)
    /// Any view of your own, placed as a row.
    case custom(@MainActor () -> UIView)
}

public extension PreferencesRow {
    /// Adds words for search to find this row by. They are never shown.
    func keywords(_ words: String) -> PreferencesRow { .keywords(words, self) }

    /// Pushes a page onto Preferences.
    static func page(
        title: String,
        value: String? = nil,
        identifier: String,
        make: @escaping @MainActor () -> UIViewController
    ) -> PreferencesRow {
        .link(title: title, value: value, destination: .pushedPage, identifier: identifier) { presenter in
            presenter.navigationController?.pushViewController(make(), animated: true)
        }
    }

    /// Presents a screen in a sheet above Preferences.
    static func sheet(
        title: String,
        value: String? = nil,
        identifier: String,
        make: @escaping @MainActor () -> UIViewController
    ) -> PreferencesRow {
        .link(title: title, value: value, destination: .sheet, identifier: identifier) { presenter in
            presenter.presentInterfaceSheet(root: make())
        }
    }

    /// Pushes the switches for launch, logo and sheet haptics.
    static func haptics(title: String, identifier: String = "preferences.haptics", note: String? = nil) -> PreferencesRow {
        .page(title: title, identifier: identifier) { HapticsViewController(note: note) }
    }

    /// Presents How to Use.
    static func help(_ content: HelpContent, identifier: String = "preferences.help") -> PreferencesRow {
        .sheet(title: content.title, identifier: identifier) { HelpViewController(content: content) }
    }

    /// Presents App Version, showing the installed version and build in the row.
    static func version(title: String, content: VersionContent, identifier: String = "preferences.version") -> PreferencesRow {
        .sheet(title: title, value: InstalledVersion.description, identifier: identifier) {
            VersionViewController(content: content)
        }
    }

    /// Shows a web page in a sheet, inside the app.
    static func webPage(title: String, url: URL, identifier: String) -> PreferencesRow {
        .link(title: title, destination: .webPage, identifier: identifier) { presenter in
            presenter.presentWebPage(url)
        }
    }

    /// Opens a link outside the app: the App Store, or another app.
    static func external(
        title: String,
        url: URL,
        destination: RowDestination = .externalApplication,
        identifier: String
    ) -> PreferencesRow {
        .link(title: title, destination: destination, identifier: identifier) { _ in
            UIApplication.shared.open(url)
        }
    }

    /// Opens the App Store at the app's page, ready to write a review.
    /// - Parameter appID: The app's numeric Apple ID, for example `6826432477`.
    static func rate(title: String, appID: String, identifier: String = "preferences.rate") -> PreferencesRow {
        .external(
            title: title,
            url: URL(string: "https://apps.apple.com/app/id\(appID)?action=write-review")!,
            destination: .appStore,
            identifier: identifier
        )
    }

    /// Opens this app's page in the Settings app.
    static func systemSettings(title: String, identifier: String = "preferences.systemSettings") -> PreferencesRow {
        .link(title: title, destination: .externalApplication, identifier: identifier) { _ in
            if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
        }
    }
}
