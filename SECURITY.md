# Security policy

Security fixes apply to the current `main` branch of KaizoshaInterfaceKit.

The repository is private and for Kaizōsha's own apps. For a suspected vulnerability, write to contact@kaizosha.org with reproduction steps, the affected commit, and the expected impact.

KaizoshaInterfaceKit has no analytics and no external package dependencies. It saves two kinds of choice in `UserDefaults`: appearance and haptics. It makes no network requests of its own; `presentWebPage(_:)` shows a URL the app supplies in a Safari view. Device-motion samples stay in memory and stop when the logo is no longer visible or the app is not active.
