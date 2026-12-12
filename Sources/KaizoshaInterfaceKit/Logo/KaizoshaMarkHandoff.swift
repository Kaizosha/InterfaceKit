import UIKit

/// Carries the Kaizōsha mark between the place it was pressed and the Credits
/// sheet, so the two marks read as one object. A third mark travels above both
/// sheets while the real ones are hidden, following each end as it moves.
@MainActor
final class KaizoshaMarkHandoff {
    private weak var source: KaizoshaMarkView?
    private weak var destination: KaizoshaMarkView?
    private var traveller: KaizoshaMarkView?
    private var animation: FrameAnimation?
    private var isOpen = false

    init(source: KaizoshaMarkView) {
        self.source = source
    }

    /// Flies the mark from where it was pressed into the Credits sheet as the sheet rises.
    func open(to destination: KaizoshaMarkView) {
        guard !isOpen, !UIAccessibility.isReduceMotionEnabled,
              let source, let window = source.window, let start = Self.center(of: source, in: window) else { return }
        isOpen = true
        self.destination = destination
        destination.alpha = 0
        let traveller = makeTraveller(like: source, at: start, in: window)
        source.alpha = 0

        var lastStart = start
        var arrivalBegan: CFTimeInterval?
        fly { [self, weak source, weak destination, weak window] elapsed, progress, duration in
            guard let window, let destination else { self.restore(); return true }
            if let source, let point = Self.center(of: source, in: window) { lastStart = point }
            // The sheet's content joins the window a moment after the press.
            guard let end = Self.center(of: destination, in: window) else {
                traveller.center = lastStart
                return false
            }
            let began = arrivalBegan ?? elapsed
            arrivalBegan = began
            let time = elapsed - began
            traveller.center = Self.point(from: lastStart, to: end, progress: progress(time))
            guard time >= duration else { return false }
            destination.alpha = 1
            self.retire(traveller)
            return true
        }
    }

    /// Flies the mark back to where it came from as the Credits sheet leaves.
    func close() {
        guard isOpen, !UIAccessibility.isReduceMotionEnabled,
              let source, let destination, let window = destination.window ?? source.window,
              let start = Self.center(of: destination, in: window) else {
            restore()
            return
        }
        isOpen = false
        clearTraveller()
        let traveller = makeTraveller(like: destination, at: start, in: window)
        destination.alpha = 0
        source.alpha = 0

        var lastStart = start
        fly { [self, weak source, weak destination, weak window] elapsed, progress, duration in
            guard let window, let source, let end = Self.center(of: source, in: window) else {
                self.restore()
                return true
            }
            if let destination, let point = Self.center(of: destination, in: window) { lastStart = point }
            traveller.center = Self.point(from: lastStart, to: end, progress: progress(elapsed))
            guard elapsed >= duration else { return false }
            source.alpha = 1
            self.retire(traveller)
            return true
        }
    }

    /// Carries the mark home with the Credits sheet while it is dragged away:
    /// the further the sheet is pulled, the nearer the mark is to the place it
    /// was pressed. Letting go flies it the rest of the way, or back into the
    /// sheet when the sheet springs back up.
    func follow(_ sheet: UIView, through coordinator: any UIViewControllerTransitionCoordinator) {
        guard isOpen, !UIAccessibility.isReduceMotionEnabled,
              let source, let destination, let window = destination.window ?? source.window,
              let start = Self.center(of: destination, in: window),
              let restingTop = Self.frame(of: sheet, in: window)?.minY else {
            restore()
            return
        }
        animation?.cancel()
        animation = nil
        clearTraveller()
        let traveller = makeTraveller(like: destination, at: start, in: window)
        destination.alpha = 0
        source.alpha = 0

        // The sheet leaves through the bottom of the window.
        let travel = max(window.bounds.height - restingTop, 1)
        var home = Self.center(of: source, in: window) ?? start
        var inSheet = start
        var release: (springsBack: Bool, from: CGPoint)?
        var releasedAt: CFTimeInterval?
        coordinator.notifyWhenInteractionChanges { context in
            release = (context.isCancelled, traveller.center)
        }
        coordinator.animate(alongsideTransition: nil) { context in
            if release == nil { release = (context.isCancelled, traveller.center) }
        }
        let duration = 0.4
        let curve = MotionCurve.bezier(0.4, 0, 0.2, 1)
        let animation = FrameAnimation { [self, weak sheet, weak source, weak destination, weak window] elapsed in
            guard let window else { self.restore(); return true }
            if let source, let point = Self.center(of: source, in: window) { home = point }
            if let destination, let point = Self.center(of: destination, in: window) { inSheet = point }
            guard let release else {
                let top = sheet.flatMap { Self.frame(of: $0, in: window)?.minY } ?? restingTop
                let pulled = min(max((top - restingTop) / travel, 0), 1)
                // The opening flight's curve, run by the finger instead of the clock.
                traveller.center = Self.point(from: inSheet, to: home, progress: curve(Double(pulled)))
                return false
            }
            let began = releasedAt ?? elapsed
            releasedAt = began
            let time = elapsed - began
            let end = release.springsBack ? inSheet : home
            traveller.center = Self.point(from: release.from, to: end, progress: curve(min(time / duration, 1)))
            guard time >= duration else { return false }
            if release.springsBack {
                destination?.alpha = 1
            } else {
                self.isOpen = false
                source?.alpha = 1
            }
            self.animation = nil
            self.retire(traveller)
            return true
        }
        self.animation = animation
        animation.start()
    }

    /// Puts both marks back at once, for a dismissal with no animation.
    func restore() {
        isOpen = false
        animation?.cancel()
        animation = nil
        clearTraveller()
        source?.alpha = 1
        destination?.alpha = 1
    }

    // MARK: Flight

    /// The flight keeps this object alive until it lands, because the Credits sheet that owns it
    /// is gone before the mark is home.
    private func fly(_ step: @escaping (CFTimeInterval, (Double) -> Double, Double) -> Bool) {
        // A plain ease in and out: the mark glides to its place and stops, with no overshoot.
        let duration = 0.45
        let curve = MotionCurve.bezier(0.4, 0, 0.2, 1)
        animation?.cancel()
        let animation = FrameAnimation { [self] elapsed in
            guard step(elapsed, { curve($0 / duration) }, duration) else { return false }
            self.animation = nil
            return true
        }
        self.animation = animation
        animation.start()
    }

    private func makeTraveller(like mark: KaizoshaMarkView, at center: CGPoint, in window: UIWindow) -> KaizoshaMarkView {
        let traveller = KaizoshaMarkView()
        traveller.material = mark.material
        traveller.isUserInteractionEnabled = false
        traveller.accessibilityElementsHidden = true
        traveller.bounds = CGRect(origin: .zero, size: KaizoshaMarkView.artworkSize)
        traveller.center = center
        window.addSubview(traveller)
        self.traveller = traveller
        return traveller
    }

    /// Fades the travelling mark over the real one beneath it, so a change of shadow or light is not a jump.
    private func retire(_ traveller: KaizoshaMarkView) {
        if self.traveller === traveller { self.traveller = nil }
        UIView.animate(withDuration: 0.18, delay: 0, options: [.curveEaseOut, .allowUserInteraction]) {
            traveller.alpha = 0
        } completion: { _ in
            traveller.removeFromSuperview()
        }
    }

    private func clearTraveller() {
        traveller?.removeFromSuperview()
        traveller = nil
    }

    /// Where a mark is drawn right now, which during a sheet transition is not where layout says it will rest.
    private static func center(of mark: UIView, in window: UIWindow) -> CGPoint? {
        guard mark.window === window else { return nil }
        let middle = CGPoint(x: mark.bounds.midX, y: mark.bounds.midY)
        if let visual = mark.layer.presentation(), let visualWindow = window.layer.presentation() {
            let point = visual.convert(middle, to: visualWindow)
            if point.x.isFinite, point.y.isFinite { return point }
        }
        return mark.convert(middle, to: window)
    }

    /// Where a view is drawn right now, in the window's coordinates.
    private static func frame(of view: UIView, in window: UIWindow) -> CGRect? {
        guard view.window === window else { return nil }
        if let visual = view.layer.presentation(), let visualWindow = window.layer.presentation() {
            let frame = visual.convert(visual.bounds, to: visualWindow)
            if frame.minY.isFinite, frame.height.isFinite { return frame }
        }
        return view.convert(view.bounds, to: window)
    }

    private static func point(from start: CGPoint, to end: CGPoint, progress: Double) -> CGPoint {
        let amount = CGFloat(progress)
        return CGPoint(x: start.x + (end.x - start.x) * amount, y: start.y + (end.y - start.y) * amount)
    }
}
