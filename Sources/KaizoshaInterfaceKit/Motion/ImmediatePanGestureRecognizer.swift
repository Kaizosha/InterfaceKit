import UIKit

/// A pan that begins after two points of movement, so a small object follows
/// the finger at once instead of after the system's longer scroll threshold.
final class ImmediatePanGestureRecognizer: UIPanGestureRecognizer {
    private static let threshold: CGFloat = 2
    private var origin: CGPoint?

    public override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        super.touchesBegan(touches, with: event)
        if origin == nil { origin = touches.first?.location(in: nil) }
    }

    public override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
        super.touchesMoved(touches, with: event)
        guard state == .possible, let origin, let point = touches.first?.location(in: nil),
              hypot(point.x - origin.x, point.y - origin.y) >= Self.threshold else { return }
        state = .began
    }

    public override func reset() {
        super.reset()
        origin = nil
    }
}
