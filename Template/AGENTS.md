# {{NAME}}

{{NAME}} is a Kaizōsha app built on KaizoshaInterfaceKit. Before adding or changing any screen, read AGENTS.md in the kit (https://github.com/Kaizosha/KaizoshaInterfaceKit/blob/main/AGENTS.md, checked out beside this repository at `../InterfaceKit`) and follow it. If the kit lacks something a screen needs, add it to the kit, release the kit, and raise `kitVersion` in app.json.

## Where things are

- `App/` the app: `AppContent.swift` holds every word, `SceneDelegate.swift` says what Start's buttons open.
- `Resources/` the icon, privacy manifest and Settings page.
- `UITests/` the checks every Kaizōsha app starts with; add the app's own.
- `app.json` name, bundle identifier, version, build, category, status bar and kit version. The Xcode project is generated from it: run `python3 Scripts/generate-project.py` after changing it or adding files, and never edit the project by hand.

## Checks

```sh
xcodebuild test -project {{PRODUCT}}.xcodeproj -scheme {{PRODUCT}} -destination "platform=iOS Simulator,name=iPhone Air"
xcodebuild test -project {{PRODUCT}}.xcodeproj -scheme {{PRODUCT}} -destination "platform=iOS Simulator,name=iPad Pro 13-inch (M5)"
```

## Shipping

Write what testers should try in `Docs/WHAT-TO-TEST.md` and add a CHANGELOG entry, then:

```sh
python3 ../InterfaceKit/Scripts/ship.py bump     # next build number; commit and push
python3 ../InterfaceKit/Scripts/ship.py all      # check, archive, upload, TestFlight
```

`ship.py` ships only a clean checkout that is pushed, fills What to Test, adds the build to the TestFlight groups and chooses it for the App Store version. It never submits for App Review.
