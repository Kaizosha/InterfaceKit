import UIKit

/// Underlined text that opens something, sized exactly to its words so a line
/// of links keeps the spacing of ordinary text.
public final class LinkControl: UIControl {
    private let label = UILabel()
    private let title: String

    public init(title: String, identifier: String, action: @escaping () -> Void) {
        self.title = title
        super.init(frame: .zero)
        label.adjustsFontForContentSizeCategory = true
        label.translatesAutoresizingMaskIntoConstraints = false
        label.isUserInteractionEnabled = false
        addSubview(label)
        NSLayoutConstraint.activate([
            label.topAnchor.constraint(equalTo: topAnchor),
            label.bottomAnchor.constraint(equalTo: bottomAnchor),
            label.leadingAnchor.constraint(equalTo: leadingAnchor),
            label.trailingAnchor.constraint(equalTo: trailingAnchor),
        ])
        setContentHuggingPriority(.required, for: .horizontal)
        isAccessibilityElement = true
        accessibilityTraits = .button
        accessibilityLabel = title
        accessibilityIdentifier = identifier
        addAction(UIAction { _ in action() }, for: .touchUpInside)
        applyTitle()
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    public var font = InterfaceFont.scaled(.caption1) { didSet { applyTitle() } }

    public override var isHighlighted: Bool { didSet { applyTitle() } }

    public override var forFirstBaselineLayout: UIView { label }
    public override var forLastBaselineLayout: UIView { label }

    /// Short words are hard to hit, so touches just outside still count.
    public override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        bounds.insetBy(dx: -8, dy: -10).contains(point)
    }

    private func applyTitle() {
        label.attributedText = NSAttributedString(string: title, attributes: [
            .font: font,
            .foregroundColor: isHighlighted ? UIColor.secondaryLabel : UIColor.label,
            .underlineStyle: NSUnderlineStyle.single.rawValue,
        ])
    }
}
