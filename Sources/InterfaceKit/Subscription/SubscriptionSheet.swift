import SwiftUI

/// The sheet that offers an app's plans, for an app that is sold by subscription.
///
/// It is two sheets. The app's emblem stands alone on the first, and the plans rise over its lower half. Pulled up, the
/// plans take the emblem along to the room beside their headline, under the finger, and each feature then plays a scene
/// in the middle of the room beneath it.
///
/// Present it with `interfaceSheet`, or from UIKit in an `InterfaceHostingController`:
///
///     SubscriptionSheet(content: content, store: store, isSubscribed: access.isActive) { progress in
///         AppEmblem(progress: progress)
///     } scene: { feature in
///         AppFeatureScene(feature: feature.id)
///     }
///
/// It closes itself when `isSubscribed` becomes true without a purchase in it, as after Restore.
public struct SubscriptionSheet<Emblem: View, Scene: View>: View {
    private let content: SubscriptionContent
    private let store: SubscriptionStore
    private let isSubscribed: Bool
    private let scene: ((SubscriptionFeature) -> AnyView)?

    @Environment(\.dismissInterfaceSheet) private var dismiss
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @State private var showsPlans = false
    @State private var step = Step.browsing
    @State private var detent = InterfaceSheetConfiguration.Detent.medium
    @State private var stage: SubscriptionEmblemStage

    private enum Step { case browsing, purchasing, completing, credits, closing }

    /// - Parameters:
    ///   - isSubscribed: Whether the person has a plan now.
    ///   - emblemLabel: What VoiceOver calls the emblem.
    ///   - emblem: The app's emblem, drawn in `SubscriptionLayout.emblemSize` in SwiftUI views only. It is told how far
    ///     it is on its way from above the plans, 0, to beside the headline, 1.
    ///   - scene: What plays under the features at full height for the one in the middle of the strip, drawn in
    ///     `SubscriptionLayout.sceneSize`. It holds still with Reduce Motion by its own hand.
    public init(
        content: SubscriptionContent, store: SubscriptionStore, isSubscribed: Bool, emblemLabel: String = "Kaizōsha",
        @ViewBuilder emblem: @escaping (_ progress: CGFloat) -> Emblem,
        @ViewBuilder scene: @escaping (SubscriptionFeature) -> Scene
    ) {
        self.content = content
        self.store = store
        self.isSubscribed = isSubscribed
        self.scene = Scene.self == EmptyView.self ? nil : { AnyView(scene($0)) }
        _stage = State(initialValue: SubscriptionEmblemStage(label: emblemLabel) { AnyView(emblem($0)) })
    }

    public var body: some View {
        // Read here: the plans are made in the presented sheet, where reading it would not draw them again.
        let isExpanded = detent == .large
        Group {
            if step == .credits, let credits = content.credits {
                InterfaceScreen { CreditsViewController(content: credits) }
                    .ignoresSafeArea()
            } else {
                NavigationStack {
                    emblemArea
                        .containerBackground(.clear, for: .navigation)
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbarBackgroundVisibility(.hidden, for: .navigationBar)
                        .toolbar {
                            ToolbarItem(placement: .topBarLeading) { closeButton }
                        }
                }
                .accessibilityIdentifier("subscription.sheet")
            }
        }
        .interfaceSheet(
            isPresented: $showsPlans,
            onDismiss: plansDidClose,
            configuration: InterfaceSheetConfiguration(
                detents: [.medium, .large],
                selection: $detent,
                backgroundInteractionThrough: .medium,
                preventsInteractiveDismissal: true
            )
        ) {
            SubscriptionPlansView(
                content: content, store: store, stage: stage, isExpanded: isExpanded, scene: scene,
                onPurchaseStart: { step = .purchasing },
                onPurchaseEnd: purchaseDidEnd,
                onClose: close
            )
            .accessibilityAction(.escape, close)
        }
        .task {
            await Task.yield()
            guard step == .browsing, !isSubscribed, !Task.isCancelled else { return }
            showsPlans = true
        }
        // On its side an iPhone has no half height, so there the sheet counts as pulled up. Upright it starts over.
        .onChange(of: verticalSizeClass) { detent = .medium }
        .onChange(of: isSubscribed, initial: true) { closeIfSubscribed() }
        .interactiveDismissDisabled(step == .purchasing || showsPlans)
    }

    private var emblemArea: some View {
        GeometryReader { geometry in
            if verticalSizeClass != .compact {
                // The emblem, centered in what shows above the plans at half height.
                SubscriptionEmblemPlace(stage: stage, place: .above)
                    .frame(width: geometry.size.width, height: geometry.size.height * SubscriptionLayout.shareAbovePlans)
            }
        }
        .ignoresSafeArea(.container, edges: .top)
    }

    private var closeButton: some View {
        Button(role: .close, action: close) { Image(systemName: "xmark") }
            .accessibilityLabel(Text(verbatim: Strings.localized("Close")))
            .accessibilityIdentifier("subscription.close")
            .disabled(step != .browsing)
    }

    private func close() {
        guard step == .browsing else { return }
        step = .closing
        if showsPlans {
            showsPlans = false
        } else {
            dismiss?()
        }
    }

    private func purchaseDidEnd(_ purchased: Bool) {
        if purchased {
            step = .completing
            showsPlans = false
        } else {
            step = .browsing
            closeIfSubscribed()
        }
    }

    private func plansDidClose() {
        switch step {
        case .closing: dismiss?()
        case .completing where content.credits != nil: step = .credits
        case .completing: dismiss?()
        default: break
        }
    }

    private func closeIfSubscribed() {
        if isSubscribed && step == .browsing { close() }
    }
}

public extension SubscriptionSheet where Scene == EmptyView {
    /// Without scenes: at full height the words and features stand above the plans with nothing beneath them.
    init(
        content: SubscriptionContent, store: SubscriptionStore, isSubscribed: Bool, emblemLabel: String = "Kaizōsha",
        @ViewBuilder emblem: @escaping (_ progress: CGFloat) -> Emblem
    ) {
        self.init(content: content, store: store, isSubscribed: isSubscribed, emblemLabel: emblemLabel, emblem: emblem) { _ in
            EmptyView()
        }
    }
}
