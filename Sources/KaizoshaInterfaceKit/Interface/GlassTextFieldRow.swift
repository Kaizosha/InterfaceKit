import UIKit

/// One line of typed text in a glass row: a name, a code, or a password. For
/// a few lines of text use `GlassTextEntryRow`.
public final class GlassTextFieldRow: UIView, UITextFieldDelegate {
    /// The system field. Set its keyboard, content type and return key here.
    public let field = UITextField()
    /// Called with the text after each change.
    public var onChange: ((String) -> Void)?
    /// Called when the return key is pressed.
    public var onSubmit: (() -> Void)?

    public var text: String {
        get { field.text ?? "" }
        set { field.text = newValue }
    }

    /// - Parameter isSecure: Hides what is typed, as for a password.
    public init(placeholder: String, isSecure: Bool = false, identifier: String) {
        super.init(frame: .zero)
        field.placeholder = placeholder
        field.isSecureTextEntry = isSecure
        field.font = InterfaceFont.scaled(.body)
        field.adjustsFontForContentSizeCategory = true
        field.textColor = .label
        field.clearButtonMode = .whileEditing
        field.autocorrectionType = isSecure ? .no : .default
        field.autocapitalizationType = isSecure ? .none : .sentences
        field.accessibilityIdentifier = identifier
        field.accessibilityLabel = placeholder
        field.delegate = self
        field.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            self.onChange?(self.text)
        }, for: .editingChanged)
        field.translatesAutoresizingMaskIntoConstraints = false

        let panel = GlassPanel()
        panel.translatesAutoresizingMaskIntoConstraints = false
        panel.contentView.addSubview(field)
        addSubview(panel)
        NSLayoutConstraint.activate([
            panel.topAnchor.constraint(equalTo: topAnchor),
            panel.bottomAnchor.constraint(equalTo: bottomAnchor),
            panel.leadingAnchor.constraint(equalTo: leadingAnchor),
            panel.trailingAnchor.constraint(equalTo: trailingAnchor),
            field.leadingAnchor.constraint(equalTo: panel.contentView.leadingAnchor, constant: InterfaceLayout.rowContentHorizontalInset),
            field.trailingAnchor.constraint(equalTo: panel.contentView.trailingAnchor, constant: -InterfaceLayout.rowContentHorizontalInset),
            field.topAnchor.constraint(equalTo: panel.contentView.topAnchor),
            field.bottomAnchor.constraint(equalTo: panel.contentView.bottomAnchor),
            panel.heightAnchor.constraint(greaterThanOrEqualToConstant: InterfaceLayout.rowMinimumHeight),
        ])
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    public func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        onSubmit?()
        return true
    }
}
