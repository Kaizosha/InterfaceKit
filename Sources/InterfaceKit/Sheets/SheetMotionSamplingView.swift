import UIKit

/// Observes native presentation geometry without taking ownership of its gestures.
final class SheetMotionSamplingView: UIView {
    var onSample: ((CGRect, CGRect, CGRect, CFTimeInterval) -> Void)?
    var onSamplingEnded: (() -> Void)?
    var onWindowChanged: ((UIWindow?) -> Void)?
    var preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 120, preferred: 120)
    var isSamplingEnabled = true {
        didSet {
            if isSamplingEnabled, window != nil { startSampling() }
            else { stopSampling() }
        }
    }

    private var displayLink: CADisplayLink?
    private var didNotifySamplingEnded = false
    private lazy var displayLinkTarget = DisplayLinkTarget(owner: self)

    public override init(frame: CGRect) {
        super.init(frame: frame)
        // This full-size background observes geometry, never touches.
        isUserInteractionEnabled = false
    }

    public required init?(coder: NSCoder) {
        super.init(coder: coder)
        isUserInteractionEnabled = false
    }

    public override func didMoveToWindow() {
        super.didMoveToWindow()
        onWindowChanged?(window)
        if window == nil {
            stopSampling()
        } else if isSamplingEnabled {
            didNotifySamplingEnded = false
            startSampling()
        }
    }

    func notifySamplingEnded() {
        guard !didNotifySamplingEnded else {
            return
        }

        didNotifySamplingEnded = true
        onSamplingEnded?()
    }

    func stopSampling() {
        displayLink?.invalidate()
        displayLink = nil
    }

    private func startSampling() {
        guard displayLink == nil else {
            return
        }

        let displayLink = CADisplayLink(
            target: displayLinkTarget,
            selector: #selector(DisplayLinkTarget.sample(_:))
        )
        displayLink.preferredFrameRateRange = preferredFrameRateRange
        displayLink.add(to: .main, forMode: .common)
        self.displayLink = displayLink
    }

    func sample(at timestamp: CFTimeInterval) {
        guard let window else {
            return
        }

        var restingFrame = convert(bounds, to: window)
        // Native rubber-band transforms must not look like a layout resize.
        restingFrame.size = bounds.size

        onSample?(
            visualFrame(in: window),
            restingFrame,
            window.bounds,
            timestamp
        )
    }

    /// UIKit moves a rapidly dismissed sheet through its presentation layer.
    /// Sampling the model hierarchy can therefore report a stale or final
    /// frame while the sheet is still visibly moving on screen.
    private func visualFrame(in window: UIWindow) -> CGRect {
        guard let visualLayer = layer.presentation(),
            let visualWindowLayer = window.layer.presentation()
        else {
            return convert(bounds, to: window)
        }

        let frame = visualLayer.convert(visualLayer.bounds, to: visualWindowLayer)
        guard frame.minY.isFinite, frame.height.isFinite else {
            return convert(bounds, to: window)
        }

        return frame
    }

    @MainActor
    private final class DisplayLinkTarget {
        weak var owner: SheetMotionSamplingView?

        init(owner: SheetMotionSamplingView) {
            self.owner = owner
        }

        // See StartSheetMotionState's deinitializer for the iOS 26 runtime workaround.
        deinit {}

        @objc func sample(_ displayLink: CADisplayLink) {
            owner?.sample(at: displayLink.timestamp)
        }
    }
}
