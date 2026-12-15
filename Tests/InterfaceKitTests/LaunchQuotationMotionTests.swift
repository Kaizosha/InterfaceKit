import SwiftUI
import XCTest
@testable import InterfaceKit

final class LaunchQuotationMotionTests: XCTestCase {
    private let artwork = CGSize(width: 156, height: 156)
    private let viewport = CGSize(width: 390, height: 844)

    func testMarksTravelOnOppositeSidesOfOneCircle() {
        let center = CGPoint(x: artwork.width / 2, y: artwork.height / 2)
        let expectedRadius = min(110, min(viewport.width, viewport.height) * 0.23)

        for elapsed in [0.0, 0.15, 0.3, 0.5, LaunchQuotationMotion.orbitDuration] {
            let progress = CGFloat(elapsed / LaunchQuotationMotion.duration)
            let opening = pose(.opening, at: progress)
            let closing = pose(.closing, at: progress)
            let first = opening.pivot.applying(opening.transform)
            let second = closing.pivot.applying(closing.transform)

            XCTAssertEqual((first.x + second.x) / 2, center.x, accuracy: 0.00001)
            XCTAssertEqual((first.y + second.y) / 2, center.y, accuracy: 0.00001)
            XCTAssertEqual(hypot(first.x - center.x, first.y - center.y), expectedRadius, accuracy: 0.00001)
            XCTAssertEqual(hypot(second.x - center.x, second.y - center.y), expectedRadius, accuracy: 0.00001)
        }
    }

    func testLandingIsContinuousAndRestoresTheExactIcon() {
        for mark in [QuotationMark.opening, .closing] {
            for boundary in [LaunchQuotationMotion.orbitDuration, LaunchQuotationMotion.contactTime] {
                let before = pose(mark, at: CGFloat((boundary - 0.000001) / LaunchQuotationMotion.duration))
                let after = pose(mark, at: CGFloat((boundary + 0.000001) / LaunchQuotationMotion.duration))
                XCTAssertEqual(before.offset.width, after.offset.width, accuracy: 0.001)
                XCTAssertEqual(before.offset.height, after.offset.height, accuracy: 0.001)
                XCTAssertEqual(before.rotation, after.rotation, accuracy: 0.001)
            }

            for elapsed in [LaunchQuotationMotion.contactTime, LaunchQuotationMotion.echoTime, LaunchQuotationMotion.duration] {
                let settled = pose(mark, at: CGFloat(elapsed / LaunchQuotationMotion.duration))
                XCTAssertEqual(settled.offset, .zero)
                XCTAssertEqual(settled.rotation, 0)
                XCTAssertEqual(settled.transform, .identity)
            }
        }
    }

    func testHeartbeatAndSmallViewportStayFiniteAndSettle() {
        for size in [CGSize.zero, CGSize(width: 320, height: 568), CGSize(width: 1024, height: 768)] {
            for step in 0...150 {
                let progress = CGFloat(step) / 150
                let position = LaunchQuotationMotion.pose(
                    for: .opening, progress: progress, artworkSize: artwork, viewportSize: size
                )
                XCTAssertTrue(position.transform.a.isFinite)
                XCTAssertTrue(position.transform.b.isFinite)
                XCTAssertTrue(position.transform.tx.isFinite)
                XCTAssertTrue(position.transform.ty.isFinite)
                XCTAssertTrue(LaunchQuotationMotion.pairScale(progress: progress).isFinite)
            }
        }

        let firstBeat = CGFloat((LaunchQuotationMotion.contactTime + 0.065) / LaunchQuotationMotion.duration)
        let secondBeat = CGFloat((LaunchQuotationMotion.echoTime + 0.07) / LaunchQuotationMotion.duration)
        XCTAssertGreaterThan(LaunchQuotationMotion.pairScale(progress: firstBeat), 1.05)
        XCTAssertGreaterThan(LaunchQuotationMotion.pairScale(progress: secondBeat), 1.03)
        XCTAssertEqual(LaunchQuotationMotion.pairScale(progress: 0), 1)
        XCTAssertEqual(LaunchQuotationMotion.pairScale(progress: 1), 1)
    }

    func testOpeningGoesBackOutTheWayItCame() {
        XCTAssertEqual(pose(.opening, at: LaunchQuotationMotion.reversedProgress(0)).rotation, 0, accuracy: 0.000_1)
        XCTAssertEqual(pose(.opening, at: LaunchQuotationMotion.reversedProgress(1)), pose(.opening, at: 0))
        XCTAssertEqual(LaunchRevealMotion.markOpacity(at: 0), 1)
        XCTAssertEqual(LaunchRevealMotion.markOpacity(at: 0.8), 0)
        XCTAssertGreaterThan(LaunchRevealMotion.curtainOpacity(at: 0.8), 0.5)
        XCTAssertEqual(LaunchRevealMotion.curtainOpacity(at: 1), 0)
    }

    private func pose(_ mark: QuotationMark, at progress: CGFloat) -> LaunchQuotationMotion.MarkPose {
        LaunchQuotationMotion.pose(for: mark, progress: progress, artworkSize: artwork, viewportSize: viewport)
    }
}
