#version 120
// v1: atmosphere grade. Single fullscreen pass, no extra buffers: ~free.
// Grades by time of day, weather, cave/sky exposure, water, and the current
// fog color (which already tracks biome + dimension).

#define WARMTH 0.04        // [0.0 0.02 0.04 0.06 0.1]
#define SATURATION 1.08    // [0.9 1.0 1.08 1.15 1.25]
#define CONTRAST 0.25      // [0.0 0.1 0.25 0.4 0.6]
#define SPLIT_TONE 0.6     // [0.0 0.3 0.6 1.0]
#define GOLDEN_HOUR 0.8    // [0.0 0.4 0.8 1.2]
#define NIGHT_BLUE 0.7     // [0.0 0.35 0.7 1.0]
#define RAIN_GRADE 0.8     // [0.0 0.4 0.8 1.0]
#define CAVE_GRADE 0.7     // [0.0 0.35 0.7 1.0]
#define WATER_GRADE 0.8    // [0.0 0.4 0.8 1.0]
#define FOG_TINT 0.10      // [0.0 0.05 0.1 0.2]
#define VIGNETTE 0.25      // [0.0 0.15 0.25 0.4]
#define SUN_GLOW 0.6       // [0.0 0.3 0.6 0.9 1.2]
#define SUNSET_SKY 0.8     // [0.0 0.4 0.8 1.2]
#define SKY_DEPTH 0.5      // [0.0 0.25 0.5 0.75 1.0]
#define TWILIGHT_LIFT 0.6  // [0.0 0.3 0.6 0.9]

uniform sampler2D colortex0;
uniform sampler2D depthtex0;       // 1.0 where nothing was drawn = sky
#ifdef DISTANT_HORIZONS
uniform sampler2D dhDepthTex0;      // DH LOD depth; 1.0 where no LOD
#endif
uniform mat4 gbufferProjectionInverse;
uniform vec3 sunPosition;          // view space
uniform vec3 upPosition;           // view space
uniform float sunAngle;            // 0 sunrise, .25 noon, .5 sunset, >.5 night
uniform float rainStrength;
uniform int isEyeInWater;          // 0 air, 1 water, 2 lava
uniform ivec2 eyeBrightnessSmooth; // .y = sky light at eye, 0..240
uniform vec3 fogColor;
uniform float nightVision;

varying vec2 texcoord;

float luma(vec3 c) { return dot(c, vec3(0.2126, 0.7152, 0.0722)); }
vec3 saturate3(vec3 c, float s) { return mix(vec3(luma(c)), c, s); }

void main() {
    vec3 c = texture2D(colortex0, texcoord).rgb;

    // --- where are we -----------------------------------------------------
    float sunH   = sin(sunAngle * 6.2831853);              // sun height proxy
    float day    = smoothstep(-0.22, -0.02, sunH);           // night only once the sun is down
    float golden = (1.0 - smoothstep(0.0, 0.35, abs(sunH))) * GOLDEN_HOUR;
    float night  = (1.0 - day) * (1.0 - nightVision) * NIGHT_BLUE;
    float sky    = clamp(float(eyeBrightnessSmooth.y) / 240.0, 0.0, 1.0);
    float cave   = (1.0 - sky) * CAVE_GRADE;
    float rain   = rainStrength * sky * RAIN_GRADE;
    // Time-of-day looks only apply where you can see the sky.
    golden *= sky; night *= sky;

    float underwater = (isEyeInWater == 1) ? WATER_GRADE : 0.0;

    // --- sky (pixels with nothing in front: vanilla sky, stars, sun, moon) --
    // Adds atmosphere on top of vanilla's sky instead of replacing it, so
    // stars/sun/moon and resource-pack sky textures stay intact.
    bool isSky = texture2D(depthtex0, texcoord).r >= 1.0;
#ifdef DISTANT_HORIZONS
    isSky = isSky && texture2D(dhDepthTex0, texcoord).r >= 1.0;
#endif

    // Twilight: sun just above to just below the horizon. Vanilla sky light
    // drops fast here and the night grade starts, so terrain crushes to black
    // while the sky is still bright. Lift terrain shadows (not the sky) and
    // ease contrast for that window.
    float twilight = (1.0 - smoothstep(0.0, 0.25, abs(sunH + 0.06))) * sky * TWILIGHT_LIFT;
    if (!isSky) {
        float lt = luma(c);
        vec3 lifted = pow(max(c, 0.0), vec3(0.72)) * vec3(1.04, 0.97, 1.06); // warm-violet dusk
        c = mix(c, lifted, twilight * (1.0 - smoothstep(0.2, 0.6, lt)));
    }

    if (isSky && isEyeInWater == 0) {
        vec4 v = gbufferProjectionInverse * vec4(texcoord * 2.0 - 1.0, 1.0, 1.0);
        vec3 dir = normalize(v.xyz / v.w);
        vec3 up  = normalize(upPosition);
        vec3 sunDir = normalize(sunPosition);
        float h  = dot(dir, up);                 // -1 below .. 1 zenith
        float sd = dot(dir, sunDir);             // 1 = looking at the sun
        float clear = 1.0 - 0.85 * rainStrength;
        float g0 = 1.0 - smoothstep(0.0, 0.35, abs(sunH)); // sun near horizon
        float sunUp = smoothstep(-0.15, 0.05, sunH);

        // Deeper blue overhead by day.
        c *= mix(vec3(1.0), vec3(0.86, 0.93, 1.08), smoothstep(0.05, 0.7, h) * day * SKY_DEPTH * clear);

        // Sunset band: orange on the sun's side, pink-violet opposite (Belt of Venus).
        float band = exp(-abs(h - 0.02) * 7.0);
        float toward = sd * 0.5 + 0.5;
        vec3 sunsetCol = mix(vec3(0.55, 0.40, 0.70), vec3(1.00, 0.48, 0.20), toward * toward);
        c += band * sunsetCol * g0 * SUNSET_SKY * 0.35 * clear;

        // Sun glow: wide soft halo + tight core, orange near the horizon.
        float s = max(sd, 0.0);
        vec3 glowCol = mix(vec3(1.0, 0.92, 0.80), vec3(1.0, 0.55, 0.25), g0);
        c += glowCol * (pow(s, 6.0) * 0.20 + pow(s, 48.0) * 0.45) * SUN_GLOW * sunUp * clear;
    }

    // --- tone: gentle S-curve (relaxed underwater, where it crushes everything)
    vec3 s = c * c * (3.0 - 2.0 * c);
    c = mix(c, s, (CONTRAST + cave * 0.15) * (1.0 - underwater) * (1.0 - 0.6 * twilight));
    // Underwater: lift shadows instead.
    c = mix(c, pow(c, vec3(0.8)), underwater);

    // --- split tone: cool shadows, warm highlights -----------------------
    float l = luma(c);
    vec3 shadowTint    = mix(vec3(0.96, 0.99, 1.05), vec3(0.92, 1.00, 1.02), cave); // caves go teal
    vec3 highlightTint = vec3(1.04, 1.00, 0.95);
    vec3 tone = mix(shadowTint, highlightTint, smoothstep(0.15, 0.75, l));
    c *= mix(vec3(1.0), tone, SPLIT_TONE);

    // --- time of day / weather ---------------------------------------------
    c *= mix(vec3(1.0), vec3(1.12, 1.00, 0.84), golden);           // golden hour
    c  = saturate3(c, 1.0 + golden * 0.15);
    c  = mix(c, saturate3(c, 0.7) * vec3(0.86, 0.94, 1.12), night); // moonlight
    c  = mix(c, saturate3(c, 0.75) * vec3(0.95, 0.98, 1.03), rain); // overcast

    // --- atmosphere from fog color (biome / dimension) --------------------
    vec3 fogHue = fogColor / max(luma(fogColor), 0.05);
    c *= mix(vec3(1.0), clamp(fogHue, 0.6, 1.5), FOG_TINT);

    // --- in-fluid ---------------------------------------------------------
    // Teal-clear rather than navy: keep red from collapsing, lift green.
    c = mix(c, saturate3(c, 0.9) * vec3(0.88, 1.04, 1.04), underwater);

    // --- base grade (v0 knobs) --------------------------------------------
    c = saturate3(c, SATURATION);
    c *= vec3(1.0 + WARMTH, 1.0, 1.0 - WARMTH);

    vec2 d = texcoord - 0.5;
    c *= 1.0 - VIGNETTE * dot(d, d) * 2.0;

    // Tiny dither: kills banding in sky/fog gradients the grade can expose.
    float n = fract(sin(dot(gl_FragCoord.xy, vec2(12.9898, 78.233))) * 43758.5453);
    c += (n - 0.5) / 255.0;

    gl_FragColor = vec4(clamp(c, 0.0, 1.0), 1.0);
}
