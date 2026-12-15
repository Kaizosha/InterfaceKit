import SwiftUI
import UIKit

/// The illuminated Kaizōsha mark for SwiftUI content, at any height: in a
/// navigation bar, or above a screen of an app's own. It only draws the mark;
/// wrap it in a `Button` to open Credits.
public struct KaizoshaMark: View {
    private let height: CGFloat
    private let castsShadow: Bool

    /// - Parameters:
    ///   - height: How tall the mark stands. Its width follows.
    ///   - castsShadow: Whether the mark casts a soft shadow on what is behind it.
    public init(height: CGFloat, castsShadow: Bool = true) {
        self.height = height
        self.castsShadow = castsShadow
    }

    /// The height the mark stands at on Start, in Preferences and on Credits.
    public static let standardHeight: CGFloat = KaizoshaLogoArtworkLayout.artworkHeight

    /// How far below the middle of a space the mark is set to look centered in it.
    public static let opticalCenterOffset: CGFloat = KaizoshaLogoArtworkLayout.opticalCenterOffsetY

    public var body: some View {
        let artwork = KaizoshaMarkView.artworkSize
        let scale = height / artwork.height
        Artwork(castsShadow: castsShadow)
            .frame(width: artwork.width, height: artwork.height)
            .scaleEffect(scale)
            .frame(width: artwork.width * scale, height: height)
            .accessibilityElement()
            .accessibilityLabel(KaizoshaBrand.name)
            .accessibilityAddTraits(.isImage)
    }

    private struct Artwork: UIViewRepresentable {
        let castsShadow: Bool

        func makeUIView(context: Context) -> KaizoshaMarkView { KaizoshaMarkView() }

        func updateUIView(_ view: KaizoshaMarkView, context: Context) {
            view.castsShadow = castsShadow
        }
    }
}
