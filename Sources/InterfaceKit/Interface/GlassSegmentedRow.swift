import UIKit

/// A choice between a few options: the system segmented control, with the same
/// room around every choice, set in a glass capsule the size of a row. Preferences uses it for System, Light
/// and Dark. Use it wherever a row offers two to four short choices.
public final class GlassSegmentedRow: UIView {
    /// The system control. Its accessibility identifier is the one given at creation.
    public let control: UISegmentedControl
    private let onChange: (Int) -> Void

    public var selectedIndex: Int {
        get { control.selectedSegmentIndex }
        set { if control.selectedSegmentIndex != newValue { control.selectedSegmentIndex = newValue } }
    }

    public init(titles: [String], identifier: String, onChange: @escaping (Int) -> Void) {
        control = EvenSegmentedControl(items: titles)
        self.onChange = onChange
        super.init(frame: .zero)
        control.accessibilityIdentifier = identifier
        control.addAction(UIAction { [weak self] _ in
            guard let self, titles.indices.contains(self.control.selectedSegmentIndex) else { return }
            self.onChange(self.control.selectedSegmentIndex)
        }, for: .valueChanged)
        control.translatesAutoresizingMaskIntoConstraints = false

        let panel = GlassPanel()
        panel.translatesAutoresizingMaskIntoConstraints = false
        panel.contentView.addSubview(control)
        addSubview(panel)
        NSLayoutConstraint.activate([
            panel.leadingAnchor.constraint(equalTo: leadingAnchor),
            panel.trailingAnchor.constraint(equalTo: trailingAnchor),
            panel.topAnchor.constraint(equalTo: topAnchor),
            panel.bottomAnchor.constraint(equalTo: bottomAnchor),
            control.leadingAnchor.constraint(equalTo: panel.contentView.leadingAnchor, constant: 6),
            control.trailingAnchor.constraint(equalTo: panel.contentView.trailingAnchor, constant: -6),
            control.topAnchor.constraint(equalTo: panel.contentView.topAnchor, constant: 6),
            control.bottomAnchor.constraint(equalTo: panel.contentView.bottomAnchor, constant: -6),
        ])
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }
}
