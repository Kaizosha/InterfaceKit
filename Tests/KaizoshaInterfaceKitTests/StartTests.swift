import CoreGraphics
import Foundation
import Testing
import UIKit
@testable import KaizoshaInterfaceKit

/// Upright and on its side, on iPhone, iPad and an unfolded iPhone Duo.
private let arrowWindows: [CGSize] = [
    CGSize(width: 402, height: 874), CGSize(width: 874, height: 402),
    CGSize(width: 1032, height: 1376), CGSize(width: 1376, height: 1032),
    CGSize(width: 744, height: 1133), CGSize(width: 900, height: 900),
]

@Suite("Start motion")
struct StartMotionTests {
    private static let resting = KaizoshaLaunchLogoMotionPolicy.restingCenter(aboveSheetAt: 440, windowWidth: 402)
    private static let island = CGRect(x: 138.5, y: 14, width: 125, height: 37)

    private func presentation(
        sheetTop: CGFloat,
        into destination: KaizoshaLaunchLogoDestination = .sensor(island),
        velocity: CGFloat = 0,
        reduceMotion: Bool = false
    ) -> KaizoshaLaunchLogoPresentation {
        KaizoshaLaunchLogoMotionPolicy.presentation(
            sheetTop: sheetTop, restingSheetTop: 440, windowHeight: 874, restingCenter: Self.resting,
            destination: destination, sheetVelocity: velocity, reduceMotion: reduceMotion
        )
    }

    @Test func markRestsCenteredAboveTheSheet() {
        let resting = presentation(sheetTop: 440)
        #expect(resting.dragProgress == 0)
        #expect(resting.center == CGPoint(x: 201, y: 220 + KaizoshaLogoArtworkLayout.opticalCenterOffsetY))
        #expect(resting.scaleX == 1 && resting.scaleY == 1)
        #expect(resting.opacity == 1)
    }

    @Test func markWithdrawsIntoTheIslandWithTheSheet() {
        let gone = presentation(sheetTop: 874, velocity: 1_200)
        #expect(gone.dragProgress == 1)
        #expect(gone.opacity == 0)
        #expect(gone.center == CGPoint(x: Self.island.midX, y: Self.island.midY))
        #expect(gone.scaleY >= 0.045)
        #expect(gone.scaleX * KaizoshaLogoArtworkLayout.artworkWidth < Self.island.width)
    }

    /// A folded iPhone's camera is a circle in the corner of its outer display.
    @Test func markFindsACameraInTheCorner() {
        let camera = CGRect(x: 400, y: 29, width: 37, height: 37)
        let gone = presentation(sheetTop: 874, into: .sensor(camera))
        #expect(gone.center == CGPoint(x: camera.midX, y: camera.midY))
        #expect(gone.scaleX * KaizoshaLogoArtworkLayout.artworkWidth < camera.width)
    }

    /// In landscape the island stands on its end, so the mark flattens the other way.
    @Test func markFlattensAlongAnUprightIsland() {
        let gone = presentation(sheetTop: 874, into: .sensor(CGRect(x: 14, y: 138, width: 37, height: 125)))
        #expect(gone.scaleX < gone.scaleY)
    }

    @Test func sensorIsFoundAmongWhatTheSystemReports() {
        typealias Policy = KaizoshaLaunchLogoMotionPolicy
        // iPhone Air: a band across the top, ending where the island does.
        let upright = Policy.sensor(among: [CGRect(x: 0, y: 0, width: 420, height: 56)], in: CGSize(width: 420, height: 912))
        #expect(upright == CGRect(x: 147.5, y: 19, width: 125, height: 37))
        let turned = Policy.sensor(among: [CGRect(x: 856, y: 0, width: 56, height: 420)], in: CGSize(width: 912, height: 420))
        #expect(turned == CGRect(x: 856, y: 147.5, width: 37, height: 125))
        // iPhone Duo, folded: the camera, and the corner it can grow into.
        let camera = CGRect(x: 399, y: 29, width: 37, height: 37)
        let folded = Policy.sensor(among: [CGRect(x: 382, y: 0, width: 84, height: 82), camera], in: CGSize(width: 466, height: 678))
        #expect(folded == camera)
        #expect(Policy.sensor(among: [], in: CGSize(width: 669, height: 951)) == nil)
    }

    @Test func markFadesInPlaceWithNoCameraShowing() {
        let halfway = presentation(sheetTop: 520, into: .fade, velocity: 900)
        #expect(halfway.center == Self.resting)
        #expect(halfway.opacity < 1 && halfway.opacity > 0)
        #expect(halfway.scaleX == halfway.scaleY)
        #expect(presentation(sheetTop: 874, into: .fade).opacity == 0)
    }

    @Test func reduceMotionOnlyFadesTheMark() {
        let halfway = presentation(sheetTop: 600, velocity: 900, reduceMotion: true)
        #expect(halfway.center == Self.resting)
        #expect(halfway.scaleX == 1 && halfway.scaleY == 1)
        #expect(halfway.tiltDegrees == 0)
        #expect(halfway.opacity < 1)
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

    @Test(arguments: arrowWindows) func arrowsTravelTheDiagonalFromCornerToCorner(window: CGSize) {
        let corner = CGPoint(x: window.width / 2, y: -window.height / 2)
        for progress in stride(from: CGFloat(0), through: 1, by: 0.25) {
            let upper = LaunchArrowGeometry.placement(direction: 1, progress: progress, viewport: window, arrowSize: 45, meetDistance: 55)
            let lower = LaunchArrowGeometry.placement(direction: -1, progress: progress, viewport: window, arrowSize: 45, meetDistance: 55)
            // Both arrows lie on the line through the center and the top trailing corner.
            #expect(abs(upper.x * corner.y - upper.y * corner.x) < 0.001)
            #expect(abs(lower.x * corner.y - lower.y * corner.x) < 0.001)
            // Opposite each other, the same distance from the center.
            #expect(abs(lower.x + upper.x) < 0.001 && abs(lower.y + upper.y) < 0.001)
            // Each points along that line: a 45° symbol turned onto this diagonal.
            #expect(abs(.pi / 4 - upper.rotation - atan2(window.height, window.width)) < 0.001)
        }
    }

    @Test(arguments: arrowWindows) func arrowsMeetAtTheCenter(window: CGSize) {
        let upper = LaunchArrowGeometry.placement(direction: 1, progress: 1, viewport: window, arrowSize: 45, meetDistance: 55)
        #expect(abs(hypot(upper.x, upper.y) - 55) < 0.001)
        #expect(upper.x > 0 && upper.y < 0)
    }

    @Test(arguments: arrowWindows) func arrowsStartOffScreen(window: CGSize) {
        let start = LaunchArrowGeometry.placement(direction: 1, progress: 0, viewport: window, arrowSize: 45, meetDistance: 55)
        // Past the corner along the diagonal far enough that no part of a 45-point arrow shows.
        let pastCorner = max(start.x - window.width / 2, -start.y - window.height / 2)
        #expect(pastCorner >= 45 / 2.0.squareRoot() - 0.001)
    }

    @Test func arrowGeometryStaysFiniteInATinyWindow() {
        for window in [CGSize(width: 10, height: 10), .zero] {
            let placement = LaunchArrowGeometry.placement(
                direction: 1, progress: 0.5, viewport: window, arrowSize: 45, meetDistance: 55
            )
            #expect(placement.x.isFinite && placement.y.isFinite && placement.rotation.isFinite)
        }
    }

    @Test func launchHapticStopsBeforeTheArrowsMeet() throws {
        #expect(try LaunchArrowHapticPattern.make(duration: 1, elapsed: 0) != nil)
        #expect(try LaunchArrowHapticPattern.make(duration: 1, elapsed: 0.85) == nil)
        #expect(try LaunchArrowHapticPattern.make(duration: 1, elapsed: -1) == nil)
        #expect(try LaunchArrowHapticPattern.make(duration: .nan, elapsed: 0) == nil)
    }

    @Test func islandInsetIsUsedOnlyForTallPhones() {
        let phone = StartLogoViewport(windowSize: CGSize(width: 402, height: 874), safeArea: UIEdgeInsets(top: 62, left: 0, bottom: 34, right: 0), isPhone: true)
        #expect(phone.cameraSafeAreaTop == 62)
        let pad = StartLogoViewport(windowSize: CGSize(width: 1_032, height: 1_376), safeArea: UIEdgeInsets(top: 62, left: 0, bottom: 34, right: 0), isPhone: false)
        #expect(pad.cameraSafeAreaTop == nil)
        let landscape = StartLogoViewport(windowSize: CGSize(width: 874, height: 402), safeArea: UIEdgeInsets(top: 62, left: 0, bottom: 34, right: 0), isPhone: true)
        #expect(landscape.cameraSafeAreaTop == nil)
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
                windowSafeArea: UIEdgeInsets(top: 62, left: 0, bottom: 34, right: 0), isPhone: true, timestamp: Double(frame) / 120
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
