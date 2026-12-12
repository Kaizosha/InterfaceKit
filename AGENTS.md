# KaizoshaInterfaceKit: design guide for AI agents

This package is the interface every Kaizōsha app shares. If you are building or changing a screen in an app that depends on it, follow this guide. If you are changing the package itself, also read "Working on the package" at the end.

## The rule

Use the kit's screens and rows. Do not rebuild them, restyle them, or write a SwiftUI look-alike. The app supplies words and actions through the content types; the kit owns layout, glass, motion and haptics.

## Which piece to use

| The app needs | Use | Do not |
|---|---|---|
| The first screen | `LaunchViewController(content:opening:)` as the window's root | Write a splash or onboarding screen |
| Settings | `PreferencesViewController(content:)` | Build a `UITableView` or SwiftUI `Form` |
| About / credits | `CreditsViewController(content:)`, opened by holding the mark in Preferences | Add an About row or screen; open it from the mark on Start |
| Help / FAQ | `HelpViewController(content:)` via `PreferencesRow.help` | Link to a web FAQ |
| Release notes | `VersionViewController(content:)` via `PreferencesRow.version` | Show an alert with what's new |
| A page of your own | Subclass `SettingsPageViewController` (or `SearchablePageViewController` for search) and fill `contentStack` with `SettingsSectionView`s | Lay out a scroll view by hand |
| Any sheet | `presentInterfaceSheet(root:)`; close with `dismissInterfaceSheet()` | Call `present(_:animated:)` directly: it skips the sheet haptics |
| A web page | `presentWebPage(_:)` | Open Safari, unless the row is marked `.externalApplication` |
| A tappable row | `GlassRowButton` with the right `RowDestination` | A plain `UIButton` or a custom cell |
| On/off | `GlassSwitchRow` | A bare `UISwitch` |
| Two to four short choices | `GlassSegmentedRow` | A menu or a list of checkmarks |
| A few lines of typed text | `GlassTextEntryRow` | A bare `UITextView` or a text field in a row |
| Asking for a rating | `ReviewRequester`, scheduled from Start; a `PreferencesRow.rate` row under Get Help | Call `requestReview` at launch or after a tap |
| Text under a row | `SupportingTextView` | A label inside the glass |
| The Kaizōsha logo | `KaizoshaLogoView` (interactive) or `KaizoshaMarkView` (still) | An image of the logo |

## Preferences: section order

Keep this order. Leave out a section the app has no use for, but do not reorder or rename them.

1. **The app's main status**, if it has one: a single `.status` row.
2. **Make It Yours**: the app's own personalization pages and switches.
3. **Appearance**: `PreferencesSection.appearance(footer:)`. Always the segmented System, Light, Dark control.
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
- Colors are `.label`, `.secondaryLabel` and the system backgrounds. No brand tint: the kit sets the window tint to `.label`.
- Fonts come from `InterfaceFont.scaled(_:)` so Dynamic Type works. Spacing comes from `InterfaceLayout`.
- Every control gets an `accessibilityIdentifier` in the form `screen.element`, like `preferences.haptics`.
- Respect Reduce Motion; the kit's own screens already do.
- The status bar is hidden during the opening and on Start, and shown while any other sheet is open. `LaunchViewController` does this; do not override it in the app. An app that should never show it sets `launch.keepsStatusBarHidden = true` and `UIStatusBarHidden` in its Info.plist; every kit sheet then keeps it hidden too, also in the side bar an iPhone Duo gives sheets on its outer display.
- Never disable the vertical bar (`preferredVerticalBarBehavior`). On iPhone Duo it holds the status items and the camera at the side; disabled, the camera's band runs across the top and no sheet can rise past it. Hide things with the visibility APIs instead.
- Landscape and folding: from iOS 27 `LaunchViewController` puts Start beside the mark in any window wider than it is tall, keeps both clear of the fold and the camera, and draws the mark into the camera or Dynamic Island when one is showing. An iPad and an unfolded iPhone Duo turn. An iPhone keeps the opening and Start upright, while the sheets opened above Start turn with it, and turns Start upright again when the last one closes (`launch.keepsPhonesUpright`, on by default; turn it off only if the app wants Start beside the mark on an iPhone held on its side). List portrait and both landscape orientations in the app's Info.plist and leave the choice to the kit.
- Open sheets with `presentInterfaceSheet`. A sheet opened from another kit sheet leaves the one beneath at its size and stands as `launch.sheetPlacement` says for the window. The standard opens it normally: from the bottom of an iPhone where Start rises (`compact`, `.withStart`), and as a centered page on an iPad or an unfolded iPhone Duo, upright (`regular`) or on its side (`beside`, both `.page`). Only while an iPhone Duo is partly folded (`folded`, `.trailing`) does it stand at the right where Start stands, clear of the fold. Change a window's style (`.withStart`, `.page`, `.form`, `.leading`, `.trailing`) or every window's with `.always(_:)`; never place kit sheets by hand or by device.
- Find room with the window's size, safe areas and `UIView.reservedRegions(kind:)`, never with device names, screen sizes or `UIHingeInteraction`. Read reserved regions during layout, so the system lays out again when they change.
- Two controls side by side must share a center line. `SegmentActionControl` keeps its toolbar aligned; call `keepAligned()` from a screen's `viewDidLayoutSubviews` when you add one.

## Reference

`Example/Sources/Brand/KaizoshaExample.swift` is a complete, correct set of content for every screen. `Example/Sources/App/SceneDelegate.swift` shows the wiring. Copy their shape.

## Working on the package

- Run `Scripts/verify.sh SIMULATOR_ID` before saying a change works. It runs the unit tests and the example's UI tests.
- The example Xcode project is generated. Edit `Scripts/generate-example-project.py` and run it; never edit `project.pbxproj`.
- New words the kit shows go in `Sources/KaizoshaInterfaceKit/Resources/Localizable.xcstrings` with every existing language filled in.
- A new component gets a page or row in the example's catalog and a line in the table above.
