import UIKit

/// Where the kit keeps the choices a person makes: appearance and haptics.
@MainActor
public enum InterfacePreferences {
    /// The store for every saved choice. Point this at an app group's defaults
    /// before showing any interface to share the choices with an extension.
    public static var defaults: UserDefaults = .standard

    /// Posted after `reset()` so open screens can show the restored values.
    public static let didReset = Notification.Name("org.kaizosha.interfacekit.preferencesDidReset")

    /// Puts appearance and haptics back to how they were first installed.
    public static func reset() {
        InterfaceHaptics.reset()
        InterfaceAppearance.set(.system)
        NotificationCenter.default.post(name: didReset, object: nil)
    }
}

/// The appearance a person chose for the app.
public enum AppearancePreference: String, CaseIterable, Identifiable, Sendable {
    case system, light, dark

    static let key = "org.kaizosha.interfacekit.appearance.v1"

    public var id: Self { self }

    public var title: String {
        switch self {
        case .system: Strings.localized("System")
        case .light: Strings.localized("Light")
        case .dark: Strings.localized("Dark")
        }
    }
}

/// Applies the saved appearance to every window, so sheets that are already open recolor too.
@MainActor
public enum InterfaceAppearance {
    public static let didChange = Notification.Name("org.kaizosha.interfacekit.appearanceDidChange")

    public static var current: AppearancePreference {
        InterfacePreferences.defaults.string(forKey: AppearancePreference.key)
            .flatMap(AppearancePreference.init(rawValue:)) ?? .system
    }

    public static func set(_ preference: AppearancePreference) {
        InterfacePreferences.defaults.set(preference.rawValue, forKey: AppearancePreference.key)
        apply()
        NotificationCenter.default.post(name: didChange, object: nil)
    }

    /// Call once a window exists, and again whenever the app becomes active.
    public static func apply() {
        let style: UIUserInterfaceStyle = switch current {
        case .system: .unspecified
        case .light: .light
        case .dark: .dark
        }
        for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
            for window in scene.windows {
                if window.overrideUserInterfaceStyle != style { window.overrideUserInterfaceStyle = style }
                if window.tintColor != UIColor.label { window.tintColor = .label }
            }
        }
    }
}

/// Where the kit gives haptic feedback, and whether the person has turned each place off.
@MainActor
public enum InterfaceHaptics {
    public enum Kind: String, CaseIterable, Sendable {
        /// The pulse as the launch arrows close when the app opens.
        case launch
        /// The texture and release when the Kaizōsha mark is dragged or pressed.
        case logo
        /// The taps as sheets open, close and are pulled.
        case sheets

        var key: String { "org.kaizosha.interfacekit.haptics.\(rawValue).v1" }

        public var title: String {
            switch self {
            case .launch: Strings.localized("Opening Animation")
            case .logo: Strings.localized("Logo")
            case .sheets: Strings.localized("Sheets")
            }
        }
    }

    public static let didChange = Notification.Name("org.kaizosha.interfacekit.hapticsDidChange")

    public static func isEnabled(_ kind: Kind) -> Bool {
        InterfacePreferences.defaults.object(forKey: kind.key) as? Bool ?? true
    }

    public static func setEnabled(_ enabled: Bool, for kind: Kind) {
        InterfacePreferences.defaults.set(enabled, forKey: kind.key)
        NotificationCenter.default.post(name: didChange, object: nil)
    }

    /// Turns every kind back on.
    public static func reset() {
        for kind in Kind.allCases { InterfacePreferences.defaults.removeObject(forKey: kind.key) }
        NotificationCenter.default.post(name: didChange, object: nil)
    }
}
