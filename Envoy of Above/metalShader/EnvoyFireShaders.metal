
//
//  EnvoyFireShaders.metal
//  Envoy of Above
//
//  Static Procedural Fire Renderer
//

#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>

using namespace metal;


float hash21(float2 p) {
    p = fract(p * float2(127.1, 311.7));
    p += dot(p, p + 34.23);
    return fract(p.x * p.y);
}

float noise(float2 p) {
    float2 i = floor(p);
    float2 f = fract(p);

    // Quintic interpolation
    f = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);

    float a = hash21(i);
    float b = hash21(i + float2(1.0, 0.0));
    float c = hash21(i + float2(0.0, 1.0));
    float d = hash21(i + float2(1.0, 1.0));

    return mix(
        mix(a, b, f.x),
        mix(c, d, f.x),
        f.y
    );
}

// MARK: - Fractal Brownian Motion

float fbm(float2 p) {
    float value = 0.0;
    float amplitude = 0.5;

    const float2x2 rotation = float2x2(
        float2(0.8, -0.6),
        float2(0.6,  0.8)
    );

    for (int i = 0; i < 6; i++) {
        value += amplitude * noise(p);
        p = rotation * p * 2.03 + 13.7;
        amplitude *= 0.5;
    }

    return value;
}

// MARK: - Ridged Noise

float ridgedNoise(float2 p) {
    float n = noise(p);
    n = 1.0 - abs(n * 2.0 - 1.0);

    return n * n;
}

float ridgedFBM(float2 p) {
    float value = 0.0;
    float amplitude = 0.5;

    for (int i = 0; i < 5; i++) {
        value += ridgedNoise(p) * amplitude;
        p = p * 2.1 + 7.3;
        amplitude *= 0.5;
    }

    return value;
}

// MARK: - Domain Warping

float2 fireWarp(float2 p) {

    float2 q = float2(
        fbm(p + float2(1.7, 9.2)),
        fbm(p + float2(8.3, 2.8))
    );

    float2 r = float2(
        fbm(p + q * 3.5 + float2(5.2, 1.3)),
        fbm(p + q * 3.5 + float2(1.8, 8.7))
    );

    return p + r * 3.0;
}

// MARK: - Flame Distortion

[[ stitchable ]]
float2 staticFlameDistortion(
    float2 position,
    float intensity
) {
    float2 p = position * 0.055;

    float2 warped = fireWarp(p);

    float nx = fbm(warped) - 0.5;

    float ny = fbm(
        warped + float2(8.3, 2.8)
    ) - 0.5;

    // Fine irregular edges
    float fine = noise(position * 0.32) - 0.5;

    // Vertically stretched flame tongues
    float tongues = pow(
        ridgedFBM(
            position * float2(0.09, 0.025)
        ),
        2.5
    );

    float2 offset = float2(
        nx * 22.0 + fine * 3.0,
        ny * 20.0 + tongues * 12.0
    );

    return position + offset * intensity;
}



float3 cinematicToneMapping(float3 color) {

    color = max(color, float3(0.0));

    const float a = 2.51;
    const float b = 0.03;
    const float c = 2.43;
    const float d = 0.59;
    const float e = 0.14;

    return clamp(
        (color * (a * color + b)) /
        (color * (c * color + d) + e),
        0.0,
        1.0
    );
}


struct Uniforms {
    float4 grade, fire, bloom, air, text, base, layers, shape, combustion, stone;
};
static_assert(sizeof(Uniforms) == 160, "Swift/Metal uniform mismatch");

constexpr sampler linearSampler(coord::normalized, address::clamp_to_edge, filter::linear);
constexpr sampler maskSampler(coord::normalized, address::clamp_to_zero, filter::linear);
constant float3 luma = float3(0.2126, 0.7152, 0.0722);

float3 srgb(float3 x) {
    x = saturate(x);
    return select(12.92 * x, 1.055 * pow(x, float3(1.0 / 2.4)) - 0.055, x > 0.0031308);
}


// MARK: - Hellfire Temperature Palette

float3 linearFromSRGB(float3 c) {
    return select(
        c / 12.92,
        pow((c + 0.055) / 1.055, float3(2.4)),
        c > 0.04045
    );
}

float3 hellfirePalette(float heat) {

    heat = saturate(heat);

    const float3 charcoal = linearFromSRGB(float3(8, 2, 1) / 255.0);
    const float3 ember = linearFromSRGB(float3(53, 5, 0) / 255.0);
    const float3 crimson = linearFromSRGB(float3(140, 16, 0) / 255.0);
    const float3 red = linearFromSRGB(float3(230, 43, 0) / 255.0);
    const float3 orange = linearFromSRGB(float3(255, 101, 0) / 255.0);
    const float3 gold = linearFromSRGB(float3(255, 176, 0) / 255.0);
    const float3 yellow = linearFromSRGB(float3(255, 230, 90) / 255.0);
    const float3 white = linearFromSRGB(float3(255, 253, 224) / 255.0);

    float3 color = charcoal;

    color = mix(color, ember,
                smoothstep(0.00, 0.12, heat));

    color = mix(color, crimson,
                smoothstep(0.12, 0.26, heat));

    color = mix(color, red,
                smoothstep(0.26, 0.40, heat));

    color = mix(color, orange,
                smoothstep(0.40, 0.55, heat));

    color = mix(color, gold,
                smoothstep(0.55, 0.70, heat));

    color = mix(color, yellow,
                smoothstep(0.70, 0.86, heat));

    color = mix(color, white,
                smoothstep(0.86, 1.00, heat));

    return color;
}

// MARK: - HDR Fire Emission

float3 emission(
    float h,
    float temperature,
    float eclipse
) {
    h = saturate(h);

    float heat = saturate(
        h + (temperature - 0.5) * 0.55
    );

    float3 color = hellfirePalette(heat);

    float energy =
        0.08 +
        pow(heat, 2.35) * 3.9;

    if (eclipse > 0) {

        float3 violet = mix(
            float3(0.12, 0.005, 0.35),
            float3(0.85, 0.65, 1.0),
            smoothstep(0.45, 1.0, heat)
        );

        return violet * energy;
    }

    return color * energy;
}



// Contour coordinates are stored in field pixels. Negative x denotes an empty cell.
kernel void contourSeeds(texture2d<float, access::write> out [[texture(0)]],
                         texture2d<float> mask [[texture(1)]], uint2 id [[thread_position_in_grid]]) {
    float2 size(out.get_width(), out.get_height());
    if (any(float2(id) >= size)) return;
    float2 uv = (float2(id) + 0.5) / size;
    float2 dx = float2(1, 0) / size, dy = float2(0, 1) / size;
    float a = mask.sample(maskSampler, uv).r;
    float2 gradient = float2(mask.sample(maskSampler, uv + dx).r - mask.sample(maskSampler, uv - dx).r,
                             mask.sample(maskSampler, uv + dy).r - mask.sample(maskSampler, uv - dy).r);
    float2 seed = float2(-1);
    if (length(gradient) > 0.48) {
        seed = max(float2(0), float2(id) + normalize(gradient) * (0.5 - a));
    }
    out.write(float4(seed, 0, 0), id);
}

kernel void jumpFlood(texture2d<float, access::write> out [[texture(0)]],
                      texture2d<float, access::read> src [[texture(1)]],
                      constant uint& stepSize [[buffer(0)]], uint2 id [[thread_position_in_grid]]) {
    uint2 size(out.get_width(), out.get_height());
    if (any(id >= size)) return;
    float2 nearest = float2(-1);
    float best = 1e10;
    for (int y = -1; y <= 1; ++y) {
        for (int x = -1; x <= 1; ++x) {
            uint2 index = uint2(int2(id) + int2(x, y) * int(stepSize));
            if (any(index >= size)) continue;
            float2 candidate = src.read(index).xy;
            float2 delta = candidate - float2(id);
            float d = dot(delta, delta);
            if (candidate.x >= 0 && d < best) {
                best = d;
                nearest = candidate;
            }
        }
    }
    out.write(float4(nearest, 0, 0), id);
}

kernel void signedDistance(texture2d<float, access::write> out [[texture(0)]],
                           texture2d<float, access::read> nearest [[texture(1)]],
                           texture2d<float> mask [[texture(2)]], uint2 id [[thread_position_in_grid]]) {
    float2 size(out.get_width(), out.get_height());
    if (any(float2(id) >= size)) return;
    float2 seed = nearest.read(id).xy;
    float a = mask.sample(maskSampler, (float2(id) + 0.5) / size).r;
    float d = seed.x < 0 ? 1.0 : length(seed - float2(id)) / min(size.x, size.y);
    out.write(float4(a > 0.5 ? -d : d), id);
}

// A shared flow field for the sigil and the SwiftUI text material.
float3 surface(float2 p, float temperature, float eclipse, float boost,
               float turbulence, float detail, float core, float filaments) {
    float2 q = p * float2(1.25, 0.94);
    float2 eddies = float2(fbm(q * 0.57), fbm(q * 0.57 + 13.2)) - 0.49;
    q += eddies * turbulence * 1.65;
    float2 fine = float2(fbm(q * 1.7 + 7.3), fbm(q * 1.7 + 37.2)) - 0.49;
    q += fine * turbulence * 0.46;
    float gas = fbm(q);
    float curls = ridgedFBM(q * 2.45 + eddies);
    float folds = fbm(q * 4.1 + fine);
    float strand = 1 - smoothstep(0.012, 0.085, abs(folds - 0.52));
    float cavities = 1 - smoothstep(0.22, 0.43, gas + 0.18 * (folds - 0.5));
    float heat = 0.483 + boost + (gas - 0.49) * 0.46 - cavities * 0.19;
    heat += detail * ((curls - 0.32) * 0.36 + (noise(q * 14) - 0.5) * 0.09);
    heat += filaments * strand * (0.048 + 0.13 * curls);
    float3 rgb = emission(heat, temperature, eclipse);
    float hot = smoothstep(0.62, 0.91, heat);
    float3 vein = eclipse > 0 ? float3(0.56, 0.32, 1) : float3(1, 0.85, 0.36);
    return rgb * mix(1.0, core, hot) + vein * core * filaments * strand * hot * 1.65;
}

// Broken carbon strata, local relief, ash and fire reflected in fissures.
float rockHeight(float2 q) {
    return 0.58 * noise(q) + 0.27 * noise(q * 2.39 + 11) + 0.15 * noise(q * 6.1);
}

float3 charcoal(float2 p, float distance, float2 warp, constant Uniforms& u) {
    float2 q = float2(p.x + p.y * 0.57, p.y - p.x * 0.48) * float2(25, 41);
    q += warp * 1.35;
    float h = rockHeight(q);
    float2 e = float2(0.048, 0);
    float2 slope = float2(rockHeight(q + e) - h, rockHeight(q + e.yx) - h);
    float3 n = normalize(float3(-slope * 15 * u.stone.x, 1));
    float ash = noise(q * 14);
    float grit = saturate(h + ((ash - 0.5) * 0.56 + (noise(q * 4.5) - 0.5) * 0.5) * u.stone.y);
    float ao = smoothstep(0.08, 0.67, h);
    float relief = pow(saturate(dot(n, normalize(float3(-0.54, -0.5, 0.61)))), 5.0);
    float fracture = abs(fbm(q * 0.29 + warp) - 0.49);
    float crack = 1 - smoothstep(0.002, 0.023, fracture);
    float rough = (0.08 + relief * 1.9) * grit * grit * ao;
    float falloff = exp(-max(distance, 0.0) * 12.0);
    float3 tint = u.text.w > 0 ? float3(0.38, 0.17, 1) : float3(1, 0.19 + u.fire.x * 0.14, 0.12);
    float3 rock = float3(0.009, 0.008, 0.007) * (0.42 + grit + rough * 2) * (1 - 0.7 * crack);
    float sparks = crack * smoothstep(0.62, 0.87, grit) * smoothstep(0.42, 0.7, noise(q * 0.48));
    float2 plume = p * 6 + warp * 1.7;
    float smoke = 0.55 * fbm(plume) + 0.30 * fbm(plume * 2.3 + 13.4)
                + 0.15 * noise(plume * 7.8 + 4.7);
    float transmission = exp(-u.air.x * smoke * smoke);
    float light = (rough * 0.115 + sparks * 0.45) * transmission
                + (1 - transmission) * u.air.y * 0.34;
    return (rock + tint * light * falloff * u.stone.z * u.fire.y) * u.air.w;
}

// Backtrace a rising plume to its fuel on the signed contour.
float4 flame(
    texture2d<float> field,
    float2 uv,
    float2 size,
    float2 p,
    float d,
    constant Uniforms& u,
    float geometryScale,
    float heatOffset,
    float distortion
) {
    float unit = min(size.x, size.y);
    float scale = max(0.01, geometryScale);
    float stretch = u.shape.y * u.combustion.x;
    if (d > scale * (0.11 * stretch + 0.055)) return 0;
    float2 q = p / scale;
    float2 bend = float2(fbm(q * 15), fbm(q * 18 + 7.2)) - 0.49;
    float2 flow = q + bend * (0.034 * u.shape.w);
    float2 flicker = float2(fbm(flow * 57), fbm(flow * 76 + 4.7)) - 0.49;
    float2 jitter =
        (bend * 0.024 + flicker * 0.017)
        * distortion
        * u.shape.w;
    float2 texel = scale * unit / size;
    float body = field.sample(linearSampler, uv + jitter * texel).r / scale;
    float2 wind = flow + flicker * (0.008 * u.shape.w);
    float fuel = fbm(wind * float2(65, 10));
    float tongue = smoothstep(0.32, 0.82, fuel + (u.shape.z - 1) * 0.09);
    float rise = stretch * (0.002 + 0.092 * tongue * tongue * tongue);
    float2 drift = float2((bend.x * 1.8 + flicker.x * 0.5) * u.shape.w, 1);
    float root = field.sample(linearSampler, uv + (jitter + drift * rise) * texel).r / scale;
    float fringe = (flicker.y * 0.016 + (fuel - 0.45) * 0.012) * u.combustion.x;
    float boundary = min(body, root + rise * 0.29) - fringe - (u.shape.z - 1) * 0.006;
    float aa = max(0.0007, 0.75 / (scale * unit));
    float alpha = 1 - smoothstep(-aa, aa + 0.002, boundary);
    if (alpha <= 0) return 0;
    float depth = smoothstep(-0.004, 0.029, -body);
    float cooling = smoothstep(0.0, 0.06, body);
    float boost = -0.062 + depth * 0.13 - cooling * 0.21 + (u.shape.x - 1) * 0.26;
    boost += (fuel - 0.48) * 0.13 + (fbm(q * 6.5) - 0.49) * 0.25;
    boost += heatOffset;
    float3 rgb = surface(flow * 25, u.fire.x, u.text.w, boost, u.shape.w,
                         u.combustion.y, u.combustion.z, u.combustion.w);
    return float4(rgb * u.fire.y, alpha);
}

[[ stitchable ]]
half4 staticEnvoyFire(float2 position, half4 color, float2 size, float heat) {
    if (color.a == 0) return 0;
    float2 p = position / max(size.y, 1.0) * float2(4, 2);
    float3 rgb = surface(p, 0.55, 0, heat, 1, 1, 1, 1) + float3(0.35, 0.09, 0.01);
    return half4(half3(srgb(cinematicToneMapping(rgb))) * color.a, color.a);
}

// Keep the expensive fire field confined to the scarlet gemstone facets.
[[ stitchable ]]
half4 royalFinish(float2 position, half4 color) {
    if (color.a == 0) return color;
    float3 c = float3(color.rgb / color.a);
    if (c.r > 0.72 && c.g < 0.13) {
        float3 fire = surface(position * 0.12, 0.5, 0, 0, 1, 1, 1, 1);
        c += srgb(cinematicToneMapping(fire)) * float3(0.18, 0.22, 0.07);
    } else {
        float grain = noise(position * float2(1.7, 0.6)) - 0.5;
        float weave = ridgedNoise(position * float2(0.55, 0.09));
        c *= 1 + grain * 0.12 + (weave - 0.35) * (c.r < 0.24 ? 0.25 : 0.045);
    }
    return half4(half3(saturate(c)) * color.a, color.a);
}

// Static icon swatches are generated once per finish and shared by Canvas and export.
kernel void iconSwatch(device uchar4 *pixels [[buffer(0)]],
                       constant float4 &look [[buffer(1)]],
                       constant uint &kind [[buffer(2)]],
                       uint2 id [[thread_position_in_grid]],
                       uint2 size [[threads_per_grid]]) {
    float2 uv = (float2(id) + 0.5) / float2(size);
    float t = dot(uv, float2(0.35, 0.65));
    float grain = noise(uv * float2(60, 200)) - 0.5;
    float shine = 0.5 + 0.5 * cos(15 * t + 0.3 * grain);
    float3 c;
    if (kind == 5) {
        float3 fire = surface(uv * 5, look.x, look.w, 0.04, 1, 1, 1, 1);
        c = srgb(cinematicToneMapping(fire * look.y));
        c = mix(float3(dot(c, luma)), c, look.z);
    } else if (kind == 4) {
        float threads = sin(uv.x * 450) * cos(uv.y * 450);
        c = float3(0.62, 0.09, 0.18) * (0.5 + 0.4 * shine + 0.12 * threads + grain * 0.2);
    } else if (kind == 3) {
        float facet = floor(ridgedNoise(uv * 4) * 5) / 5;
        c = mix(float3(0.15,0.12,0.46), float3(0.62,1,1), facet * 0.63 + shine * 0.47);
    } else {
        float3 base = kind == 0 ? float3(1,0.70,0.28) :
                      kind == 1 ? float3(0.84,0.89,1) : float3(0.37,0.39,0.44);
        c = base * (0.52 + 0.55 * shine + grain * 0.14) + 0.32 * pow(shine, 9.0);
    }
    pixels[id.y * size.x + id.x] = uchar4(uchar3(saturate(c) * 255), 255);
}

float4 particles(float2 p, float pixel, constant Uniforms& u) {
    float4 result = 0;
    for (int i = 0; i < 3; ++i) {
        float scale = 12.0 + 16.0 * i;
        float2 grid = (p + i * 7.31) * scale;
        float2 id = floor(grid);
        if (hash21(id) > u.air.z * 0.082) continue;
        float2 d = fract(grid) - 0.5 - (float2(hash21(id + 3), hash21(id + 8)) - 0.5) * 0.64;
        d.x += d.y * (hash21(id + 11) - 0.5);
        float radius = 0.016 + hash21(id + 6) * 0.031;
        float aa = max(pixel * scale * 0.6, 0.008);
        float distance = length(d * float2(1.35, 0.62));
        float a = (1 - smoothstep(radius - aa, radius + aa, distance)) * min(1.0, radius / aa);
        bool ash = hash21(id + 19) < 0.32;
        float3 tint = ash ? float3(0.22, 0.19, 0.17) : emission(0.88, u.fire.x, u.text.w) * u.fire.y;
        result += float4(tint, 1) * a / (1.0 + i * 0.42);
    }
    return result;
}

kernel void artworkScene(
    texture2d<float, access::write> out [[texture(0)]],
    texture2d<float> field [[texture(1)]],
    texture2d<float> title [[texture(2)]],
    texture2d<float> titleField [[texture(3)]],
    constant Uniforms& u [[buffer(0)]],
    uint2 id [[thread_position_in_grid]]
)  {
    float2 size = float2(out.get_width(), out.get_height());
    if (any(float2(id) >= size)) return;
    float2 uv = (float2(id) + 0.5) / size;
    float unit = min(size.x, size.y);
    // Split the seed into small exact integers before mixing to avoid float precision loss.
    float2 key = float2(uint(u.fire.w) & 127u, uint(u.fire.w) >> 7);
    float2 seed = float2(hash21(key + float2(0, 3)), hash21(key.yx + float2(9, 0))) * 23;
    float2 p = (uv - 0.5) * size / unit + seed;
    float2 warp = float2(fbm(p * 5), fbm(p * 5 + 13.1)) - 0.5;
    float4 scene = u.base * u.base.a;
    float d = u.layers.x > 0 ? field.sample(linearSampler, uv).r : 0.18;
    if (u.base.a > 0 && u.air.w > 0) scene.rgb += charcoal(p, d, warp, u);
    if (u.air.z > 0) {
        float4 dust = particles(p, 1 / unit, u);
        scene.rgb += dust.rgb;
        scene.a += (1 - scene.a) * saturate(dust.a);
    }
    
    // MARK: - Sigil Material

    if (u.layers.x > 0) {

        float4 sigilFire = flame(
            field,
            uv,
            size,
            p,
            d,
            u,
            u.stone.w,
            0.0,
            u.fire.z
        );

        scene = mix(
            scene,
            float4(sigilFire.rgb, 1.0),
            sigilFire.a
        );
    }

    // MARK: - Typography Material

    if (u.layers.y > 0) {

        float textDistance =
            titleField.sample(linearSampler, uv).r;

        float textScale = max(
            0.025,
            u.layers.w * 1.8
        );

        float4 textFire = flame(
            titleField,
            uv,
            size,
            p,
            textDistance,
            u,
            textScale,
            u.text.x,
            u.text.y
        );

        scene = mix(
            scene,
            float4(textFire.rgb, 1.0),
            textFire.a
        );
    }
    out.write(scene, id);
}

kernel void extractHighlights(texture2d<float, access::write> out [[texture(0)]],
                              texture2d<float, access::read> scene [[texture(1)]],
                              texture2d<float> title [[texture(2)]],
                              constant Uniforms& u [[buffer(0)]], uint2 id [[thread_position_in_grid]]) {
    if (id.x >= out.get_width() || id.y >= out.get_height()) return;
    uint2 size(scene.get_width(), scene.get_height());
    float3 sum = 0;
    for (uint y = 0; y < 4; ++y) {
        for (uint x = 0; x < 4; ++x) {
            uint2 pos = min(id * 4 + uint2(x, y), size - 1);
            float3 color = scene.read(pos).rgb;
            float peak = max(color.r, max(color.g, color.b));
            float weight = saturate((peak - u.bloom.z) / max(peak, 0.001));
            if (u.layers.y > 0) {
                float a = title.sample(maskSampler, (float2(pos) + 0.5) / float2(size)).r;
                weight *= mix(1.0, 0.24 * u.text.z, a);
            }
            sum += color * weight;
        }
    }
    out.write(float4(sum / 16, 0), id);
}

float4 gaussian(texture2d<float> source, uint2 id, float2 axis, float radius) {
    float2 size(source.get_width(), source.get_height());
    float2 uv = (float2(id) + 0.5) / size;
    float sigma = max(0.5, min(size.x, size.y) * radius * 0.009);
    float3 sum = source.sample(linearSampler, uv).rgb;
    float total = 1;
    // Pair adjacent taps using bilinear filtering.
    for (int i = 1; i <= int(ceil(3 * sigma)); i += 2) {
        float2 x = float2(i, i + 1) / sigma;
        float2 w = exp(-0.5 * x * x);
        float weight = w.x + w.y;
        float2 delta = axis * (float(i) + w.y / weight) / size;
        sum += weight * (source.sample(linearSampler, uv + delta).rgb
                       + source.sample(linearSampler, uv - delta).rgb);
        total += 2 * weight;
    }
    return float4(sum / total, 0);
}

kernel void blurHorizontal(texture2d<float, access::write> out [[texture(0)]],
                           texture2d<float> source [[texture(1)]],
                           constant Uniforms& u [[buffer(0)]], uint2 id [[thread_position_in_grid]]) {
    if (id.x < out.get_width() && id.y < out.get_height())
        out.write(gaussian(source, id, float2(1, 0), u.bloom.x), id);
}

kernel void blurVertical(texture2d<float, access::write> out [[texture(0)]],
                         texture2d<float> source [[texture(1)]],
                         constant Uniforms& u [[buffer(0)]], uint2 id [[thread_position_in_grid]]) {
    if (id.x < out.get_width() && id.y < out.get_height())
        out.write(gaussian(source, id, float2(0, 1), u.bloom.x), id);
}

kernel void finishArtwork(texture2d<float, access::write> out [[texture(0)]],
                          texture2d<float, access::read> scene [[texture(1)]],
                          texture2d<float> blurred [[texture(2)]],
                          constant Uniforms& u [[buffer(0)]], uint2 id [[thread_position_in_grid]]) {
    float2 size(out.get_width(), out.get_height());
    if (any(float2(id) >= size)) return;
    float2 uv = (float2(id) + 0.5) / size;
    float4 color = scene.read(id);
    float3 glow = 0;
    if (u.bloom.y > 0) glow = blurred.sample(linearSampler, uv).rgb * u.bloom.y;
    float coverage = 1 - exp(-2.2 * max(glow.r, max(glow.g, glow.b)));
    float alpha = color.a + (1 - color.a) * coverage;
    float3 rgb = (color.rgb + glow) / max(alpha, 0.0001);
    float vignette = 1 - u.bloom.w * smoothstep(0.19, 0.73, length(uv - 0.5));
    rgb *= exp2(u.grade.x) * vignette;
    float brightness = dot(rgb, luma);
    rgb *= mix(
        float3(1.0, 0.91, 0.84),
        float3(1.0, 1.02, 0.98),
        smoothstep(0.02, 0.85, brightness)
    );
    rgb = cinematicToneMapping(rgb);
    rgb = mix(float3(dot(rgb, luma)), rgb, u.grade.z);
    rgb = pow(saturate(rgb), float3(u.grade.y));
    float2 grainUV = uv * size / min(size.x, size.y) * 950;
    // Integer hashing avoids visible bands at high seed values.
    uint2 cell = uint2(grainUV);
    uint bits = cell.x * 1597334677u ^ cell.y * 3812015801u ^ uint(u.fire.w);
    bits = (bits ^ (bits >> 16)) * 2246822519u;
    bits = (bits ^ (bits >> 13)) * 3266489917u;
    float grain = float(bits >> 8) / 16777216.0 - 0.5;
    rgb = saturate(srgb(rgb) + grain * u.grade.w);
    out.write(float4(rgb * alpha, alpha), id);
}
