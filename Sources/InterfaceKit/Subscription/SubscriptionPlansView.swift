import SafariServices
import SwiftUI

/// The plans, with what they give above them: the upper of a `SubscriptionSheet`'s two sheets.
struct SubscriptionPlansView: View {
    let content: SubscriptionContent
    let store: SubscriptionStore
    let stage: SubscriptionEmblemStage
    /// Whether the sheet stands at full height.
    let isExpanded: Bool
    let scene: ((SubscriptionFeature) -> AnyView)?
    let onPurchaseStart: () -> Void
    let onPurchaseEnd: (Bool) -> Void
    let onClose: () -> Void

    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @State private var offer = Offer.loading
    @State private var offerRequest = UUID()
    @State private var selection = ""
    @State private var purchase: SubscriptionPlan?
    @State private var restore: UUID?
    @State private var issue: Issue?
    @State private var page: WebPage?
    @State private var focusedFeature: SubscriptionFeature?
    @State private var copyHeight: CGFloat = 0
    @State private var copyRoom: CGFloat = 0

    private enum Offer: Equatable { case loading, plans([SubscriptionPlan]), unavailable }

    private enum Issue: Equatable {
        case purchase(String), restore(String)

        var message: String {
            switch self {
            case .purchase(let message), .restore(let message): message
            }
        }
    }

    private struct WebPage: Identifiable {
        let url: URL
        var id: URL { url }
    }

    var body: some View {
        GeometryReader { geometry in
            switch offer {
            case .plans(let plans): offered(plans, in: geometry)
            case .loading:
                ProgressView { Text(verbatim: Strings.localized("Loading Plans")) }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .overlay(alignment: .topLeading) { compactCloseButton }
                    .safeAreaInset(edge: .bottom) { legalLinks() }
            case .unavailable:
                ScrollView {
                    VStack(spacing: InterfaceLayout.groupedContentInset) {
                        unavailable
                        legalLinks()
                    }
                    .padding(InterfaceLayout.contentInset)
                    .frame(maxWidth: .infinity, minHeight: geometry.size.height)
                }
                .interfaceScrollHaptics()
                .scrollBounceBehavior(.basedOnSize)
                .overlay(alignment: .topLeading) { compactCloseButton }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("subscription.plans")
        .task(id: offerRequest) { await loadPlans() }
        .task(id: purchase?.id) { await buyChosenPlan() }
        .task(id: restore) { await restorePurchases() }
        .onDisappear { restore = nil }
        .alert(
            Text(verbatim: issueTitle),
            isPresented: Binding(get: { issue != nil }, set: { if !$0 { issue = nil } }),
            presenting: issue
        ) { issue in
            if case .restore = issue {
                Button(Strings.localized("Try Again")) { requestRestore() }
                Button(Strings.localized("Close"), role: .cancel) {}
            } else {
                Button(Strings.localized("OK"), role: .cancel) {}
            }
        } message: { Text(verbatim: $0.message) }
        .interfaceSheet(item: $page) { page in
            SubscriptionWebPage(url: page.url).ignoresSafeArea()
        }
    }

    private var issueTitle: String {
        if case .restore = issue { Strings.localized("Could Not Restore Purchases") }
        else { Strings.localized("Could Not Complete Purchase") }
    }

    // MARK: Layout

    // Laid out here, not in StoreKit's `SubscriptionStoreView`: that view keeps every drag to itself, so the sheet could
    // not be pulled up by it.
    @ViewBuilder private func offered(_ plans: [SubscriptionPlan], in geometry: GeometryProxy) -> some View {
        let bottomInset = SubscriptionLayout.bottomInset - geometry.safeAreaInsets.bottom
        if typeSize.isAccessibilitySize {
            ScrollView {
                VStack(spacing: 0) {
                    copy()
                    Spacer(minLength: SubscriptionLayout.spacing)
                    controls(for: plans, bottomInset: 0)
                }
                .frame(minHeight: geometry.size.height)
            }
            .interfaceScrollHaptics()
            .scrollBounceBehavior(.basedOnSize, axes: .vertical)
        } else if verticalSizeClass == .compact {
            // On its side, an iPhone stacks the words above the plans, as it does upright. The close button stands in
            // this sheet, which fills the screen there and leaves no room above it, beside the headline: a row of its
            // own would push the features under the plans.
            VStack(spacing: SubscriptionLayout.spacing / 2) {
                ScrollView {
                    copy(topInset: SubscriptionLayout.wideSpacing, headlineInset: SubscriptionLayout.tapTarget + SubscriptionLayout.wideSpacing)
                }
                .interfaceScrollHaptics()
                .scrollBounceBehavior(.basedOnSize, axes: .vertical)
                .overlay(alignment: .topLeading) { closeButton }
                .frame(maxWidth: InterfaceLayout.readableContentWidth)

                controls(for: plans, bottomInset: bottomInset)
                    .frame(maxWidth: InterfaceLayout.readableContentWidth)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            VStack(spacing: SubscriptionLayout.spacing / 2) {
                ScrollView {
                    VStack(spacing: 0) {
                        copy()
                            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { copyHeight = $0 }
                        // At full height the room under the features shows the one in the middle of the strip.
                        if showsScene, let scene, let feature = focusedFeature ?? content.features.first {
                            SubscriptionSceneStage(feature: feature, scene: scene)
                                .frame(height: copyRoom - copyHeight)
                                .transition(.opacity)
                        }
                    }
                    .animation(.smooth, value: showsScene)
                }
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { copyRoom = $0 }
                .interfaceScrollHaptics()
                .scrollBounceBehavior(.basedOnSize, axes: .vertical)
                .clipped()

                controls(for: plans, bottomInset: bottomInset)
            }
        }
    }

    private var showsScene: Bool {
        isExpanded && scene != nil && copyRoom - copyHeight >= SubscriptionLayout.leastSceneRoom
    }

    private func copy(topInset: CGFloat = InterfaceLayout.contentInset, headlineInset: CGFloat = 0) -> some View {
        VStack(alignment: .leading, spacing: SubscriptionLayout.wideSpacing) {
            VStack(alignment: .leading, spacing: SubscriptionLayout.spacing) {
                HStack(spacing: SubscriptionLayout.wideSpacing) {
                    headline.padding(.leading, headlineInset)
                    if !typeSize.isAccessibilitySize {
                        Spacer(minLength: 0)
                        SubscriptionEmblemPlace(stage: stage, place: .headline)
                            .frame(width: SubscriptionLayout.emblemBesideHeadline, height: SubscriptionLayout.emblemBesideHeadline)
                            .accessibilityHidden(true)
                    }
                }
                Text(verbatim: content.tagline)
                    .font(.callout.weight(.medium))
                    .fontDesign(.monospaced)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.leading)
            }
            .fixedSize(horizontal: false, vertical: true)
            SubscriptionFeatureStrip(
                features: content.features,
                playsEveryFeature: scene != nil && isExpanded && !isBusy && page == nil,
                onFocus: { focusedFeature = $0 }
            )
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("subscription.features")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, InterfaceLayout.contentInset)
        .padding(.top, topInset)
    }

    private var headline: some View {
        Group {
            if verticalSizeClass == .compact {
                // On its side an iPhone has the width for it, and no height for every line above the plans.
                Text(verbatim: content.headline.joined(separator: " "))
            } else {
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(content.headline.indices, id: \.self) { Text(verbatim: content.headline[$0]) }
                }
            }
        }
        .font(.largeTitle.bold())
        .fontDesign(.serif)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(verbatim: content.headline.joined(separator: " ")))
        .accessibilityAddTraits(.isHeader)
        .accessibilityIdentifier("subscription.headline")
    }

    @ViewBuilder private var compactCloseButton: some View {
        if verticalSizeClass == .compact { closeButton }
    }

    private var closeButton: some View {
        Button(role: .close, action: onClose) {
            Image(systemName: "xmark").font(.system(size: SubscriptionLayout.closeSymbol))
                .frame(width: SubscriptionLayout.tapTarget, height: SubscriptionLayout.tapTarget)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: .circle)
        .accessibilityLabel(Text(verbatim: Strings.localized("Close")))
        .accessibilityIdentifier("subscription.plans.close")
        .disabled(purchase != nil)
        .padding(.horizontal, InterfaceLayout.contentInset)
        // Level with the headline, which stands in the middle of the emblem's height.
        .padding(.top, SubscriptionLayout.wideSpacing + (SubscriptionLayout.emblemBesideHeadline - SubscriptionLayout.tapTarget) / 2)
    }

    private var unavailable: some View {
        VStack(spacing: SubscriptionLayout.spacing) {
            Text(verbatim: Strings.localized("Plans Unavailable"))
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            Text(verbatim: Strings.localized("Check your connection and try again, or restore your purchases."))
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Button {
                offer = .loading
                offerRequest = UUID()
            } label: {
                Label(Strings.localized("Try Again"), systemImage: "arrow.clockwise")
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.capsule)
            .accessibilityIdentifier("subscription.retry")
        }
        .multilineTextAlignment(.center)
    }

    // MARK: Controls

    private func controls(for plans: [SubscriptionPlan], bottomInset: CGFloat) -> some View {
        let chosen = plans.first { $0.id == selection } ?? plans.first
        return VStack(spacing: SubscriptionLayout.controlSpacing) {
            legalLinks(isOneTime: chosen?.isOneTime == true)
            if plans.count > 1 { planPicker(plans).disabled(isBusy) }
            if let chosen {
                SubscribeButton(plan: chosen) { requestPurchase(chosen) }
                    .disabled(isBusy)
            }
        }
        .padding(.horizontal, InterfaceLayout.contentInset)
        .padding(.bottom, bottomInset)
    }

    private var isBusy: Bool { purchase != nil || restore != nil }

    @ViewBuilder private func planPicker(_ plans: [SubscriptionPlan]) -> some View {
        if typeSize.isAccessibilitySize {
            planMenu(plans)
        } else {
            InterfaceSegmentedPicker(
                Strings.localized("Plan"), identifier: "subscription.plan", selection: $selection,
                choices: plans.map { .init(title(of: $0, among: plans), value: $0.id) }, fillsWidth: true
            )
            .controlSize(.large)
        }
    }

    private func planMenu(_ plans: [SubscriptionPlan]) -> some View {
        let chosen = plans.first { $0.id == selection }.map { title(of: $0, among: plans) } ?? ""
        return Menu {
            Picker(Strings.localized("Plan"), selection: $selection) {
                ForEach(plans) { Text(verbatim: title(of: $0, among: plans)).tag($0.id) }
            }
            .pickerStyle(.inline)
        } label: {
            HStack(alignment: .firstTextBaseline, spacing: SubscriptionLayout.spacing) {
                Text(verbatim: chosen)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.subheadline)
                    .accessibilityHidden(true)
            }
            .font(.headline)
            .padding(.horizontal, SubscriptionLayout.spacing)
            .frame(minHeight: SubscriptionLayout.planMenuHeight)
        }
        .buttonStyle(.glass)
        .buttonBorderShape(.capsule)
        .accessibilityLabel(Text(verbatim: Strings.localized("Plan")))
        .accessibilityValue(Text(verbatim: chosen))
        .accessibilityIdentifier("subscription.plan")
    }

    /// Three choices leave no room for prices; the button beneath shows the chosen one.
    private func title(of plan: SubscriptionPlan, among plans: [SubscriptionPlan]) -> String {
        plans.count > 2 && !typeSize.isAccessibilitySize ? plan.title : "\(plan.title) · \(plan.price)"
    }

    private func legalLinks(isOneTime: Bool = false) -> some View {
        SubscriptionLegalLinks(
            isOneTime: isOneTime, isRestoring: restore != nil, onRestore: requestRestore,
            onTerms: { page = WebPage(url: content.terms) }, onPrivacy: { page = WebPage(url: content.privacy) }
        )
    }

    // MARK: The store

    private func loadPlans() async {
        guard case .loading = offer else { return }
        let plans = try? await store.plans()
        guard !Task.isCancelled else { return }
        if let plans, let first = plans.first {
            if !plans.contains(where: { $0.id == selection }) { selection = first.id }
            offer = .plans(plans)
        } else {
            offer = .unavailable
        }
    }

    private func requestPurchase(_ plan: SubscriptionPlan) {
        guard !isBusy else { return }
        purchase = plan
        onPurchaseStart()
    }

    private func buyChosenPlan() async {
        guard let plan = purchase else { return }
        var purchased = false
        defer {
            purchase = nil
            onPurchaseEnd(purchased)
        }
        do {
            purchased = try await store.purchase(plan)
        } catch is CancellationError {
            return
        } catch {
            issue = .purchase(error.localizedDescription)
        }
    }

    private func requestRestore() {
        guard !isBusy else { return }
        restore = UUID()
    }

    private func restorePurchases() async {
        guard let request = restore else { return }
        defer { if restore == request { restore = nil } }
        do {
            try await store.restore()
        } catch {
            guard !Task.isCancelled, !(error is CancellationError), restore == request else { return }
            issue = .restore(error.localizedDescription)
        }
    }
}

/// A feature's scene in the middle of the room, which gives way to the next one as the strip moves on.
private struct SubscriptionSceneStage: View {
    let feature: SubscriptionFeature
    let scene: (SubscriptionFeature) -> AnyView
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { room in
            let stage = SubscriptionLayout.sceneSize
            let scale = min(room.size.width / stage.width, room.size.height / stage.height, SubscriptionLayout.largestSceneScale)
            ZStack {
                scene(feature)
                    .id(feature.id)
                    .transition(reduceMotion ? AnyTransition.opacity : AnyTransition(.blurReplace))
            }
            .animation(.smooth(duration: SubscriptionLayout.sceneChange), value: feature.id)
            .frame(width: stage.width, height: stage.height)
            .scaleEffect(scale)
            .frame(width: room.size.width, height: room.size.height)
        }
        // The scenes are drawings: their words keep their size with the rest of the drawing, and VoiceOver has the strip's.
        .dynamicTypeSize(.large)
        .accessibilityHidden(true)
    }
}

/// The one filled button: what it does, the price of the plan chosen above it, and two chevrons that nod when tapped.
private struct SubscribeButton: View {
    let plan: SubscriptionPlan
    let action: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var taps = 0

    var body: some View {
        Button(role: .confirm) {
            if !reduceMotion { taps += 1 }
            action()
        } label: {
            label
                .font(.title3.weight(.semibold))
                .contentTransition(.numericText())
                .frame(maxWidth: .infinity, minHeight: SubscriptionLayout.actionLabelHeight)
                .padding(SubscriptionLayout.spacing)
                .contentShape(Capsule())
        }
        .kaizoshaGlassButtonStyle(.init(tint: .primary))
        .frame(maxWidth: .infinity, minHeight: SubscriptionLayout.actionHeight)
        .contentShape(Capsule())
        .layoutPriority(1)
        .accessibilityLabel(Text(verbatim: plan.isOneTime
            ? Strings.localized("Buy \(plan.name), \(plan.price)")
            : Strings.localized("Subscribe to \(plan.name), \(plan.price)")))
        .accessibilityIdentifier("subscription.subscribe")
    }

    private var title: Text {
        Text(verbatim: plan.isOneTime ? Strings.localized("Buy Once") : Strings.localized("Subscribe"))
    }

    @ViewBuilder private var label: some View {
        if typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: SubscriptionLayout.spacing) {
                title.fixedSize(horizontal: false, vertical: true)
                HStack(alignment: .firstTextBaseline, spacing: SubscriptionLayout.wideSpacing) {
                    price
                    Spacer(minLength: SubscriptionLayout.spacing)
                    symbol
                }
            }
        } else {
            HStack(spacing: SubscriptionLayout.wideSpacing) {
                title.lineLimit(1).minimumScaleFactor(0.7)
                Spacer(minLength: SubscriptionLayout.wideSpacing)
                price
                symbol
            }
        }
    }

    private var price: some View {
        Text(verbatim: plan.price)
            .font(.subheadline.weight(.semibold).monospacedDigit())
            .lineLimit(1)
            .layoutPriority(1)
            .contentTransition(.numericText())
            .animation(reduceMotion ? nil : .snappy(duration: 0.32, extraBounce: 0), value: plan.price)
    }

    private var symbol: some View {
        Image(systemName: "chevron.forward.2")
            .font(.title2)
            .symbolRenderingMode(.hierarchical)
            .symbolEffect(.bounce.up.wholeSymbol, options: .speed(1.35).nonRepeating, value: taps)
    }
}

/// What the App Store asks a subscription to say, in one line, or two, or a list where text is large.
private struct SubscriptionLegalLinks: View {
    let isOneTime: Bool
    let isRestoring: Bool
    let onRestore: () -> Void
    let onTerms: () -> Void
    let onPrivacy: () -> Void

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: SubscriptionLayout.spacing) {
                promise
                separator
                links(separated: true)
            }
            .fixedSize(horizontal: true, vertical: false)
            VStack(spacing: SubscriptionLayout.spacing / 2) {
                promise
                HStack(spacing: SubscriptionLayout.spacing) { links(separated: true) }
            }
            .fixedSize(horizontal: true, vertical: false)
            VStack(spacing: SubscriptionLayout.spacing / 2) {
                promise
                links(separated: false)
            }
        }
        .font(.caption2.weight(.semibold))
        .textCase(.uppercase)
        .tracking(0.55)
        .foregroundStyle(.secondary)
        .multilineTextAlignment(.center)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("subscription.legal")
    }

    private var promise: some View {
        Text(verbatim: isOneTime ? Strings.localized("One-time purchase") : Strings.localized("Cancel anytime"))
            .accessibilityIdentifier("subscription.promise")
    }

    private var separator: some View { Text(verbatim: "·").accessibilityHidden(true) }

    @ViewBuilder private func links(separated: Bool) -> some View {
        link(accessibilityLabel: Strings.localized("Restore Purchases"), identifier: "subscription.restore", action: onRestore) {
            if isRestoring {
                ProgressView().controlSize(.small)
            } else {
                Text(verbatim: Strings.localized("Restore"))
            }
        }
        .disabled(isRestoring)
        if separated { separator }
        link(accessibilityLabel: Strings.localized("Terms of Service"), identifier: "subscription.terms", action: onTerms) {
            Text(verbatim: Strings.localized("Terms"))
        }
        if separated { separator }
        link(accessibilityLabel: Strings.localized("Privacy Policy"), identifier: "subscription.privacy", action: onPrivacy) {
            Text(verbatim: Strings.localized("Privacy"))
        }
    }

    private func link<Label: View>(
        accessibilityLabel: String, identifier: String, action: @escaping () -> Void, @ViewBuilder label: () -> Label
    ) -> some View {
        Button(action: action) {
            label()
                .frame(minWidth: SubscriptionLayout.tapTarget)
                .padding(.vertical, SubscriptionLayout.spacing)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: accessibilityLabel))
        .accessibilityIdentifier(identifier)
    }
}

private struct SubscriptionWebPage: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> SFSafariViewController {
        let controller = SFSafariViewController(url: url)
        controller.dismissButtonStyle = .close
        return controller
    }

    func updateUIViewController(_ controller: SFSafariViewController, context: Context) {}
}
