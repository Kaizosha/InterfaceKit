import UIKit

/// Owns the sampled native-sheet geometry for one Start presentation.
/// UIKit's model frame supplies the resting baseline while its presentation
/// frame drives both the native entrance and interactive dismissal.
@MainActor
final class StartSheetMotionState {
    private(set) var sheetTop: CGFloat?
    private(set) var restingSheetTop: CGFloat?
    private(set) var logoViewport: StartLogoViewport?
    var windowHeight: CGFloat { logoViewport?.windowSize.height ?? 0 }
    private(set) var sheetVelocity: CGFloat = 0
    private(set) var isTracking = false
    private(set) var isSettled = false
    private(set) var isCompletingHandoff = false
    /// Called after any sampled value changes so the logo can redraw.
    var onChange: (() -> Void)?

    private var lastSheetTop: CGFloat?
    private var lastTimestamp: CFTimeInterval?
    private var stationaryFrameCount = 0
    private var hasResolvedRestingFrame = false
    private var handoffTrajectory: KaizoshaLaunchLogoHandoffTrajectory?
    private var handoffStartTimestamp: CFTimeInterval?
    private var handoffReachedTarget = false
    private var handoffDisplayLink: CADisplayLink?
    private var handoffDisplayLinkTarget: HandoffDisplayLinkTarget?
    private var handoffCompletion: (@MainActor () -> Void)?

    // Avoid synthesized isolated deinitialization on older iOS 26 runtimes.
    // https://github.com/swiftlang/swift/issues/88036
    deinit {}

    func record(
        sheetFrame: CGRect,
        restingSheetFrame: CGRect? = nil,
        windowBounds: CGRect,
        windowSafeAreaTop: CGFloat,
        isPhone: Bool,
        timestamp: CFTimeInterval
    ) {
        guard !isCompletingHandoff,
            sheetFrame.minY.isFinite,
            windowBounds.width.isFinite, windowBounds.width > 0,
            windowBounds.height.isFinite, windowBounds.height > 0
        else {
            return
        }

        let viewport = StartLogoViewport(
            windowSize: windowBounds.size,
            safeAreaTop: windowSafeAreaTop,
            isPhone: isPhone
        )
        if logoViewport != viewport {
            resetForViewport(viewport)
        }

        isTracking = true

        if !isSettled,
            let restingSheetFrame,
            restingSheetFrame.minY.isFinite,
            restingSheetFrame.minY >= windowBounds.minY,
            restingSheetFrame.minY < windowBounds.height * 0.85
        {
            restingSheetTop = restingSheetFrame.minY
            hasResolvedRestingFrame = true
        }

        let delta = lastSheetTop.map { sheetFrame.minY - $0 } ?? 0
        if let lastTimestamp {
            let sampleElapsed = max(timestamp - lastTimestamp, 1.0 / 240.0)
            let instantaneousVelocity = delta / sampleElapsed
            sheetVelocity = sheetVelocity * 0.72 + instantaneousVelocity * 0.28
        }

        if !isSettled {
            if !hasResolvedRestingFrame {
                restingSheetTop = min(
                    restingSheetTop ?? sheetFrame.minY,
                    sheetFrame.minY
                )
            } else {
                sheetTop = sheetFrame.minY
            }

            let isNearStationary =
                abs(delta) < 0.35
                && sheetFrame.minY < windowBounds.height * 0.85
            stationaryFrameCount =
                isNearStationary
                ? stationaryFrameCount + 1
                : 0
            if stationaryFrameCount >= 5 {
                isSettled = true
                sheetVelocity = 0
                sheetTop = restingSheetTop
            }
        } else {
            sheetTop = sheetFrame.minY
        }

        lastSheetTop = sheetFrame.minY
        lastTimestamp = timestamp
        onChange?()
    }

    /// Continues an interactive native dismissal from its final sampled frame.
    /// Programmatic transitions and Reduce Motion still clean up immediately.
    func finishDismissal(
        reduceMotion: Bool,
        onComplete: @escaping @MainActor () -> Void
    ) {
        if isCompletingHandoff {
            handoffCompletion = onComplete
            return
        }

        guard !reduceMotion, startVelocityHandoff() else {
            endPresentation()
            onComplete()
            return
        }

        handoffCompletion = onComplete
    }

    /// Starts the continuation as soon as the native sheet stops reporting frames.
    func samplingDidEnd(reduceMotion: Bool) {
        guard !reduceMotion, !isCompletingHandoff else {
            return
        }

        _ = startVelocityHandoff()
    }

    @discardableResult
    private func startVelocityHandoff() -> Bool {
        guard isSettled,
            let sheetTop,
            let restingSheetTop,
            let trajectory = KaizoshaLaunchLogoHandoffTrajectory(
                sheetTop: sheetTop,
                restingSheetTop: restingSheetTop,
                windowHeight: windowHeight,
                releaseVelocity: max(sheetVelocity, 0)
            )
        else {
            return false
        }

        isTracking = false
        isCompletingHandoff = true
        handoffTrajectory = trajectory
        handoffStartTimestamp = nil
        handoffReachedTarget = false

        let target = HandoffDisplayLinkTarget(owner: self)
        let displayLink = CADisplayLink(
            target: target,
            selector: #selector(HandoffDisplayLinkTarget.advance(_:))
        )
        displayLink.preferredFrameRateRange = CAFrameRateRange(
            minimum: 60,
            maximum: 120,
            preferred: 120
        )
        displayLink.add(to: .main, forMode: .common)
        handoffDisplayLinkTarget = target
        handoffDisplayLink = displayLink
        onChange?()
        return true
    }

    func endPresentation() {
        stopHandoffDriver()
        clearPresentationState()
    }

    func advanceHandoff(at timestamp: CFTimeInterval) {
        guard let handoffTrajectory else {
            finishHandoff()
            return
        }

        if handoffReachedTarget {
            finishHandoff()
            return
        }

        let startTimestamp = handoffStartTimestamp ?? timestamp
        handoffStartTimestamp = startTimestamp
        let sample = handoffTrajectory.sample(
            at: max(timestamp - startTimestamp, 0)
        )
        sheetTop = sample.sheetTop
        sheetVelocity = sample.sheetVelocity
        handoffReachedTarget = sample.progress >= 1
        onChange?()
    }

    private func finishHandoff() {
        let completion = handoffCompletion
        stopHandoffDriver()
        clearPresentationState()
        completion?()
    }

    private func stopHandoffDriver() {
        handoffDisplayLink?.invalidate()
        handoffDisplayLink = nil
        handoffDisplayLinkTarget = nil
        handoffTrajectory = nil
        handoffStartTimestamp = nil
        handoffReachedTarget = false
        handoffCompletion = nil
    }

    private func clearPresentationState() {
        sheetTop = nil
        restingSheetTop = nil
        logoViewport = nil
        sheetVelocity = 0
        isTracking = false
        isSettled = false
        isCompletingHandoff = false
        lastSheetTop = nil
        lastTimestamp = nil
        stationaryFrameCount = 0
        hasResolvedRestingFrame = false
        onChange?()
    }

    private func resetForViewport(_ viewport: StartLogoViewport) {
        logoViewport = viewport
        sheetTop = nil
        restingSheetTop = nil
        sheetVelocity = 0
        isSettled = false
        lastSheetTop = nil
        lastTimestamp = nil
        stationaryFrameCount = 0
        hasResolvedRestingFrame = false
    }

    @MainActor
    final class HandoffDisplayLinkTarget {
        weak var owner: StartSheetMotionState?

        init(owner: StartSheetMotionState) {
            self.owner = owner
        }

        @objc func advance(_ displayLink: CADisplayLink) {
            guard let owner else {
                displayLink.invalidate()
                return
            }
            owner.advanceHandoff(at: displayLink.timestamp)
        }
    }
}
