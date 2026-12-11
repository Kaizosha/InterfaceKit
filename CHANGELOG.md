# Changelog

## 1.2.0

Wide windows and iPhone Duo.

- In a wide window (an iPad or an unfolded iPhone in landscape) Start stands at the trailing edge at full height and takes half the window, with the mark centered in the other half. This uses `UISheetPresentationController.preferredPlacement`, so it needs iOS 27; earlier systems keep the half-height sheet.
- On a short screen, such as a folded iPhone Duo, Start rises as far as its words need instead of scrolling.
- A phone turns to landscape only while its window is large enough for the side-by-side layout. List every orientation in the app's Info.plist; `LaunchViewController` narrows them.
- The launch screen lays out again when the hinge moves (`UIHingeInteraction`), and Start keeps its full width where the system would stand status items in a bar at the side.
- The status bar is hidden only during the opening and on Start. It returns while Preferences or any other sheet is open above Start.

## 1.1.0

Example app 1.1 (build 10). What TL;Pinch needed to be built entirely on the kit.

- `GlassTextEntryRow`: a glass panel for a few lines of typed text, with a placeholder, a character count and a Done bar.
- `ReviewPrompt` and `ReviewRequester`: ask for an App Store rating after real use, once for each version. `PreferencesRow.rate` opens the App Store to write a review.
- `InterfacePreferences.resetAppChoices`: Reset App restores the app's own choices along with appearance and haptics.
- `StartContent.Action.value`: a state VoiceOver reads after an action's title.
- `LaunchViewController.onStartShown`, `setPrimaryAction(_:)` and `setSecondaryAction(_:)`: keep Start current each time it rises.
- `StartViewController.returnToStart(then:)`: closes open sheets before a quick action runs.

## 1.0.0

Example app 1.0 (build 9). The first release of the kit, taken from TL;Pinch.

- The Metal Kaizōsha logo: `KaizoshaLogoView` and `KaizoshaMarkView`.
- The opening and Start sheet: `LaunchViewController` and `StartViewController`.
- `PreferencesViewController`, `HapticsViewController`, `CreditsViewController`, `HelpViewController` and `VersionViewController`, each filled from a content type the app supplies.
- Sheet presentation with travel haptics, a web page sheet, and the glass rows, pages and controls the screens are built from.
- Saved appearance and haptics choices, a privacy manifest, and the kit's own words in English and 22 translations.
- An example app that opens like a Kaizōsha app, with example content about Kaizōsha, and lists every component.
