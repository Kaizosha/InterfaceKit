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

/// The Kaizōsha mark drawn in SwiftUI alone, for artwork a shader is applied
/// to, such as the mark on an app's emblem. It casts no shadow of its own.
/// Anywhere else use `KaizoshaMark`, which brings its own light.
public struct KaizoshaMarkArtwork: View {
    /// What the mark's pillars are made of.
    public enum Pillars: Sendable {
        /// System glass, as in the mark above Start: the same mark, for an emblem with room for it.
        case glass
        /// Filled, for a small badge: glass that small is too pale to read.
        case solid
    }

    private let height: CGFloat
    private let pillars: Pillars
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    public init(height: CGFloat, pillars: Pillars = .solid) {
        self.height = height
        self.pillars = pillars
    }

    public var body: some View {
        let scale = height / KaizoshaLogoArtworkLayout.artworkHeight
        KaizoshaLogoArtwork(reduceTransparency: reduceTransparency, isSolid: pillars == .solid, castsShadow: false)
            .scaleEffect(scale)
            .frame(width: KaizoshaLogoArtworkLayout.artworkWidth * scale, height: height)
            .environment(\.layoutDirection, .leftToRight)
            .accessibilityHidden(true)
    }
}

/// The Kaizōsha mark you can play with, for SwiftUI content: `KaizoshaLogoView`
/// at the mark's standard height. It follows a drag with elastic resistance,
/// springs back on release, and moves its light as the device tilts, as the
/// mark above Start does. Give it the room it should stand in; the mark stays
/// in the middle and can be pulled past the edges.
public struct KaizoshaPlayableMark: View {
    private let identifier: String?
    private let onOpenCredits: (() -> Void)?

    /// - Parameters:
    ///   - identifier: The mark's accessibility identifier.
    ///   - onOpenCredits: Called when the mark is pressed and held.
    public init(identifier: String? = nil, onOpenCredits: (() -> Void)? = nil) {
        self.identifier = identifier
        self.onOpenCredits = onOpenCredits
    }

    public var body: some View {
        Playable(identifier: identifier, onOpenCredits: onOpenCredits)
    }

    private struct Playable: UIViewRepresentable {
        let identifier: String?
        let onOpenCredits: (() -> Void)?

        func makeUIView(context: Context) -> KaizoshaLogoView {
            let view = KaizoshaLogoView()
            view.clipsToBounds = false
            return view
        }

        func updateUIView(_ view: KaizoshaLogoView, context: Context) {
            if let identifier { view.mark.accessibilityIdentifier = identifier }
            view.onOpenCredits = onOpenCredits.map { open in { _ in open() } }
        }

        func sizeThatFits(_ proposal: ProposedViewSize, uiView: KaizoshaLogoView, context: Context) -> CGSize? {
            CGSize(
                width: proposal.width ?? KaizoshaMarkView.artworkSize.width,
                height: proposal.height ?? KaizoshaLogoView.preferredHeight
            )
        }
    }
}
