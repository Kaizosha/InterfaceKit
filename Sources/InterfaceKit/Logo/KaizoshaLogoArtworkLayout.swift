import CoreGraphics

/// One shared grid keeps the three characters and pillars optically aligned
/// everywhere the Kaizōsha mark appears.
nonisolated enum KaizoshaLogoArtworkLayout {
    static let artworkWidth: CGFloat = 160
    static let artworkHeight: CGFloat = 151
    static let columnRegionWidth: CGFloat = 148
    static let columnWidth: CGFloat = 40
    static let columnSpacing: CGFloat = 14
    static let pillarHeight: CGFloat = 105
    static let rowSpacing: CGFloat = 9
    static let shadowRadius: CGFloat = 16
    static let shadowOffsetY: CGFloat = 6
    /// Room around the pillars for the shadow system glass casts by itself.
    static let glassShadowRoom: CGFloat = 60
    /// The pillars are heavier than the characters beneath them, so the mark's
    /// visual weight sits above the middle of its frame. Placing the frame this
    /// far below the middle of a space makes the mark look centered in it.
    static let opticalCenterOffsetY: CGFloat = 6

    /// Where the light sits when nothing is steering it: above and to the left.
    static let restingLightDirection = CGVector(dx: -0.22, dy: -0.32)

    static func columnCenter(at index: Int) -> CGFloat {
        columnWidth / 2
            + CGFloat(index) * (columnWidth + columnSpacing)
    }
}
