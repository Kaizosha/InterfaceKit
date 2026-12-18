import SwiftUI

/// The illuminated Kaizōsha mark: system glass pillars finished by the Metal
/// refraction, elastic and singularity shaders. SwiftUI is the only place the
/// system offers shaped glass and layer shaders, so this one view uses it.
/// An app's emblem is drawn the same way, with its own artwork in the mark's place.
struct KaizoshaGlassMark: View {
    /// Drawn instead of the Kaizōsha mark. SwiftUI views only: a layer shader cannot draw a UIKit view.
    var artwork: AnyView?
    let lightDirection: CGVector
    var sheetProgress: CGFloat = 0
    var sheetVelocity: CGFloat = 0
    let interaction: KaizoshaLogoInteractionPresentation
    let reduceMotion: Bool
    let reduceTransparency: Bool
    var castsShadow = true
    @Environment(\.displayScale) private var displayScale

    var body: some View {
        let effectProgress =
            reduceMotion
            ? CGFloat.zero
            : sheetProgress
        let refractionProgress = max(
            effectProgress,
            interaction.stretch * 0.34
        )
        let combinedVelocity = min(
            max(
                sheetVelocity
                    + interaction.refractionVelocity,
                -1
            ),
            1
        )

        // Read here, on the main actor; the effect closure below runs off it.
        let scale = displayScale

        Group {
            if let artwork { artwork } else { KaizoshaLogoArtwork(reduceTransparency: reduceTransparency, castsShadow: castsShadow) }
        }
        .compositingGroup()
        .visualEffect { content, proxy in
            content
                .layerEffect(
                    ShaderLibrary.bundle(.module).kaizoshaGlassRefraction(
                        .float2(proxy.size),
                        .float2(lightDirection),
                        .float(refractionProgress),
                        .float(combinedVelocity),
                        .float(scale)
                    ),
                    maxSampleOffset: CGSize(width: 8, height: 8),
                    isEnabled: !reduceTransparency
                )
                .distortionEffect(
                    ShaderLibrary.bundle(.module).kaizoshaElasticWarp(
                        .float2(proxy.size),
                        .float2(interaction.direction),
                        .float(interaction.stretch),
                        .float(interaction.normalizedSpeed)
                    ),
                    maxSampleOffset: CGSize(width: 36, height: 36),
                    isEnabled: !reduceMotion
                        && interaction.stretch > 0.001
                        && effectProgress < 0.92
                )
                .distortionEffect(
                    ShaderLibrary.bundle(.module).kaizoshaSingularityWarp(
                        .float2(proxy.size),
                        .float(effectProgress),
                        .float(sheetVelocity)
                    ),
                    maxSampleOffset: CGSize(width: 84, height: 38),
                    isEnabled: !reduceMotion
                        && effectProgress > 0.001
                )
        }
        .shadow(
            color: Color.primary.opacity(
                reduceTransparency || !castsShadow
                    ? 0
                    : 0.16 * (1 - effectProgress)
            ),
            radius: KaizoshaLogoArtworkLayout.shadowRadius,
            y: KaizoshaLogoArtworkLayout.shadowOffsetY
        )
    }
}

/// SwiftUI builds a shader the first time it draws with one, and the mark
/// draws its stretch only once a finger pulls it, so that first drag waited on
/// the build and lost its opening moments, haptics included. Any mark that is
/// made builds them all in the background, with the ink of the Credits signature.
@MainActor enum KaizoshaGlassShaders {
    private static var isPrepared = false

    static func prepare() {
        guard !isPrepared else { return }
        isPrepared = true
        let library = ShaderLibrary.bundle(.module)
        let shaders: [(Shader, Shader.UsageType)] = [
            (library.kaizoshaGlassRefraction(.float2(0, 0), .float2(0, 0), .float(0), .float(0), .float(1)), .layerEffect),
            (library.kaizoshaElasticWarp(.float2(0, 0), .float2(0, 0), .float(0), .float(0)), .distortionEffect),
            (library.kaizoshaSingularityWarp(.float2(0, 0), .float(0), .float(0)), .distortionEffect),
            // Credits opens from a mark, so its signature's ink is ready by then too.
            (library.kaizoshaSignatureInk(.float2(0, 0), .float(0), .float(0), .color(.black)), .layerEffect),
            (library.kaizoshaHandwriting(.float2(0, 0), .float2(0, 0), .floatArray([0, 0, 0, 0]), .float(0), .float(0), .color(.black), .float(1)), .colorEffect),
        ]
        for (shader, usage) in shaders {
            Task.detached(priority: .utility) { try? await shader.compile(as: usage) }
        }
    }
}
