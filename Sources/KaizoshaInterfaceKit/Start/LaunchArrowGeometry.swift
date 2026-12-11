import CoreGraphics
import Foundation

/// Where one launch arrow sits as the pair travels in from opposite corners
/// and meets beside the center of the window.
nonisolated enum LaunchArrowGeometry {
    static let arrowSize: CGFloat = 45
    static let meetHorizontalOffset: CGFloat = 22
    static let meetVerticalOffset: CGFloat = 50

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
        meetHorizontalOffset: CGFloat,
        meetVerticalOffset: CGFloat
    ) -> Placement {
        let horizontalTravel = viewport.width / 2 - meetHorizontalOffset
        let verticalTravel = viewport.height / 2 - meetVerticalOffset
        // A window smaller than the meeting point has no travel; keep the geometry finite.
        let offscreenScale = 1 + arrowSize * 0.75 / max(min(horizontalTravel, verticalTravel), 1)
        let startHorizontalOffset = meetHorizontalOffset + horizontalTravel * offscreenScale
        let startVerticalOffset = meetVerticalOffset + verticalTravel * offscreenScale
        return Placement(
            x: direction * (startHorizontalOffset + (meetHorizontalOffset - startHorizontalOffset) * progress),
            y: -direction * (startVerticalOffset + (meetVerticalOffset - startVerticalOffset) * progress),
            rotation: .pi / 4 - atan2(verticalTravel, horizontalTravel)
        )
    }
}
