import InterfaceKit
import UIKit

/// Example content about Kaizōsha for every screen in the kit. A real app
/// writes its own; the kit only lays the words out.
@MainActor
enum KaizoshaExample {
    static let productName = "InterfaceKit"
    static let packageURL = "https://github.com/Kaizosha/InterfaceKit"

    // MARK: Start

    static let start = StartContent(
        headline: ["From Me", "Comes", "The Future."],
        subtitle: "kaizōsha designs and builds useful software for web and mobile - including open-source tools",
        primaryAction: .init(symbol: "square.grid.2x2", title: "Browse Components"),
        secondaryAction: .init(symbol: "pencil.and.outline", title: "Preferences"),
        byline: "\(productName) by",
        agreement: "By using \(productName), you agree to:",
        terms: .init(title: "Terms of Service", url: KaizoshaBrand.terms),
        privacy: .init(title: "Privacy Policy", url: KaizoshaBrand.privacy)
    )

    // MARK: Credits

    static let credits = CreditsContent.madeByKaizosha(paragraphs: [
        "**Kaizōsha** is a software company. We design and build useful software products for web and mobile platforms, including *open-source* tools.",
        "**InterfaceKit** is the interface Kaizōsha apps share: the mark, the opening, and the sheets around this one. It is drawn with *system glass* and *Metal*, and it is open source.",
        "Both are made by one person, kon (Kaizō Konpaku). Tap either name for ways to reach out.",
    ])

    // MARK: How to Use

    static let help = HelpContent(
        title: "How to Use",
        searchPrompt: "Search Help",
        sections: [
            .init(title: "Getting Started", topics: [
                .init(
                    id: "install",
                    question: "How do I add InterfaceKit to my app?",
                    answer: "In Xcode, choose File, then Add Package Dependencies, and enter \(packageURL). Add the InterfaceKit product to your app target, then import InterfaceKit. The kit needs iOS or iPadOS 26 or later."
                ),
                .init(
                    id: "opening",
                    question: "How do I open my app the way this one opens?",
                    answer: "Make a LaunchViewController with your StartContent and set it as your window’s root view controller. It plays the opening you choose (the mark, the arrows or the quotation marks), then shows the Kaizōsha mark above the Start sheet. Set its two action handlers to decide what the buttons do."
                ),
                .init(
                    id: "motion",
                    question: "Why does the app ask about motion?",
                    answer: "The light on the Kaizōsha mark follows the tilt of your device. Add NSMotionUsageDescription to your app’s Info.plist to explain this. Motion samples stay in memory and stop when the mark is off screen."
                ),
            ]),
            .init(title: "Using the Kit", topics: [
                .init(
                    id: "credits",
                    question: "How do I open Credits?",
                    answer: "Press and hold the Kaizōsha mark, above the Start sheet or at the bottom of Preferences. The mark travels into the Credits sheet and back out when you close it."
                ),
                .init(
                    id: "pull",
                    question: "What happens when I pull the Start sheet down?",
                    answer: "The mark is drawn up into the top of the screen as the sheet leaves, and the opening plays again. On an iPhone on its side Start fills the screen and stays put; turn it upright to pull it down. You can also drag the mark itself: it stretches, then springs back."
                ),
                .init(
                    id: "haptics",
                    question: "How do I turn haptics off?",
                    answer: "Open Preferences and choose Haptics. The opening animation, the logo and the sheets each have their own switch. Haptics are available on iPhone."
                ),
                .init(
                    id: "appearance",
                    question: "How do I keep the app light or dark?",
                    answer: "Open Preferences and choose Light, System or Dark under Appearance. The choice applies at once, including to sheets that are already open."
                ),
            ]),
            .init(title: "Kaizōsha", topics: [
                .init(
                    id: "products",
                    question: "What does Kaizōsha make?",
                    answer: "Together plays videos from your library with on-device captions and translation. Sekai is an offline-first globe package for SwiftUI, rendered with Metal. Hush is a macOS assistant for live audio, text and screen capture. TL;Pinch summarizes web pages in Safari on your device."
                ),
                .init(
                    id: "contact",
                    question: "How do I reach Kaizōsha?",
                    answer: "Write to contact@kaizosha.org for new work and to support@kaizosha.org for help with a product. For support, include the product, your device and app version, and steps to reproduce the problem."
                ),
            ]),
        ],
        expandedTopicIDs: ["install"]
    )

    // MARK: App Version

    static let version = VersionContent(
        subtitle: "What’s New in \(productName)",
        menuTitle: "App Version",
        searchPrompt: "Search What’s New",
        releases: [
            .init(version: "4.7.0", sections: [
                .init(title: "Sheets", features: [
                    .init(
                        id: "clearOnItsSide",
                        title: "Clear glass on its side",
                        detail: "On an iPhone on its side, rows in every sheet are clear glass instead of gray, and reach the same margins as the buttons above them."
                    ),
                    .init(
                        id: "stackedBars",
                        title: "One bar at a time",
                        detail: "On an iPad or an open iPhone Duo, a sheet's buttons fade as another sheet covers them."
                    ),
                ]),
            ]),
            .init(version: "4.6.0", sections: [
                .init(title: "Subscription", features: [
                    .init(
                        id: "subscriptionSheet",
                        title: "A sheet for plans",
                        detail: "An app's plans rise over its emblem. Pull them up and they take the emblem along to their headline, and each feature plays a scene beneath."
                    ),
                ]),
                .init(title: "Sheets", features: [
                    .init(
                        id: "recedingScreen",
                        title: "The screen behind steps back",
                        detail: "As a sheet reaches full height, the screen behind it moves back and darkens with your finger, also when that screen is not a sheet itself."
                    ),
                    .init(
                        id: "steadyChoices",
                        title: "Choices that hold still",
                        detail: "The words in a segmented control no longer flicker while its sheet changes height."
                    ),
                ]),
            ]),
            .init(version: "4.5.0", sections: [
                .init(title: "Sheets", features: [
                    .init(
                        id: "bottomBarActions",
                        title: "Answers in the bottom bar",
                        detail: "When something asks first, Cancel and the action stand in the bottom bar, in line with the bar of the page beneath."
                    ),
                    .init(
                        id: "glassNames",
                        title: "Names in glass",
                        detail: "Typing a name is clear glass throughout: the field, the close button and the checkmark, also while the keyboard is up."
                    ),
                ]),
            ]),
            .init(version: "4.4.1", sections: [
                .init(title: "Rows", features: [
                    .init(
                        id: "oneLineRows",
                        title: "One line a row",
                        detail: "Rows in Preferences, How to Use and What’s New keep their words on one line, as in Settings. Longer words end in an ellipsis, and wrap only at the largest text sizes."
                    ),
                ]),
            ]),
            .init(version: "4.4.0", sections: [
                .init(title: "On Its Side", features: [
                    .init(
                        id: "stackedOnItsSide",
                        title: "Stacked, never side by side",
                        detail: "Turned on its side, Start stays beneath the mark. On an iPhone, Start and Preferences are normal sheets that fill the screen, closed with their buttons rather than a pull."
                    ),
                ]),
                .init(title: "Credits", features: [
                    .init(
                        id: "draggableSignature",
                        title: "A signature you can pull",
                        detail: "Pull the signature at the end of Credits: it stays in its place and stretches toward your finger like elastic, then springs back when you let go."
                    ),
                ]),
            ]),
            .init(version: "4.3.0", sections: [
                .init(title: "Opening", features: [
                    .init(
                        id: "markOpening",
                        title: "An opening of its own",
                        detail: "The Kaizōsha mark glides up from below, through the middle and into the camera without stopping, then comes back down above Start."
                    ),
                ]),
            ]),
            .init(version: "4.2.0", sections: [
                .init(title: "Controls", features: [
                    .init(
                        id: "systemSegments",
                        title: "Segments as Safari has them",
                        detail: "Segmented choices are the system’s again: every choice as wide as the longest, with room on both sides of its words."
                    ),
                ]),
                .init(title: "Preferences", features: [
                    .init(
                        id: "appearanceOrder",
                        title: "Light, System, Dark",
                        detail: "Appearance puts System, the default, between Light and Dark."
                    ),
                ]),
            ]),
            .init(version: "4.1.0", sections: [
                .init(title: "Logo", features: [
                    .init(
                        id: "glassMark",
                        title: "The same mark on an emblem",
                        detail: "An app’s emblem can carry the Kaizōsha mark in glass, as it stands above Start."
                    ),
                ]),
            ]),
            .init(version: "4.0.0", sections: [
                .init(title: "Controls", features: [
                    .init(
                        id: "evenSegments",
                        title: "Room around every choice",
                        detail: "Segmented choices are as wide as their words, with the same room on both sides of each."
                    ),
                    .init(
                        id: "segmentActions",
                        title: "Action sheets like Start",
                        detail: "An action sheet’s buttons have a symbol and words, side by side when they fit."
                    ),
                ]),
                .init(title: "Search", features: [
                    .init(
                        id: "searchMicrophone",
                        title: "A microphone in search",
                        detail: "Search fields can listen for the words. In this example it types a sample instead."
                    ),
                ]),
                .init(title: "Logo", features: [
                    .init(
                        id: "appEmblem",
                        title: "An emblem of your own",
                        detail: "An app’s emblem can have the logo’s glass, light and pull."
                    ),
                ]),
            ]),
            .init(version: "3.4.2", sections: [
                .init(title: "Sheets", features: [
                    .init(
                        id: "stackedSheets",
                        title: "Sheets stack like cards",
                        detail: "The screen behind a full-height sheet darkens again, and the sheet’s glass stays clear."
                    ),
                ]),
            ]),
            .init(version: "3.4.1", sections: [
                .init(title: "Sheets", features: [
                    .init(
                        id: "clearGlass",
                        title: "Clear glass in every sheet",
                        detail: "Rows and buttons no longer turn gray in a sheet opened from a plain screen."
                    ),
                ]),
            ]),
            .init(version: "3.4.0", sections: [
                .init(title: "Sheets", features: [
                    .init(
                        id: "nameSheet",
                        title: "Names from Preferences",
                        detail: "A row in Preferences can ask for a name in a half-height sheet."
                    ),
                ]),
            ]),
            .init(version: "3.3.0", sections: [
                .init(title: "Sheets", features: [
                    .init(
                        id: "actionSheet",
                        title: "Questions in a half-height sheet",
                        detail: "An action sheet asks before something that can’t be undone, and a name sheet asks for a name."
                    ),
                    .init(
                        id: "systemDimming",
                        title: "What is behind a sheet is dimmed again",
                        detail: "A sheet opened from a plain screen stands out from it, as the system’s own do."
                    ),
                ]),
                .init(title: "Interface", features: [
                    .init(
                        id: "scrollHaptics",
                        title: "Scrolling has a feel",
                        detail: "A soft hum follows the page’s speed. The Haptics page turns it off."
                    ),
                ]),
            ]),
            .init(version: "3.2.2", sections: [
                .init(title: "Opening", features: [
                    .init(
                        id: "openingReveal",
                        title: "The opening gives way to the app",
                        detail: "The marks shrink away, and an app's own first screen is standing behind them."
                    ),
                ]),
            ]),
            .init(version: "3.1.0", sections: [
                .init(title: "Opening", features: [
                    .init(
                        id: "openingIntoApp",
                        title: "The opening can lead straight into an app",
                        detail: "An app that shows Start once can follow the opening with its own first screen from then on."
                    ),
                ]),
                .init(title: "Interface", features: [
                    .init(
                        id: "monoSwitch",
                        title: "Switches are in one color",
                        detail: "A switch that is on is black in light and gray in dark, not green."
                    ),
                    .init(
                        id: "playableMark",
                        title: "The mark you can pull about, in SwiftUI",
                        detail: "KaizoshaPlayableMark stretches and springs back as the mark above Start does."
                    ),
                ]),
            ]),
            .init(version: "3.0.1", sections: [
                .init(title: "Sheets", features: [
                    .init(
                        id: "standingHome",
                        title: "No glimpse of Start before a standing Home",
                        detail: "With Start set not to rise, the app’s own sheet opens above it in the same moment, so Start is not seen first."
                    ),
                ]),
            ]),
            .init(version: "3.0.0", sections: [
                .init(title: "The Kit", features: [
                    .init(
                        id: "kitName",
                        title: "The kit is named InterfaceKit",
                        detail: "The package and its module are InterfaceKit now, as CaptionKit is CaptionKit. Apps write import InterfaceKit."
                    ),
                    .init(
                        id: "signedCredits",
                        title: "One letter in every app",
                        detail: "Credits can be made with madeByKaizosha: the app writes Kon’s letter, and the title, signature, motto and ways to reach Kon are the same everywhere."
                    ),
                ]),
                .init(title: "Sheets", features: [
                    .init(
                        id: "sheetCrash",
                        title: "SwiftUI sheets no longer crash on a device",
                        detail: "A sheet opened with interfaceSheet could close the app on an iPhone while it was drawn. It no longer does."
                    ),
                    .init(
                        id: "standingSheet",
                        title: "An app can open with its Home already standing",
                        detail: "Start can be in place without rising, and a sheet can be presented above it without animation, so a returning person opens straight on the app’s own Home."
                    ),
                ]),
            ]),
            .init(version: "2.8.1", sections: [
                .init(title: "Sheets", features: [
                    .init(
                        id: "sheetBar",
                        title: "A sheet keeps its own bar",
                        detail: "A SwiftUI sheet opened from inside a navigation stack shows its own title, buttons and search, where VoiceOver finds them."
                    ),
                ]),
            ]),
            .init(version: "2.8.0", sections: [
                .init(title: "Preferences", features: [
                    .init(
                        id: "search",
                        title: "Search Preferences",
                        detail: "Preferences has the system’s search. It finds a row by its title, its value, its section, or words an app adds for it."
                    ),
                    .init(
                        id: "rows",
                        title: "More rows",
                        detail: "Rows and Controls shows the new value, selection and text field rows, and the action button."
                    ),
                ]),
                .init(title: "The Opening", features: [
                    .init(
                        id: "quotation",
                        title: "A second opening",
                        detail: "An app can open with two quotation marks that circle in and beat twice, in place of the arrows."
                    ),
                ]),
            ]),
            .init(version: "2.7.0", sections: [
                .init(title: "Credits", features: [
                    .init(
                        id: "kon",
                        title: "Kon's own hand",
                        detail: "Signed \"kon\", Made by Kaizōsha now writes itself in in Kon's rushed scrawl, drawn stroke by stroke in Metal. Tap a name in the note for a popover of ways to reach its owner."
                    ),
                ]),
            ]),
            .init(version: "2.6.0", sections: [
                .init(title: "Credits", features: [
                    .init(
                        id: "signed",
                        title: "Signed by hand",
                        detail: "Made by Kaizōsha can end with a signature that writes itself in with Metal ink as you reach it, and a line in spaced capitals at its foot."
                    ),
                ]),
            ]),
            .init(version: "2.5.3", sections: [
                .init(title: "Haptics", features: [
                    .init(
                        id: "smooth",
                        title: "A smooth hum under every drag",
                        detail: "Dragging a sheet or the mark plays one soft hum that swells with your speed and fades as you stop, instead of a row of taps, and it no longer goes quiet when you drag up and down for a while."
                    ),
                ]),
            ]),
            .init(version: "2.5.1", sections: [
                .init(title: "Haptics", features: [
                    .init(
                        id: "texture",
                        title: "Haptics keep up",
                        detail: "Drag a sheet or the mark as fast as you like and the texture keeps its beat to the end, from the very first drag, also with a thumb resting on the screen."
                    ),
                ]),
                .init(title: "Start", features: [
                    .init(
                        id: "halfturn",
                        title: "Turned straight over",
                        detail: "Turn an iPhone from one side straight over to the other: the mark moves to the side of the Dynamic Island and Start to the other side, and Start still pulls away."
                    ),
                ]),
            ]),
            .init(version: "2.5.0", sections: [
                .init(title: "Start", features: [
                    .init(
                        id: "turns",
                        title: "Start turns on iPhone",
                        detail: "Every device turns now, iPhone included: on its side, Start stands beside the mark. Close a sheet on its side and Start is already there, with no turn back upright."
                    ),
                ]),
            ]),
            .init(version: "2.4.1", sections: [
                .init(title: "Start", features: [
                    .init(
                        id: "duo",
                        title: "iPhone Duo turns folded",
                        detail: "A folded iPhone Duo turns like an open one, with Start beside the mark on its side. Other iPhones keep Start upright."
                    ),
                    .init(
                        id: "camera",
                        title: "The mark by the camera",
                        detail: "On its side, the mark stands where the camera or Dynamic Island is, and Start on the other side, so pulling Start away always draws the mark into it."
                    ),
                ]),
            ]),
            .init(version: "2.4.0", sections: [
                .init(title: "Start", features: [
                    .init(
                        id: "upright",
                        title: "Start stays upright on iPhone",
                        detail: "An iPhone keeps Start upright, while Preferences and the other sheets turn with it. An iPad and an unfolded iPhone Duo still turn."
                    ),
                    .init(
                        id: "arrows",
                        title: "Arrows on one line",
                        detail: "The opening's arrows travel along the diagonal from corner to corner and meet in the middle, upright or on its side."
                    ),
                ]),
                .init(title: "Sheets", features: [
                    .init(
                        id: "credits",
                        title: "The mark follows a drag",
                        detail: "Drag Credits away and the mark travels home with your finger."
                    ),
                    .init(
                        id: "taps",
                        title: "Steadier sheet taps",
                        detail: "The tap as a sheet opens or closes always plays, and plays as you let go of a sheet you drag away."
                    ),
                    .init(
                        id: "styles",
                        title: "Sheet Style",
                        detail: "Preferences, then Sheet Style, opens Preferences in each of UIKit's presentation styles."
                    ),
                ]),
            ]),
            .init(version: "2.3.0", sections: [
                .init(title: "Sheets", features: [
                    .init(
                        id: "placement",
                        title: "Sheets open normally",
                        detail: "Sheets opened from Start rise from the bottom of an iPhone and open as centered pages on an iPad or an unfolded iPhone Duo, upright or on its side. While an iPhone Duo is partly folded they stand at the right, where Start stands."
                    ),
                    .init(
                        id: "rotation",
                        title: "Start in every rotation",
                        detail: "Every device turns from iOS 27. On its side, Start stands beside the mark."
                    ),
                    .init(
                        id: "choices",
                        title: "Sheet Placement",
                        detail: "Browse Components, then Sheet Placement, chooses where sheets stand in each kind of window."
                    ),
                ]),
            ]),
            .init(version: "1.1", sections: [
                .init(title: "Rows", features: [
                    .init(
                        id: "entry",
                        title: "Text entry",
                        detail: "A glass panel for a few lines of typed text. It shows an example while empty, counts against its limit and grows from three lines to six."
                    ),
                ]),
                .init(title: "For Apps", features: [
                    .init(
                        id: "review",
                        title: "Rating prompt",
                        detail: "Apps can ask for an App Store rating after real use over several days, once for each version."
                    ),
                    .init(
                        id: "reset",
                        title: "Reset App restores everything",
                        detail: "An app’s own saved choices are restored together with appearance and haptics."
                    ),
                ]),
            ]),
            .init(version: "1.0", sections: [
                .init(title: "The Mark", features: [
                    .init(
                        id: "logo",
                        title: "The Kaizōsha logo in Metal",
                        detail: "Three system-glass pillars above 改造社, finished by refraction, elastic and singularity shaders. Drag the mark to stretch it and tilt your device to move its light."
                    ),
                    .init(
                        id: "credits",
                        title: "Made by Kaizōsha",
                        detail: "Press and hold the mark to open Credits. The mark travels into the sheet and returns when it closes."
                    ),
                ]),
                .init(title: "The Opening", features: [
                    .init(
                        id: "start",
                        title: "Start",
                        detail: "Two arrows meet, then the mark appears above a half-height sheet with a headline, two actions and the legal links. Pull the sheet down and the mark is drawn into the top of the screen."
                    ),
                ]),
                .init(title: "Sheets", features: [
                    .init(
                        id: "preferences",
                        title: "Preferences",
                        detail: "Sections of glass rows for status, pages, sheets, links, switches and appearance, with the mark beneath them."
                    ),
                    .init(
                        id: "help",
                        title: "How to Use",
                        detail: "Questions that open to their answers, with search in the bottom bar on iPhone."
                    ),
                    .init(
                        id: "version",
                        title: "App Version",
                        detail: "What each release added, with search. When there is more than one release, tap the version in the title to choose another."
                    ),
                ]),
            ]),
        ],
        expandedFeatureIDs: ["entry"]
    )

    // MARK: Preferences

    static func preferences() -> PreferencesContent {
        PreferencesContent(
            title: "Preferences",
            sections: [
                .init(title: KaizoshaBrand.name, rows: [
                    .status(
                        symbol: "checkmark.seal",
                        title: "InterfaceKit Is Ready",
                        detail: "Every screen in this app comes from the InterfaceKit package.",
                        identifier: "preferences.status"
                    ),
                ]),
                .init(title: "Make It Yours", rows: [
                    .toggle(
                        title: "Logo Haptics",
                        identifier: "preferences.logoHaptics",
                        isOn: { InterfaceHaptics.isEnabled(.logo) },
                        onChange: { InterfaceHaptics.setEnabled($0, for: .logo) }
                    ),
                    .note("A switch row. This one turns the texture of the mark on or off."),
                    .value(title: "Kit Version", identifier: "preferences.kitVersion") { InstalledVersion.version }
                        .keywords("package release number"),
                    .link(
                        title: "Sheet Style",
                        value: ExampleSheetStyle.chosen.title,
                        destination: .pushedPage,
                        identifier: "preferences.sheetStyle"
                    ) { preferences in
                        preferences.navigationController?.pushViewController(SheetStyleViewController(), animated: true)
                    },
                    .note("How Preferences opens from Start: try each style UIKit offers."),
                ]),
                .appearance(footer: "Use your device’s appearance, or keep \(productName) light or dark."),
                // Haptics appears here on iPhone only; System Settings is always there.
                .system(hapticsNote: "Choose where \(productName) uses haptic feedback. These choices stay on this device."),
                .init(title: "Get Help", rows: [
                    .help(help),
                    .external(title: "Kaizōsha on GitHub", url: KaizoshaBrand.github, identifier: "preferences.github"),
                ]),
                .init(title: "About", rows: [
                    .version(title: "App Version", content: version),
                    .webPage(title: "Terms of Service", url: KaizoshaBrand.terms, identifier: "preferences.terms"),
                    .webPage(title: "Privacy Policy", url: KaizoshaBrand.privacy, identifier: "preferences.privacy"),
                ]),
            ],
            credits: credits,
            searchPrompt: "Search Preferences"
        )
    }
}
