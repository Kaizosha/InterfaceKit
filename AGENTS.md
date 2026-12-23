# InterfaceKit: design guide for AI agents

This package is the interface every Kaizōsha app shares. If you are building or changing a screen in an app that depends on it, follow this guide. If you are changing the package itself, also read "Working on the package" at the end.

## The rule

Use the kit's screens and rows. Do not rebuild them, restyle them, or write a SwiftUI look-alike. The app supplies words and actions through the content types; the kit owns layout, glass, motion and haptics.

## Which piece to use

| The app needs | Use | Do not |
|---|---|---|
| The first screen | `LaunchViewController(content:opening:)` as the window's root | Write a splash or onboarding screen |
| Settings | `PreferencesViewController(content:)` | Build a `UITableView` or SwiftUI `Form` |
| About / credits | `CreditsViewController(content:)`, opened by holding the mark in Preferences; `signature` and `footer` for a personal note, `contact` (such as `KaizoshaBrand.founder`) for a name that opens ways to reach its owner | Add an About row or screen; open it from the mark on Start; draw a signature yourself; build your own contact menu |
| Help / FAQ | `HelpViewController(content:)` via `PreferencesRow.help` | Link to a web FAQ |
| Release notes | `VersionViewController(content:)` via `PreferencesRow.version` | Show an alert with what's new |
| A page of your own | Subclass `SettingsPageViewController` (or `SearchablePageViewController` for search) and fill `contentStack` with `SettingsSectionView`s | Lay out a scroll view by hand |
| Any sheet | `presentInterfaceSheet(root:)`; close with `dismissInterfaceSheet()` | Call `present(_:animated:)` directly: it skips the sheet haptics |
| A question before something that can't be undone | `interfaceActionSheet(isPresented:)`, or `presentInterfaceActionSheet(_:)` from UIKit | A `confirmationDialog`, or an alert with a destructive button |
| A name, typed in | `interfaceNameSheet(isPresented:)`, or `presentInterfaceNameSheet(_:)` from UIKit | An alert with a text field |
| Choosing several rows | `InterfaceSelectionMark` at the start of each row, with the `isSelected` trait on the row | A checkmark of your own |
| The feel of scrolling, in SwiftUI | `interfaceScrollHaptics()` on the `ScrollView`, `List` or `Form`; the kit's own pages have it | A generator fired from scroll offsets |
| A web page | `presentWebPage(_:)` | Open Safari, unless the row is marked `.externalApplication` |
| A tappable row | `GlassRowButton` with the right `RowDestination` | A plain `UIButton` or a custom cell |
| On/off | `GlassSwitchRow` | A bare `UISwitch` |
| Two to four short choices | `GlassSegmentedRow`; `InterfaceSegmentedPicker` in SwiftUI (`.controlSize(.large)` above a large button). Both are the system's control, every choice as wide as the longest with room around its words, as in Safari. `EvenSegmentedControl` only where words differ so much in length that equal segments cramp one | A menu or a list of checkmarks; a bare segmented `Picker`, which sits tight against its longest word |
| A few lines of typed text | `GlassTextEntryRow` | A bare `UITextView` or a text field in a row |
| A fact with no action | `GlassValueRow`, or `PreferencesRow.value` | A disabled button |
| One choice from a list | `SelectionPageViewController` with `SelectionOption`s (`GlassSelectionRow` on a page of your own); `PreferencesRow.menu` for a short menu | A picker wheel or a table of checkmarks |
| One line of typed text, or a password | `GlassTextFieldRow` | A bare `UITextField` |
| A page's main action | `ActionButton` | A custom filled button |
| An action drawn like Start's, a symbol and its words | `SegmentActionControl`, or `InterfaceSegmentAction` in SwiftUI | A glass button styled to look like one |
| A microphone in search | `SearchDictation.listen`, set once at launch; the kit's search fields then show it, and `.searchable` with `interfaceSearchDictation()` | `searchDictationBehavior`, which shows nothing outside Apple's apps; a microphone button of your own |
| Search in Preferences | `PreferencesContent(searchPrompt:)`, with `row.keywords("…")` for extra words | A search field of your own |
| A haptic choice of your own | `InterfaceHaptics.appKinds`, read with `InterfaceHaptics.isEnabled(_:)` | A switch and a defaults key of your own |
| A different opening | `LaunchOpening.mark(accessibilityLabel:)`, `.quotation` or `.arrows` | An animation of your own before Start |
| A screen written in SwiftUI | `interfaceSheet(isPresented:)` to present it, `InterfaceHostingController` from UIKit, `dismissInterfaceSheet` to close it, `interfaceSearch` for search, `InterfaceScreen` to show a kit screen inside it, `KaizoshaMark` for the mark | SwiftUI's `sheet`, which skips the sheet haptics and placement; a search field of your own |
| Plans to subscribe to | `SubscriptionSheet(content:store:isSubscribed:emblem:scene:)`, presented with `interfaceSheet` | StoreKit's `SubscriptionStoreView`, which keeps every drag to itself so the sheet can't be pulled up by it; a paywall of your own |
| Asking for a rating | `ReviewRequester`, scheduled from Start; a `PreferencesRow.rate` row under Get Help | Call `requestReview` at launch or after a tap |
| Text under a row | `SupportingTextView` | A label inside the glass |
| The Kaizōsha logo | `KaizoshaLogoView` (interactive) or `KaizoshaMarkView` (still) | An image of the logo |
| An app's own emblem with the logo's feel | `KaizoshaLogoView(size:label:identifier:artwork:)`, with `KaizoshaMarkArtwork` to badge it (`pillars: .glass` for the mark as it stands above Start) | A shader or gesture of your own |

## Preferences: section order

Keep this order. Leave out a section the app has no use for, but do not reorder or rename them.

1. **The app's main status**, if it has one: a single `.status` row.
2. **Make It Yours**: the app's own personalization pages and switches.
3. **Appearance**: `PreferencesSection.appearance(footer:)`. Always the segmented Light, System, Dark control, with System the default. An app's Settings.bundle lists them in the same order.
4. **System**: `PreferencesSection.system()`. The kit fills it: Haptics on iPhone only, then System Settings last. Put a row here only if it is about the device or the Settings app. Never add Haptics yourself and never check the device idiom yourself.
5. **Get Help**: How to Use first, then rating or support links.
6. **About**: App Version first, then Terms of Service, then Privacy Policy.

The Kaizōsha mark sits beneath the last section (`showsLogo`, on by default) and opens Credits when held. Pass `credits`.

## Words

- Section titles and row titles use title case: "Make It Yours", "App Version".
- Supporting text is a full sentence that says what the row does.
- Row titles never end with a chevron, arrow or ellipsis; the `RowDestination` draws the symbol.
- Use `Strings` the kit already translates through `.appearance()` and `.system()` instead of writing "Appearance", "System", "Haptics" or "System Settings" again.

## Saved choices and the Settings app

- Read and write appearance and haptics only through `InterfaceAppearance` and `InterfaceHaptics`.
- Before any haptic of your own, check `InterfaceHaptics.isEnabled(_:)` for the closest kind.
- If the app saves choices of its own, set `InterfacePreferences.resetAppChoices` so Reset App restores them too.
- Call `InterfacePreferences.synchronizeWithSystemSettings()` in `application(_:didFinishLaunchingWithOptions:)` and in `sceneDidBecomeActive(_:)`.
- The app's `Settings.bundle` is a copy of `Example/Resources/Settings.bundle` with the app's name in the footers. Its keys must stay equal to `InterfacePreferences.SettingsKey`. Rows that only some devices support carry `SupportedUserInterfaceIdioms`, as the haptics switches do.

## Always

- UIKit, iOS 26, Swift 6. System glass only (`UIGlassEffect`, `GlassPanel`); no custom blur, gradient or shadow behind rows.
- Never let the system dim behind a sheet, and never loosen a test that measures its glass. While the system may dim, it draws all glass in the sheet flat gray, even with its dimming hidden. `SheetShield` does the rest of dimming's work and darkens the screen behind a sheet itself, only once the sheet is tall enough to be opaque. This came back once, in 3.3.0. A sheet with a text field rests at half and full height, never at half alone: while the keyboard holds up a sheet that has no full height, the system dims behind it whatever it was told.
- Everything that scrolls fades softly under its bars. Kit sheets set it for the SwiftUI content they hold; a UIKit scroll view of your own sets `topEdgeEffect.style` and `bottomEdgeEffect.style` to `.soft`.
- Colors are `.label`, `.secondaryLabel` and the system backgrounds. No brand tint: the kit sets the window tint to `.label`.
- Fonts come from `InterfaceFont.scaled(_:)` so Dynamic Type works. Spacing comes from `InterfaceLayout`.
- Every control gets an `accessibilityIdentifier` in the form `screen.element`, like `preferences.haptics`.
- Respect Reduce Motion; the kit's own screens already do.
- The status bar is hidden during the opening and on Start, and shown while any other sheet is open. `LaunchViewController` does this; do not override it in the app. An app that should never show it sets `launch.keepsStatusBarHidden = true` and `UIStatusBarHidden` in its Info.plist; every kit sheet then keeps it hidden too, also in the side bar an iPhone Duo gives sheets on its outer display.
- Never disable the vertical bar (`preferredVerticalBarBehavior`). On iPhone Duo it holds the status items and the camera at the side; disabled, the camera's band runs across the top and no sheet can rise past it. Hide things with the visibility APIs instead.
- Landscape and folding: from iOS 27 `LaunchViewController` keeps Start beneath the mark however the device is held, never beside it; on an iPhone on its side Start and the sheets above it are normal sheets that fill the screen. Only a partly folded iPhone Duo puts Start beside the mark, one on each side of the fold, the mark on the camera's side. It keeps both clear of the fold and the camera, and draws the mark into the camera or Dynamic Island when one is showing. Every device turns, iPhone included, folded or open; never keep Start upright in the app. Before iOS 27 an iPhone keeps Start upright and turns only for a sheet above it. List portrait and both landscape orientations in the app's Info.plist and leave the choice to the kit. An iPhone, a folded iPhone Duo included, never turns an app upside down; that is the system's rule.
- Open sheets with `presentInterfaceSheet`. A sheet opened from another kit sheet leaves the one beneath at its size and stands as `launch.sheetPlacement` says for the window. The standard opens it normally: from the bottom of an iPhone where Start rises (`compact`, `.withStart`), and as a centered page on an iPad or an unfolded iPhone Duo, upright or on its side (`regular`, `.page`); on an iPhone on its side every sheet fills the screen. Only while an iPhone Duo is partly folded (`folded`, `.trailing`) does it stand at the right where Start stands, clear of the fold. Change a window's style (`.withStart`, `.page`, `.form`, `.leading`, `.trailing`) or every window's with `.always(_:)`; never place kit sheets by hand or by device.
- Find room with the window's size, safe areas and `UIView.reservedRegions(kind:)`, never with device names, screen sizes or `UIHingeInteraction`. Read reserved regions during layout, so the system lays out again when they change.
- Two controls side by side must share a center line. `SegmentActionControl` keeps its toolbar aligned; call `keepAligned()` from a screen's `viewDidLayoutSubviews` when you add one.

## Starting an app

Make every new Kaizōsha app with the kit's template, never from Xcode's:

```sh
python3 ../InterfaceKit/Scripts/new-app.py "My App" org.kaizosha.MyApp
```

It makes the folder beside the kit with the opening, Start, Preferences, How to Use, App Version and Credits wired up, every orientation listed, a privacy manifest, a Settings page for appearance and haptics, UI tests for the kit's rules, an `AGENTS.md` that points here, and a `ship.json`. The Xcode project is generated from `app.json` by the app's `Scripts/generate-project.py`; the status bar is one switch there (`statusBarHidden`). Then write the words in `App/AppContent.swift` and say what Start's buttons open in `App/SceneDelegate.swift`.

## Shipping

Every Kaizōsha app ships with `Scripts/ship.py`, run from the app's repository with its `ship.json`:

```sh
python3 ../InterfaceKit/Scripts/ship.py bump     # next build number; commit and push
python3 ../InterfaceKit/Scripts/ship.py all      # check, archive, upload, TestFlight
```

- Only a clean checkout whose HEAD is pushed ships, so every TestFlight build is a commit on `main`. A build number is used once.
- Before shipping: a CHANGELOG entry, What to Test in `Docs/WHAT-TO-TEST.md` (at most 4,000 characters, steps a tester can follow), the version's What's New in the app's App Version sheet, and the app's checks passing on an iPhone and an iPad simulator.
- `ship.py` archives into Xcode's Organizer, runs the app's own verifier on the archived app when `ship.json` names one, uploads with the build number unchanged, waits for processing, fills What to Test, adds the build to the TestFlight groups and chooses it for the App Store version of the same number when that version can still be edited.
- It never submits for App Review, expires builds or changes the App Store listing. Those wait for the person who owns the app.
- App Store Connect keys stay on the Mac: `~/.appstoreconnect/config.json` holds the key and issuer ids, `~/.appstoreconnect/private_keys/` the `.p8`. `Scripts/asc.py` is a small client for anything else the API does.

## Reference

`Example/Sources/Brand/KaizoshaExample.swift` is a complete, correct set of content for every screen. `Example/Sources/App/SceneDelegate.swift` shows the wiring. Copy their shape.

## Working on the package

- Run `Scripts/verify.sh SIMULATOR_ID` before saying a change works. It runs the unit tests and the example's UI tests.
- The example Xcode project is generated. Edit `Scripts/generate-example-project.py` and run it; never edit `project.pbxproj`.
- New words the kit shows go in `Sources/InterfaceKit/Resources/Localizable.xcstrings` with every existing language filled in.
- A new component gets a page or row in the example's catalog and a line in the table above.
- A release: a CHANGELOG entry, the example's What's New and its build number (`python3 Scripts/ship.py bump`), a tag with the version, then raise the version the apps require. The example ships like any app: `Example/WHAT-TO-TEST.md`, then `python3 Scripts/ship.py all`.
- `Template/` is the app `Scripts/new-app.py` makes. Change it with the kit, and check it by making an app and running that app's UI tests on an iPhone and an iPad simulator.
