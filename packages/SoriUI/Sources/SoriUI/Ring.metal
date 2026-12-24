#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

constant int stringCount = 6;

struct RingShape {
    float drift;
    float flow;
    float level;
    float3 bands;
    float calm;
};

static float patch(float angle, float center, float floor) {
    float lobe = 0.5 + 0.5 * cos(angle - center);
    return floor + (1.0 - floor) * lobe * sqrt(lobe);
}

static float stringRadius(float angle, float index, thread const RingShape &shape) {
    float spread = mix(1.0, -0.65, index);
    float lag = index * 0.9;
    float idle = 0.030 * sin(angle * 2.0 + shape.drift * 1.1 + lag * 2.2)
        + 0.022 * sin(angle * 3.0 - shape.drift * 1.5 + lag * 3.0);
    float low = shape.bands.x * 0.150 * sin(angle * 3.0 - shape.flow * 1.3 + lag * 0.5)
        * patch(angle, shape.drift * 0.9, 0.45);
    float mid = shape.bands.y * 0.120 * sin(angle * 5.0 + shape.flow * 1.9 + lag * 0.6)
        * patch(angle, 2.1 - shape.drift * 1.3, 0.20);
    float high = shape.bands.z * 0.080 * sin(angle * 9.0 - shape.flow * 2.9 + lag * 0.7)
        * patch(angle, 4.2 + shape.drift * 1.7, 0.08);
    float wave = idle + spread * (low + mid + high);
    return 0.57 + 0.012 * sin(shape.drift * 1.7) + shape.level * 0.035 + wave * (1.0 - shape.calm);
}

[[ stitchable ]] half4 soriRing(
    float2 position,
    half4 source,
    float2 size,
    float drift,
    float flow,
    float level,
    float3 bands,
    float vitality,
    float focus,
    float brightness
) {
    float extent = min(size.x, size.y) * 0.5;
    float2 uv = (position - size * 0.5) / extent;
    float distance = length(uv);
    if (distance < 0.12 || distance > 1.0) { return half4(0.0); }
    float angle = atan2(uv.y, uv.x);

    RingShape shape = { drift, flow, level, bands, focus };
    float3 teal = mix(float3(0.00, 0.66, 0.64), float3(0.16, 0.92, 0.84), brightness);
    float3 sky = mix(float3(0.00, 0.60, 0.90), float3(0.30, 0.80, 1.00), brightness);
    float3 blue = mix(float3(0.16, 0.42, 0.96), float3(0.42, 0.62, 1.00), brightness);
    float3 mint = mix(float3(0.10, 0.78, 0.56), float3(0.62, 1.00, 0.84), brightness);

    float thickness = max(0.72 / extent, 0.0110) * (1.0 + focus * 0.7);
    float edge = 0.6 / extent;
    float nudge = 0.012;
    float clear = 1.0;
    float weight = 0.0001;
    float glow = 0.0;
    float3 color = float3(0.0);

    for (int i = 0; i < stringCount; i++) {
        float index = float(i) / float(stringCount - 1);
        float here = stringRadius(angle, index, shape);
        float slope = (stringRadius(angle + nudge, index, shape) - stringRadius(angle - nudge, index, shape)) / (2.0 * nudge * max(distance, 0.3));
        float gap = abs(distance - here) / sqrt(1.0 + slope * slope);
        float line = 1.0 - smoothstep(thickness - edge, thickness + edge, gap);
        float lead = i == 0 ? 1.0 : 0.62 + 0.30 * sin(angle + index * 5.0 + drift * 0.8);
        float cover = line * lead;

        float hue = 0.5 + 0.5 * sin(angle + index * 2.6 - drift * 0.6);
        float3 tint = mix(mix(teal, sky, hue), mix(mint, blue, hue), index * 0.85);
        color += tint * cover;
        weight += cover;
        clear *= 1.0 - cover;
        glow += exp(-gap * 15.0) * lead;
    }
    color /= weight;

    float comet = fract((angle - flow * 1.15) / (2.0 * M_PI_F));
    float tail = mix(1.0, 0.16 + 0.84 * comet * comet * (1.0 - smoothstep(0.93, 1.0, comet)), focus);
    float alpha = (1.0 - clear) * tail;
    float fade = (1.0 - smoothstep(0.72, 1.0, distance)) * smoothstep(0.25, 0.60, distance);
    float halo = glow / float(stringCount) * (0.10 + level * 0.20 + focus * 0.18) * tail * fade * mix(0.8, 1.2, brightness);

    float3 haze = mix(teal, sky, 0.5 + 0.5 * sin(angle - drift * 0.6));
    color = mix(color, mix(color, float3(1.0), 0.45), clamp(weight - 1.0, 0.0, 1.0) * brightness);
    float3 result = color * alpha + haze * halo * (1.0 - alpha);
    float opacity = alpha + halo * (1.0 - alpha);

    float gray = dot(result, float3(0.30, 0.59, 0.11));
    result = mix(float3(gray), result, vitality);
    float presence = mix(0.62, 1.0, vitality);
    return half4(half3(result * presence), half(opacity * presence)) * source.a;
}
