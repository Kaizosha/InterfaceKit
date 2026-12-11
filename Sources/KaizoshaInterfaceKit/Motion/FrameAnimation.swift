import UIKit

/// Runs a closure once per display frame until it reports that it has finished.
@MainActor
final class FrameAnimation {
    private var displayLink: CADisplayLink?
    private var startTimestamp: CFTimeInterval?
    private let step: (CFTimeInterval) -> Bool

    /// - Parameter step: Receives the elapsed time and returns `true` once finished.
    init(step: @escaping (CFTimeInterval) -> Bool) {
        self.step = step
    }

    func start() {
        guard displayLink == nil else { return }
        let displayLink = CADisplayLink(target: self, selector: #selector(advance(_:)))
        displayLink.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 120, preferred: 120)
        displayLink.add(to: .main, forMode: .common)
        self.displayLink = displayLink
    }

    func cancel() {
        displayLink?.invalidate()
        displayLink = nil
    }

    @objc private func advance(_ displayLink: CADisplayLink) {
        let start = startTimestamp ?? displayLink.timestamp
        startTimestamp = start
        if step(max(displayLink.targetTimestamp - start, 0)) { cancel() }
    }
}

/// Timing functions shared by the logo and launch animations.
nonisolated enum MotionCurve {
    /// Progress from 0 toward 1 for a spring released with a normalized velocity.
    static func spring(
        mass: Double = 1,
        stiffness: Double,
        damping: Double,
        initialVelocity: Double = 0
    ) -> (progress: (Double) -> Double, settlingDuration: Double) {
        let natural = (stiffness / mass).squareRoot()
        let ratio = damping / (2 * (stiffness * mass).squareRoot())
        let decay = ratio * natural
        let settling = log(1_000) / max(decay, 0.001)
        if ratio < 1 {
            let damped = natural * (1 - ratio * ratio).squareRoot()
            let sine = (decay - initialVelocity) / damped
            return ({ time in
                1 - exp(-decay * time) * (cos(damped * time) + sine * sin(damped * time))
            }, settling)
        }
        return ({ time in
            1 - exp(-natural * time) * (1 + (natural - initialVelocity) * time)
        }, log(1_000) / max(natural, 0.001) * 1.6)
    }

    /// A spring described by how long it takes and how much it overshoots.
    static func spring(duration: Double, bounce: Double) -> (progress: (Double) -> Double, settlingDuration: Double) {
        let natural = 2 * Double.pi / duration
        return spring(stiffness: natural * natural, damping: 4 * Double.pi * (1 - bounce) / duration)
    }

    /// A cubic Bézier timing curve through (0, 0) and (1, 1).
    static func bezier(_ x1: Double, _ y1: Double, _ x2: Double, _ y2: Double) -> (Double) -> Double {
        func coordinate(_ t: Double, _ a: Double, _ b: Double) -> Double {
            let inverse = 1 - t
            return 3 * inverse * inverse * t * a + 3 * inverse * t * t * b + t * t * t
        }
        return { fraction in
            let x = min(max(fraction, 0), 1)
            var low = 0.0
            var high = 1.0
            var t = x
            for _ in 0..<24 {
                let value = coordinate(t, x1, x2)
                if abs(value - x) < 0.000_01 { break }
                if value < x { low = t } else { high = t }
                t = (low + high) / 2
            }
            return coordinate(t, y1, y2)
        }
    }

    static func easeOut(_ fraction: Double) -> Double {
        bezier(0, 0, 0.58, 1)(fraction)
    }
}
