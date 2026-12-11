import SwiftUI

/// The illuminated Kaizōsha mark: system glass pillars finished by the Metal
/// refraction, elastic and singularity shaders. SwiftUI is the only place the
/// system offers shaped glass and layer shaders, so this one view uses it.
struct KaizoshaGlassMark: View {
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

        KaizoshaLogoArtwork(
            reduceTransparency: reduceTransparency
        )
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
