import SwiftUI
import UIKit

private struct SubscriptionStripWidth: PreferenceKey {
    static let defaultValue: CGFloat = 0

    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

/// Keeps the emblem and the plans in use while an explanation is open above them. SwiftUI's
/// `presentationBackgroundInteraction` does this for sheets, not for popovers.
private struct PopoverPassthrough: UIViewControllerRepresentable {
    /// A tap on the sheet behind still closes the explanation, as a tap outside a popover does.
    let onTapBehind: () -> Void

    func makeUIViewController(context: Context) -> Controller {
        let controller = Controller()
        controller.onTapBehind = onTapBehind
        return controller
    }

    func updateUIViewController(_ controller: Controller, context: Context) {
        controller.onTapBehind = onTapBehind
    }

    final class Controller: UIViewController, UIGestureRecognizerDelegate {
        var onTapBehind: () -> Void = {}
        private var tapBehind: UITapGestureRecognizer?

        // SwiftUI sets the popover's passthrough views as it presents it, so this follows.
        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            var top: UIViewController = self
            while let parent = top.parent { top = parent }
            guard let popover = top.popoverPresentationController, let window = view.window,
                  let sheet = top.presentingViewController?.view else { return }
            // The sheet can still be dragged and a plan chosen; the emblem sits in the window above it.
            popover.passthroughViews = [sheet] + window.subviews.filter { $0 is KaizoshaLogoView }
            guard tapBehind == nil else { return }
            let tap = UITapGestureRecognizer(target: self, action: #selector(tappedBehind))
            tap.cancelsTouchesInView = false
            tap.delegate = self
            sheet.addGestureRecognizer(tap)
            tapBehind = tap
        }

        override func viewWillDisappear(_ animated: Bool) {
            super.viewWillDisappear(animated)
            if let tapBehind { tapBehind.view?.removeGestureRecognizer(tapBehind) }
            tapBehind = nil
        }

        @objc private func tappedBehind() { onTapBehind() }

        // The tap reaches what is under it too: a plan, the Subscribe button, another feature.
        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                               shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }
    }
}

/// What the plans give, in a strip that moves by itself and can be dragged. A tap on a feature explains it.
struct SubscriptionFeatureStrip: View {
    let features: [SubscriptionFeature]
    /// Brings one feature after another to the middle, for the scenes that play beneath the strip.
    var playsEveryFeature = false
    /// Told which feature is in the middle of the strip, or open, as that changes.
    var onFocus: ((SubscriptionFeature) -> Void)? = nil
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOverEnabled
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.layoutDirection) private var layoutDirection
    @ScaledMetric(relativeTo: .caption) private var stripHeight = 36.0

    @State private var cycleWidth: CGFloat = 0
    @State private var startedAt = Date.now
    @State private var pausedDuration: TimeInterval = 0
    @State private var pauseStartedAt: Date?
    @State private var manualTravel: CGFloat = 0
    @State private var selectedItem: Selection?
    @State private var isTouring = false
    @State private var glide: Glide?
    @State private var viewportWidth: CGFloat = 0
    /// The middle of each feature's button within one run of them.
    @State private var middles: [SubscriptionFeature.ID: CGFloat] = [:]
    @GestureState private var dragTranslation: CGFloat = 0

    nonisolated private static let run = "subscription.features.run"

    private var travelDirection: CGFloat { layoutDirection == .rightToLeft ? -1 : 1 }

    var body: some View {
        Group {
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: SubscriptionLayout.spacing) {
                    ForEach(features) { feature in
                        featureButton(feature, copyIndex: 0)
                    }
                }
            } else if reduceMotion || voiceOverEnabled {
                ScrollView(.horizontal) {
                    featureSequence(copyIndex: 0)
                }
                .scrollIndicators(.hidden)
                .scrollEdgeEffectStyle(.soft, for: [.leading, .trailing])
                .frame(height: stripHeight)
            } else {
                continuousTicker
                    .frame(height: stripHeight)
            }
        }
        .task(id: playsEveryFeature) { await tour() }
        .onChange(of: selectedItem) { _, item in
            if let item { onFocus?(item.feature) }
        }
        .onChange(of: shouldPause, initial: true) { _, isPaused in
            if isPaused {
                pauseStartedAt = pauseStartedAt ?? .now
            } else if let pauseStartedAt {
                pausedDuration += Date.now.timeIntervalSince(pauseStartedAt)
                self.pauseStartedAt = nil
            }
        }
    }

    private var shouldPause: Bool {
        reduceMotion || voiceOverEnabled || typeSize.isAccessibilitySize || selectedItem != nil || isTouring
    }

    /// VoiceOver, Reduce Motion and large text keep the strip in the person's own hands.
    private func tour() async {
        guard playsEveryFeature, !voiceOverEnabled, !reduceMotion, !typeSize.isAccessibilitySize else { return }
        defer {
            endGlide()
            isTouring = false
        }
        do {
            try await Task.sleep(for: SubscriptionLayout.tourStart)
            isTouring = true
            // The strip stops first, and then its buttons are where the glide expects them.
            try await Task.sleep(for: .milliseconds(50))
            var isFirst = true
            while true {
                // From the one in the middle now, which may be one the person dragged there.
                if selectedItem == nil, let middle = centeredFeature(at: .now) {
                    glide = Glide(start: .now, distance: distanceToMiddle(isFirst ? middle : feature(after: middle)))
                    try await Task.sleep(for: .seconds(SubscriptionLayout.tourGlide))
                    endGlide()
                    isFirst = false
                }
                try await Task.sleep(for: SubscriptionLayout.tourPlaying)
            }
        } catch {
            // The sheet came back down.
        }
    }

    /// The one after it in the strip, which begins again after the last.
    private func feature(after feature: SubscriptionFeature) -> SubscriptionFeature {
        guard let index = features.firstIndex(of: feature) else { return feature }
        return features[(index + 1) % features.count]
    }

    /// How far the strip has to go, the shorter way round, for a feature's button to stand in the middle.
    private func distanceToMiddle(_ feature: SubscriptionFeature) -> CGFloat {
        guard cycleWidth > 0, viewportWidth > 0, let middle = middles[feature.id] else { return 0 }
        return (middle - viewportWidth / 2 - wrappedTravel(at: .now)).remainder(dividingBy: cycleWidth)
    }

    private func endGlide() {
        guard let glide else { return }
        manualTravel += glide.distance(at: .now)
        self.glide = nil
    }

    private var continuousTicker: some View {
        GeometryReader { viewport in
            TimelineView(
                .animation(minimumInterval: glide == nil ? 1.0 / 30 : nil, paused: shouldPause && glide == nil)
            ) { timeline in
                let edgeFraction = min(16 / max(viewport.size.width, 1), 0.08)
                HStack(spacing: 0) {
                    ForEach(0..<copyCount(for: viewport.size.width), id: \.self) {
                        copyIndex in
                        featureSequence(copyIndex: copyIndex)
                    }
                }
                .fixedSize(horizontal: true, vertical: false)
                .offset(x: -wrappedTravel(at: timeline.date) * travelDirection)
                .onChange(of: centeredFeature(at: timeline.date), initial: true) { _, feature in
                    if selectedItem == nil, let feature { onFocus?(feature) }
                }
                .frame(
                    width: viewport.size.width,
                    height: viewport.size.height,
                    alignment: .leading
                )
                .contentShape(Rectangle())
                .clipped()
                .mask {
                    LinearGradient(
                        stops: [
                            .init(color: .clear, location: 0),
                            .init(color: .white, location: edgeFraction),
                            .init(color: .white, location: 1 - edgeFraction),
                            .init(color: .clear, location: 1)
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                }
                .simultaneousGesture(
                    DragGesture(minimumDistance: 8)
                        .updating($dragTranslation) { value, state, _ in
                            if abs(value.translation.width) > abs(value.translation.height) {
                                state = value.translation.width
                            }
                        }
                        .onEnded { value in
                            if abs(value.translation.width) > abs(value.translation.height) {
                                manualTravel -= value.translation.width * travelDirection
                            }
                        }
                )
            }
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { viewportWidth = $0 }
        .onPreferenceChange(SubscriptionStripWidth.self) {
            measuredWidth in
            if measuredWidth > 0 && abs(cycleWidth - measuredWidth) > 0.5 {
                cycleWidth = measuredWidth
            }
        }
    }

    private func featureSequence(copyIndex: Int) -> some View {
        HStack(spacing: SubscriptionLayout.spacing) {
            ForEach(features) { feature in
                featureButton(feature, copyIndex: copyIndex)
                    .onGeometryChange(for: CGFloat.self) {
                        $0.frame(in: .named(Self.run)).midX
                    } action: { middle in
                        if copyIndex == 0 { middles[feature.id] = middle }
                    }
            }
        }
        .coordinateSpace(.named(Self.run))
        .padding(.trailing, SubscriptionLayout.spacing)
        .fixedSize(horizontal: true, vertical: false)
        .background {
            if copyIndex == 0 {
                GeometryReader { geometry in
                    Color.clear.preference(
                        key: SubscriptionStripWidth.self,
                        value: geometry.size.width
                    )
                }
            }
        }
    }

    private func featureButton(
        _ feature: SubscriptionFeature,
        copyIndex: Int
    ) -> some View {
        let item = Selection(feature: feature, copyIndex: copyIndex)

        return Button {
            selectedItem = item
        } label: {
            Text(verbatim: feature.title)
                .font(.caption.weight(.semibold))
                .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                .fixedSize(horizontal: !typeSize.isAccessibilitySize, vertical: true)
                .frame(minWidth: 84)
                .padding(.horizontal, SubscriptionLayout.spacing)
        }
        .kaizoshaGlassButtonStyle(.init(tint: .primary))
        .controlSize(.small)
        .fixedSize(horizontal: !typeSize.isAccessibilitySize, vertical: false)
        .accessibilityLabel(Text(verbatim: feature.title))
        .accessibilityHint(Text(verbatim: feature.explanation))
        .accessibilityIdentifier(
            "subscription.feature.\(feature.id)"
        )
        .popover(
            isPresented: isShowingPopover(for: item),
            attachmentAnchor: .point(.bottom),
            arrowEdge: .top
        ) {
            featurePopover(for: feature)
                .presentationCompactAdaptation(typeSize.isAccessibilitySize ? .sheet : .popover)
                .background { PopoverPassthrough { isShowingPopover(for: item).wrappedValue = false } }
        }
    }

    private func featurePopover(
        for feature: SubscriptionFeature
    ) -> some View {
        ViewThatFits(in: .vertical) {
            featureExplanation(for: feature)
            ScrollView { featureExplanation(for: feature) }.interfaceScrollHaptics()
        }
        .frame(idealWidth: 260, maxWidth: 440, alignment: .leading)
    }

    private func featureExplanation(for feature: SubscriptionFeature) -> some View {
        Text(verbatim: feature.explanation)
            .font(.callout)
            .foregroundStyle(.primary)
            .fixedSize(horizontal: false, vertical: true)
            .padding(InterfaceLayout.groupedContentInset)
            .accessibilityIdentifier("subscription.feature.explanation")
    }

    private func isShowingPopover(for item: Selection) -> Binding<Bool> {
        Binding(
            get: { selectedItem == item },
            set: { isShowing in
                if !isShowing && selectedItem == item { selectedItem = nil }
            }
        )
    }

    /// The feature whose button is nearest the middle of the strip.
    private func centeredFeature(at date: Date) -> SubscriptionFeature? {
        guard cycleWidth > 0, viewportWidth > 0, !middles.isEmpty else { return nil }
        let middle = (wrappedTravel(at: date) + viewportWidth / 2).truncatingRemainder(dividingBy: cycleWidth)
        func distance(_ point: CGFloat) -> CGFloat {
            let apart = abs(point - middle).truncatingRemainder(dividingBy: cycleWidth)
            return min(apart, cycleWidth - apart)
        }
        let nearest = middles.min { distance($0.value) < distance($1.value) }?.key
        return features.first { $0.id == nearest }
    }

    private func copyCount(for viewportWidth: CGFloat) -> Int {
        guard cycleWidth > 0 else { return 3 }
        return max(3, Int(ceil(viewportWidth / cycleWidth)) + 2)
    }

    private func wrappedTravel(at date: Date) -> CGFloat {
        guard cycleWidth > 0 else { return 0 }

        let currentPause = pauseStartedAt.map {
            max(0, date.timeIntervalSince($0))
        } ?? 0
        let elapsed = max(
            0,
            date.timeIntervalSince(startedAt) - pausedDuration - currentPause
        )
        let distance = CGFloat(elapsed) * SubscriptionLayout.stripPointsPerSecond
            + manualTravel + (glide?.distance(at: date) ?? 0) - dragTranslation * travelDirection
        let wrapped = distance.truncatingRemainder(dividingBy: cycleWidth)
        return wrapped < 0 ? wrapped + cycleWidth : wrapped
    }

    /// The strip on its way to the next feature.
    private struct Glide {
        let start: Date
        let distance: CGFloat

        func distance(at date: Date) -> CGFloat {
            let progress = min(max(date.timeIntervalSince(start) / SubscriptionLayout.tourGlide, 0), 1)
            return distance * progress * progress * (3 - 2 * progress)
        }
    }

    private struct Selection: Equatable {
        let feature: SubscriptionFeature
        let copyIndex: Int
    }
}
