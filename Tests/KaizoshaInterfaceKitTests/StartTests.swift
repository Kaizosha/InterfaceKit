import CoreGraphics
import Foundation
import Testing
@testable import KaizoshaInterfaceKit

@Suite("Start motion")
struct StartMotionTests {
    @Test func markRestsCenteredAboveTheSheet() {
        let presentation = KaizoshaLaunchLogoMotionPolicy.presentation(
            sheetTop: 440, restingSheetTop: 440, windowHeight: 874, safeAreaTop: 62, sheetVelocity: 0, reduceMotion: false
        )
        #expect(presentation.dragProgress == 0)
        #expect(presentation.centerY == 220 + KaizoshaLogoArtworkLayout.opticalCenterOffsetY)
        #expect(presentation.scaleX == 1 && presentation.scaleY == 1)
        #expect(presentation.opacity == 1)
    }

    @Test func markIsGoneWhenTheSheetHasLeft() {
        let presentation = KaizoshaLaunchLogoMotionPolicy.presentation(
            sheetTop: 874, restingSheetTop: 440, windowHeight: 874, safeAreaTop: 62, sheetVelocity: 1_200, reduceMotion: false
        )
        #expect(presentation.dragProgress == 1)
        #expect(presentation.opacity == 0)
        #expect(presentation.centerY <= 32)
        #expect(presentation.scaleY >= 0.045)
    }

    @Test func reduceMotionOnlyFadesTheMark() {
        let presentation = KaizoshaLaunchLogoMotionPolicy.presentation(
            sheetTop: 600, restingSheetTop: 440, windowHeight: 874, safeAreaTop: 62, sheetVelocity: 900, reduceMotion: true
        )
        #expect(presentation.centerY == 220 + KaizoshaLogoArtworkLayout.opticalCenterOffsetY)
        #expect(presentation.scaleX == 1 && presentation.scaleY == 1)
        #expect(presentation.tiltDegrees == 0)
        #expect(presentation.opacity < 1)
    }

    @Test func handoffContinuesToItsTargetWithoutGoingBack() throws {
        let trajectory = try #require(KaizoshaLaunchLogoHandoffTrajectory(
            sheetTop: 520, restingSheetTop: 440, windowHeight: 874, releaseVelocity: 1_400
        ))
        #expect(trajectory.sample(at: 0).sheetTop == 520)
        var last = CGFloat(520)
        for step in 0...20 {
            let sample = trajectory.sample(at: trajectory.duration * Double(step) / 20)
            #expect(sample.sheetTop >= last - 0.001)
            #expect(sample.sheetVelocity >= 0)
            last = sample.sheetTop
        }
        #expect(abs(last - trajectory.targetSheetTop) < 0.001)
        #expect((0.12...0.34).contains(trajectory.duration))
    }

    @Test func handoffIsNotNeededOnceTheSheetHasArrived() {
        #expect(KaizoshaLaunchLogoHandoffTrajectory(
            sheetTop: 2_000, restingSheetTop: 440, windowHeight: 874, releaseVelocity: 900
        ) == nil)
    }

    @Test func arrowsMeetBesideTheCenter() {
        let viewport = CGSize(width: 402, height: 874)
        let upper = LaunchArrowGeometry.placement(
            direction: 1, progress: 1, viewport: viewport, arrowSize: 45, meetHorizontalOffset: 22, meetVerticalOffset: 50
        )
        let lower = LaunchArrowGeometry.placement(
            direction: -1, progress: 1, viewport: viewport, arrowSize: 45, meetHorizontalOffset: 22, meetVerticalOffset: 50
        )
        #expect(abs(upper.x - 22) < 0.001 && abs(upper.y + 50) < 0.001)
        #expect(abs(lower.x + upper.x) < 0.001 && abs(lower.y + upper.y) < 0.001)
    }

    @Test func arrowsStartOffScreen() {
        let viewport = CGSize(width: 402, height: 874)
        let start = LaunchArrowGeometry.placement(
            direction: 1, progress: 0, viewport: viewport, arrowSize: 45, meetHorizontalOffset: 22, meetVerticalOffset: 50
        )
        #expect(start.x > viewport.width / 2)
        #expect(start.y < -viewport.height / 2)
    }

    @Test func arrowGeometryStaysFiniteInATinyWindow() {
        let placement = LaunchArrowGeometry.placement(
            direction: 1, progress: 0.5, viewport: CGSize(width: 10, height: 10), arrowSize: 45, meetHorizontalOffset: 22, meetVerticalOffset: 50
        )
        #expect(placement.x.isFinite && placement.y.isFinite && placement.rotation.isFinite)
    }

    @Test func launchHapticStopsBeforeTheArrowsMeet() throws {
        #expect(try LaunchArrowHapticPattern.make(duration: 1, elapsed: 0) != nil)
        #expect(try LaunchArrowHapticPattern.make(duration: 1, elapsed: 0.85) == nil)
        #expect(try LaunchArrowHapticPattern.make(duration: 1, elapsed: -1) == nil)
        #expect(try LaunchArrowHapticPattern.make(duration: .nan, elapsed: 0) == nil)
    }

    @Test func islandInsetIsUsedOnlyForTallPhones() {
        let phone = StartLogoViewport(windowSize: CGSize(width: 402, height: 874), safeAreaTop: 62, isPhone: true)
        #expect(phone.resolvedSafeAreaTop(fallback: 20) == 62)
        let pad = StartLogoViewport(windowSize: CGSize(width: 1_032, height: 1_376), safeAreaTop: 62, isPhone: false)
        #expect(pad.resolvedSafeAreaTop(fallback: 24) == 24)
        let landscape = StartLogoViewport(windowSize: CGSize(width: 874, height: 402), safeAreaTop: 62, isPhone: true)
        #expect(landscape.resolvedSafeAreaTop(fallback: 0) == 0)
    }

    @MainActor
    @Test func sheetSettlesAfterStandingStill() {
        let state = StartSheetMotionState()
        var changes = 0
        state.onChange = { changes += 1 }
        let window = CGRect(x: 0, y: 0, width: 402, height: 874)
        let resting = CGRect(x: 0, y: 440, width: 402, height: 434)
        for frame in 0..<8 {
            state.record(
                sheetFrame: resting, restingSheetFrame: resting, windowBounds: window,
                windowSafeAreaTop: 62, isPhone: true, timestamp: Double(frame) / 120
            )
        }
        #expect(state.isSettled)
        #expect(state.restingSheetTop == 440)
        #expect(state.sheetTop == 440)
        #expect(state.sheetVelocity == 0)
        #expect(changes == 8)

        state.endPresentation()
        #expect(state.sheetTop == nil)
        #expect(!state.isSettled)
    }

    @MainActor
    @Test func reduceMotionEndsDismissalAtOnce() {
        let state = StartSheetMotionState()
        var finished = false
        state.finishDismissal(reduceMotion: true) { finished = true }
        #expect(finished)
        #expect(!state.isCompletingHandoff)
    }
}
