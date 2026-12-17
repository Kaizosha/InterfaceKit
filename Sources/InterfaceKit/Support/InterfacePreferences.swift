import UIKit

/// Where the kit keeps the choices a person makes: appearance and haptics.
@MainActor
public enum InterfacePreferences {
    /// The store for every saved choice. Point this at an app group's defaults
    /// before showing any interface to share the choices with an extension.
    public static var defaults: UserDefaults = .standard

    /// Posted after `reset()` so open screens can show the restored values.
    public static let didReset = Notification.Name("org.kaizosha.interfacekit.preferencesDidReset")

    /// Restores the app's own saved choices. `reset()` runs it before posting
    /// `didReset`, so open screens reload everything at once.
    public static var resetAppChoices: (@MainActor () -> Void)?

    /// Puts appearance and haptics back to how they were first installed, and
    /// the app's own choices too when `resetAppChoices` is set.
    public static func reset() {
        InterfaceHaptics.reset()
        InterfaceAppearance.set(.system)
        resetAppChoices?()
        NotificationCenter.default.post(name: didReset, object: nil)
    }

    /// The keys your app's `Settings.bundle` uses, so its page in the Settings
    /// app shows and changes the same choices as Preferences.
    public enum SettingsKey {
        /// `system`, `light` or `dark`.
        public static let appearance = AppearancePreference.key
        /// A title-value row showing the installed version and build.
        public static let installedVersion = "org.kaizosha.interfacekit.settings.installedVersion.v1"
        /// The first of the two switches that reset the app.
        public static let resetRequested = "org.kaizosha.interfacekit.settings.reset.requested.v1"
        /// The second of the two switches that reset the app.
        public static let resetConfirmed = "org.kaizosha.interfacekit.settings.reset.confirmed.v1"
        /// The switch for one kind of haptic feedback.
        public static func haptics(_ kind: InterfaceHaptics.Kind) -> String { kind.key }
    }

    /// Keeps the app and its page in the Settings app in step. Call it when
    /// the app launches and each time it becomes active: it writes the
    /// installed version for Settings to show, applies the appearance chosen
    /// there, and resets the saved choices if both reset switches are on.
    ///
    /// - Returns: Whether the choices were reset.
    @discardableResult
    public static func synchronizeWithSystemSettings() -> Bool {
        defaults.set(InstalledVersion.description, forKey: SettingsKey.installedVersion)
        let shouldReset = defaults.bool(forKey: SettingsKey.resetRequested) && defaults.bool(forKey: SettingsKey.resetConfirmed)
        if shouldReset {
            defaults.set(false, forKey: SettingsKey.resetRequested)
            defaults.set(false, forKey: SettingsKey.resetConfirmed)
            reset()
        } else {
            InterfaceAppearance.apply()
        }
        return shouldReset
    }
}

/// The appearance a person chose for the app. The cases are in the order they are offered: Light and Dark either side
/// of System, which is the default.
public enum AppearancePreference: String, CaseIterable, Identifiable, Sendable {
    case light, system, dark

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
        // The Settings app shows the saved value, so it is always written, System included.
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
        /// The soft hum under a page as it scrolls.
        case scrolling

        /// The key the choice is saved under, for the app's `Settings.bundle`.
        public var key: String { "org.kaizosha.interfacekit.haptics.\(rawValue).v1" }

        public var title: String {
            switch self {
            case .launch: Strings.localized("Opening Animation")
            case .logo: Strings.localized("Logo")
            case .sheets: Strings.localized("Sheets")
            case .scrolling: Strings.localized("Scrolling")
            }
        }
    }

    /// A place the app itself gives haptic feedback, with a switch of its
    /// own on the Haptics page beneath the kit's.
    public struct AppKind: Sendable, Equatable, Identifiable {
        /// A short, stable name, such as `controls`. It is part of the saved key.
        public var id: String
        /// The switch's title, in title case.
        public var title: String
        /// A sentence beneath the switch that says what is felt.
        public var detail: String?

        public init(id: String, title: String, detail: String? = nil) {
            self.id = id
            self.title = title
            self.detail = detail
        }

        /// The key the choice is saved under, for the app's `Settings.bundle`.
        public var key: String { "org.kaizosha.interfacekit.haptics.app.\(id).v1" }
    }

    /// The app's own kinds of haptic feedback. Set it before showing any
    /// interface; the Haptics page lists them and `reset()` restores them.
    public static var appKinds: [AppKind] = []

    public static func isEnabled(_ kind: AppKind) -> Bool {
        InterfacePreferences.defaults.object(forKey: kind.key) as? Bool ?? true
    }

    public static func setEnabled(_ enabled: Bool, for kind: AppKind) {
        InterfacePreferences.defaults.set(enabled, forKey: kind.key)
        NotificationCenter.default.post(name: didChange, object: nil)
    }

    /// Whether every kind, the app's included, is as first installed.
    public static var isAtDefaults: Bool {
        Kind.allCases.allSatisfy(isEnabled) && appKinds.allSatisfy(isEnabled)
    }

    public static let didChange = Notification.Name("org.kaizosha.interfacekit.hapticsDidChange")

    /// Whether this device has the haptic engine these choices control. Only iPhone does.
    public static var isSupported: Bool { UIDevice.current.userInterfaceIdiom == .phone }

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
        for kind in appKinds { InterfacePreferences.defaults.removeObject(forKey: kind.key) }
        NotificationCenter.default.post(name: didChange, object: nil)
    }
}
