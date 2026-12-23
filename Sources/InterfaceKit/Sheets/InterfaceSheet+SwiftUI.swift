import SwiftUI
import UIKit

/// How a kit sheet that shows SwiftUI content stands: its heights, and what
/// stays in reach behind it.
public struct InterfaceSheetConfiguration {
    /// A height a sheet can rest at.
    public enum Detent: Hashable, Sendable {
        case medium, large

        var identifier: UISheetPresentationController.Detent.Identifier {
            self == .medium ? .medium : .large
        }

        @MainActor var native: UISheetPresentationController.Detent {
            self == .medium ? .medium() : .large()
        }
    }

    public var detents: Set<Detent>
    /// The height the sheet rests at now, written as it is dragged.
    public var selection: Binding<Detent>?
    /// The tallest height at which what is behind the sheet can still be used.
    public var backgroundInteractionThrough: Detent?
    /// Whether scrolling to the edge of the content makes a short sheet tall.
    public var expandsWhenScrolledToEdge: Bool
    /// Whether the sheet can only be closed by its own controls.
    public var preventsInteractiveDismissal: Bool

    public init(
        detents: Set<Detent> = [.large],
        selection: Binding<Detent>? = nil,
        backgroundInteractionThrough: Detent? = nil,
        expandsWhenScrolledToEdge: Bool = true,
        preventsInteractiveDismissal: Bool = false
    ) {
        precondition(!detents.isEmpty, "A sheet needs a height to rest at.")
        self.detents = detents
        self.selection = selection
        self.backgroundInteractionThrough = backgroundInteractionThrough
        self.expandsWhenScrolledToEdge = expandsWhenScrolledToEdge
        self.preventsInteractiveDismissal = preventsInteractiveDismissal
    }

    var ordered: [Detent] { [.medium, .large].filter(detents.contains) }
}

public extension View {
    /// Presents SwiftUI content of your own in a kit sheet, the way
    /// `presentInterfaceSheet` does: with the sheet haptics, and standing where
    /// the window says. Use it instead of `sheet(isPresented:)` for content
    /// the kit has no screen for. The content brings its own `NavigationStack`
    /// if it needs a bar.
    func interfaceSheet<Content: View>(
        isPresented: Binding<Bool>,
        onDismiss: (() -> Void)? = nil,
        configuration: InterfaceSheetConfiguration = InterfaceSheetConfiguration(),
        @ViewBuilder content: @escaping () -> Content
    ) -> some View {
        background {
            InterfaceSheetPresenter(
                isPresented: isPresented,
                configuration: configuration,
                onDismiss: onDismiss,
                content: { AnyView(content()) }
            )
            .accessibilityHidden(true)
        }
    }

    /// Presents a kit sheet for an item, and closes it when the item is cleared.
    func interfaceSheet<Item: Identifiable, Content: View>(
        item: Binding<Item?>,
        onDismiss: (() -> Void)? = nil,
        configuration: InterfaceSheetConfiguration = InterfaceSheetConfiguration(),
        @ViewBuilder content: @escaping (Item) -> Content
    ) -> some View {
        interfaceSheet(
            isPresented: Binding(
                get: { item.wrappedValue != nil },
                set: { if !$0 { item.wrappedValue = nil } }
            ),
            onDismiss: onDismiss,
            configuration: configuration
        ) {
            if let selected = item.wrappedValue {
                content(selected).id(selected.id)
            }
        }
    }
}

/// Closes the kit sheet a view is shown in. Call it like a function.
public struct DismissInterfaceSheetAction: Equatable, Sendable {
    /// The sheet it closes, so SwiftUI can tell two actions apart.
    private let sheet: ObjectIdentifier
    private let handler: @MainActor () -> Void

    init(sheet: AnyObject, handler: @escaping @MainActor () -> Void) {
        self.sheet = ObjectIdentifier(sheet)
        self.handler = handler
    }

    @MainActor public func callAsFunction() { handler() }

    public static func == (lhs: Self, rhs: Self) -> Bool { lhs.sheet == rhs.sheet }
}

public extension EnvironmentValues {
    /// Closes the kit sheet this view is shown in. `nil` outside one.
    @Entry var dismissInterfaceSheet: DismissInterfaceSheetAction? = nil
}

/// A kit screen, or any view controller, shown inside SwiftUI content: for
/// example Preferences in a sheet opened with `interfaceSheet`. It stands in
/// a navigation bar of its own, so its pages can be pushed.
public struct InterfaceScreen: UIViewControllerRepresentable {
    private let make: @MainActor () -> UIViewController

    public init(_ make: @escaping @MainActor () -> UIViewController) {
        self.make = make
    }

    public func makeUIViewController(context: Context) -> UINavigationController {
        let navigation = UINavigationController(rootViewController: make())
        navigation.view.backgroundColor = .clear
        return navigation
    }

    public func updateUIViewController(_ controller: UINavigationController, context: Context) {}
}

/// SwiftUI content of your own, as a kit sheet. Present it with
/// `presentInterfaceSheet(_:)` from UIKit; from SwiftUI use `interfaceSheet`.
/// The content finds `dismissInterfaceSheet` in its environment.
public final class InterfaceHostingController: UIHostingController<AnyView>, InterfaceSheet {
    public private(set) lazy var sheetBehavior = SheetBehavior(controller: self)
    var onDisappeared: ((InterfaceHostingController) -> Void)?

    public init<Content: View>(@ViewBuilder content: () -> Content) {
        super.init(rootView: AnyView(EmptyView()))
        setContent(content())
    }

    @available(*, unavailable)
    @MainActor @preconcurrency public required dynamic init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    /// Replaces what the sheet shows.
    public func setContent<Content: View>(_ content: Content) {
        rootView = AnyView(content.softScrollEdges().environment(\.dismissInterfaceSheet, DismissInterfaceSheetAction(sheet: self) { [weak self] in
            self?.dismissInterfaceSheet()
        }))
    }

    public override var prefersStatusBarHidden: Bool { sheetBehavior.prefersStatusBarHidden }
    public override var preferredStatusBarStyle: UIStatusBarStyle { sheetBehavior.preferredStatusBarStyle }
    public override var childForStatusBarStyle: UIViewController? { nil }

    public override func viewDidLoad() {
        super.viewDidLoad()
        // Sheets paint nothing of their own, so the system's sheet material shows through.
        view.backgroundColor = .clear
        sheetBehavior.install()
    }

    public override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        sheetBehavior.viewWillDisappear(animated: animated)
    }

    public override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        sheetBehavior.viewDidDisappear()
        if isBeingDismissed || presentingViewController == nil { onDisappeared?(self) }
    }
}

private extension View {
    /// Everything that scrolls in a kit sheet fades softly under its bars, as the kit's own pages do.
    func softScrollEdges() -> some View { scrollEdgeEffectStyle(.soft, for: .all) }
}

/// Keeps one kit sheet in step with a binding: presents it when the binding
/// turns on, closes it when it turns off, and turns the binding off when the
/// sheet is dragged away.
private struct InterfaceSheetPresenter: UIViewControllerRepresentable {
    let isPresented: Binding<Bool>
    let configuration: InterfaceSheetConfiguration
    var onDismiss: (() -> Void)?
    let content: () -> AnyView

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIViewController(context: Context) -> AnchorController {
        let controller = AnchorController()
        controller.coordinator = context.coordinator
        context.coordinator.anchor = controller
        return controller
    }

    func updateUIViewController(_ controller: AnchorController, context: Context) {
        context.coordinator.update(self, environment: context.environment)
    }

    static func dismantleUIViewController(_ controller: AnchorController, coordinator: Coordinator) {
        coordinator.dismantle()
        controller.coordinator = nil
    }

    @MainActor
    final class Coordinator: NSObject, UISheetPresentationControllerDelegate {
        private enum Phase { case idle, presenting, presented, dismissing }
        weak var anchor: AnchorController?
        private var request: InterfaceSheetPresenter?
        private var environment: EnvironmentValues?
        /// What the presenter read while it was last in full view. Once a sheet fills the screen, as every sheet does on
        /// an iPhone on its side, the system marks what is behind it as covered, and SwiftUI puts that in the presenter's
        /// environment. A sheet that took it over would draw its own glass flat gray.
        private var uncoveredEnvironment: EnvironmentValues?
        private var host: InterfaceHostingController?
        private var phase = Phase.idle
        private var lastRequestedPresentation: Bool?
        private var requestRevision = 0
        private var presentationRevision = 0
        private var waitsForTransition = false
        private var isDismantled = false
        private var lastRequestedDetent: InterfaceSheetConfiguration.Detent?
        private var lastConfiguredDetents: Set<InterfaceSheetConfiguration.Detent>?

        func update(_ request: InterfaceSheetPresenter, environment: EnvironmentValues) {
            let requested = request.isPresented.wrappedValue
            if lastRequestedPresentation != requested { requestRevision &+= 1 }
            lastRequestedPresentation = requested
            self.request = request
            self.environment = environment
            if !isPresenterCovered || uncoveredEnvironment?.hasAccessibilitySettings(of: environment) == false {
                uncoveredEnvironment = environment
            }
            if let host, requested, !isDismantled {
                show(request, in: host, environment: environment)
                if let sheet = host.sheetPresentationController { configure(sheet, of: host) }
            }
            // Not from inside SwiftUI's update of the presenter. A sheet first
            // rendered there, from an anchor inside a `NavigationStack`, is
            // taken for part of that stack: its own stack is dropped and its
            // toolbar appears in the bar beneath.
            DispatchQueue.main.async { [weak self] in self?.reconcile() }
        }

        /// On an iPhone on its side a sheet fills the screen, and what is behind it counts as covered.
        private var isPresenterCovered: Bool {
            guard let presenter = anchor?.presenter else { return false }
            return presenter.traitCollection.verticalSizeClass == .compact && presenter.presentedViewController != nil
        }

        func reconcile() {
            guard let request else { return }
            switch phase {
            case .idle:
                guard !isDismantled, request.isPresented.wrappedValue,
                      let anchor, anchor.viewIfLoaded?.window != nil,
                      let presenter = anchor.presenter else { return }
                guard presenter.presentedViewController == nil,
                      !presenter.isBeingPresented, !presenter.isBeingDismissed else {
                    waitForTransition(of: presenter)
                    return
                }
                guard let environment else { return }
                let host = InterfaceHostingController { EmptyView() }
                host.onDisappeared = { [weak self] controller in self?.finish(controller) }
                self.host = host
                show(request, in: host, environment: environment)
                presentationRevision = requestRevision
                phase = .presenting
                presenter.presentInterfaceSheet(
                    host,
                    style: request.configuration.backgroundInteractionThrough == nil ? .pageSheet : .formSheet,
                    configure: { [self] sheet in configure(sheet, of: host) },
                    onDismiss: nil
                )
                guard host.presentingViewController != nil || host.isBeingPresented else {
                    // Something else took the presenter in the meantime; try again when it is free.
                    self.host = nil
                    phase = .idle
                    waitForTransition(of: presenter)
                    return
                }
                let presented = { [self, weak host] in
                    guard let host, self.host === host, phase == .presenting else { return }
                    phase = .presented
                    reconcile()
                }
                if let transition = host.transitionCoordinator {
                    transition.animate(alongsideTransition: nil) { _ in presented() }
                } else {
                    presented()
                }
            case .presented:
                if isDismantled || !request.isPresented.wrappedValue { dismiss() }
            case .presenting, .dismissing:
                break
            }
        }

        private func show(_ request: InterfaceSheetPresenter, in host: InterfaceHostingController, environment: EnvironmentValues) {
            host.rootView = AnyView(request.content()
                .softScrollEdges()
                .environment(\.dismissInterfaceSheet, DismissInterfaceSheetAction(sheet: host) { [weak self, weak host] in
                    guard let self, let host, self.host === host else { return }
                    self.requestDismissal()
                })
                .transformEnvironment(\.self, transform: InheritedEnvironment(
                    values: uncoveredEnvironment ?? environment, current: environment
                ).apply))
        }

        func requestDismissal() {
            request?.isPresented.wrappedValue = false
            if lastRequestedPresentation != false { requestRevision &+= 1 }
            lastRequestedPresentation = false
            reconcile()
        }

        private func configure(_ sheet: UISheetPresentationController, of host: InterfaceHostingController) {
            guard let configuration = request?.configuration else { return }
            host.isModalInPresentation = configuration.preventsInteractiveDismissal
            sheet.delegate = self
            sheet.prefersGrabberVisible = false
            let current = host.sheetBehavior.borrowedFullHeight ? sheet.detents.dropLast() : sheet.detents[...]
            if current.map(\.identifier) != configuration.ordered.map(\.identifier)
                || lastConfiguredDetents != configuration.detents {
                lastConfiguredDetents = configuration.detents
                host.sheetBehavior.borrowedFullHeight = false
                sheet.detents = configuration.ordered.map(\.native)
                sheet.invalidateDetents()
            }
            if let selection = configuration.selection {
                let wanted = selection.wrappedValue
                if lastRequestedDetent != wanted {
                    lastRequestedDetent = wanted
                    if phase == .presented, environment?.accessibilityReduceMotion != true {
                        sheet.animateChanges { sheet.selectedDetentIdentifier = wanted.identifier }
                    } else {
                        sheet.selectedDetentIdentifier = wanted.identifier
                    }
                }
            } else {
                lastRequestedDetent = nil
            }
            if host.sheetBehavior.shield == nil {
                // Read once as the sheet is presented, then never dimmed.
                sheet.largestUndimmedDetentIdentifier = configuration.backgroundInteractionThrough?.identifier
            } else {
                sheet.neverDim(inCompactHeight: host.presentingViewController?.traitCollection.verticalSizeClass == .compact)
                shieldWhatIsBehind(sheet, of: host)
            }
            sheet.prefersScrollingExpandsWhenScrolledToEdge = configuration.expandsWhenScrolledToEdge
            host.presentingViewController?.enclosingInterfaceSheet?.sheetBehavior.coveringSheetDidMove(sheet)
        }

        /// What is behind a sheet is in use only while the sheet is as short as its configuration asks.
        private func shieldWhatIsBehind(_ sheet: UISheetPresentationController, of host: InterfaceHostingController) {
            let through = request?.configuration.backgroundInteractionThrough
            host.sheetBehavior.shield?.isActive = through == nil || through == .medium && sheet.restsAtLarge
        }

        private func waitForTransition(of presenter: UIViewController) {
            guard !waitsForTransition else { return }
            guard let transition = presenter.transitionCoordinator
                ?? presenter.presentedViewController?.transitionCoordinator else { return }
            waitsForTransition = true
            let registered = transition.animate(alongsideTransition: nil) { [weak self] _ in
                self?.waitsForTransition = false
                self?.reconcile()
            }
            if !registered { waitsForTransition = false }
        }

        private func dismiss() {
            guard let host, phase == .presented else { return }
            phase = .dismissing
            guard host.presentingViewController != nil else {
                finish(host)
                return
            }
            host.dismiss(animated: !isDismantled) { [self, weak host] in
                if let host { finish(host) }
            }
        }

        private func finish(_ dismissed: InterfaceHostingController) {
            guard host === dismissed, dismissed.presentingViewController == nil else { return }
            let reopens = !isDismantled && presentationRevision != requestRevision
                && request?.isPresented.wrappedValue == true
            host = nil
            lastRequestedDetent = nil
            lastConfiguredDetents = nil
            phase = .idle
            dismissed.onDisappeared = nil
            if !reopens { request?.isPresented.wrappedValue = false }
            request?.onDismiss?()
            if reopens { reconcile() }
        }

        func dismantle() {
            isDismantled = true
            anchor = nil
            // SwiftUI can dismantle during graph invalidation; binding writes must wait.
            DispatchQueue.main.async { [self] in
                if host == nil, request?.isPresented.wrappedValue == true {
                    request?.isPresented.wrappedValue = false
                }
                reconcile()
            }
        }

        func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
            if let host = presentationController.presentedViewController as? InterfaceHostingController { finish(host) }
        }

        func sheetPresentationControllerDidChangeSelectedDetentIdentifier(_ sheet: UISheetPresentationController) {
            guard sheet.presentedViewController === host, let configuration = request?.configuration,
                  let detent = configuration.ordered.first(where: { $0.identifier == sheet.selectedDetentIdentifier })
            else { return }
            lastRequestedDetent = detent
            configuration.selection?.wrappedValue = detent
            if let host { shieldWhatIsBehind(sheet, of: host) }
            host?.presentingViewController?.enclosingInterfaceSheet?.sheetBehavior.coveringSheetDidMove(sheet)
        }
    }

    final class AnchorController: UIViewController {
        weak var coordinator: Coordinator?

        override func loadView() {
            view = UIView()
            view.isUserInteractionEnabled = false
        }

        /// The controller to present from: the outermost one this anchor is
        /// in, which is a presented sheet or the window's root.
        var presenter: UIViewController? {
            var outermost = parent
            while let next = outermost?.parent { outermost = next }
            return outermost
        }

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            coordinator?.reconcile()
        }

        override func viewDidLayoutSubviews() {
            super.viewDidLayoutSubviews()
            coordinator?.reconcile()
        }
    }
}


private extension EnvironmentValues {
    /// These cannot be written into an environment, so when one changes the whole of the newer environment is taken.
    func hasAccessibilitySettings(of other: EnvironmentValues) -> Bool {
        accessibilityReduceMotion == other.accessibilityReduceMotion
            && accessibilityReduceTransparency == other.accessibilityReduceTransparency
            && accessibilityDifferentiateWithoutColor == other.accessibilityDifferentiateWithoutColor
            && accessibilityInvertColors == other.accessibilityInvertColors
            && colorSchemeContrast == other.colorSchemeContrast
    }
}

/// What a sheet takes from its presenter. SwiftUI may resolve the environment on its
/// render thread, so this must not be main-actor code: a main-actor closure traps there.
private struct InheritedEnvironment: @unchecked Sendable {
    /// What the presenter read while nothing covered it.
    let values: EnvironmentValues
    /// What it reads now. The two differ only while a sheet fills the screen.
    let current: EnvironmentValues

    /// The sheet reads what its presenter reads, and keeps what the system tells the sheet itself.
    nonisolated var apply: @Sendable (inout EnvironmentValues) -> Void {
        { destination in
            let accessibilityEnabled = destination.accessibilityEnabled
            let dismiss = destination.dismissInterfaceSheet
            let horizontal = destination.horizontalSizeClass
            let vertical = destination.verticalSizeClass
            destination = values
            // What can change while the presenter is covered.
            destination.scenePhase = current.scenePhase
            destination.colorScheme = current.colorScheme
            destination.dynamicTypeSize = current.dynamicTypeSize
            destination.legibilityWeight = current.legibilityWeight
            destination.layoutDirection = current.layoutDirection
            destination.locale = current.locale
            destination.calendar = current.calendar
            destination.timeZone = current.timeZone
            destination.isEnabled = current.isEnabled
            destination.accessibilityEnabled = accessibilityEnabled
            destination.dismissInterfaceSheet = dismiss
            destination.horizontalSizeClass = horizontal
            destination.verticalSizeClass = vertical
        }
    }
}
