#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

static half3 hueColor(float h) {
    float3 p = abs(fract(float3(h) + float3(1.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0);
    return half3(clamp(p - 1.0, 0.0, 1.0));
}

/// A glossy band that sweeps left to right over a changed line. `progress` runs 0 → 1.
/// Returns premultiplied color, so it can be drawn straight over the text.
[[ stitchable ]] half4 sumToolsWave(float2 position, half4 color, float2 size, float progress,
                                    half4 warm, half4 light, float multicolor) {
    float x = position.x / max(size.x, 1.0);
    float y = position.y / max(size.y, 1.0);
    float front = progress * 1.5 - 0.25;
    float d = x - front + (y - 0.5) * 0.15;
    float band = exp(-d * d * 40.0);
    float ripple = 0.5 + 0.5 * sin(x * 38.0 - progress * 18.0 + y * 6.0);
    // A thin highlight near the top of the band reads as a metallic reflection.
    float gloss = pow(max(0.0, 1.0 - abs(y - 0.35) * 3.0), 3.0) * band;
    half3 tint = multicolor > 0.5
        ? mix(hueColor(fract(x * 0.6 + progress * 0.5)), warm.rgb, 0.45h)
        : mix(warm.rgb, light.rgb, half(ripple));
    float fadeOut = 1.0 - smoothstep(0.85, 1.0, progress);
    float alpha = clamp(band * (0.35 + 0.35 * ripple) + gloss * 0.5, 0.0, 0.75) * fadeOut;
    half3 rgb = min(tint + half3(gloss * 0.6), half3(1.0));
    return half4(rgb * half(alpha), half(alpha));
}
