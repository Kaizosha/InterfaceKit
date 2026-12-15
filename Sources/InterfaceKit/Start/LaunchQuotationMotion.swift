import CoreGraphics
import Foundation

/// Where the two quotation marks are at each moment of the opening: they
/// circle in on opposite sides of one orbit, land as the pair, and beat twice.
nonisolated enum LaunchQuotationMotion {
    static let duration = 1.5
    static let orbitDuration = 0.75
    /// When the marks meet, and the first beat plays.
    static let contactTime = 1.0
    /// When the second, lighter beat plays.
    static let echoTime = 1.15
    /// The widest the pair is drawn, and the share of the window's shorter side it takes.
    static let maximumSide: CGFloat = 156
    static let sideFraction: CGFloat = 0.42

    static func side(in viewport: CGSize) -> CGFloat {
        min(maximumSide, min(viewport.width, viewport.height) * sideFraction)
    }

    struct MarkPose: Equatable {
        let offset: CGSize
        let rotation: CGFloat
        let pivot: CGPoint

        /// A turn about `pivot`, then a move by `offset`, from the artwork's top leading corner.
        var transform: CGAffineTransform {
            let cosine = cos(rotation)
            let sine = sin(rotation)
            return CGAffineTransform(
                a: cosine, b: sine, c: -sine, d: cosine,
                tx: pivot.x - cosine * pivot.x + sine * pivot.y + offset.width,
                ty: pivot.y - sine * pivot.x - cosine * pivot.y + offset.height
            )
        }
    }

    static func pose(
        for mark: QuotationMark,
        progress: CGFloat,
        artworkSize: CGSize,
        viewportSize: CGSize
    ) -> MarkPose {
        let bounds = LaunchQuotationGeometry.path(for: mark).boundingBoxOfPath
        let pivot = CGPoint(
            x: bounds.midX * artworkSize.width / LaunchQuotationGeometry.canvas,
            y: bounds.midY * artworkSize.height / LaunchQuotationGeometry.canvas
        )
        let elapsed = Double(min(1, max(0, progress))) * duration
        guard elapsed < contactTime else {
            return MarkPose(offset: .zero, rotation: 0, pivot: pivot)
        }

        let restingOffset = CGSize(width: pivot.x - artworkSize.width / 2, height: pivot.y - artworkSize.height / 2)
        let restingRadius = hypot(restingOffset.width, restingOffset.height)
        let orbitRadius = max(restingRadius, min(110, min(viewportSize.width, viewportSize.height) * 0.23))
        let orbitProgress = eased(elapsed / orbitDuration)
        let landingProgress = eased((elapsed - orbitDuration) / (contactTime - orbitDuration))
        let radius = orbitRadius + (restingRadius - orbitRadius) * landingProgress
        let rotation = -CGFloat.pi * 1.25 * (1 - orbitProgress)
        let angle = atan2(restingOffset.height, restingOffset.width) + rotation
        let offset = CGSize(
            width: cos(angle) * radius - restingOffset.width,
            height: sin(angle) * radius - restingOffset.height
        )
        return MarkPose(offset: offset, rotation: rotation, pivot: pivot)
    }

    /// Where the opening is as it goes back out, from the marks together to where they came in.
    /// The beats are not played again.
    static func reversedProgress(_ fraction: CGFloat) -> CGFloat {
        CGFloat(contactTime / duration) * (1 - min(1, max(0, fraction)))
    }

    /// The pair swells a little at each beat.
    static func pairScale(progress: CGFloat) -> CGFloat {
        let elapsed = Double(min(1, max(0, progress))) * duration
        return 1 + 0.075 * pulse(at: elapsed, starting: contactTime, duration: 0.13)
            + 0.045 * pulse(at: elapsed, starting: echoTime, duration: 0.14)
    }

    /// The marks fade in over the first frames, unless transparency is reduced.
    static func opacity(progress: CGFloat, reduceTransparency: Bool) -> Float {
        reduceTransparency ? 1 : Float(min(1, max(0, progress) * 25))
    }

    private static func pulse(at elapsed: Double, starting start: Double, duration: Double) -> CGFloat {
        let progress = (elapsed - start) / duration
        guard progress > 0, progress < 1 else { return 0 }
        let amplitude = sin(.pi * progress)
        return CGFloat(amplitude * amplitude)
    }

    private static func eased(_ value: Double) -> CGFloat {
        let clamped = CGFloat(min(1, max(0, value)))
        return clamped * clamped * (3 - 2 * clamped)
    }
}
