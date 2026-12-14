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
public final class InterfaceHostingController: UIViewController, InterfaceSheet {
    public private(set) lazy var sheetBehavior = SheetBehavior(controller: self)
    var onDisappeared: ((InterfaceHostingController) -> Void)?
    // The content is a child, so the sheet's own views sit beside it and not inside SwiftUI's view.
    private let hosting = UIHostingController(rootView: AnyView(EmptyView()))

    /// What the sheet shows.
    var rootView: AnyView {
        get { hosting.rootView }
        set { hosting.rootView = newValue }
    }

    public init<Content: View>(@ViewBuilder content: () -> Content) {
        super.init(nibName: nil, bundle: nil)
        setContent(content())
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    /// Replaces what the sheet shows.
    public func setContent<Content: View>(_ content: Content) {
        rootView = AnyView(content.environment(\.dismissInterfaceSheet, DismissInterfaceSheetAction(sheet: self) { [weak self] in
            self?.dismissInterfaceSheet()
        }))
    }

    public override var prefersStatusBarHidden: Bool { sheetBehavior.prefersStatusBarHidden }
    public override var childForStatusBarStyle: UIViewController? { hosting }
    public override var childForHomeIndicatorAutoHidden: UIViewController? { hosting }
    public override var childForScreenEdgesDeferringSystemGestures: UIViewController? { hosting }

    public override func viewDidLoad() {
        super.viewDidLoad()
        // Sheets paint nothing of their own, so the system's sheet material shows through.
        view.backgroundColor = .clear
        hosting.view.backgroundColor = .clear
        addChild(hosting)
        hosting.view.frame = view.bounds
        hosting.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(hosting.view)
        hosting.didMove(toParent: self)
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
            if let host, requested, !isDismantled {
                show(request, in: host, environment: environment)
                if let sheet = host.sheetPresentationController { configure(sheet, of: host) }
            }
            reconcile()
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
                presenter.presentInterfaceSheet(host, configure: { [self] sheet in configure(sheet, of: host) })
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
                .environment(\.dismissInterfaceSheet, DismissInterfaceSheetAction(sheet: host) { [weak self, weak host] in
                    guard let self, let host, self.host === host else { return }
                    self.requestDismissal()
                })
                .transformEnvironment(\.self) { destination in
                    // The sheet reads what its presenter reads, and keeps what the
                    // system tells the sheet itself.
                    let accessibilityEnabled = destination.accessibilityEnabled
                    let dismiss = destination.dismissInterfaceSheet
                    let horizontal = destination.horizontalSizeClass
                    let vertical = destination.verticalSizeClass
                    destination = environment
                    destination.accessibilityEnabled = accessibilityEnabled
                    destination.dismissInterfaceSheet = dismiss
                    destination.horizontalSizeClass = horizontal
                    destination.verticalSizeClass = vertical
                })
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
            if sheet.detents.map(\.identifier) != configuration.ordered.map(\.identifier)
                || lastConfiguredDetents != configuration.detents {
                lastConfiguredDetents = configuration.detents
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
            if let through = configuration.backgroundInteractionThrough {
                sheet.largestUndimmedDetentIdentifier = through.identifier
            }
            sheet.prefersScrollingExpandsWhenScrolledToEdge = configuration.expandsWhenScrolledToEdge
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
        }
    }

    final class AnchorController: UIViewController {
        weak var coordinator: Coordinator?

        override func loadView() {
            view = UIView()
            view.isUserInteractionEnabled = false
        }

        /// The controller to present from: the nearest one that is itself
        /// presented, or the window's root.
        var presenter: UIViewController? {
            var ancestor = parent
            while let controller = ancestor {
                if controller.presentingViewController != nil || controller.parent == nil { return controller }
                ancestor = controller.parent
            }
            return nil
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
