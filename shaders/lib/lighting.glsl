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
uniform float far;         // render distance in blocks
uniform mat4 gbufferModelViewInverse;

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
#define DH_FOG_START 0.35      // [0.2 0.35 0.5 0.65]  fraction of DH distance where haze begins
#endif

vec3 applyFog(vec3 c, vec3 viewPos, vec3 fogCol) {
#ifdef DISTANT_HORIZONS
    // With DH, real chunks and LODs share one fog over DH's whole range, so
    // there's no fogged ring where vanilla's render distance ends.
    if (isEyeInWater == 0) {
        float d = length(viewPos);
        float dhEnd = float(dhRenderDistance);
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
