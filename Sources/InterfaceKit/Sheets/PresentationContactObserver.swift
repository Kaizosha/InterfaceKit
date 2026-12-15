import UIKit

final class PresentationContactObserver: UIGestureRecognizer {
    private let shouldObserve: (CGPoint, UIView?) -> Bool
    private let onBegin: (CGPoint, TimeInterval, UIView?) -> Void
    private let onMove: (CGPoint, TimeInterval) -> Void
    private let onEnd: (Bool) -> Void
    private weak var trackedTouch: UITouch?

    init(shouldObserve: @escaping (CGPoint, UIView?) -> Bool,
         onBegin: @escaping (CGPoint, TimeInterval, UIView?) -> Void,
         onMove: @escaping (CGPoint, TimeInterval) -> Void, onEnd: @escaping (Bool) -> Void) {
        self.shouldObserve = shouldObserve
        self.onBegin = onBegin
        self.onMove = onMove
        self.onEnd = onEnd
        super.init(target: nil, action: nil)
        cancelsTouchesInView = false
        delaysTouchesBegan = false
        delaysTouchesEnded = false
    }

    public override func canPrevent(_ preventedGestureRecognizer: UIGestureRecognizer) -> Bool { false }
    public override func canBePrevented(by preventingGestureRecognizer: UIGestureRecognizer) -> Bool { false }
    public override func shouldRequireFailure(of otherGestureRecognizer: UIGestureRecognizer) -> Bool { false }
    public override func shouldBeRequiredToFail(by otherGestureRecognizer: UIGestureRecognizer) -> Bool { false }

    public override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        super.touchesBegan(touches, with: event)
        // Another finger landing mid-drag, such as a thumb at the edge of the
        // screen, leaves the drag's texture playing instead of ending it.
        if trackedTouch != nil {
            for touch in touches { ignore(touch, for: event) }
            return
        }
        guard touches.count == 1, let touch = touches.first,
              shouldObserve(touch.location(in: view), touch.view) else {
            onEnd(true)
            state = .failed
            return
        }
        trackedTouch = touch
        onBegin(touch.location(in: view), touch.timestamp, touch.view)
    }

    public override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
        super.touchesMoved(touches, with: event)
        guard let trackedTouch, touches.contains(trackedTouch) else { return }
        onMove(trackedTouch.location(in: view), trackedTouch.timestamp)
    }

    public override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
        super.touchesEnded(touches, with: event)
        guard let trackedTouch, touches.contains(trackedTouch) else { return }
        onMove(trackedTouch.location(in: view), trackedTouch.timestamp)
        onEnd(false)
        state = .failed
    }

    public override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
        super.touchesCancelled(touches, with: event)
        onEnd(true)
        state = .failed
    }

    public override func reset() {
        super.reset()
        trackedTouch = nil
    }
}
