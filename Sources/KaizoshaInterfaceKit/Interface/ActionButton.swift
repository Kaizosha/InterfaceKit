import UIKit

/// A full-width capsule for the one thing a page is for, such as Continue or
/// Save. The prominent style is the page's main action; the quiet style, in
/// plain glass, is what stands beside or beneath it.
public final class ActionButton: UIButton {
    public enum Style: Sendable {
        /// The main action: the system's prominent glass.
        case prominent
        /// A second action: plain glass.
        case quiet
    }

    /// The least height of every action, before text grows.
    public static let minimumHeight: CGFloat = 50

    public var actionTitle: String {
        didSet { applyTitle() }
    }

    /// - Parameter symbol: An SF Symbol name, drawn before the title.
    public init(
        title: String,
        symbol: String? = nil,
        style: Style = .prominent,
        identifier: String,
        action: @escaping () -> Void
    ) {
        actionTitle = title
        super.init(frame: .zero)
        var configuration: UIButton.Configuration = style == .prominent ? .prominentGlass() : .glass()
        configuration.cornerStyle = .capsule
        configuration.imagePadding = 8
        configuration.contentInsets = NSDirectionalEdgeInsets(
            top: InterfaceLayout.rowVerticalPadding, leading: InterfaceLayout.contentInset,
            bottom: InterfaceLayout.rowVerticalPadding, trailing: InterfaceLayout.contentInset
        )
        if let symbol {
            configuration.image = UIImage(
                systemName: symbol,
                withConfiguration: UIImage.SymbolConfiguration(font: InterfaceFont.scaled(.body, weight: .semibold))
            )
        }
        self.configuration = configuration
        accessibilityIdentifier = identifier
        addAction(UIAction { _ in action() }, for: .primaryActionTriggered)
        heightAnchor.constraint(greaterThanOrEqualToConstant: Self.minimumHeight).isActive = true
        applyTitle()
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    private func applyTitle() {
        var title = AttributedString(actionTitle)
        title.font = InterfaceFont.scaled(.body, weight: .semibold)
        configuration?.attributedTitle = title
        configuration?.titleAlignment = .center
        titleLabel?.numberOfLines = 0
        titleLabel?.textAlignment = .center
    }
}
