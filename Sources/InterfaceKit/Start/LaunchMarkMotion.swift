import CoreGraphics
import Foundation

/// Where the Kaizōsha mark is at each moment of its opening: one smooth journey from below the window, through the
/// middle and up into the camera or Dynamic Island. It never stops. Only its speed changes: quick as it comes up,
/// slower as it passes the middle, quicker again on the way to the camera. It grows a little until it passes the
/// middle, then shrinks evenly and fades into the camera. Its shape never changes, and nothing is felt.
nonisolated enum LaunchMarkMotion {
    static let duration = 1.5

    /// How large the mark is as it comes up from below, as it passes the middle, and as it reaches the camera,
    /// against its size above Start. It is never larger than it is there.
    static let startScale: CGFloat = 0.7
    static let middleScale: CGFloat = 0.9
    static let endScale: CGFloat = 0.3

    /// The mark's speed as it leaves, as it passes the middle and as it reaches the camera, against its average
    /// speed. None is zero, so it never stops.
    static let leavingSpeed: CGFloat = 1.5
    static let middleSpeed: CGFloat = 0.45
    static let arrivingSpeed: CGFloat = 0.8
    /// When the mark passes the middle, as a part of `duration`.
    static let middleTime: CGFloat = 0.5

    /// How far below the middle the mark starts: out of sight beneath the window.
    static func startDistance(in viewport: CGSize, artworkHeight: CGFloat) -> CGFloat {
        viewport.height / 2 + artworkHeight * startScale
    }

    /// How far along the journey the mark is, 0 below the window and 1 in the camera, `middle` being where it
    /// passes the middle. Two cubic Hermite curves that meet at the middle at the same speed, so the speed changes
    /// smoothly; their speeds are held where each curve can only go forward.
    static func distance(at elapsed: Double, middle: CGFloat) -> CGFloat {
        let time = fraction(elapsed, from: 0, to: duration)
        let middle = min(0.9, max(0.1, middle))
        if time <= middleTime {
            return hermite(
                time / middleTime, from: 0, to: middle,
                leaving: leavingSpeed * middleTime, arriving: middleSpeed * middleTime
            )
        }
        return hermite(
            (time - middleTime) / (1 - middleTime), from: middle, to: 1,
            leaving: middleSpeed * (1 - middleTime), arriving: arrivingSpeed * (1 - middleTime)
        )
    }

    /// The mark's size `distance` along the journey.
    static func scale(at distance: CGFloat, middle: CGFloat) -> CGFloat {
        if distance <= middle {
            return startScale + (middleScale - startScale) * smoothstep(portion(distance, from: 0, to: middle))
        }
        return middleScale + (endScale - middleScale) * smoothstep(portion(distance, from: middle, to: 1))
    }

    /// The mark fades in as it comes into view, and out as it reaches the camera.
    static func opacity(at elapsed: Double, middle: CGFloat) -> Double {
        let fadingIn = smoothstep(fraction(elapsed, from: 0, to: 0.18))
        let fadingOut = smoothstep(portion(distance(at: elapsed, middle: middle), from: 0.85, to: 1))
        return Double(fadingIn * (1 - fadingOut))
    }

    /// The way the mark goes: a curve from below the window through the middle into the camera, measured along
    /// its length so the mark's speed is the same wherever the curve bends.
    struct Journey {
        /// How far along the journey the mark passes the middle.
        let middle: CGFloat
        private let start: CGPoint
        private let control: CGPoint
        private let end: CGPoint
        private let lengths: [CGFloat]
        private static let samples = 64

        init(from start: CGPoint, through middle: CGPoint, to end: CGPoint) {
            self.start = start
            self.end = end
            // A quadratic curve that passes through the middle halfway along.
            control = CGPoint(x: 2 * middle.x - (start.x + end.x) / 2, y: 2 * middle.y - (start.y + end.y) / 2)
            var lengths: [CGFloat] = [0]
            var previous = start
            for step in 1...Self.samples {
                let next = Self.point(CGFloat(step) / CGFloat(Self.samples), start, control, end)
                lengths.append(lengths[step - 1] + hypot(next.x - previous.x, next.y - previous.y))
                previous = next
            }
            self.lengths = lengths
            let total = lengths[Self.samples]
            self.middle = total > 0 ? lengths[Self.samples / 2] / total : 0.5
        }

        /// The point `distance` along the journey.
        func point(at distance: CGFloat) -> CGPoint {
            let total = lengths[Self.samples]
            guard total > 0 else { return end }
            let target = min(1, max(0, distance)) * total
            var low = 0
            var high = Self.samples
            while high - low > 1 {
                let probe = (low + high) / 2
                if lengths[probe] < target { low = probe } else { high = probe }
            }
            let span = lengths[high] - lengths[low]
            let within = span > 0 ? (target - lengths[low]) / span : 0
            return Self.point((CGFloat(low) + within) / CGFloat(Self.samples), start, control, end)
        }

        private static func point(_ t: CGFloat, _ a: CGPoint, _ b: CGPoint, _ c: CGPoint) -> CGPoint {
            let u = 1 - t
            return CGPoint(
                x: u * u * a.x + 2 * u * t * b.x + t * t * c.x,
                y: u * u * a.y + 2 * u * t * b.y + t * t * c.y
            )
        }
    }

    private static func hermite(
        _ s: CGFloat, from a: CGFloat, to b: CGFloat, leaving: CGFloat, arriving: CGFloat
    ) -> CGFloat {
        // Speeds up to twice the straight path's keep the curve going forward (Fritsch and Carlson).
        let limit = 2 * (b - a)
        let leaving = min(leaving, limit)
        let arriving = min(arriving, limit)
        let s2 = s * s
        let s3 = s2 * s
        return (2 * s3 - 3 * s2 + 1) * a + (s3 - 2 * s2 + s) * leaving + (3 * s2 - 2 * s3) * b + (s3 - s2) * arriving
    }

    private static func fraction(_ value: Double, from start: Double, to end: Double) -> CGFloat {
        CGFloat(min(1, max(0, (value - start) / (end - start))))
    }

    private static func portion(_ value: CGFloat, from start: CGFloat, to end: CGFloat) -> CGFloat {
        guard end > start else { return value >= end ? 1 : 0 }
        return min(1, max(0, (value - start) / (end - start)))
    }

    private static func smoothstep(_ value: CGFloat) -> CGFloat {
        value * value * (3 - 2 * value)
    }
}
