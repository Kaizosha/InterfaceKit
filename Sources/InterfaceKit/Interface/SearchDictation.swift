import SwiftUI
import UIKit

/// The microphone at the end of an empty search field, to say the words
/// instead of typing them.
///
/// iOS shows its own only in Apple's apps, so this one asks the app to listen.
/// The kit never touches the microphone: that would make every app that uses it
/// explain why. Set `listen` once at launch, and the kit's search fields have
/// the button; leave it out, and they have none.
///
/// ```swift
/// SearchDictation.listen = { MyListener.words() }
/// ```
@MainActor
public enum SearchDictation {
    /// Starts listening. Each value is everything heard so far; end the stream
    /// when the person stops talking. The kit cancels it when they tap the
    /// button again, type, or leave the field. A thrown error is shown in an
    /// alert, with its own description; `CancellationError` is not.
    public static var listen: (@MainActor () -> AsyncThrowingStream<String, any Error>)?
    /// Whether the microphone is free. Return false while the app records.
    public static var isAvailable: @MainActor () -> Bool = { true }
}

/// The button itself. `interfaceSearch` and the kit's search pages put it in
/// their fields; call `attach(to:)` for a text field of your own.
@MainActor
public final class SearchDictationButton: UIButton {
    private weak var field: UITextField?
    private var listening: Task<Void, Never>?
    private var isWriting = false
    /// Whether the app is listening for this field.
    public var isListening: Bool { listening != nil }
    /// Called when listening starts or ends, for a field that shows something else in the button's place.
    public var onListeningChange: (() -> Void)?

    /// Puts the button in `field`, unless it is there already or the app does not listen.
    public static func attach(to field: UITextField) {
        guard SearchDictation.listen != nil else { return }
        if let button = field.rightView as? SearchDictationButton { button.refresh(); return }
        let button = SearchDictationButton(field: field)
        field.rightView = button
        button.refresh()
    }

    /// For a field that places the button itself; otherwise use `attach(to:)`.
    public init(field: UITextField) {
        self.field = field
        super.init(frame: CGRect(x: 0, y: 0, width: 44, height: 44))
        var configuration = UIButton.Configuration.plain()
        configuration.contentInsets = .zero
        self.configuration = configuration
        sizeSymbol()
        registerForTraitChanges([UITraitPreferredContentSizeCategory.self]) { (button: Self, _) in button.sizeSymbol() }
        tintColor = .label
        accessibilityIdentifier = "search.dictation"
        addTarget(self, action: #selector(toggle), for: .touchUpInside)
        field.addTarget(self, action: #selector(wordsChanged), for: .editingChanged)
        refresh()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    public override var intrinsicContentSize: CGSize { CGSize(width: 44, height: 44) }

    private func sizeSymbol() {
        configuration?.preferredSymbolConfigurationForImage = .searchField(for: traitCollection)
    }

    public override func didMoveToWindow() {
        super.didMoveToWindow()
        if window == nil { stop() }
    }

    /// Shown while the field is empty, where the clear button stands once it is not, and while it listens.
    private func refresh() {
        defer { onListeningChange?() }
        if let field, field.rightView === self {
            let isShown = isListening || (field.text ?? "").isEmpty && SearchDictation.isAvailable()
            let mode: UITextField.ViewMode = isShown ? .always : .never
            if field.rightViewMode != mode { field.rightViewMode = mode }
        }
        let image = UIImage(systemName: isListening ? "microphone.fill" : "microphone")
        if configuration?.image != image { configuration?.image = image }
        accessibilityLabel = isListening ? Strings.localized("Stop Dictating") : Strings.localized("Dictate")
        if isListening, !UIAccessibility.isReduceMotionEnabled {
            imageView?.addSymbolEffect(.pulse, options: .repeating)
        } else {
            imageView?.removeAllSymbolEffects()
        }
    }

    @objc private func toggle() {
        if listening != nil { stop(); return }
        guard let listen = SearchDictation.listen, SearchDictation.isAvailable() else { refresh(); return }
        listening = Task { [weak self] in
            do {
                for try await words in listen() {
                    guard !Task.isCancelled else { return }
                    self?.write(words)
                }
            } catch is CancellationError {
            } catch {
                if !Task.isCancelled { self?.explain(error) }
            }
            guard !Task.isCancelled else { return }
            self?.listening = nil
            self?.refresh()
        }
        refresh()
    }

    private func stop() {
        guard let listening else { return }
        self.listening = nil
        listening.cancel()
        refresh()
    }

    private func write(_ words: String) {
        guard let field, field.text != words else { return }
        isWriting = true
        field.text = words
        // What the keyboard would send, so the search bar and SwiftUI's binding hear of it.
        field.sendActions(for: .editingChanged)
        isWriting = false
    }

    @objc private func wordsChanged() {
        // Typed over: the keyboard has it now.
        if !isWriting { stop() }
        refresh()
    }

    private func explain(_ error: any Error) {
        var presenter = window?.rootViewController
        while let above = presenter?.presentedViewController, !above.isBeingDismissed { presenter = above }
        guard let presenter else { return }
        let alert = UIAlertController(title: Strings.localized("Dictation Unavailable"), message: error.localizedDescription, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: Strings.localized("Done"), style: .cancel))
        presenter.present(alert, animated: true)
    }
}

/// Finds the search field SwiftUI made for a screen and gives it the microphone.
struct SearchDictationAttachment: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> Finder { Finder() }
    func updateUIViewController(_ finder: Finder, context: Context) {
        // SwiftUI sets the search field up after this update.
        DispatchQueue.main.async { [weak finder] in finder?.attach() }
    }

    final class Finder: UIViewController {
        override func viewDidLoad() {
            super.viewDidLoad()
            view.isUserInteractionEnabled = false
            view.isAccessibilityElement = false
        }

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            attach()
        }

        override func viewDidLayoutSubviews() {
            super.viewDidLayoutSubviews()
            attach()
        }

        func attach() {
            var candidate: UIViewController? = self
            while let controller = candidate {
                if let search = controller.navigationItem.searchController {
                    SearchDictationButton.attach(to: search.searchBar.searchTextField)
                    return
                }
                candidate = controller.parent
            }
        }
    }
}

public extension UIImage.SymbolConfiguration {
    /// A symbol inside a search field: the size of its words, up to the largest ordinary text size. A bar keeps its
    /// height at the accessibility sizes, so a symbol that went on growing would be cut off by the field's edge.
    static func searchField(for traits: UITraitCollection) -> UIImage.SymbolConfiguration {
        let size = traits.preferredContentSizeCategory
        let largest = UITraitCollection(preferredContentSizeCategory: size.isAccessibilityCategory ? .extraExtraExtraLarge : size)
        return .init(font: .preferredFont(forTextStyle: .body, compatibleWith: largest))
    }
}
