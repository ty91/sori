#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

static float3 hash3(float3 p) {
    p = float3(dot(p, float3(127.1, 311.7, 74.7)), dot(p, float3(269.5, 183.3, 246.1)), dot(p, float3(113.5, 271.9, 124.6)));
    return -1.0 + 2.0 * fract(sin(p) * 43758.5453123);
}

static float gradientNoise(float3 p) {
    float3 i = floor(p);
    float3 f = fract(p);
    float3 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
    float x00 = mix(dot(hash3(i), f), dot(hash3(i + float3(1, 0, 0)), f - float3(1, 0, 0)), u.x);
    float x10 = mix(dot(hash3(i + float3(0, 1, 0)), f - float3(0, 1, 0)), dot(hash3(i + float3(1, 1, 0)), f - float3(1, 1, 0)), u.x);
    float x01 = mix(dot(hash3(i + float3(0, 0, 1)), f - float3(0, 0, 1)), dot(hash3(i + float3(1, 0, 1)), f - float3(1, 0, 1)), u.x);
    float x11 = mix(dot(hash3(i + float3(0, 1, 1)), f - float3(0, 1, 1)), dot(hash3(i + float3(1, 1, 1)), f - float3(1, 1, 1)), u.x);
    return mix(mix(x00, x10, u.y), mix(x01, x11, u.y), u.z);
}

static float2 turn(float2 p, float angle) {
    float c = cos(angle);
    float s = sin(angle);
    return float2(c * p.x - s * p.y, s * p.x + c * p.y);
}

static float veil(float2 p, float phase, float frequency, float amplitude, float softness) {
    float taper = 1.0 - smoothstep(0.35, 1.05, abs(p.x));
    float curve = sin(p.x * frequency + phase) * amplitude * taper + sin(p.x * frequency * 0.47 - phase * 0.6) * amplitude * 0.6;
    float offset = p.y - curve;
    float crest = exp(-abs(offset) / 0.032) * 0.36;
    float sheet = offset > 0.0 ? exp(-offset / softness) : exp(offset / 0.035);
    return (sheet * 0.75 + crest) * (0.25 + 0.75 * taper);
}

[[ stitchable ]] half4 soriOrb(
    float2 position,
    half4 source,
    float2 size,
    float drift,
    float flow,
    float level,
    float3 bands,
    float vitality,
    float focus
) {
    const float3 night = float3(0.085, 0.012, 0.030);
    const float3 wine = float3(0.42, 0.03, 0.09);
    const float3 coral = float3(1.00, 0.27, 0.20);
    const float3 rose = float3(1.00, 0.24, 0.42);
    const float3 amber = float3(1.00, 0.60, 0.28);
    const float3 pearl = float3(1.00, 0.93, 0.86);
    const float3 ice = float3(0.78, 0.80, 1.00);

    float2 uv = (position - size * 0.5) / (min(size.x, size.y) * 0.5);
    float distance = length(uv);
    float angle = atan2(uv.y, uv.x);

    float sway = sin(angle * 2.0 + drift * 1.3) * (0.004 + bands.x * 0.018)
        + sin(angle * 3.0 - flow * 0.9 + 1.7) * bands.y * 0.011;
    float radius = 0.50 + sin(drift * 1.9) * 0.008 + level * 0.040 + sway * (1.0 - focus) - focus * 0.030;

    float pixel = 2.0 / min(size.x, size.y);
    float body = 1.0 - smoothstep(radius - pixel, radius + pixel, distance);
    float2 q = uv / radius;
    float rr = min(dot(q, q), 1.0);
    float z = sqrt(1.0 - rr);

    float2 lens = q * (0.70 + 0.30 * (1.0 - z));
    lens = turn(lens, drift * 0.22 + focus * (1.0 - sqrt(rr)) * 3.4);
    lens += 0.10 * float2(
        gradientNoise(float3(lens * 1.1, flow * 0.24)),
        gradientNoise(float3(lens * 1.1 + 4.7, flow * 0.21))
    );

    float reach = 0.10 + level * 0.12;
    float first = veil(turn(lens, 0.35 + sin(drift * 0.41) * 0.30), flow * 0.80, 2.6, reach + bands.x * 0.22, 0.34 + level * 0.12);
    float second = veil(turn(lens, 2.35 + sin(drift * 0.33 + 1.0) * 0.35), flow * 1.05 + 2.1, 3.1, reach + bands.y * 0.20, 0.28 + level * 0.10);
    float third = veil(turn(lens, 4.30 + sin(drift * 0.37 + 2.2) * 0.32), flow * 0.92 + 4.4, 2.2, reach + bands.x * 0.10 + bands.y * 0.10, 0.38);
    float filament = veil(turn(lens, 1.20 + drift * 0.15), flow * 1.60, 4.6, 0.08 + bands.z * 0.26, 0.07);

    float power = 0.62 + level * 0.75 + focus * 0.45;
    float depth = smoothstep(0.0, 0.75, z);
    float core = exp(-rr * (4.6 - level * 1.8 - focus * 1.2));

    float3 color = mix(night, wine, 0.30 + 0.50 * z * z);
    color += coral * first * power * depth;
    color += rose * second * power * depth * 0.72;
    color += amber * third * power * depth * 0.66;
    color += pearl * filament * (0.10 + bands.z * 0.75 + focus * 0.20) * depth;
    color += mix(coral, amber, 0.55) * core * (0.16 + level * 0.55 + focus * 0.55);
    color += pearl * core * core * (level * 0.32 + focus * 0.42);

    float3 normal = normalize(float3(q, z + 1e-3));
    float key = max(dot(normal, normalize(float3(-0.50, -0.72, 0.48))), 0.0);
    float back = max(dot(normal, normalize(float3(0.55, 0.78, 0.30))), 0.0);
    float fresnel = pow(1.0 - z, 3.2);
    color += ice * fresnel * smoothstep(0.35, 1.0, key) * 0.62;
    color += mix(coral, amber, 0.5) * fresnel * smoothstep(0.30, 1.0, back) * (0.55 + level * 0.45);
    color += float3(1.0) * pow(key, 60.0) * 0.50;

    color = 1.0 - exp(-color * 1.35);
    float gray = dot(color, float3(0.30, 0.59, 0.11));
    color = mix(float3(gray) * float3(0.98, 0.90, 0.90), color, vitality);

    float outside = max(distance - radius, 0.0);
    float fade = 1.0 - smoothstep(0.66, 1.0, distance);
    float halo = (exp(-outside * 8.0) * (0.12 + level * 0.24 + focus * 0.20) + exp(-outside * 3.4) * level * 0.12) * fade * fade * vitality;
    float3 glow = mix(coral, mix(coral, amber, 0.6), level);

    float alpha = body + (1.0 - body) * halo * 0.55;
    float3 result = color * body + glow * halo * (1.0 - body);
    return half4(half3(result), half(alpha)) * source.a;
}
