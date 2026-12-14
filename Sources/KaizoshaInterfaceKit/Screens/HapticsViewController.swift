import UIKit

/// Haptics: one switch for each place the kit gives haptic feedback.
///
/// Push it from Preferences, or use `PreferencesRow.haptics`.
public final class HapticsViewController: SettingsPageViewController {
    private let note: String?
    private var switches: [(InterfaceHaptics.Kind, GlassSwitchRow)] = []
    private var appSwitches: [(InterfaceHaptics.AppKind, GlassSwitchRow)] = []

    /// - Parameter note: A line beneath the switches, for example that the choices stay on this device.
    public init(note: String? = nil) {
        self.note = note
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    deinit { NotificationCenter.default.removeObserver(self) }

    public override func viewDidLoad() {
        super.viewDidLoad()
        title = Strings.localized("Haptics")
        navigationItem.largeTitleDisplayMode = .never
        scrollView.accessibilityIdentifier = "haptics.content"

        switches = InterfaceHaptics.Kind.allCases.map { kind in
            (kind, GlassSwitchRow(title: kind.title, identifier: "haptics.\(kind.rawValue)") { isOn in
                InterfaceHaptics.setEnabled(isOn, for: kind)
            })
        }
        appSwitches = InterfaceHaptics.appKinds.map { kind in
            (kind, GlassSwitchRow(title: kind.title, identifier: "haptics.\(kind.id)") { isOn in
                InterfaceHaptics.setEnabled(isOn, for: kind)
            })
        }
        // The app's own kinds follow the kit's, each with its sentence beneath it.
        let appRows: [UIView] = appSwitches.flatMap { kind, row in
            [row] + (kind.detail.map { [SupportingTextView($0)] } ?? [])
        }
        contentStack.addArrangedSubview(SettingsSectionView(
            title: Strings.localized("Haptics"),
            rows: switches.map(\.1) + appRows + (note.map { [SupportingTextView($0)] } ?? [])
        ))

        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(refresh), name: UIApplication.didBecomeActiveNotification, object: nil)
        center.addObserver(self, selector: #selector(refresh), name: InterfacePreferences.didReset, object: nil)
        refresh()
    }

    public override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        refresh()
    }

    @objc private func refresh() {
        for (kind, row) in switches { row.isOn = InterfaceHaptics.isEnabled(kind) }
        for (kind, row) in appSwitches { row.isOn = InterfaceHaptics.isEnabled(kind) }
    }
}
