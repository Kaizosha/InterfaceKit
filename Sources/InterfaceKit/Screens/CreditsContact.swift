import UIKit

/// The popover a contact's name opens in Credits: each way to reach them, its
/// title over the username they go by there. It stays a popover on iPhone too,
/// pointing at the name, rather than becoming a sheet.
final class CreditsContactViewController: UIViewController, UIPopoverPresentationControllerDelegate {
    private let contact: CreditsContent.Contact
    private let stack = UIStackView()

    init(contact: CreditsContent.Contact, from source: UIView) {
        self.contact = contact
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .popover
        if let popover = popoverPresentationController {
            popover.sourceView = source
            popover.sourceRect = source.bounds
            popover.permittedArrowDirections = [.up, .down]
            popover.delegate = self
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.accessibilityIdentifier = "credits.contact.popover"
        stack.axis = .vertical
        stack.spacing = 2
        stack.translatesAutoresizingMaskIntoConstraints = false
        for (index, link) in contact.links.enumerated() {
            stack.addArrangedSubview(row(for: link, identifier: "credits.contact.\(index)"))
        }
        // Scrolls where the links are taller than the room the popover is given.
        let scroll = UIScrollView()
        scroll.alwaysBounceVertical = false
        scroll.topEdgeEffect.style = .soft
        scroll.bottomEdgeEffect.style = .soft
        scroll.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scroll)
        scroll.addSubview(stack)
        let room = view.safeAreaLayoutGuide, content = scroll.contentLayoutGuide
        NSLayoutConstraint.activate([
            scroll.topAnchor.constraint(equalTo: room.topAnchor),
            scroll.bottomAnchor.constraint(equalTo: room.bottomAnchor),
            scroll.leadingAnchor.constraint(equalTo: room.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: room.trailingAnchor),
            content.widthAnchor.constraint(equalTo: scroll.frameLayoutGuide.widthAnchor),
            stack.topAnchor.constraint(equalTo: content.topAnchor, constant: 8),
            stack.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -8),
            stack.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 8),
            stack.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -8),
        ])
        registerForTraitChanges([UITraitPreferredContentSizeCategory.self]) { (controller: CreditsContactViewController, _) in
            controller.fitContent()
        }
        fitContent()
    }

    /// As wide as the longest row needs, within reason, and as tall as the rows.
    private func fitContent() {
        let fitting = stack.systemLayoutSizeFitting(
            CGSize(width: 0, height: UIView.layoutFittingCompressedSize.height),
            withHorizontalFittingPriority: .fittingSizeLevel,
            verticalFittingPriority: .fittingSizeLevel
        )
        let width = min(max(fitting.width, 240), 340)
        let height = stack.systemLayoutSizeFitting(
            CGSize(width: width, height: UIView.layoutFittingCompressedSize.height),
            withHorizontalFittingPriority: .required,
            verticalFittingPriority: .fittingSizeLevel
        ).height
        preferredContentSize = CGSize(width: width + 16, height: height + 16)
    }

    private func row(for link: CreditsContent.Contact.Link, identifier: String) -> UIButton {
        var configuration = UIButton.Configuration.plain()
        configuration.background.cornerRadius = 14
        let button = UIButton(configuration: configuration)
        button.configurationUpdateHandler = { button in
            button.configuration?.background.backgroundColor = button.isHighlighted ? .tertiarySystemFill : .clear
        }

        // The symbols sit in one column, so every title starts at the same edge.
        let symbol = UIImageView(image: UIImage(systemName: link.systemImage))
        symbol.preferredSymbolConfiguration = UIImage.SymbolConfiguration(textStyle: .body)
        symbol.tintColor = .label
        symbol.contentMode = .center
        symbol.setContentHuggingPriority(.required, for: .horizontal)
        let title = UILabel.interface(link.title, font: InterfaceFont.scaled(.body))
        // Usernames are set in the same monospace as the note they come from.
        let username = UILabel.interface(
            link.username,
            font: UIFontMetrics(forTextStyle: .footnote).scaledFont(for: .monospacedSystemFont(ofSize: 13, weight: .regular)),
            color: .secondaryLabel
        )
        let words = UIStackView(arrangedSubviews: [title, username])
        words.axis = .vertical
        words.spacing = 2
        let content = UIStackView(arrangedSubviews: [symbol, words])
        content.spacing = 14
        content.alignment = .center
        content.isUserInteractionEnabled = false
        content.translatesAutoresizingMaskIntoConstraints = false
        button.addSubview(content)
        let column = symbol.widthAnchor.constraint(equalToConstant: UIFontMetrics(forTextStyle: .body).scaledValue(for: 28))
        NSLayoutConstraint.activate([
            column,
            content.topAnchor.constraint(equalTo: button.topAnchor, constant: 10),
            content.bottomAnchor.constraint(equalTo: button.bottomAnchor, constant: -10),
            content.leadingAnchor.constraint(equalTo: button.leadingAnchor, constant: 14),
            content.trailingAnchor.constraint(lessThanOrEqualTo: button.trailingAnchor, constant: -14),
        ])

        button.accessibilityIdentifier = identifier
        button.accessibilityLabel = link.title
        button.accessibilityValue = link.username
        button.accessibilityTraits = .link
        button.addAction(UIAction { [weak self] _ in self?.open(link.url) }, for: .primaryActionTriggered)
        return button
    }

    private func open(_ url: URL) {
        let scene = view.window?.windowScene
        dismiss(animated: true)
        scene?.open(url, options: nil)
    }

    // MARK: UIPopoverPresentationControllerDelegate

    func adaptivePresentationStyle(
        for controller: UIPresentationController,
        traitCollection: UITraitCollection
    ) -> UIModalPresentationStyle {
        .none
    }
}
