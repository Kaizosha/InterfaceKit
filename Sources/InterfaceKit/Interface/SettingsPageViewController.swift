import UIKit

/// A scrolling page of sections, centered and limited to a readable width.
open class SettingsPageViewController: UIViewController, UIScrollViewDelegate {
    public let scrollView = UIScrollView()
    private var scrollHaptics: ScrollHaptics?
    public let contentStack = UIStackView()

    /// The space above and below the sections.
    open var verticalInset: CGFloat { InterfaceLayout.groupedContentInset }

    open override func viewDidLoad() {
        super.viewDidLoad()
        // Sheets paint nothing of their own, so the system's sheet material shows through.
        view.backgroundColor = .clear
        scrollView.alwaysBounceVertical = false
        scrollView.keyboardDismissMode = .interactive
        scrollView.topEdgeEffect.style = .soft
        scrollView.bottomEdgeEffect.style = .soft
        scrollView.delegate = self
        scrollHaptics = ScrollHaptics(scrollView)
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)

        contentStack.axis = .vertical
        contentStack.spacing = InterfaceLayout.sectionSpacing
        contentStack.translatesAutoresizingMaskIntoConstraints = false
        scrollView.addSubview(contentStack)

        let content = scrollView.contentLayoutGuide
        let frame = scrollView.frameLayoutGuide
        let fill = contentStack.widthAnchor.constraint(equalTo: frame.widthAnchor)
        // Just below required, so only the readable-width limit can narrow the page.
        fill.priority = UILayoutPriority(999)
        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.topAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            contentStack.topAnchor.constraint(equalTo: content.topAnchor, constant: verticalInset),
            contentStack.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -verticalInset),
            contentStack.centerXAnchor.constraint(equalTo: frame.centerXAnchor),
            contentStack.widthAnchor.constraint(lessThanOrEqualToConstant: InterfaceLayout.maximumContentWidth),
            contentStack.widthAnchor.constraint(lessThanOrEqualTo: frame.widthAnchor),
            fill,
            content.widthAnchor.constraint(equalTo: frame.widthAnchor),
        ])

        let center = NotificationCenter.default
        for name in [UIResponder.keyboardWillChangeFrameNotification, UIResponder.keyboardWillHideNotification] {
            center.addObserver(self, selector: #selector(keyboardFrameChanged(_:)), name: name, object: nil)
        }
    }

    open func scrollViewDidScroll(_ scrollView: UIScrollView) {}

    /// Called after the page has made room for the keyboard, or taken it back.
    open func keyboardInsetDidChange() {}

    /// Scrolls just far enough to show `target` above the keyboard.
    public func reveal(_ target: UIView, animated: Bool) {
        scrollView.layoutIfNeeded()
        let frame = target.convert(target.bounds, to: scrollView).insetBy(dx: 0, dy: -InterfaceLayout.groupedContentInset)
        scrollView.scrollRectToVisible(frame, animated: animated)
    }

    @objc private func keyboardFrameChanged(_ notification: Notification) {
        guard isViewLoaded, let window = view.window,
              let end = (notification.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? NSValue)?.cgRectValue else { return }
        let keyboard = view.convert(end, from: window.screen.coordinateSpace)
        let covered = notification.name == UIResponder.keyboardWillHideNotification
            ? 0
            : max(scrollView.frame.maxY - keyboard.minY - view.safeAreaInsets.bottom, 0)
        guard abs(scrollView.contentInset.bottom - covered) > 0.5 else { return }
        scrollView.contentInset.bottom = covered
        scrollView.verticalScrollIndicatorInsets.bottom = covered
        keyboardInsetDidChange()
    }
}

/// The bar above the keyboard that ends editing. It sits clear of the keys and
/// lets touches beside its button reach the page underneath.
public final class KeyboardDoneBar: UIView {
    public init(done: @escaping () -> Void) {
        super.init(frame: CGRect(x: 0, y: 0, width: 320, height: 60))
        autoresizingMask = .flexibleWidth
        backgroundColor = .clear

        var configuration = UIButton.Configuration.glass()
        configuration.image = UIImage(
            systemName: "checkmark",
            withConfiguration: UIImage.SymbolConfiguration(font: InterfaceFont.scaled(.body, weight: .semibold))
        )
        configuration.cornerStyle = .capsule
        configuration.baseForegroundColor = .label
        let button = UIButton(configuration: configuration, primaryAction: UIAction { _ in done() })
        button.accessibilityLabel = Strings.localized("Done")
        button.accessibilityIdentifier = "keyboard.done"
        button.translatesAutoresizingMaskIntoConstraints = false
        addSubview(button)
        NSLayoutConstraint.activate([
            button.widthAnchor.constraint(equalToConstant: 44),
            button.heightAnchor.constraint(equalToConstant: 44),
            button.trailingAnchor.constraint(equalTo: safeAreaLayoutGuide.trailingAnchor, constant: -InterfaceLayout.groupedContentInset),
            button.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -10),
        ])
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    public override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        let hit = super.hitTest(point, with: event)
        return hit === self ? nil : hit
    }
}
