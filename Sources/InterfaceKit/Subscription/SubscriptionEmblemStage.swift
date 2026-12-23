import SwiftUI
import UIKit

/// Carries one emblem between the space above the plans and the room beside the plans' headline.
///
/// The two places are in two sheets, and neither can draw outside itself, so the emblem stands above both, in the
/// window. Where it is and how large follows the plans' sheet: at half height it is in the space above, at full height
/// beside the headline, and between the two it is on its way, under the finger. It is the same emblem throughout, so
/// it can be pulled about wherever it is.
@MainActor
final class SubscriptionEmblemStage: NSObject {
    enum Place { case above, headline }

    private let label: String
    private let artwork: (CGFloat) -> AnyView
    private weak var above: UIView?
    private weak var headline: UIView?
    private var emblem: KaizoshaLogoView?
    private let motion = SubscriptionEmblemMotion()
    private weak var raisedOver: UIView?
    private var link: CADisplayLink?
    /// How many frames in a row neither place was on screen, and for how many the emblem was left as it is.
    private var missingFrames = 0
    private var heldFrames = 0
    /// What the last frame showed, and how far the plans had moved in it.
    private var last: Reading?
    private var lastMove: CGFloat = 0
    /// A sheet swaps its content in two steps, so a few empty frames are not the end.
    private static let patience = 4

    init(label: String, artwork: @escaping (CGFloat) -> AnyView) {
        self.label = label
        self.artwork = artwork
    }

    func setPlace(_ view: UIView, as place: Place) {
        switch place {
        case .above: above = view
        case .headline: headline = view
        }
        guard link == nil else { return }
        let link = CADisplayLink(target: EmblemFrame(self), selector: #selector(EmblemFrame.step))
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    /// The window holds the emblem, so one whose sheet is gone would stay there, unseen and in the way of touches.
    isolated deinit {
        link?.invalidate()
        emblem?.removeFromSuperview()
    }

    /// Takes the emblem away with the screen it belongs to.
    private func close() {
        link?.invalidate()
        link = nil
        last = nil
        guard let emblem else { return }
        self.emblem = nil
        UIView.animate(withDuration: 0.18) { emblem.alpha = 0 } completion: { _ in emblem.removeFromSuperview() }
    }

    fileprivate func follow() {
        guard let window = above?.window ?? headline?.window else {
            missingFrames += 1
            if missingFrames > Self.patience { close() }
            return
        }
        guard let now = reading(in: window) else { return }
        missingFrames = 0
        last = now
        let emblem = self.emblem ?? makeEmblem(in: window)
        // A sheet that opens later stands above the emblem, so lift it over the plans once, and over nothing after them.
        if let sheet = headline?.presentedSheet, sheet !== raisedOver {
            raisedOver = sheet
            window.bringSubviewToFront(emblem)
        }

        let full = SubscriptionLayout.emblemSize.height
        let endScale = SubscriptionLayout.emblemBesideHeadline / full
        guard let start = now.space else {
            if abs(motion.progress - 1) > 0.002 { motion.progress = 1 }
            if let end = now.room { place(emblem, at: end.middle, scale: endScale, alpha: 1) }
            return
        }
        let startScale = min(1, start.height * SubscriptionLayout.emblemShareOfSpace / full)
        // Where the plans' top edge is when the emblem has arrived.
        let arrival = start.minY + SubscriptionLayout.emblemArrival
        let eased = now.top.map { Self.progress(of: $0, from: start.maxY, to: arrival) } ?? 0
        let shown = now.room == nil ? 0 : eased
        if abs(motion.progress - shown) > 0.002 { motion.progress = shown }

        guard let room = now.room, let top = now.top else {
            // No room beside the headline: the sheet covers it as it rises.
            place(emblem, at: start.middle, scale: startScale, alpha: 1 - eased)
            return
        }
        // It heads for where the headline comes to rest, not for where it is now: that is still far down while the
        // plans rise, and the emblem would sink over their words before it rose with them.
        let from = start.middle
        let to = CGPoint(x: room.midX, y: room.midY - max(top - arrival, 0))
        if UIAccessibility.isReduceMotionEnabled {
            // It fades out of one place and into the other.
            let arrived = eased > 0.5
            place(emblem, at: arrived ? to : from, scale: arrived ? endScale : startScale, alpha: abs(eased - 0.5) * 2)
        } else {
            place(emblem, at: CGPoint(x: from.x + (to.x - from.x) * eased, y: from.y + (to.y - from.y) * eased),
                scale: startScale + (endScale - startScale) * eased, alpha: 1)
        }
    }

    /// How far the emblem is on its way when the plans' top edge is at `top`: 0 at `start` and below, 1 at `arrival`
    /// and above, slow at both ends.
    static func progress(of top: CGFloat, from start: CGFloat, to arrival: CGFloat) -> CGFloat {
        let share = min(max((start - top) / max(start - arrival, 1), 0), 1)
        return share * share * (3 - 2 * share)
    }

    /// Where everything the emblem follows is drawn in one frame.
    private struct Reading {
        /// The space above the plans.
        var space: CGRect?
        /// The room beside the headline.
        var room: CGRect?
        /// The top edge of the plans' sheet.
        var top: CGFloat?
    }

    /// This frame's reading, or none when the emblem should stay as it is: as a drag begins, the system can say for one
    /// frame that the plans' sheet is at the top of the screen, and a sheet that swaps its content leaves its places
    /// empty for a frame or two.
    private func reading(in window: UIWindow) -> Reading? {
        var now = Reading()
        now.space = above.flatMap { Self.frame(of: $0, in: window) }.flatMap { $0.height > 1 ? $0 : nil }
        if let headline, headline.window === window, headline.bounds.height > 1, let sheet = headline.presentedSheet,
           let plans = Self.frame(of: sheet, in: window), sheet.bounds.width > 1 {
            // The sheet is drawn a little smaller at half height, and the room within it with it.
            let drawn = plans.width / sheet.bounds.width
            let room = headline.convert(headline.bounds, to: sheet)
            now.top = plans.minY
            now.room = CGRect(x: plans.minX + room.minX * drawn, y: plans.minY + room.minY * drawn,
                              width: room.width * drawn, height: room.height * drawn)
        }
        let isEmpty = now.space == nil && now.room == nil
        guard let last else { return isEmpty ? nil : now }
        let lost = last.space != nil && now.space == nil || last.room != nil && now.room == nil
        let moved: CGFloat? = if let before = last.top, let top = now.top { top - before } else { nil }
        let leapt = moved.map { abs($0 - lastMove) > SubscriptionLayout.emblemLeap } ?? false
        if lost || leapt, heldFrames < (lost ? Self.patience : 1) {
            heldFrames += 1
            return nil
        }
        lastMove = (moved ?? 0) / CGFloat(heldFrames + 1)
        heldFrames = 0
        return isEmpty ? nil : now
    }

    private func makeEmblem(in window: UIWindow) -> KaizoshaLogoView {
        let size = SubscriptionLayout.emblemSize
        let emblem = KaizoshaLogoView(size: size, label: label, identifier: "subscription.emblem") { [motion, artwork] in
            SubscriptionEmblemArtwork(motion: motion, artwork: artwork)
        }
        // Metal with nothing around it: on white, a shadow reads as a gray smudge.
        emblem.mark.castsShadow = false
        emblem.bounds = CGRect(origin: .zero, size: size)
        window.addSubview(emblem)
        self.emblem = emblem
        return emblem
    }

    private func place(_ emblem: UIView, at center: CGPoint, scale: CGFloat, alpha: CGFloat) {
        if hypot(emblem.center.x - center.x, emblem.center.y - center.y) > 0.05 { emblem.center = center }
        if abs(emblem.transform.a - scale) > 0.0005 { emblem.transform = CGAffineTransform(scaleX: scale, y: scale) }
        if abs(emblem.alpha - alpha) > 0.001 { emblem.alpha = alpha }
    }

    /// Where a view is drawn now, which while a sheet moves is not where layout says it will rest.
    private static func frame(of view: UIView, in window: UIWindow) -> CGRect? {
        guard view.window === window else { return nil }
        if let shown = view.layer.presentation(), let shownWindow = window.layer.presentation() {
            let frame = shown.convert(shown.bounds, to: shownWindow)
            if frame.minX.isFinite, frame.minY.isFinite, frame.height.isFinite { return frame }
        }
        return view.convert(view.bounds, to: window)
    }
}

/// Where the emblem is between its two places, which the stage sets as the plans move.
@MainActor @Observable
final class SubscriptionEmblemMotion {
    /// 0 above the plans, 1 beside the headline.
    var progress: CGFloat = 0
}

/// The app's emblem, drawn again by itself as it travels, with nothing around it drawn again.
private struct SubscriptionEmblemArtwork: View {
    let motion: SubscriptionEmblemMotion
    let artwork: (CGFloat) -> AnyView

    var body: some View {
        artwork(motion.progress)
            .frame(width: SubscriptionLayout.emblemSize.width, height: SubscriptionLayout.emblemSize.height)
    }
}

/// A display link keeps its target alive, so it holds this instead of the stage.
private final class EmblemFrame: NSObject {
    private weak var stage: SubscriptionEmblemStage?
    init(_ stage: SubscriptionEmblemStage) { self.stage = stage }

    @MainActor @objc func step(_ link: CADisplayLink) {
        guard let stage else { link.invalidate(); return }
        stage.follow()
    }
}

/// Marks where the emblem can stand. It draws nothing and takes no touches.
struct SubscriptionEmblemPlace: UIViewRepresentable {
    let stage: SubscriptionEmblemStage
    let place: SubscriptionEmblemStage.Place

    func makeUIView(context: Context) -> Marker {
        let view = Marker()
        view.isUserInteractionEnabled = false
        view.onWindow = { [stage, place] in stage.setPlace($0, as: place) }
        return view
    }

    func updateUIView(_ view: Marker, context: Context) {}

    final class Marker: UIView {
        var onWindow: ((UIView) -> Void)?

        override func didMoveToWindow() {
            super.didMoveToWindow()
            if window != nil { onWindow?(self) }
        }
    }
}

private extension CGRect {
    var middle: CGPoint { CGPoint(x: midX, y: midY) }
}

private extension UIView {
    /// The sheet this view is shown in.
    var presentedSheet: UIView? {
        var responder: UIResponder? = self
        while let current = responder {
            if let controller = current as? UIViewController, controller.parent == nil {
                return controller.presentationController?.presentedView
            }
            responder = current.next
        }
        return nil
    }
}
