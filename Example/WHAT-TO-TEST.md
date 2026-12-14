# What to Test

InterfaceKit 2.8.0: Preferences that can be searched, more rows, and a second opening.

- Open Preferences and tap the search field at the bottom. Type "dark": only Appearance should stay. Type "release": Kit Version should stay, found by a word that is not on screen. Type nonsense: the empty search message should show. Clear the field: everything returns, with the mark at the bottom.
- Components, then Rows and Controls: Fields and Facts should show a text field row, a value row, a Pace row that pushes a list with a checkmark on the current choice, and a Main Action button. Choose another pace and go back: the menu row above should show it.
- Everything else should be as it was in 2.7.0: the arrows, Start, the mark, Credits and its signature, How to Use and App Version.
- Preferences, then App Version: 2.8.0 should list Search Preferences, More rows and A second opening.
