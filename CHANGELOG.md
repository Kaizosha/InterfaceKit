# Changelog

## 4.7.0

- A sheet opened from SwiftUI keeps its glass clear on an iPhone on its side. Every sheet fills the screen there, the system marks what is behind it as covered, and the sheet took that over from the view that opened it and drew its own rows flat gray. It now takes what that view read while it was last in full view.
- Rows reach the margins of the sheet or screen on every iPhone on its side, in line with the bar buttons: `InterfaceLayout.maximumContentWidth` is 1000 points, up from 760. `InterfaceLayout.readableContentWidth` is the old width, for words and choices that should stay close together; the subscription sheet uses it.
- In a window as wide as an iPad's, the bar of a sheet fades as another sheet covers it. The tops of its buttons showed in the strip between the two.
- On a folded iPhone Duo the screen behind a full-height sheet stays where it is, as black showed down both sides of the sheet, and the clock beside the page stays dark.
- Turning an iPhone with a full-height sheet open no longer leaves the screen behind it with round corners, on black.
- Set your window's `backgroundColor` to `.systemBackground`, as the example and new apps now do. Without a color the window is black, and it shows past the edge of a screen that is slow to lay itself out as it is turned.

## 4.6.0

- `SubscriptionSheet` offers an app's plans. The app's emblem stands alone above them; pulled up, the plans take it along to the room beside their headline, under the finger, and each feature then plays a scene in the middle of the room beneath. The app supplies the words (`SubscriptionContent`), the emblem, the scenes, and closures that load, buy and restore (`SubscriptionStore`); the kit owns the sheet, the plan picker, the button, the legal line and what is shown when plans cannot be loaded or a purchase fails. It is translated like the rest of the kit. Without scenes it leaves that room empty.
- On an iPhone, the root screen moves back behind a sheet as the sheet reaches full height, as a sheet behind another does, in step with the finger. The system only does this for sheets.
- `InterfaceSegmentedPicker(fillsWidth: true)` keeps its words still while the sheet it stands in changes height. SwiftUI drew them again at every step, which showed as flickering. `SteadySegmentedControl` is the control on its own.
- A sheet presented from SwiftUI no longer keeps the status bar dark over a screen that has darkened behind it.

## 4.5.0

- An action sheet's buttons stand in the sheet's bottom bar, in line with the bar of the page beneath, Cancel first. Words too long to stand side by side still put the action above Cancel, and at the largest text sizes the buttons' text now stops growing where it would run past the sheet's margins.
- A name sheet is glass throughout: the checkmark is clear glass like the close button beside it instead of a filled circle, and the field answers a touch. It rises to full height for the keyboard. With only half height to rest at, the system dimmed behind it while the keyboard was up and drew its glass gray.
- Everything that scrolls in a sheet opened with `interfaceSheet`, `interfaceActionSheet` or `interfaceNameSheet` fades softly under its bars, as the kit's own pages do. Set `scrollEdgeEffectStyle` inside the sheet to change it. The contact list in Credits has it too.
- A `PreferencesRow.menu` shows the new choice as soon as its menu closes. It kept the old one until Preferences next appeared. `GlassRowButton.onMenuClosed` tells you the same in a row of your own.
- `castsShadow = false` on a mark now takes away the soft shadow system glass casts by itself, not only the one the kit adds, and `KaizoshaMarkArtwork` never casts one. Around an emblem the glass's shadow was cut off in a faint square.
- `SheetShield` no longer darkens the screen behind a sheet that only rests at half height, which is glass, when the keyboard lifts it.
- At the accessibility text sizes a glass row sets its value beneath its title instead of squeezing both onto one line, and a word too long for the row is set smaller instead of being broken in two. A row taller than a line keeps its corners clear of its words: `GlassPanel`'s default shape, and every glass row, is no rounder than `InterfaceLayout.rowMaximumCornerRadius`.
- The microphone in a search field stops growing at the accessibility text sizes, where it was cut off by the field's edge. `UIImage.SymbolConfiguration.searchField(for:)` gives a symbol in a field of your own the same size.
- The mark, and an app's own emblem in a `KaizoshaLogoView`, is never mirrored where the language runs right to left.

## 4.4.1

- Glass rows keep their title and value on one line, as rows in Settings do: words too long for the row end in an ellipsis instead of taking a second line. This covers `GlassRowButton`, `GlassSwitchRow`, `GlassValueRow`, `GlassSelectionRow` and the questions in How to Use and What's New. At the accessibility text sizes they still wrap.

## 4.4.0

- Start stays beneath the mark however the device is held, never beside it. On an iPhone on its side, Start and the sheets above it are normal sheets that fill the screen, with nothing resized and no strip left at either side. Like any sheet that fills an iPhone's screen on its side, they are not pulled down there: sheets close with their buttons, and Start pulls away again once the iPhone is upright. Only a partly folded iPhone Duo still puts the mark and Start on either side of its fold.
- Kit sheets no longer ask to stay attached to the bottom edge in a short window (`prefersEdgeAttachedInCompactHeight` is off), except those placed at the leading or trailing edge.
- `SheetPlacement.beside` is no longer used: on its side a window is `compact` or `regular` as it is upright. It is kept so code that sets it still builds.
- The signature at the end of Credits can be pulled. It stays in its place and stretches toward the finger like elastic, the edge away from the pull holding still, then springs back when let go, with the mark's drag haptics. A drag that starts on it does not scroll Credits.
- The example's Sheet Placement page drops its On Its Side choice.

## 4.3.0

- `LaunchOpening.mark(accessibilityLabel:)` is the Kaizōsha mark's own opening. The mark glides from below the window, through the middle and on up into the camera or Dynamic Island in one smooth journey. It never stops: only its speed changes, slower as it passes the middle. It grows a little until it passes the middle, never past its size above Start, then shrinks evenly and fades without changing shape. It comes back down above Start as the sheet rises. Where no camera shows, it goes up into the top of the window. It plays no haptics. With Reduce Motion it only fades in and out in the middle.
- The example opens with it.

## 4.2.0

- Segmented choices are the system's again, as in Safari: every choice as wide as the longest. `InterfaceSegmentedPicker` is SwiftUI's segmented `Picker`, and `GlassSegmentedRow` a plain `UISegmentedControl`. When it takes only the width it needs, `InterfaceSegmentedPicker` leaves room on both sides of the longest word, so no word sits tight against its edges.
- `InterfaceSegmentedPicker` follows `controlSize`: `.controlSize(.large)` is the taller control for above a large button. Its `height:` and `font:` are deprecated and no longer drawn.
- `EvenSegmentedControl`, with each choice as wide as its words, is still there for choices whose words differ greatly in length.
- Appearance offers Light, System and Dark in that order, with System in the middle as the default it already was. `AppearancePreference.allCases` follows the same order. List them the same way in your Settings.bundle's `Titles` and `Values`.
- In a UI test, read an `InterfaceSegmentedPicker`'s choice from its segments (`picker.buttons["Monthly"].isSelected`): the control itself no longer reports a value.

## 4.1.0

- `KaizoshaMarkArtwork(height:pillars:)` can draw the mark in system glass, as it stands above Start, so an app's emblem carries the same mark as everywhere else: `pillars: .glass`. `.solid`, still the default, is the filled mark for a small badge. With Reduce Transparency the glass mark's pillars are filled, as the mark above Start's are.

## 4.0.0

- **Breaking:** `InterfaceActionSheet.action` is a `LocalizedStringResource`, no longer a `LocalizedStringKey`. A string literal still works; a `LocalizedStringKey` you built must become a `LocalizedStringResource`.
- An action sheet's buttons are segmented actions, like Start's: a symbol and words. Cancel stands beside the action when both fit, and below it when they don't. `symbol` chooses the action's symbol; leave it out for a trash can on a destructive action and a checkmark otherwise.
- Segmented choices have the same room on both sides of every choice instead of the same width, so a long word is no longer cramped beside a short one. `GlassSegmentedRow` has it; `EvenSegmentedControl` is the control on its own, and `InterfaceSegmentedPicker` the same in SwiftUI, in place of a `Picker` with the segmented style.
- `InterfaceSegmentAction` is a single-segment action in SwiftUI. `SegmentActionControl.isDestructive` draws it in red.
- A microphone in search. iOS shows its own only in Apple's apps, so set `SearchDictation.listen` once at launch and the kit's search fields have one: `interfaceSearch`, the kit's search pages, and `.searchable` with `interfaceSearchDictation()`. `SearchDictationButton.attach(to:)` adds it to a field of your own. The kit never opens the microphone itself.
- `KaizoshaLogoView(size:label:identifier:artwork:)` gives an app's own emblem the mark's material, light, pull and feel. `KaizoshaMarkArtwork` is the mark drawn in SwiftUI alone, with solid pillars, to badge such an emblem.
- A row's title keeps the width its words need, up to most of the row, so a long value no longer breaks it in the middle of a word. The value takes what is left, on two lines if it must.

## 3.4.2

- Sheets stack like cards again. On an iPhone, the screen behind a sheet darkens as the sheet nears full height, and so does a sheet behind another, in step with the finger. The sheet's glass stays clear.
- The cause of gray glass was not dimming showing through: while the system may dim behind a sheet, it draws all glass in that sheet flat gray. So the kit still never lets it, and does the darkening itself, only behind a sheet tall enough to be opaque. Sheets above Start, on an iPad, and on an iPhone on its side are as they were.

## 3.4.1

- Fixed flat, gray glass in every sheet opened from a plain screen. 3.3.0 had brought back the system's dimming behind sheets, and the dimming shows through a sheet's glass. What is behind a sheet is undimmed again, takes no touches, is skipped by VoiceOver, and closes the sheet when tapped, as in 3.2.2.
- The same now holds for sheets 3.2.2 had missed: on an iPhone on its side, above another sheet on an iPad, and a sheet pulled up to full height after leaving what is behind it in use. On its side, an iPhone's sheet now reaches the screen's edges as a sheet instead of filling the screen.

## 3.4.0

- `presentInterfaceNameSheet(_:)` asks for a name from UIKit, such as from a row in Preferences, in the same half-height sheet as `interfaceNameSheet(isPresented:_:)`.

## 3.3.0

- Sheets opened from a plain screen dim what is behind them again, as the system does. 3.2.2 had turned that off, which left a white sheet with no visible edge over a white screen. The invisible view 3.2.2 put over the screen is gone with it.
- Scrolling has a feel: a soft hum that swells with the page's speed and fades as it slows. The kit's pages have it, and `interfaceScrollHaptics()` gives it to a SwiftUI `ScrollView`, `List` or `Form`. The Haptics page has a Scrolling switch, and `Settings.bundle` a matching one.
- `interfaceActionSheet(isPresented:_:)`, and `presentInterfaceActionSheet(_:)` in UIKit, ask before something that can't be undone, in a sheet at half height instead of a dialog.
- `interfaceNameSheet(isPresented:_:)` asks for a name in a sheet at half height instead of an alert with a field.
- `InterfaceSelectionMark` is the circle at the start of a row while several can be chosen.

## 3.2.2

- Fixed flat, gray glass in every sheet opened from a plain screen. The system dims what is behind such a sheet, and the dimming showed through the sheet's glass. Kit sheets are now never dimmed; what is behind one still takes no touches, is skipped by VoiceOver, and closes the sheet when tapped.

## 3.2.1

- `LaunchViewController.reveal` ends the opening more simply: the marks shrink away where they met and the app's screen is standing behind them. They no longer circle back out.

## 3.2.0

- `LaunchViewController.reveal(_:completion:)` follows the opening with an app's own first screen, as the whole screen: the opening plays backward, the marks go out the way they came, and the screen is standing behind them. With Reduce Motion it fades. Called while Start is up, Start swipes down and the screen is standing behind it.
- Credits can name more than one contact: `CreditsContent.contacts`. `contact` is still there, and is the first of them. A popover with more links than it has room for scrolls.
- `KaizoshaBrand.company` is Kaizōsha's own contact, beside `KaizoshaBrand.founder`, which now lists Kon's own email, website, X, Instagram, Threads, TikTok, YouTube and GitHub. `CreditsContent.madeByKaizosha(paragraphs:)` has both: a tap on either name opens its links.

## 3.1.0

- `LaunchViewController.onOpeningFinished` is called when the opening has played, in place of raising Start. An app that shows Start once sets it from then on: the opening leads to the app's own first screen, and the mark and Start are not shown.
- `KaizoshaPlayableMark` is the mark you can pull about, for SwiftUI content: it stretches under a drag and springs back, as the mark above Start does.
- A `GlassSwitchRow` that is on is in the kit's one color, `UIColor.interfaceSwitchOn`: black in light and gray in dark, not green.

## 3.0.1

- With `startRisesAnimated` off, `whenStartIsReady` runs in the same turn as Start is put in place, not after a transition that does not happen. An app's Home opens above Start at once, and Start is not seen first.

## 3.0.0

The kit is named InterfaceKit, as CaptionKit is CaptionKit.

- **Breaking.** The package, its library and its module are `InterfaceKit`, not `KaizoshaInterfaceKit`, and the repository is `Kaizosha/InterfaceKit`. Write `import InterfaceKit`, add the `InterfaceKit` product, and point the package at the new address; the old address still redirects. Nothing else is renamed: `KaizoshaMark`, `KaizoshaBrand` and the rest keep their names, and no stored preference changes.
- Fixed a crash on a device in every sheet opened with `interfaceSheet`. The closure that hands the presenter's environment to the sheet was main-actor code, and SwiftUI resolves the environment on its render thread on a device, where a main-actor closure traps. The simulator does not take that path.
- `CreditsContent.madeByKaizosha(paragraphs:)` makes the credits every Kaizōsha app shows: the app writes Kon's letter, and the title, the signature, the motto and the ways to reach Kon are the same everywhere.
- `presentInterfaceSheet(_:animated:configure:onDismiss:)` takes `animated`, and `LaunchViewController.startRisesAnimated` can be turned off: an app whose Home is a sheet above Start can open with Home already standing.
- The example app's target and product are `InterfaceKitExample`, so they do not share a name with the package's target. It is still called InterfaceKit on the Home Screen, and its scheme is still `InterfaceKit`.
- `KaizoshaMark.standardHeight` and `KaizoshaMark.opticalCenterOffset` say how tall the mark stands on Start and how far below the middle of a space it is set, for a screen that places the mark the way Start does.

## 2.8.1

A sheet opened from inside a navigation stack keeps its own bar.

- `interfaceSheet` no longer presents from inside SwiftUI's update of the presenting view. A sheet opened from within a `NavigationStack` was taken for part of that stack: its own bar was dropped, and its close button, title and search field appeared in the bar of the sheet beneath, where VoiceOver could not reach them.
- `interfaceSheet` presents from the outermost controller of the view it is on, the presented sheet or the window's root.
- `KaizoshaMark` in a navigation bar no longer adds itself to the bar's navigation controller as a child. The controller took it for a pushed screen: after a sideways drag on the mark, the screen beneath the bar went blank.
- `InterfaceHostingController` is a `UIHostingController` again, not a container around one as in 2.8.0.
- What is beneath a short sheet that leaves it undimmed stays reachable by VoiceOver. `interfaceSheet` presents such a sheet as a form sheet at page size, as SwiftUI does: UIKit gives a page sheet a region above it that VoiceOver activates to close the sheet, in place of what is there. A kit sheet beneath one is no longer hidden from VoiceOver while the sheet above rests short of the top.

## 2.8.0

What Skeleton needed to be rebuilt on the kit: an opening of its own, Preferences that can be searched, and kit sheets, search and the mark for SwiftUI content.

- `LaunchOpening.quotation(accessibilityLabel:)` is a second opening: two quotation marks circle in on one orbit, land as a pair and beat twice, with a tap at each beat. It honors Reduce Motion and the Opening Animation haptic choice, as the arrows do.
- Preferences can be searched. Give `PreferencesContent` a `searchPrompt` and it has the system's search: it keeps the rows whose title, value, section or keywords hold every word typed, each with the notes beneath it. `row.keywords("…")` adds words a row is found by and never shows them. Without a prompt, Preferences is as it was.
- New Preferences rows: `.value` shows a fact, `.menu` opens a menu of choices where it is tapped, and `.toggle` takes `isEnabled`, which dims a switch that cannot be used now. `PreferencesViewController.content` can be set again to show new values, `onWillAppear` runs each time Preferences returns, and `refresh()` is public.
- New building blocks: `GlassValueRow`, `GlassSelectionRow` with `SelectionPageViewController` for one choice from a list, `GlassTextFieldRow` for one line or a password, and `ActionButton` for a page's main action. `GlassSwitchRow` has `isEnabled`. `SearchablePageViewController` has `showsSearch`, `beginSearching()` and `endSearching()`.
- An app can add haptic choices of its own: set `InterfaceHaptics.appKinds`, and each has a switch on the Haptics page, is read with `InterfaceHaptics.isEnabled(_:)` and resets with the rest.
- `VersionViewController.onContinue` shows a Continue button, for what is new after an update.
- For screens written in SwiftUI: `interfaceSheet(isPresented:)` and `interfaceSheet(item:)` present content in a kit sheet with the sheet haptics and placement, `dismissInterfaceSheet` in the environment closes it, `InterfaceHostingController` presents SwiftUI content from UIKit, `InterfaceScreen` shows a kit screen inside SwiftUI content, `interfaceSearch(text:isPresented:prompt:)` is the system's search in the bottom bar, `KaizoshaMark(height:)` is the mark at any size, and `kaizoshaGlassButtonStyle` styles a button as native glass.
- "Continue" is translated into the kit's 22 languages.
- Start rests while it is hidden. Once another sheet has settled above it, Start stops sampling its own position on every frame, and the mark's light stops following the device when that sheet covers the mark; both resume when Start is uncovered. Before, they ran for as long as the app was open.
- `InterfaceHostingController` keeps its SwiftUI content in a child, so the sheet's own views no longer sit inside SwiftUI's view, which UIKit warned about.
- The example's Rows and Controls page shows the new rows, and its Preferences can be searched.

## 2.7.0

Credits signed in Kon's own hand, and ways to reach Kon.

- A signature of "kon" is no longer set in a script: the `kaizoshaHandwriting` Metal shader draws it as Kon signs it, a rushed scrawl with a spike for a k, a squashed o, an n that trails off and a slash underneath. The pen follows the strokes in the order they were written, slowing into turns and lifting between strokes, in a little over a second, and the ink lies fresh before it dries. Any other name is still set in Snell Roundhand and written in as before.
- `CreditsContent` takes a `contact`: a name and the places to reach its owner. Wherever the name is written in the paragraphs it is set in the primary color with a dotted underline, and tapping it opens a popover that points at it, on iPhone too, listing each place with the username beneath in monospace. Tapping one opens it. VoiceOver reads the name as a button and each place as a link with its username.
- `KaizoshaBrand.founder` is Kon's contact: email, GitHub, X and the Kaizōsha website. "Email" and "Website" are translated into the kit's 22 languages.
- The handwriting shader is built in the background with the others.
- The example's Credits is signed "kon" and names Kaizō Konpaku.

## 2.6.0

Credits can be signed.

- `CreditsContent` takes a `signature` and a `footer`, both optional. The signature is set in Snell Roundhand on the trailing side beneath the paragraphs, and the `kaizoshaSignatureInk` Metal shader writes it in the first time it comes into view: a nib that leans with the letters crosses the name in a moment and a half, the ink spreading a little where it touches and lying fresh, a glossy blue-black in light mode, before it dries to the label color. With Reduce Motion on, it is simply there, dry.
- The footer is a short line, such as a motto, set in spaced monospaced capitals at the foot of the sheet, or after the last line when the text runs longer. VoiceOver reads it as written.
- The signature's shader is built in the background with the mark's, so Credits opens without a pause.
- The example's Credits is signed.

## 2.5.3

A smooth hum under every drag, that never goes quiet.

- Dragging a sheet, the mark or Credits plays one soft, continuous hum instead of a row of taps. It starts as the finger moves, swells as the drag speeds up, fades within a moment of the finger stopping or letting go, and goes on humming gently as a released sheet travels back. It plays at 16 to 40% of full strength.
- The hum comes from a haptic engine of its own. Earlier versions played a separate tap every 7 to 13 points through a UIKit feedback generator, and each tap held a player in the app's shared haptic engine that it gave back only after a few seconds' rest. On an iPhone, dragging up and down used them all within seconds (even at 40 taps a second), and every haptic in the drag went silent, into the next drag too.
- Every other haptic is as it was in 2.5.0: the light tap as sheets open and close, the medium tap as the mark settles, the heavy tap as Credits opens and the opening's pulse under the arrows. 2.5.2's stronger taps are gone.
- Kept from 2.5.1: the mark's shaders are built before its first drag, a second finger on the screen no longer ends a drag's hum, and Start follows an iPhone turned straight over and pulls away after any turn.

## 2.5.2

Haptics you can feel.

- The texture as you drag a sheet, the mark or Credits is a crisp tap from 60% of full strength up to full, firmer the further and faster you drag. It was a soft tap at 20 to 54%, which could not be felt once 2.5.1 spaced the taps out.
- The mark settling home after a drag taps at 75% to full strength (it was 42 to 84%); opening Credits taps at full strength.
- Sheets tap with a medium tap as they open and close instead of a light one, and a drag that lets a sheet spring back taps at 60% instead of 20%.
- The opening's pulse under the arrows builds to 85% of full strength instead of 48%, a little sharper.

## 2.5.1

Haptics that keep up with a drag, and Start that follows a half turn.

- The texture as you drag a sheet, the mark or Credits leaves at least 50 milliseconds between taps. A drag reports every frame, up to 120 times a second, and taps that close together run into each other on the Taptic Engine or are dropped, so a long quick drag could feel as if its texture had stopped. A second finger touching the screen during a drag, such as a thumb at its edge, no longer ends the drag's texture.
- The mark's shaders are built in the background as soon as a mark is made. The first drag of the mark used to wait for them and lose its first moments, haptics included.
- Turned straight over from one side to the other, an iPhone moves the mark to the side of the Dynamic Island and Start to the other side. A half turn keeps the window's size, so nothing laid Start out again: it stayed over the Dynamic Island, the mark on the wrong side, and pulling Start down there could fail.
- Upright again after a turn, Start chooses its resting height again instead of keeping the full height it had beside the mark.

## 2.5.0

Start turns on every device, iPhone included.

- From iOS 27 an iPhone turns Start with it, like an iPad and an iPhone Duo: on its side, Start stands beside the mark, the mark on the side of the Dynamic Island. Closing a sheet on its side leaves Start beside the mark; it used to show Start on its side for a moment and then turn it upright. Before iOS 27 an iPhone still keeps Start upright and turns only for a sheet above it.
- `LaunchViewController.keepsPhonesUpright` is deprecated and does nothing. The kit no longer asks `UIHingeInteraction` whether the device folds.
- The example's Sheet Placement page loses its upright switch.

## 2.4.1

iPhone Duo turns folded too, and the mark stands by the camera.

- An iPhone that folds turns in every posture, folded or open, Start beside the mark on its side. With `keepsPhonesUpright` on, only an iPhone without a hinge keeps Start upright. A folded iPhone Duo used to keep Start upright like any other iPhone.
- Beside Start, the mark stands on the side where the camera or Dynamic Island is showing, and Start moves to the other side: on a folded iPhone Duo, or an iPhone on its side, turned either way round. Pulling Start away now always draws the mark into the camera there; it used to fade when Start stood over the camera. Without a camera in the window, Start stays at the trailing edge.
- **New:** `Scripts/new-app.py` makes a Kaizōsha app from `Template/`: the opening, Start, Preferences, How to Use, App Version and Credits wired to the kit, every orientation listed, a privacy manifest, a Settings page, UI tests for the kit's rules, an `AGENTS.md` and a project generated from `app.json`.
- **New:** `Scripts/ship.py` ships any Kaizōsha app to TestFlight from its `ship.json`: it checks that the checkout is clean and pushed and the build number unused, archives, runs the app's verifier, uploads, fills What to Test from the repository, adds the build to the TestFlight groups and chooses it for the App Store version. It never submits for review. `Scripts/asc.py` is the App Store Connect client it uses, reading the key from `~/.appstoreconnect/`.

## 2.4.0

Start stays upright on iPhone, arrows on one line, the mark follows a drag, and sheet taps that always play.

- An iPhone keeps the opening and Start upright again, and now lets the sheets opened above Start turn with it: Preferences turns on its side, and Start is upright again once it closes. An iPad and an unfolded iPhone Duo still turn, Start beside the mark on their side. `keepsPhonesUpright` is now on by default; turn it off for the 2.3.0 behavior.
- The launch arrows travel along the window's diagonal and meet at its center, so the two arrows and the corners they come from are on one line in a window of any shape, upright or on its side. They used to meet at a fixed offset, which was on the diagonal only on an upright iPhone.
- Dragging Credits away carries the mark home with the finger, the further the sheet is pulled the nearer it is to the place it was pressed. Letting go flies it the rest of the way, or back into the sheet if the sheet springs back. It used to jump home as soon as the drag began.
- The light tap as a kit sheet opens or closes comes from a generator that belongs to the window and stays prepared, instead of one made on the spot with no view, which could play late or not at all. Closing taps as the sheet starts to leave, or as the finger lets go of a drag that carries it off, instead of after it has gone; a drag that springs back plays nothing, and sheets that close together tap once.
- The example app's Preferences has a Sheet Style page that opens Preferences in each of UIKit's presentation styles, to compare them on iPad.

## 2.3.0

Every rotation on every device, sheets that open normally, and one setting for where they stand.

- Every device turns from iOS 27, iPhone included, with Start beside the mark on its side. **New:** `LaunchViewController.keepsPhonesUpright` brings back the 2.2.0 rule, an iPhone upright unless its window is large both ways.
- Sheets opened above Start open normally: from the bottom of an iPhone, leaving Start its size, and as a centered page on an iPad or an unfolded iPhone Duo, upright or on its side. While an iPhone Duo is partly folded they stand at the right where Start stands, the full height of the window and clear of the fold.
- **New:** `LaunchViewController.sheetPlacement` says where those sheets stand in each kind of window: `compact`, `regular`, `beside` and `folded`, each `.withStart`, `.page`, `.form`, `.leading` or `.trailing`. `.always(_:)` uses one style everywhere. Open sheets move as soon as it changes, and as the device turns, folds or resizes.
- The example app's catalog has a Sheet Placement page to try each style and the iPhone upright switch.

## 2.2.0

An iPhone stays upright, and sheets on iPad keep the page style.

- An iPhone stays upright unless its window is large both ways, as an unfolded iPhone Duo's is. Start stands beside the mark only on an iPad and an unfolded iPhone Duo. This brings back the rule from 1.2.0, now from iOS 27.
- In a regular-width window (iPad, an unfolded iPhone Duo), a sheet opened from Start or another kit sheet keeps the page style: centered, dimming what is behind it, and leaving Start its size. It no longer takes Start's place at the side. In a compact window it still stands where the sheet beneath stands.
- Kit sheets show the status bar only when the controller beneath them does. An app with `keepsStatusBarHidden` no longer shows the time and signal in the side bar an iPhone Duo gives sheets on its outer display.

## 2.1.0

Sheets above Start, the full height beside the camera, and an app with no status bar.

- A sheet opened from another kit sheet stands where that sheet stands, at full height, and the sheet beneath keeps its size instead of shrinking back. Beside the mark, Preferences now takes Start's place on the trailing side instead of opening part way across the window. Turning or folding the device moves every open kit sheet with Start.
- Start no longer disables the vertical bar. On a folded iPhone Duo held with its camera at the top, the camera's band now stands at the side, so Start rises to the top of the window instead of stopping below the camera. Start's words still use the empty bar's room and keep clear of the camera itself.
- **New:** `LaunchViewController.keepsStatusBarHidden` keeps the status bar hidden while other sheets are open above Start too. Off by default.
- While another sheet covers Start, Start keeps its layout, so the status bar returning above it no longer moves its words.
- A kit sheet covered by another is hidden from VoiceOver, since the sheet above no longer dims it.

## 2.0.0

Landscape everywhere, the camera, and steadier motion. Needs no change in an app beyond removing `launch.credits`.

- **Removed:** `LaunchViewController.credits` and `StartViewController.credits`. Holding the mark on Start does nothing now. Credits open from the mark in Preferences, as before.
- From iOS 27 Start stands beside the mark in every window wider than it is tall, now including an iPhone in landscape and a folded iPhone Duo on its side. Before iOS 27 an iPhone stays upright.
- Beside the mark, Start's headline and actions are at the top of the sheet and the legal links at the bottom. In a short window the room between them closes before anything scrolls.
- The mark withdraws into the camera or Dynamic Island wherever it is showing: top center, a corner of a folded iPhone Duo, or the side in landscape. Where none is showing, as on an iPad or an unfolded iPhone Duo, the mark fades in place. This reads `UIView.reservedRegions(kind: .occlusion)`.
- A partly folded iPhone Duo keeps Start on one side of the fold and the mark on the other, using `reservedRegions(kind: .division)` in place of `UIHingeInteraction`. Start also keeps its words clear of the camera.
- The mark and Start move together while the device turns or unfolds.
- The light on the mark follows the view it is drawn in (`CMMotionManager.deviceMotionBody`), so it is right in every orientation and on both displays.
- **Fixed:** the square action could rest a few points below the wide one. `SegmentActionControl` now follows its toolbar until it has settled.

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
