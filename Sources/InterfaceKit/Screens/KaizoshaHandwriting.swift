import CoreGraphics
import Foundation

/// Kon's own signature, "kon" in lowercase, as the pen moved: each stroke a
/// run of points the hand passed through, in a 180 × 120 box with y running
/// down. The pen's path between them is a smooth curve, and its width follows
/// how fast it moved.
nonisolated enum KaizoshaHandwriting {
    /// The name the kit draws in Kon's hand instead of setting it in a script.
    static let name = "kon"
    static let box = CGSize(width: 180, height: 120)

    /// Dashed off without looking, the way a signature gets rushed: the k a
    /// spike up and back with a zigzag for its arm, an o squashed small and
    /// left open, an n that manages one hump before it gives up into a long
    /// tail, and a slash underneath.
    static let strokes: [[CGPoint]] = [
        [
            // k: a fast spike up and straight back down, no loop.
            p(10, 102), p(22, 62), p(34, 24), p(41, 7), p(37, 12), p(30, 40), p(23, 72), p(18, 103),
            // Its arm and kick, zigzagged without lifting.
            p(24, 86), p(38, 68), p(47, 61), p(33, 79), p(29, 83), p(40, 92), p(52, 101),
            // o: small, squashed, never closed.
            p(60, 94), p(66, 82), p(61, 77), p(54, 85), p(55, 97), p(63, 98), p(69, 88), p(68, 79), p(74, 83),
            // n: one hump, then a long tail.
            p(78, 82), p(79, 97), p(84, 83), p(91, 79), p(94, 91), p(97, 99), p(106, 92), p(130, 83), p(176, 74),
        ],
        // A slash underneath.
        [p(26, 116), p(70, 110), p(150, 101)],
    ]

    /// How far the hand drifts from the line it means, in the box's units.
    static let tremor: CGFloat = 1.0

    struct Sample: Equatable {
        var point: CGPoint
        var width: CGFloat
        /// Ink laid down before this point, along every stroke so far.
        var length: CGFloat
        var startsStroke: Bool
    }

    /// The pen's path, a point every unit or two, with its width.
    static let samples: [Sample] = makeSamples()

    /// How much ink is down a given share of the way through the writing.
    /// The pen slows into curves, speeds along straight runs, and pauses as
    /// it lifts between strokes.
    static func drawnLength(at progress: Double) -> CGFloat {
        let timeline = Self.timeline
        guard let last = timeline.last else { return 0 }
        let time = min(max(progress, 0), 1) * last.time
        var low = 0
        var high = timeline.count - 1
        while low < high {
            let mid = (low + high) / 2
            if timeline[mid].time < time { low = mid + 1 } else { high = mid }
        }
        guard low > 0 else { return timeline[0].length }
        let a = timeline[low - 1], b = timeline[low]
        let span = b.time - a.time
        let t = span > 0 ? (time - a.time) / span : 1
        return a.length + (b.length - a.length) * CGFloat(t)
    }

    static var totalLength: CGFloat { samples.last?.length ?? 0 }

    /// The samples as the shader reads them: x, y, width and length, with a
    /// negative width where a new stroke starts.
    static let shaderPoints: [Float] = samples.flatMap { sample in
        [Float(sample.point.x), Float(sample.point.y),
         Float(sample.startsStroke ? -sample.width : sample.width), Float(sample.length)]
    }

    // MARK: Building the path

    private static func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }

    private struct Built { var samples: [Sample]; var slowness: [CGFloat] }

    private static let built: Built = build()
    private static func makeSamples() -> [Sample] { built.samples }

    private static let timeline: [(time: Double, length: CGFloat)] = {
        var result: [(time: Double, length: CGFloat)] = []
        var time = 0.0
        let samples = built.samples
        for (index, sample) in samples.enumerated() {
            if index == 0 {
                result.append((0, 0))
                continue
            }
            if sample.startsStroke {
                // The pen lifts and comes down again.
                time += 0.06
                result.append((time, sample.length))
                continue
            }
            let step = Double(sample.length - samples[index - 1].length)
            let slow = Double(built.slowness[index])
            time += step / (1 - 0.6 * slow)
            result.append((time, sample.length))
        }
        return result
    }()

    private static func build() -> Built {
        var samples: [Sample] = []
        var slowness: [CGFloat] = []
        var length: CGFloat = 0
        let pen: CGFloat = 2.8
        var wavered = 0
        for stroke in strokes {
            let intended = smooth(stroke)
            // The hand drifts slowly off the line it means, with only a trace of shake.
            let path = intended.map { point -> CGPoint in
                wavered += 1
                let i = CGFloat(wavered)
                return CGPoint(
                    x: point.x + tremor * (0.75 * sin(i * 0.071 + 1.3) + 0.25 * sin(i * 0.19) + 0.08 * sin(i * 1.7)),
                    y: point.y + tremor * (0.75 * cos(i * 0.057 + 0.4) + 0.25 * sin(i * 0.17 + 2) + 0.08 * sin(i * 1.3))
                )
            }
            let strokeLength = zip(path, path.dropFirst()).reduce(0) { $0 + distance($1.0, $1.1) }
            // How sharply the line turns at each point, spread over its
            // neighbours: a pen slows into a turn and out of it, so the ink
            // thickens gradually rather than pooling at one point.
            let turns: [CGFloat] = intended.indices.map { index in
                guard index > 0, index < intended.count - 1 else { return 0 }
                let a = angle(intended[index - 1], intended[index]), b = angle(intended[index], intended[index + 1])
                var delta = abs(b - a)
                if delta > .pi { delta = 2 * .pi - delta }
                return delta
            }
            var along: CGFloat = 0
            for (index, point) in path.enumerated() {
                if index > 0 {
                    let step = distance(path[index - 1], point)
                    along += step
                    length += step
                }
                let window = turns[max(index - 6, 0)...min(index + 6, path.count - 1)]
                let turn = min(window.reduce(0, +) / 0.9, 1)
                // A short stroke is a dab; a long one starts and ends lightly.
                let fromEnd = min(along, strokeLength - along)
                let taper = strokeLength < 12 ? 1 : min(0.3 + fromEnd / 14 * 0.7, 1)
                let width = pen * (0.6 + 0.45 * turn) * taper
                samples.append(Sample(point: point, width: width, length: length, startsStroke: index == 0))
                slowness.append(turn)
            }
        }
        return Built(samples: samples, slowness: slowness)
    }

    /// A Catmull–Rom curve through the points, a sample every unit or two.
    private static func smooth(_ points: [CGPoint]) -> [CGPoint] {
        guard points.count > 2 else {
            guard points.count == 2 else { return points }
            let steps = max(Int(distance(points[0], points[1]) / 1.5), 2)
            return (0...steps).map { i in
                let t = CGFloat(i) / CGFloat(steps)
                return CGPoint(x: points[0].x + (points[1].x - points[0].x) * t, y: points[0].y + (points[1].y - points[0].y) * t)
            }
        }
        var result: [CGPoint] = [points[0]]
        for i in 0..<(points.count - 1) {
            let p0 = points[max(i - 1, 0)], p1 = points[i], p2 = points[i + 1], p3 = points[min(i + 2, points.count - 1)]
            let steps = max(Int(distance(p1, p2) / 1.5), 2)
            for s in 1...steps {
                let t = CGFloat(s) / CGFloat(steps), t2 = t * t, t3 = t2 * t
                func axis(_ a: CGFloat, _ b: CGFloat, _ c: CGFloat, _ d: CGFloat) -> CGFloat {
                    0.5 * (2 * b + (-a + c) * t + (2 * a - 5 * b + 4 * c - d) * t2 + (-a + 3 * b - 3 * c + d) * t3)
                }
                result.append(CGPoint(x: axis(p0.x, p1.x, p2.x, p3.x), y: axis(p0.y, p1.y, p2.y, p3.y)))
            }
        }
        return result
    }

    private static func distance(_ a: CGPoint, _ b: CGPoint) -> CGFloat { hypot(b.x - a.x, b.y - a.y) }
    private static func angle(_ a: CGPoint, _ b: CGPoint) -> CGFloat { atan2(b.y - a.y, b.x - a.x) }
}
