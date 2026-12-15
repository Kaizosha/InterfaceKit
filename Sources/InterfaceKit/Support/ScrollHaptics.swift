import SwiftUI
import UIKit

/// The feel under a scroll: the same soft hum as under a drag, lighter because
/// a scroll lasts longer. It swells with the page's speed and fades as the page
/// slows. Only a finger starts it, so a page that scrolls itself is silent.
@MainActor
final class ScrollTravel {
    private var last: (offset: CGPoint, time: TimeInterval)?
    private var isMoving = false

    // See StartSheetMotionState's deinitializer for the iOS 26 runtime workaround.
    deinit {}

    static var isAllowed: Bool {
        InterfaceHaptics.isEnabled(.scrolling) && !UIAccessibility.isReduceMotionEnabled
    }

    /// How strongly the hum plays at a speed in points per second: nothing
    /// while the page is still, and never as strong as the hum under a drag.
    static func intensity(speed: CGFloat) -> CGFloat {
        guard speed.isFinite, speed > 20 else { return 0 }
        return 0.08 + min(speed / 3_000, 1).squareRoot() * 0.22
    }

    func begin() {
        guard !isMoving, Self.isAllowed else { return }
        isMoving = true
        last = nil
        TextureHaptics.shared.prepare()
    }

    func move(to offset: CGPoint, at time: TimeInterval = CACurrentMediaTime()) {
        guard isMoving else { return }
        guard let last else { self.last = (offset, time); return }
        guard time > last.time else { return }
        self.last = (offset, time)
        let distance = hypot(offset.x - last.offset.x, offset.y - last.offset.y)
        guard distance > 0 else { return }
        TextureHaptics.shared.glide(intensity: Self.intensity(speed: distance / CGFloat(time - last.time)))
    }

    func end() {
        guard isMoving else { return }
        isMoving = false
        last = nil
        TextureHaptics.shared.settle()
    }
}

/// Follows a UIKit scroll view from the touch that moves it until it rests,
/// without taking its delegate.
@MainActor
final class ScrollHaptics: NSObject {
    private weak var scrollView: UIScrollView?
    private let travel = ScrollTravel()
    private var link: CADisplayLink?

    init(_ scrollView: UIScrollView) {
        self.scrollView = scrollView
        super.init()
        scrollView.panGestureRecognizer.addTarget(self, action: #selector(panned))
    }

    deinit {}

    @objc private func panned(_ pan: UIPanGestureRecognizer) {
        guard pan.state == .began, link == nil, ScrollTravel.isAllowed else { return }
        travel.begin()
        // The link holds this object until the page rests or leaves the window.
        let link = CADisplayLink(target: self, selector: #selector(step))
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    @objc private func step(_ link: CADisplayLink) {
        guard let scrollView, scrollView.window != nil,
              scrollView.isTracking || scrollView.isDragging || scrollView.isDecelerating else {
            link.invalidate()
            self.link = nil
            travel.end()
            return
        }
        travel.move(to: scrollView.contentOffset, at: link.timestamp)
    }
}

public extension View {
    /// Gives a SwiftUI `ScrollView`, `List` or `Form` the kit's scrolling feel.
    /// The kit's own pages already have it. The person can turn it off on the
    /// Haptics page, and it is off with Reduce Motion.
    func interfaceScrollHaptics() -> some View { modifier(ScrollHapticsModifier()) }
}

private struct ScrollHapticsModifier: ViewModifier {
    @State private var travel = ScrollTravel()

    func body(content: Content) -> some View {
        content
            .onScrollPhaseChange { _, phase in
                switch phase {
                case .tracking, .interacting, .decelerating: travel.begin()
                case .idle, .animating: travel.end()
                @unknown default: travel.end()
                }
            }
            .onScrollGeometryChange(for: CGPoint.self) { $0.contentOffset } action: { _, offset in
                travel.move(to: offset)
            }
            .onDisappear { travel.end() }
    }
}
