#version 120
// Clouds, blended toward the painted skybox clouds. Designed for Clouds: Fast
// (one flat sheet), where the shape comes entirely from the shader:
//  - shape: wide blur of the cloud map (1 texel = 12 blocks) + value-noise
//    erosion, thresholded into soft, irregular, non-grid edges
//  - thickness shading: dense centers a bit darker, thin edges brighter
//  - fade toward the horizon (skybox clouds take over) + distance haze
//  - sunset warmth near the sun, gray in rain
// Fancy clouds (boxes) also work, but their silhouettes stay boxy.

#define CLOUD_OPACITY 0.85   // [0.4 0.6 0.7 0.85 1.0]
#define CLOUD_SHADE 0.5      // [0.0 0.25 0.5 0.75]
#define CLOUD_SUNSET 0.8     // [0.0 0.4 0.8 1.2]
#define CLOUD_SOFTNESS 1.0   // [0.0 0.5 0.75 1.0]  0 = vanilla hard edges
#define CLOUD_WISP 0.5       // [0.0 0.25 0.5 0.75 1.0]  edge noise
#define CLOUD_HORIZON 0.6    // [0.0 0.3 0.6 0.9]  how early clouds dissolve toward the horizon
#define CLOUD_HAZE 0.5       // [0.0 0.25 0.5 0.75]
#define CLOUD_RANGE 768.0  // [384.0 512.0 768.0 1024.0 1536.0]  blocks; match ~32 x "Minimum Cloud Distance"
#define CLOUD_SPACE_RADIUS 220.0 // [160.0 220.0 300.0 400.0]  cloud radius once you climb past Y 300 (Galacticraft planet below is ~150-190 wide)
#define CLOUD_DUSK 0.7       // [0.0 0.35 0.7 1.0]  golden-hour blend toward sky color
#define CLOUD_RIM 0.6        // [0.0 0.3 0.6 1.0]  backlit edge glow at sunset
#define CLOUD_DETAIL 0.15    // [0.0 0.08 0.15 0.25]  internal brightness variation
#define CLOUD_TEX_SIZE 256.0 // vanilla clouds.png resolution

// Shared with final.fsh (same option): used to keep daytime clouds neutral.
#define WARMTH 0.04        // [0.0 0.02 0.04 0.06 0.1]
#define SPLIT_TONE 0.6     // [0.0 0.3 0.6 1.0]

uniform sampler2D texture;
uniform vec3 fogColor;
uniform vec3 skyColor;
uniform vec3 sunPosition;
uniform vec3 upPosition;

varying vec2 texcoord;
varying vec4 tint;
varying vec3 viewPos;
varying vec3 normalView;

#include "/lib/lighting.glsl"

float cov(vec2 uv) { return texture2D(texture, uv).a; }

vec4 bspline(float f) {
    float f2 = f * f, f3 = f2 * f;
    return vec4((1.0 - f) * (1.0 - f) * (1.0 - f),
                3.0 * f3 - 6.0 * f2 + 4.0,
                -3.0 * f3 + 3.0 * f2 + 3.0 * f + 1.0,
                f3) / 6.0;
}

// One row of 4 texels (x = -1..2 around cell i), weighted by wx.
float covRow(vec2 i, float dy, vec4 wx) {
    vec2 b = (i + vec2(0.5, 0.5 + dy)) / CLOUD_TEX_SIZE;
    float t = 1.0 / CLOUD_TEX_SIZE;
    return dot(vec4(cov(b + vec2(-t, 0.0)), cov(b), cov(b + vec2(t, 0.0)), cov(b + vec2(2.0 * t, 0.0))), wx);
}

// Cubic B-spline over the 4x4 surrounding texels: a smooth (C2) coverage
// field with ~2-texel blur. Nearest-sampled blurs stay piecewise-constant and
// show the 12-block texel grid when clouds are close overhead; this doesn't.
float softCov(vec2 uv) {
    vec2 p = uv * CLOUD_TEX_SIZE - 0.5;
    vec2 i = floor(p);
    vec4 wx = bspline(p.x - i.x);
    vec4 wy = bspline(p.y - i.y);
    vec4 rows;
    rows.x = covRow(i, -1.0, wx);
    rows.y = covRow(i,  0.0, wx);
    rows.z = covRow(i,  1.0, wx);
    rows.w = covRow(i,  2.0, wx);
    return dot(rows, wy);
}

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
    vec2 i = floor(p), f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
               mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void main() {
    float raw = cov(texcoord);
    float thick = softCov(texcoord);

    // Erode edges with two octaves of noise (in cloud-map space, so it drifts with the clouds).
    // Noise in a rotated frame so its lattice doesn't line up with the texel grid.
    vec2 np = mat2(0.866, -0.5, 0.5, 0.866) * (texcoord * CLOUD_TEX_SIZE);
    float n = vnoise(np * 1.7) * 0.65 + vnoise(mat2(0.6, -0.8, 0.8, 0.6) * np * 4.3) * 0.35;
    float shaped = smoothstep(0.25, 0.65, thick + (n - 0.5) * 0.35 * CLOUD_WISP);
    float coverage = mix(raw, shaped, CLOUD_SOFTNESS);
    if (coverage < 0.01) discard;

    vec3 up = normalize(upPosition);
    vec3 sunDir = normalize(sunPosition);
    vec3 dir = normalize(viewPos);
    float sunH = sin(sunAngle * 6.2831853);
    float g0 = 1.0 - smoothstep(0.0, 0.35, abs(sunH));
    float night = nightFactor();

    vec3 c = tint.rgb;  // vanilla cloud color (time of day / weather)
    float elev = dot(dir, up);
    float toward = max(dot(dir, sunDir), 0.0);
    float rim = 1.0 - shaped;   // 1 at thin edges, 0 in solid interior

    // Thickness: dense centers slightly darker and cooler, thin edges lit through.
    // Eased off at golden hour, when clouds should glow rather than shade.
    float dense = smoothstep(0.55, 1.0, thick);
    c *= mix(vec3(1.0), vec3(0.84, 0.87, 0.93), dense * CLOUD_SHADE * (1.0 - 0.7 * g0));
    c *= 1.0 + rim * 0.12;
    // Internal detail: broad, faint brightness variation inside large masses.
    float detail = vnoise(mat2(0.94, -0.34, 0.34, 0.94) * np * 0.6) * 0.6 + vnoise(np * 2.4) * 0.4;
    c *= 1.0 + (detail - 0.5) * CLOUD_DETAIL * (0.3 + 0.7 * dense);
    // Fancy boxes: gentle side/underside shading only.
    float facing = dot(normalView, up);
    c *= mix(1.0, mix(0.85, 1.0, facing * 0.5 + 0.5), CLOUD_SHADE * (1.0 - step(0.99, abs(facing))));

    // Golden hour: vanilla's dusk cloud color is a dull orange-gray, which reads
    // as flat stickers over the painted sunset. Pull clouds toward the sky
    // color behind them (same model as final's sky pass), brighter, so they sit
    // *in* the sky like the skybox clouds do.
    float side = dot(dir, sunDir) * 0.5 + 0.5;
    vec3 sunsetCol = mix(vec3(0.62, 0.45, 0.72), vec3(1.00, 0.55, 0.30), side * side);
    vec3 skyBehind = mix(fogColor, skyColor, smoothstep(0.0, 0.6, elev));
    vec3 duskCloud = mix(skyBehind * 1.3, sunsetCol, 0.55) * mix(0.9, 1.25, toward);
    float goldenK = g0 * CLOUD_DUSK * (1.0 - night * 0.7) * (1.0 - rainStrength);
    c = mix(c, duskCloud, goldenK);
    // Backlit rims: thin edges facing the sun glow warm.
    c += vec3(1.0, 0.72, 0.42) * rim * pow(toward, 2.0) * goldenK * CLOUD_RIM;

    // Sunset: extra warmth toward the sun outside the dusk blend.
    c *= mix(vec3(1.0), vec3(1.15, 0.93, 0.80), g0 * pow(toward, 1.5) * CLOUD_SUNSET * (1.0 - night) * (1.0 - goldenK));

    // Daytime: undo final's warm grade (warmth + warm highlights) on clouds so
    // they stay neutral white like the skybox clouds. Golden hour keeps it.
    vec3 warmGrade = vec3(1.0 + WARMTH, 1.0, 1.0 - WARMTH) * mix(vec3(1.0), vec3(1.04, 1.00, 0.95), SPLIT_TONE);
    c /= mix(vec3(1.0), warmGrade, (1.0 - g0) * (1.0 - night));

    // Rain: heavier, grayer.
    c = mix(c, vec3(luma(c)) * 0.8, rainStrength * 0.6);

    // From high up (rocket ascent) shrink the cloud layer to a disc a bit wider
    // than Galacticraft's planet, instead of covering the whole view.
    float range = mix(CLOUD_RANGE, CLOUD_SPACE_RADIUS, smoothstep(300.0, 420.0, cameraPosition.y));

    // Haze toward the horizon color with distance and low elevation.
    float dist = length((gbufferModelViewInverse * vec4(viewPos, 0.0)).xz);  // world-horizontal distance
    float haze = max(clamp(dist / range, 0.0, 1.0), 1.0 - smoothstep(0.0, 0.35, elev));
    c = mix(c, mix(fogColor, skyColor, 0.3), haze * CLOUD_HAZE);

    float alpha = coverage * CLOUD_OPACITY * mix(1.0, 1.15, rainStrength);
    alpha *= 1.0 - 0.35 * goldenK;   // let the glowing sky through at dusk
    alpha *= mix(1.0, smoothstep(0.02, 0.30, elev), CLOUD_HORIZON);
    alpha *= 1.0 - smoothstep(range * 0.65, range, dist);

/* DRAWBUFFERS:0 */
    gl_FragData[0] = vec4(c, clamp(alpha, 0.0, 1.0));
}
