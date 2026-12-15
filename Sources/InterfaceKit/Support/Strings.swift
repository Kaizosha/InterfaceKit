import Foundation

/// The few words the kit says itself. Everything else on screen is supplied by the app.
enum Strings {
    static func localized(_ key: String.LocalizationValue) -> String {
        String(localized: key, bundle: .module)
    }
}
