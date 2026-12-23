# InterfaceKit

The interface Kaizōsha apps share, taken from TL;Pinch: the Metal logo, the opening with its Start sheet, and the Preferences, Credits, How to Use and App Version sheets. The kit lays the screens out and moves them; your app supplies the words.

| | |
|---|---|
| Package and module | `InterfaceKit` |
| Platforms | iOS and iPadOS 26 or later |
| Interface | UIKit; the logo is system glass with Metal shaders |
| Language mode | Swift 6 |
| Tools | Xcode 27 |
| Dependencies | None |
| Languages | The kit's own words are in English and 22 translations |

## Add it to your app

In Xcode choose **File › Add Package Dependencies** and enter:

```
https://github.com/Kaizosha/InterfaceKit
```

Choose version **4.6.0** or later and add the **InterfaceKit** product to your app target.

The repository is private and for Kaizōsha's own apps. Xcode needs a GitHub account with access to the Kaizosha organization (Settings, Accounts) to fetch it.

Add `NSMotionUsageDescription` to your Info.plist. The light on the logo follows the tilt of the device.

## Open your app with it

```swift
import InterfaceKit
import UIKit

let start = StartContent(
    headline: ["From Me", "Comes", "The Future."],
    subtitle: "kaizōsha designs and builds useful software for web and mobile",
    primaryAction: .init(symbol: "square.grid.2x2", title: "Browse Components"),
    secondaryAction: .init(symbol: "pencil.and.outline", title: "Preferences"),
    byline: "InterfaceKit by",
    agreement: "By using InterfaceKit, you agree to:",
    terms: .init(title: "Terms of Service", url: KaizoshaBrand.terms),
    privacy: .init(title: "Privacy Policy", url: KaizoshaBrand.privacy)
)

let launch = LaunchViewController(content: start, opening: .arrows(accessibilityLabel: "InterfaceKit"))
launch.onSecondaryAction = { start in
    start.presentInterfaceSheet(root: PreferencesViewController(content: preferences))
}
window.rootViewController = launch
```

Two arrows travel in along the window's diagonal from opposite corners and meet at its center, then the mark appears with the Start sheet beneath it. `.mark` is the mark's own opening instead: it travels from below the window, through the middle and on up into the camera or Dynamic Island in one smooth journey that only slows as it passes the middle, growing a little and keeping its shape, to come back down above Start as the sheet rises. `.quotation` brings in two quotation marks, for an app about speech. Every device turns, iPhone included, and Start stays beneath the mark however it is held, never beside it. On an iPhone on its side, Start and the sheets above it are normal sheets that fill the screen, with nothing resized; as such sheets do, they are not pulled down there, and Start pulls away again once the iPhone is upright. Only a partly folded iPhone Duo puts the mark and Start on either side of its fold. Before iOS 27 an iPhone keeps Start upright and turns only for the sheets opened above it. Pulling the sheet down draws the mark into the camera or Dynamic Island when one is showing, and plays the opening again. Dragging the mark stretches it. The mark in Preferences opens Credits when held, and travels into that sheet; dragging Credits away carries it back with your finger. The signature at the end of Credits stretches toward your finger like elastic when pulled, and springs back when let go.

### Where sheets stand

To show Start once, set `launch.onOpeningFinished` from then on. It is called in place of raising Start. `reveal` puts the app's own first screen in the window while the marks shrink away above it; use `presentInterfaceSheet` instead for a first screen that is a sheet:

```swift
launch.onOpeningFinished = { launch in launch.reveal(home) }
```

Sheets opened above Start follow `launch.sheetPlacement`, one style for each kind of window. The standard needs no code, and opens sheets normally:

| Window | Standard | Looks like |
|---|---|---|
| `compact`: an iPhone or a folded iPhone Duo | `.withStart` | Rises from the bottom where Start does, leaving Start its size; on an iPhone on its side it fills the screen |
| `regular`: an iPad, an unfolded iPhone Duo, or a large iPhone on its side | `.page` | A centered page; on an iPhone on its side it fills the screen |
| `beside`: no longer used, as Start stays beneath the mark on its side | `.page` | |
| `folded`: an iPhone Duo partly folded (iOS 27.1) | `.trailing` | At the right with Start, full height, clear of the fold |

Change one window, or all of them, and the open sheets move at once:

```swift
launch.sheetPlacement.regular = .form        // a centered form on an iPad
launch.sheetPlacement = .always(.page)       // a centered page everywhere
```

The styles are `.withStart`, `.page`, `.form`, `.leading` and `.trailing`. In the example app, **Browse Components > Sheet Placement** tries each one, and **Preferences > Sheet Style** opens Preferences in each of UIKit's presentation styles to compare them.

On an iPad a page sheet is a page wide, with a margin at each side and below, as iPadOS draws every page sheet; only an iPhone's sheets reach the edges of the screen.

## What is in the kit

| Component | Type | You supply |
|---|---|---|
| Kaizōsha logo | `KaizoshaLogoView` (drag, light, haptics), `KaizoshaMarkView` (artwork only) | Nothing |
| Opening and Start | `LaunchViewController`, `StartViewController` | `StartContent`, `LaunchOpening` |
| Preferences | `PreferencesViewController` | `PreferencesContent` of sections and `PreferencesRow`s |
| Made by Kaizōsha | `CreditsViewController` | `CreditsContent` |
| How to Use | `HelpViewController` | `HelpContent` |
| App Version | `VersionViewController` | `VersionContent` |
| Haptics | `HapticsViewController`, `InterfaceHaptics` | Nothing |
| Appearance | `InterfaceAppearance`, `AppearancePreference` | Nothing |
| Rating prompt | `ReviewPrompt`, `ReviewRequester`, `PreferencesRow.rate` | Your own count of uses and active days |
| Sheets | `presentInterfaceSheet(root:)`, `presentWebPage(_:)`, `SheetViewController`, `SheetNavigationController` | Your view controller |
| Building blocks | `SettingsPageViewController`, `SearchablePageViewController`, `SettingsSectionView`, `GlassRowButton`, `GlassSwitchRow`, `GlassSegmentedRow`, `GlassTextEntryRow`, `DisclosureRowView`, `GlassPanel`, `SupportingTextView`, `SegmentActionControl`, `LinkControl` | Titles and actions; a row's words stay on one line, as in Settings, and wrap only at the accessibility text sizes |

Preferences rows cover the common cases:

```swift
let preferences = PreferencesContent(
    title: "Preferences",
    sections: [
        .appearance(footer: "Use your device’s appearance, or keep MyApp light or dark."),
        .system(),
        .init(title: "Get Help", rows: [.help(help)]),
        .init(title: "About", rows: [
            .version(title: "App Version", content: version),
            .webPage(title: "Privacy Policy", url: KaizoshaBrand.privacy, identifier: "preferences.privacy"),
        ]),
    ],
    credits: credits
)
```

`.appearance()` and `.system()` are sections the kit fills in, in its own translated words. System holds what the device supports: Haptics on iPhone only, then System Settings.

Credits paragraphs use `**bold**` and `*italic*`. Credits written by one person can carry a `signature`, which a Metal shader writes in by hand as it comes into view ("kon" in Kon's own rushed hand), and a `footer`, a short line such as a motto, set in spaced capitals at the foot of the sheet. Present every kit screen with `presentInterfaceSheet(root:)` so it gets the sheet haptics and a close button that works.

Appearance and haptics choices are saved in `UserDefaults.standard`. Set `InterfacePreferences.defaults` before showing any interface to keep them somewhere else, such as an app group.

### Your app's page in the Settings app

Copy `Example/Resources/Settings.bundle` into your app and change the app name in its footers. It shows Appearance, the haptics switches (on iPhone only), the installed version and Reset App, using the keys in `InterfacePreferences.SettingsKey`. Call `InterfacePreferences.synchronizeWithSystemSettings()` at launch and each time a scene becomes active.

## Start a new app

```sh
python3 Scripts/new-app.py "My App" org.kaizosha.MyApp
```

makes `../MyApp`: a Kaizōsha app for iPhone and iPad that opens with the arrows, the mark and Start, has Preferences, How to Use, App Version and Credits, its UI tests, and a `ship.json`. Its Xcode project is generated from `app.json`. Write its words in `App/AppContent.swift` and replace the icon in `Resources/`.

## Ship an app

From an app's repository, with this kit checked out beside it:

```sh
python3 ../InterfaceKit/Scripts/ship.py check    # what would ship, and whether it can
python3 ../InterfaceKit/Scripts/ship.py bump     # next build number; commit and push it
python3 ../InterfaceKit/Scripts/ship.py all      # archive, upload, What to Test, TestFlight groups
```

It ships only a clean checkout that is pushed, takes What to Test from `Docs/WHAT-TO-TEST.md`, and chooses the build for the App Store version when one of that number is still being prepared. It never submits for App Review. The App Store Connect key stays in `~/.appstoreconnect/` (see `Scripts/asc.py`).

## For AI coding agents

[`AGENTS.md`](AGENTS.md) is the design guide: which component to use for what, the order of Preferences sections, and what not to build by hand. Agents working in this repository read it by themselves. In an app that uses the package, add this line to the app's own `AGENTS.md` or `CLAUDE.md` so they follow it there too:

```
This app's interface is built with InterfaceKit. Before adding or changing any screen, read AGENTS.md in that package (https://github.com/Kaizosha/InterfaceKit/blob/main/AGENTS.md) and follow it.
```

## Layout

| Folder | Contents |
|---|---|
| `Sources/InterfaceKit/Logo` | The mark, its shaders' SwiftUI host, drag, lighting, haptics and the flight into Credits. |
| `Sources/InterfaceKit/Start` | The openings (arrows, quotation marks, the mark), the mark above Start, the Start sheet and its motion. |
| `Sources/InterfaceKit/Screens` | Preferences, Haptics, Credits, How to Use, App Version and their content types. |
| `Sources/InterfaceKit/Sheets` | Sheet presentation, travel haptics and the web page sheet. |
| `Sources/InterfaceKit/Interface` | Layout constants, glass rows, pages and controls. |
| `Sources/InterfaceKit/Motion` | Frame animation, timing curves and the immediate pan gesture. |
| `Sources/InterfaceKit/Support` | Saved choices, installed version, brand facts, strings and the hum under a drag. |
| `Sources/InterfaceKit/Resources` | `KaizoshaLogo.metal` and the string catalog. |
| `Tests/InterfaceKitTests` | Unit tests for motion, geometry, markup, saved choices and screens. |
| `Example` | The example app, its UI tests and its generated Xcode project. |
| `Template` | The app `Scripts/new-app.py` makes. |
| `Scripts` | The example project generator, the verifier, `new-app.py`, `ship.py` and `asc.py`. |

## Run the example

Open `Example/InterfaceKit.xcodeproj`, choose the **InterfaceKit** scheme and an iPhone or iPad, and run. The app opens the way a Kaizōsha app does, with example content about Kaizōsha. **Browse Components** lists each component on its own; the pencil opens Preferences.

To install on your own device, select it as the destination and run. The project signs with the Kaizōsha team; change the team under Signing & Capabilities if you are not on it.

To send a build to TestFlight, write `Example/WHAT-TO-TEST.md`, then `python3 Scripts/ship.py bump`, commit and push, and `python3 Scripts/ship.py all`, as for any app.

The project is generated. After adding or removing files under `Example/`, run:

```sh
python3 Scripts/generate-example-project.py
```

## Check your work

```sh
xcrun simctl list devices available     # pick a simulator ID
Scripts/verify.sh SIMULATOR_ID
```

This runs the package's unit tests and the example's UI tests, and prints where the results and screenshots are. The tests do not cover how the logo looks, how haptics feel, or device-motion lighting; check those on an iPhone.

## License

[MIT](LICENSE). Developed by Kaizōsha and Kaizō Konpaku.
