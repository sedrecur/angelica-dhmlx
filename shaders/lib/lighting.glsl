// Shared colored lighting (gbuffers_textured_lit, gbuffers_water).
// The vanilla lightmap is a 16x16 table indexed by (block light, sky light).
// Sampling its two edges separates the sources:
//   block-only = lightmap(block, 0)   sky-only = lightmap(0, sky)
// Block light gets a warm torch tint; sky light keeps vanilla's time-of-day
// color (cooled at night). Combined per channel with max(), so daylight
// matches vanilla and torchlight at night reads orange against blue shadows.

#define TORCH_WARMTH 0.7   // [0.0 0.35 0.5 0.7 0.85 1.0]
#define TORCH_BOOST 1.1    // [0.9 1.0 1.1 1.25 1.4]
#define MOON_COOL 0.5      // [0.0 0.25 0.5 0.75 1.0]

#define UNDERWATER_VIS 2.5 // [1.0 1.5 2.0 2.5 3.0 4.0]  multiplies vanilla's short underwater fog distance

uniform sampler2D lightmap;
uniform float sunAngle;
uniform int isEyeInWater;  // 0 air, 1 water, 2 lava
uniform float rainStrength;
uniform float far;         // render distance in blocks
uniform mat4 gbufferModelViewInverse;
uniform vec3 cameraPosition;

#define BORDER_FOG 0.85    // [0.0 0.7 0.75 0.8 0.85 0.9]  where (fraction of render distance) the round edge fade starts; 0 = off

const float LM_EDGE = 1.0 / 32.0;  // center of the first lightmap texel (level 0)

float luma(vec3 c) { return dot(c, vec3(0.2126, 0.7152, 0.0722)); }

// 0 by day, 1 at night (sun below the horizon).
float nightFactor() {
    return 1.0 - smoothstep(-0.22, -0.02, sin(sunAngle * 6.2831853));
}

vec3 coloredLight(vec2 lm) {
    vec3 skyL   = texture2D(lightmap, vec2(LM_EDGE, lm.y)).rgb;
    vec3 blockL = texture2D(lightmap, vec2(lm.x, LM_EDGE)).rgb;

    vec3 torch = mix(vec3(1.0), vec3(1.25, 0.95, 0.62), TORCH_WARMTH); // luma ~1
    blockL = luma(blockL) * torch * TORCH_BOOST;

    skyL *= mix(vec3(1.0), vec3(0.80, 0.90, 1.15), nightFactor() * MOON_COOL);
    return max(skyL, blockL);
}

#ifdef DISTANT_HORIZONS
uniform int dhRenderDistance;  // blocks
#define DH_FOG_START 0.65      // [0.5 0.65 0.8]  fraction of DH distance where the final fade to fog begins
#define DH_NEAR_CULL 0.9      // [0.75 0.8 0.85 0.9 0.95]  LODs hidden inside this fraction of vanilla render distance
#define LOD_SPACE_FADE 300.0  // [260.0 300.0 350.0 400.0 450.0]  camera Y where LODs start dissolving (Galacticraft draws its planet below during ascent: Earth from ~Y300, Moon later). Above 1.7.10 build height, so only flight is affected

// Shared LOD culls (DH programs only):
//  - near field: real chunks own everything inside DH_NEAR_CULL x render distance.
//    3D distance, not horizontal: high up, real chunks below fall past the far
//    plane and stop drawing, so LODs must take over (else a black hole under you).
//  - altitude: dither-dissolve LODs over LOD_SPACE_FADE .. +150 camera Y.
bool dhCulled(vec3 viewPos) {
    if (length(viewPos) < far * DH_NEAR_CULL) return true;
    float fade = smoothstep(LOD_SPACE_FADE, LOD_SPACE_FADE + 150.0, cameraPosition.y);
    float n = fract(sin(dot(floor(gl_FragCoord.xy), vec2(12.9898, 78.233))) * 43758.5453);
    return n < fade;
}
#define AERIAL 0.6             // [0.0 0.3 0.6 0.9 1.2]  distance haze: desaturate, lift, blue-shift
#define MIST 0.5               // [0.0 0.25 0.5 0.75 1.0]  low-lying valley mist
#define MIST_HEIGHT 72.0       // [56.0 64.0 72.0 80.0 96.0]  world Y the mist settles below
#endif

vec3 applyFog(vec3 c, vec3 viewPos, vec3 fogCol) {
#ifdef DISTANT_HORIZONS
    // With DH, real chunks and LODs share one atmosphere over DH's whole range
    // (no fogged ring where vanilla's render distance ends). Old-school depth
    // cueing, done gently:
    //  1. aerial perspective: with distance, colors lose saturation and
    //     contrast and drift toward a slightly blue haze
    //  2. valley mist: haze that pools below MIST_HEIGHT and thins with altitude,
    //     so ridges stand out of misty lowlands
    //  3. a final fade to the fog color at the edge of DH range
    if (isEyeInWater == 0) {
        float d = length(viewPos);
        float dhEnd = float(dhRenderDistance);
        vec3 haze = fogCol * vec3(0.93, 0.98, 1.07);

        // 1. Aerial perspective (exponential with distance).
        float aerial = (1.0 - exp(-pow(d / (dhEnd * 0.45), 1.3))) * AERIAL;
        aerial = clamp(aerial * (1.0 + 0.6 * rainStrength), 0.0, 0.85);
        float l = luma(c);
        c = mix(c, vec3(l), aerial * 0.6);                 // desaturate
        c = mix(c, haze, aerial * 0.55);                   // lift + tint toward haze

        // 2. Valley mist: density by fragment height, grows with distance.
        float y = (gbufferModelViewInverse * vec4(viewPos, 1.0)).y + cameraPosition.y;
        // Starts well out (no mist in your immediate surroundings), capped so a
        // basin just under MIST_HEIGHT reads as haze, not a pale surface.
        float low = exp(-max(y - MIST_HEIGHT, 0.0) / 14.0);
        float mist = low * smoothstep(64.0, 480.0, d) * MIST;
        mist *= 1.0 + 0.5 * rainStrength + 0.4 * (1.0 - smoothstep(0.0, 0.3, abs(sin(sunAngle * 6.2831853))));
        vec3 mistCol = mix(haze, vec3(luma(haze)), 0.2) * 0.95;   // haze-colored, not white
        c = mix(c, mistCol, clamp(mist, 0.0, 0.5));

        // 3. Final fade at the edge of the LOD range.
        return mix(c, fogCol, smoothstep(dhEnd * DH_FOG_START, dhEnd * 0.98, d));
    }
#endif
    float scale = (isEyeInWater == 1) ? UNDERWATER_VIS : 1.0;
    float start = gl_Fog.start * scale, end = gl_Fog.end * scale;
    float fog = clamp((length(viewPos) - start) / max(end - start, 1e-3), 0.0, 1.0);
    // Border fog: horizontal (cylindrical) distance, fully fogged just inside the
    // last chunk ring, so the square chunk grid's corners don't show as a jagged
    // edge. Narrow band near the limit keeps nearer silhouettes crisp.
    if (BORDER_FOG > 0.0 && isEyeInWater == 0) {
        vec3 worldOffset = mat3(gbufferModelViewInverse) * viewPos;
        float flatDist = length(worldOffset.xz);
        fog = max(fog, smoothstep(far * BORDER_FOG, far * 0.97, flatDist));
    }
    return mix(c, fogCol, fog);
}
