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
        #expect(tracker.feedback(translation: CGSize(width: 2, height: 0), velocity: .zero) == nil)
        let feedback = tracker.feedback(translation: CGSize(width: 12, height: 0), velocity: .zero)
        #expect(feedback != nil)
        #expect((feedback?.intensity ?? 0) <= 0.54)
    }

    @Test func humFollowsTheFingersSpeed() {
        let pulled = CGSize(width: 0, height: 80)
        #expect(KaizoshaLogoDragPolicy.glideIntensity(translation: pulled, velocity: .zero) == 0)
        let slow = KaizoshaLogoDragPolicy.glideIntensity(translation: pulled, velocity: CGSize(width: 0, height: 120))
        let quick = KaizoshaLogoDragPolicy.glideIntensity(translation: pulled, velocity: CGSize(width: 0, height: 1_800))
        #expect(slow > 0 && slow < quick)
        #expect(quick <= 0.4)
        #expect(KaizoshaLogoDragPolicy.glideIntensity(translation: pulled, velocity: CGSize(width: CGFloat.infinity, height: 0)) == 0)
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
