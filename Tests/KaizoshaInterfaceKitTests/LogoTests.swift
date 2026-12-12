import CoreGraphics
import Testing
@testable import KaizoshaInterfaceKit

@Suite("Logo drag")
struct LogoDragTests {
    @Test func rubberBandNeverPassesItsLimit() {
        for distance in stride(from: CGFloat(0), through: 5_000, by: 37) {
            let banded = KaizoshaLogoDragPolicy.extendedRubberBandedDistance(distance, freeDistance: 76, limit: 176)
            #expect(banded >= 0)
            #expect(banded <= 176)
            #expect(banded <= distance + 0.001)
        }
    }

    @Test func shortDragsFollowTheFingerExactly() {
        #expect(KaizoshaLogoDragPolicy.extendedRubberBandedDistance(40, freeDistance: 76, limit: 176) == 40)
    }

    @Test func directionFallsBackToVelocityThenDown() {
        let fromVelocity = KaizoshaLogoDragPolicy.resolvedDirection(translation: .zero, velocity: CGSize(width: 300, height: 0))
        #expect(fromVelocity == CGVector(dx: 1, dy: 0))
        let resting = KaizoshaLogoDragPolicy.resolvedDirection(translation: .zero, velocity: .zero)
        #expect(resting == CGVector(dx: 0, dy: 1))
    }

    @Test func presentationStaysWithinItsBounds() {
        let presentation = KaizoshaLogoInteractionPolicy.presentation(
            translation: CGSize(width: 900, height: -1_400), velocity: CGSize(width: 6_000, height: -9_000), reduceMotion: false
        )
        #expect(hypot(presentation.offset.width, presentation.offset.height) <= KaizoshaLogoInteractionPolicy.maximumPresentedDistance + 0.001)
        #expect(abs(presentation.tiltDegrees) <= 11)
        #expect((0...1).contains(presentation.stretch))
        #expect(presentation.scaleX >= 0.93 && presentation.scaleY >= 0.93)
    }

    @Test func reduceMotionRemovesStretchAndTilt() {
        let presentation = KaizoshaLogoInteractionPolicy.presentation(
            translation: CGSize(width: 300, height: 300), velocity: CGSize(width: 2_000, height: 2_000), reduceMotion: true
        )
        #expect(presentation.stretch == 0)
        #expect(presentation.tiltDegrees == 0)
        #expect(presentation.scaleX == 1 && presentation.scaleY == 1)
        #expect(hypot(presentation.offset.width, presentation.offset.height) <= KaizoshaLogoInteractionPolicy.reducedMotionMaximumDistance)
    }

    @Test func textureArrivesOnlyAfterEnoughTravel() {
        var tracker = KaizoshaLogoHapticTextureTracker()
        tracker.begin()
        #expect(tracker.feedback(translation: CGSize(width: 2, height: 0), velocity: .zero, timestamp: 0) == nil)
        let feedback = tracker.feedback(translation: CGSize(width: 12, height: 0), velocity: .zero, timestamp: 0.016)
        #expect(feedback != nil)
        #expect((feedback?.intensity ?? 0) >= 0.6 && (feedback?.intensity ?? 0) <= 1)
    }

    @Test func textureTapsLeaveRoomBetweenThem() {
        // A quick drag on ProMotion: 20 points every 1/120 s for half a second.
        var tracker = KaizoshaLogoHapticTextureTracker()
        tracker.begin()
        let velocity = CGSize(width: 0, height: 2_400)
        var taps: [Double] = []
        for frame in 1...60 {
            let time = Double(frame) / 120
            if tracker.feedback(translation: CGSize(width: 0, height: Double(frame) * 20), velocity: velocity, timestamp: time) != nil {
                taps.append(time)
            }
        }
        let gaps = zip(taps.dropFirst(), taps).map { $0 - $1 }
        #expect(taps.count >= 8)
        #expect(gaps.allSatisfy { $0 >= KaizoshaLogoDragPolicy.textureFeedbackMinimumInterval - 1e-9 })
        // Slow enough that travel, not time, sets the pace: every 7 points.
        tracker.begin()
        var slowTaps = 0
        for frame in 1...120 {
            if tracker.feedback(translation: CGSize(width: Double(frame), height: 0), velocity: CGSize(width: 120, height: 0), timestamp: Double(frame) / 120) != nil {
                slowTaps += 1
            }
        }
        #expect(slowTaps >= 15)
    }

    @Test func lightFilterMovesTowardItsTarget() {
        let filtered = KaizoshaLogoLightPolicy.filteredDirection(
            current: CGVector(dx: 0, dy: 0), target: CGVector(dx: 1, dy: -1), response: 0.5
        )
        #expect(filtered == CGVector(dx: 0.5, dy: -0.5))
    }

    @Test func pillarsSitOnTheSharedGrid() {
        let layout = KaizoshaLogoArtworkLayout.self
        #expect(layout.columnCenter(at: 0) == 20)
        #expect(layout.columnCenter(at: 2) + layout.columnWidth / 2 == layout.columnRegionWidth)
    }
}

@Suite("Motion curves")
struct MotionCurveTests {
    @Test func bezierStartsAtZeroAndEndsAtOne() {
        let curve = MotionCurve.bezier(0.4, 0, 0.2, 1)
        #expect(abs(curve(0)) < 0.001)
        #expect(abs(curve(1) - 1) < 0.001)
        #expect(curve(-3) == curve(0))
        #expect(curve(7) == curve(1))
    }

    @Test func springSettlesAtOne() {
        let spring = MotionCurve.spring(stiffness: 155, damping: 12.5, initialVelocity: 2)
        #expect(abs(spring.progress(0)) < 0.001)
        #expect(abs(spring.progress(spring.settlingDuration) - 1) < 0.01)
    }

    @Test func criticallyDampedSpringSettlesAtOne() {
        let spring = MotionCurve.spring(duration: 0.4, bounce: 0)
        #expect(abs(spring.progress(spring.settlingDuration) - 1) < 0.01)
    }
}
