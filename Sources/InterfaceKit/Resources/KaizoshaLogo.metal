#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>

using namespace metal;

/// Adds restrained chromatic refraction and a specular line positioned by the
/// supplied light direction while preserving the semantic source color.
[[ stitchable ]] half4 kaizoshaGlassRefraction(
    float2 position,
    SwiftUI::Layer layer,
    float2 size,
    float2 lightDirection,
    float progress,
    float velocity,
    float displayScale
) {
    float2 safeSize = max(size, float2(1.0));
    float2 uv = saturate(position / safeSize);
    float pull = smoothstep(0.0, 1.0, progress);
    float2 light = clamp(lightDirection, float2(-1.0), float2(1.0));

    // The refraction moves samples by about a point. A display with one pixel
    // per point cannot draw that smoothly, so there the mark keeps its own
    // edge and surface, and only the highlight and caustics are added.
    half crisp = half(saturate(2.0 - displayScale));
    half4 source = layer.sample(position);

    float2 refraction = float2(
        sin(uv.y * 18.0 + light.y * 4.8),
        cos(uv.x * 15.0 - light.x * 4.2)
    );
    refraction *= 0.75 + pull * 1.7;
    refraction += light * (1.1 + pull * 0.75);
    refraction.x += velocity * 2.2 * sin(uv.y * M_PI_F);

    half4 center = mix(layer.sample(position + refraction * 0.42), source, crisp);
    half alpha = center.a;
    if (alpha <= 0.001h) {
        return center;
    }

    float chromaDistance = 0.9 + pull * 0.45;
    float2 dispersionAxis = normalize(
        float2(0.94, 0.18) + light * 0.16
    );
    half4 redSample = layer.sample(
        position + refraction + dispersionAxis * chromaDistance
    );
    half4 greenSample = layer.sample(position + refraction * 0.65);
    half4 blueSample = layer.sample(
        position + refraction - dispersionAxis * chromaDistance
    );

    half3 base = center.rgb / max(alpha, 0.001h);
    half3 refracted = half3(
        redSample.r / max(redSample.a, 0.001h),
        greenSample.g / max(greenSample.a, 0.001h),
        blueSample.b / max(blueSample.a, 0.001h)
    );

    float2 highlightCenter = saturate(
        float2(0.5) + light * float2(0.42, 0.38)
    );
    float2 highlightNormal = normalize(
        float2(0.92, 0.46) + float2(light.y, -light.x) * 0.24
    );
    float diagonal = dot(uv, highlightNormal);
    float specularPosition = dot(highlightCenter, highlightNormal);
    float specular = exp(
        -pow(diagonal - specularPosition, 2.0) * 125.0
    );
    float lightPhase = light.x * 6.2 - light.y * 4.8;
    float caustic = 0.5 + 0.5 * sin(
        uv.x * 21.0 - uv.y * 14.0 + lightPhase
    );
    caustic *= 0.5 + 0.5 * sin(
        uv.y * 27.0 + uv.x * 9.0 - lightPhase * 0.73
    );

    half3 glassColor = mix(base, refracted, 0.11h * (1.0h - crisp));
    glassColor += half3(0.34h, 0.39h, 0.46h) * half(specular);
    glassColor += half3(0.025h, 0.042h, 0.055h) * half(caustic);

    return half4(glassColor * alpha, alpha);
}

/// Pulls the complete mark through a tapered, velocity-sensitive singularity.
/// The same progress field reverses continuously as the native sheet returns.
[[ stitchable ]] float2 kaizoshaSingularityWarp(
    float2 position,
    float2 size,
    float progress,
    float velocity
) {
    float2 safeSize = max(size, float2(1.0));
    float2 uv = saturate(position / safeSize);
    float pull = smoothstep(0.0, 1.0, progress);
    float speed = saturate(abs(velocity));
    float centerX = safeSize.x * 0.5;
    float halfWidth = safeSize.x * 0.5;
    float verticalEnvelope = sin(uv.y * M_PI_F);

    // Material nearest the sensor narrows first while the lower edge trails.
    // Inverse sampling turns this aperture into a continuous funnel instead of
    // clipping the artwork behind a shrinking rectangle.
    float gravity = pow(saturate(1.0 - uv.y), 0.72);
    float funnel = pull * (0.10 + gravity * 0.82);
    float aperture = max(
        1.0 - funnel * (0.82 + speed * 0.06),
        0.14
    );
    float2 source = position;
    source.x = centerX + (position.x - centerX) / aperture;

    // The center stream reaches the pull point first. Outer material lags by a
    // few pixels, creating the stretched neck associated with strong suction.
    float sampledX = (source.x - centerX) / max(halfWidth, 1.0);
    float coreStream = exp(-sampledX * sampledX * 4.2);
    float differentialPull = mix(-5.0, 18.0, coreStream);
    source.y += differentialPull
        * pull
        * verticalEnvelope
        * (1.0 + speed * 0.35);

    // A restrained curl keeps the funnel fluid. Signed velocity bends the
    // stream in the release direction and naturally unwinds on sheet return.
    float curl = sin(uv.y * 11.0 + pull * 4.6);
    source.x += curl
        * pull
        * gravity
        * verticalEnvelope
        * (4.0 + speed * 3.0);
    source.x += velocity
        * verticalEnvelope
        * (uv.y - 0.32)
        * 8.0;

    return source;
}

/// Gives a dragged mark a bounded gel-like stretch along the active drag.
/// The mark remains in layout; this shader only bends its rendered material.
[[ stitchable ]] float2 kaizoshaElasticWarp(
    float2 position,
    float2 size,
    float2 dragDirection,
    float stretch,
    float speed
) {
    float2 safeSize = max(size, float2(1.0));
    float2 uv = saturate(position / safeSize);
    float2 centered = uv - float2(0.5);
    float directionLength = length(dragDirection);
    float2 direction = directionLength > 0.001
        ? dragDirection / directionLength
        : float2(0.0, 1.0);
    float2 tangent = float2(-direction.y, direction.x);
    float boundedStretch = saturate(stretch);
    float boundedSpeed = saturate(speed);
    float along = dot(centered, direction);
    float across = dot(centered, tangent);
    float edgeEnvelope =
        sin(uv.x * M_PI_F) * sin(uv.y * M_PI_F);

    float2 source = position;
    source -= direction
        * along
        * boundedStretch
        * (18.0 + boundedSpeed * 8.0);
    source += tangent
        * sin(along * M_PI_F * 2.0)
        * edgeEnvelope
        * boundedStretch
        * (4.0 + boundedSpeed * 7.0);
    source += direction
        * across
        * across
        * boundedStretch
        * boundedSpeed
        * 8.0;

    return source;
}

/// Writes a signature in as a pen would. Ink appears behind a nib that leans
/// with the script and crosses the name, spreads a little where the nib
/// touches the page, and lies fresh while wet: a deeper blue-black with a gloss
/// along the edges that face the light, drying to the plain ink color. A faint
/// change of weight along the line keeps it from reading as type.
///
/// `progress` carries the nib from before the name (0) to past it (1);
/// `drying` takes the whole name from wet (0) to dry (1).
[[ stitchable ]] half4 kaizoshaSignatureInk(
    float2 position,
    SwiftUI::Layer layer,
    float2 size,
    float progress,
    float drying,
    half4 ink
) {
    float2 safeSize = max(size, float2(1.0));
    float slant = 0.32;
    float leanReach = safeSize.y * 0.5 * slant;
    float nibWidth = safeSize.x * 0.05 + 6.0;
    float travel = safeSize.x + leanReach * 2.0 + nibWidth * 2.0;
    float nib = -leanReach - nibWidth + travel * saturate(progress);
    // Higher on the line counts as further along, so the nib's edge leans like the letters.
    float along = position.x - (safeSize.y * 0.5 - position.y) * slant;
    float behind = nib - along;

    half written = half(smoothstep(-nibWidth * 0.5, nibWidth * 0.5, behind));
    if (written <= 0.001h) {
        return half4(0.0h);
    }

    // Where the nib is touching, the ink spreads by up to a point.
    float touching = saturate(1.0 - abs(behind) / (nibWidth * 1.5)) * (1.0 - saturate(drying));
    half coverage = layer.sample(position).a;
    if (touching > 0.01) {
        float radius = 0.9 * touching;
        for (int i = 0; i < 6; i++) {
            float angle = float(i) * (M_PI_F / 3.0);
            coverage = max(coverage, layer.sample(position + float2(cos(angle), sin(angle)) * radius).a * 0.85h);
        }
    }
    if (coverage <= 0.001h) {
        return half4(0.0h);
    }

    // Fresh ink trails the nib and dries over a third of the name.
    float dryLength = safeSize.x * 0.33 + 18.0;
    half wet = half(exp(-max(behind, 0.0) / dryLength) * (1.0 - saturate(drying)));

    half3 base = ink.rgb / max(ink.a, 0.001h);
    half lightness = dot(base, half3(0.2126h, 0.7152h, 0.0722h));
    half3 freshTint = lightness < 0.5h ? half3(0.09h, 0.14h, 0.38h) : half3(0.80h, 0.86h, 1.0h);
    half3 color = mix(base, freshTint, wet * 0.75h);

    // Gloss on the inside of edges that face the light, above and to the left.
    half shadowed = layer.sample(position + float2(-0.8, -1.0)).a;
    half rim = saturate(coverage - shadowed);
    color = mix(color, half3(1.0h), rim * wet * 0.55h * (1.0h - lightness));

    // A pen presses a little harder and softer as it moves.
    half pressure = half(0.94 + 0.06 * sin(position.x * 0.19 + sin(position.y * 0.31) * 2.2));
    half alpha = coverage * written * pressure * ink.a;
    return half4(color * alpha, alpha);
}

/// Draws Kon's signature as the pen wrote it. `points` holds the pen's path
/// from `KaizoshaHandwriting`: x, y, width and the length of ink laid down
/// before each point, with a negative width where the pen came down again.
/// Ink covers the path up to `drawn`, swells a little at the nib, and lies
/// fresh, a deeper blue-black, before `drying` takes it to the plain ink.
[[ stitchable ]] half4 kaizoshaHandwriting(
    float2 position,
    half4 color,
    float2 size,
    float2 box,
    device const float *points,
    int count,
    float drawn,
    float drying,
    half4 ink,
    float displayScale
) {
    float scale = size.x / max(box.x, 1.0);
    float2 p = position / max(scale, 0.0001);
    float soften = 0.7 / max(displayScale * scale, 0.0001);
    float fresh = 1.0 - saturate(drying);
    int samples = count / 4;

    half coverage = 0.0h;
    float coveredAt = 0.0;
    for (int i = 1; i < samples; i++) {
        float aLength = points[(i - 1) * 4 + 3];
        if (aLength >= drawn) {
            break;
        }
        float bWidth = points[i * 4 + 2];
        if (bWidth < 0.0) {
            continue;
        }
        float2 a = float2(points[(i - 1) * 4], points[(i - 1) * 4 + 1]);
        float2 b = float2(points[i * 4], points[i * 4 + 1]);
        float aWidth = abs(points[(i - 1) * 4 + 2]);
        float bLength = points[i * 4 + 3];
        if (bLength > drawn) {
            float t = (drawn - aLength) / max(bLength - aLength, 0.0001);
            b = mix(a, b, t);
            bWidth = mix(aWidth, bWidth, t);
            bLength = drawn;
        }
        float reach = max(aWidth, bWidth) * 0.8 + soften + 1.0;
        if (p.x < min(a.x, b.x) - reach || p.x > max(a.x, b.x) + reach
            || p.y < min(a.y, b.y) - reach || p.y > max(a.y, b.y) + reach) {
            continue;
        }
        float2 pa = p - a;
        float2 ba = b - a;
        float h = saturate(dot(pa, ba) / max(dot(ba, ba), 0.000001));
        float along = mix(aLength, bLength, h);
        // Ink pools a little where the nib is touching.
        float pool = 1.0 + 0.28 * exp(-(drawn - along) / 3.0) * fresh;
        float radius = mix(aWidth, bWidth, h) * 0.5 * pool;
        half covered = half(smoothstep(radius + soften, radius - soften, length(pa - ba * h)));
        if (covered > coverage) {
            coverage = covered;
            coveredAt = along;
        }
    }
    if (coverage <= 0.001h) {
        return half4(0.0h);
    }

    // Fresh ink trails the nib and dries over the last part of the name.
    half wet = half(exp(-max(drawn - coveredAt, 0.0) / 120.0) * fresh);
    half3 base = ink.rgb / max(ink.a, 0.001h);
    half lightness = dot(base, half3(0.2126h, 0.7152h, 0.0722h));
    half3 freshTint = lightness < 0.5h ? half3(0.09h, 0.14h, 0.38h) : half3(0.80h, 0.86h, 1.0h);
    half3 inked = mix(base, freshTint, wet * 0.75h);
    half alpha = coverage * ink.a;
    return half4(inked * alpha, alpha);
}
