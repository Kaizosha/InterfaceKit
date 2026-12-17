import XCTest
@testable import InterfaceKit

final class LaunchMarkMotionTests: XCTestCase {
    private let portrait = LaunchMarkMotion.Journey(
        from: CGPoint(x: 195, y: 428 + 528), through: CGPoint(x: 195, y: 428), to: CGPoint(x: 195, y: 37)
    )
    private let landscape = LaunchMarkMotion.Journey(
        from: CGPoint(x: 422, y: 201 + 301), through: CGPoint(x: 422, y: 201), to: CGPoint(x: 40, y: 195)
    )

    func testMarkStartsOutOfSightBelowTheWindow() {
        let viewport = CGSize(width: 390, height: 844)
        let artworkHeight: CGFloat = 151
        let below = LaunchMarkMotion.startDistance(in: viewport, artworkHeight: artworkHeight)
        XCTAssertGreaterThan(below - artworkHeight * LaunchMarkMotion.startScale / 2, viewport.height / 2)
        XCTAssertEqual(LaunchMarkMotion.distance(at: 0, middle: portrait.middle), 0)
        XCTAssertEqual(LaunchMarkMotion.opacity(at: 0, middle: portrait.middle), 0)
    }

    func testJourneyPassesThroughTheMiddleIntoTheCamera() {
        let cases: [(LaunchMarkMotion.Journey, CGPoint, CGPoint)] = [
            (portrait, CGPoint(x: 195, y: 428), CGPoint(x: 195, y: 37)),
            (landscape, CGPoint(x: 422, y: 201), CGPoint(x: 40, y: 195)),
        ]
        for (journey, expectedMiddle, camera) in cases {
            let middle = journey.point(at: journey.middle)
            let end = journey.point(at: 1)
            XCTAssertEqual(middle.x, expectedMiddle.x, accuracy: 0.5)
            XCTAssertEqual(middle.y, expectedMiddle.y, accuracy: 0.5)
            XCTAssertEqual(end.x, camera.x, accuracy: 0.5)
            XCTAssertEqual(end.y, camera.y, accuracy: 0.5)
        }
    }

    func testMarkNeverStopsAndOnlyItsSpeedChanges() {
        for journey in [portrait, landscape] {
            let steps = 300
            var previous = LaunchMarkMotion.distance(at: 0, middle: journey.middle)
            var speeds: [CGFloat] = []
            for step in 1...steps {
                let distance = LaunchMarkMotion.distance(
                    at: LaunchMarkMotion.duration * Double(step) / Double(steps), middle: journey.middle
                )
                speeds.append((distance - previous) * CGFloat(steps))
                previous = distance
            }
            XCTAssertEqual(previous, 1, accuracy: 0.0001)
            // Always moving, slower as it passes the middle than as it leaves.
            XCTAssertGreaterThan(speeds.min() ?? 0, 0.3)
            XCTAssertLessThan(speeds[steps / 2], speeds[0])
            // The speed changes smoothly: no jump between one frame and the next.
            for index in 1..<speeds.count {
                XCTAssertLessThan(abs(speeds[index] - speeds[index - 1]), 0.05)
            }
        }
    }

    func testMarkGrowsALittleToTheMiddleThenShrinksIntoTheCamera() {
        let middle = portrait.middle
        XCTAssertEqual(LaunchMarkMotion.scale(at: 0, middle: middle), LaunchMarkMotion.startScale, accuracy: 0.0001)
        XCTAssertEqual(LaunchMarkMotion.scale(at: middle, middle: middle), LaunchMarkMotion.middleScale, accuracy: 0.0001)
        XCTAssertEqual(LaunchMarkMotion.scale(at: 1, middle: middle), LaunchMarkMotion.endScale, accuracy: 0.0001)
        for step in 0...100 {
            XCTAssertLessThanOrEqual(LaunchMarkMotion.scale(at: CGFloat(step) / 100, middle: middle), LaunchMarkMotion.middleScale + 0.0001)
        }
    }

    func testMarkIsWhollyVisibleMidwayAndGoneInTheCamera() {
        let halfway = LaunchMarkMotion.duration * Double(LaunchMarkMotion.middleTime)
        XCTAssertEqual(LaunchMarkMotion.opacity(at: halfway, middle: portrait.middle), 1, accuracy: 0.0001)
        XCTAssertEqual(LaunchMarkMotion.opacity(at: LaunchMarkMotion.duration, middle: portrait.middle), 0, accuracy: 0.0001)
    }

    func testOpeningIsAvailable() {
        XCTAssertNotEqual(LaunchOpening.mark(accessibilityLabel: "Kaizōsha"), .arrows(accessibilityLabel: "Kaizōsha"))
    }
}
