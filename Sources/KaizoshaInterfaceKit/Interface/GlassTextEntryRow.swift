import UIKit

/// A glass panel for a few lines of free text: a placeholder while it is
/// empty, a count against the limit, and a Done bar above the keyboard.
///
/// It rests at three lines and grows to six before the text scrolls inside it.
/// On a `SettingsPageViewController`, call `reveal(_:animated:)` with this row
/// from `onEditingActivity` and `keyboardInsetDidChange()` to keep it above the keyboard.
public final class GlassTextEntryRow: UIView, UITextViewDelegate {
    /// Called with the new text each time the person changes it.
    public var onChange: ((String) -> Void)?
    /// Called when editing begins and after each change, so the page can keep the row in view.
    public var onEditingActivity: (() -> Void)?

    public let maximumLength: Int

    public var text: String {
        get { textView.text }
        set {
            guard textView.text != newValue else { return }
            textView.text = String(newValue.prefix(maximumLength))
            refreshDetails()
        }
    }

    /// Whether the keyboard is up for this row.
    public var isEditing: Bool { textView.isFirstResponder }

    private let textView = UITextView()
    private let placeholder: UILabel
    private let counter = UILabel.interface(font: InterfaceFont.scaled(.caption1), color: .secondaryLabel, alignment: .right)
    private var textHeight: NSLayoutConstraint!

    /// - Parameters:
    ///   - title: What VoiceOver calls the field, usually the section's title.
    ///   - placeholder: An example shown while the field is empty.
    ///   - maximumLength: The most characters the field accepts.
    ///   - identifier: The field's accessibility identifier.
    public init(title: String, placeholder text: String, maximumLength: Int, identifier: String) {
        self.maximumLength = maximumLength
        placeholder = UILabel.interface(text, color: .placeholderText)
        super.init(frame: .zero)

        textView.delegate = self
        textView.font = InterfaceFont.scaled(.body)
        textView.adjustsFontForContentSizeCategory = true
        textView.backgroundColor = .clear
        textView.textContainerInset = .zero
        textView.textContainer.lineFragmentPadding = 0
        textView.accessibilityLabel = title
        textView.accessibilityIdentifier = identifier
        textView.inputAccessoryView = KeyboardDoneBar { [weak self] in self?.endEditing() }

        placeholder.isAccessibilityElement = false
        placeholder.translatesAutoresizingMaskIntoConstraints = false
        textView.addSubview(placeholder)

        let stack = UIStackView(arrangedSubviews: [textView, counter])
        stack.axis = .vertical
        stack.spacing = 8
        stack.translatesAutoresizingMaskIntoConstraints = false
        let panel = GlassPanel(corners: .uniformCorners(radius: .fixed(28)))
        panel.translatesAutoresizingMaskIntoConstraints = false
        panel.contentView.addSubview(stack)
        addSubview(panel)
        let inset = InterfaceLayout.rowContentHorizontalInset
        textHeight = textView.heightAnchor.constraint(equalToConstant: 66)
        NSLayoutConstraint.activate([
            panel.topAnchor.constraint(equalTo: topAnchor),
            panel.bottomAnchor.constraint(equalTo: bottomAnchor),
            panel.leadingAnchor.constraint(equalTo: leadingAnchor),
            panel.trailingAnchor.constraint(equalTo: trailingAnchor),
            stack.topAnchor.constraint(equalTo: panel.contentView.topAnchor, constant: inset),
            stack.bottomAnchor.constraint(equalTo: panel.contentView.bottomAnchor, constant: -inset),
            stack.leadingAnchor.constraint(equalTo: panel.contentView.leadingAnchor, constant: inset),
            stack.trailingAnchor.constraint(equalTo: panel.contentView.trailingAnchor, constant: -inset),
            placeholder.topAnchor.constraint(equalTo: textView.topAnchor),
            placeholder.leadingAnchor.constraint(equalTo: textView.frameLayoutGuide.leadingAnchor),
            placeholder.widthAnchor.constraint(equalTo: textView.frameLayoutGuide.widthAnchor),
            textHeight,
        ])
        registerForTraitChanges([UITraitPreferredContentSizeCategory.self]) { (row: GlassTextEntryRow, _) in
            row.resize()
        }
        refreshDetails()
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    public override func layoutSubviews() {
        super.layoutSubviews()
        resize()
    }

    /// Puts the keyboard away.
    public func endEditing() {
        textView.resignFirstResponder()
    }

    private func refreshDetails() {
        let count = textView.text.count
        placeholder.isHidden = count > 0
        counter.text = Strings.localized("\(count)/\(maximumLength)")
        counter.accessibilityLabel = Strings.localized("\(count) of \(maximumLength) characters")
        resize()
    }

    private func resize() {
        guard textView.bounds.width > 0 else { return }
        let width = CGSize(width: textView.bounds.width, height: .greatestFiniteMagnitude)
        let fitting = textView.sizeThatFits(width).height
        let height = Self.height(
            fitting: fitting,
            placeholder: placeholder.isHidden ? 0 : placeholder.sizeThatFits(width).height,
            line: (textView.font ?? InterfaceFont.scaled(.body)).lineHeight
        )
        textView.isScrollEnabled = fitting > height + 0.5
        if abs(textHeight.constant - height) > 0.5 { textHeight.constant = height }
    }

    /// Three lines at rest, growing to six.
    static func height(fitting: CGFloat, placeholder: CGFloat, line: CGFloat) -> CGFloat {
        min(max(fitting, placeholder, line * 3), line * 6).rounded(.up)
    }

    public func textViewDidBeginEditing(_ textView: UITextView) {
        onEditingActivity?()
    }

    public func textViewDidChange(_ textView: UITextView) {
        if textView.text.count > maximumLength { textView.text = String(textView.text.prefix(maximumLength)) }
        refreshDetails()
        onChange?(textView.text)
        onEditingActivity?()
    }
}
