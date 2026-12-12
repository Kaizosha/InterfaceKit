import CoreGraphics
import Foundation

/// Where one launch arrow sits as the pair travels in from opposite corners
/// and meets at the center of the window. Both travel along the window's
/// diagonal, from the top trailing corner and the bottom leading corner, so
/// the two arrows and the corners stay on one straight line in a window of
/// any shape, upright or on its side.
nonisolated enum LaunchArrowGeometry {
    static let arrowSize: CGFloat = 45
    /// How far from the center each arrow stops.
    static let meetDistance: CGFloat = 55

    struct Placement: Equatable {
        /// Offset from the center of the window.
        let x: CGFloat
        let y: CGFloat
        /// Rotation in radians that points the arrow along its travel line.
        let rotation: CGFloat
    }

    /// - Parameter direction: `1` for the arrow entering from the top trailing
    ///   corner, `-1` for its opposite.
    static func placement(
        direction: CGFloat,
        progress: CGFloat,
        viewport: CGSize,
        arrowSize: CGFloat,
        meetDistance: CGFloat
    ) -> Placement {
        let halfWidth = max(viewport.width, 0) / 2
        let halfHeight = max(viewport.height, 0) / 2
        let corner = hypot(halfWidth, halfHeight)
        // An empty window has no diagonal; keep the geometry finite.
        guard corner > 0 else { return Placement(x: 0, y: 0, rotation: 0) }
        let along = (x: halfWidth / corner, y: halfHeight / corner)
        // Past the corner by the arrow's size, so it begins wholly off screen.
        let start = corner + arrowSize
        let meet = min(meetDistance, corner)
        let distance = start + (meet - start) * progress
        return Placement(
            x: direction * along.x * distance,
            y: -direction * along.y * distance,
            // The symbols point at 45°; turn them onto this window's diagonal.
            rotation: .pi / 4 - atan2(halfHeight, halfWidth)
        )
    }
}
