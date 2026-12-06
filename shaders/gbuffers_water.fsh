#version 120
// Water: fresnel, sky reflection, procedural wave normals, sun/moon glint.
// All per-fragment math on the water surface itself; no extra passes, no SSR.
// Non-water translucents (glass, ice) are lit like everything else.

#define WATER_TEXTURE 0.5   // [0.0 0.25 0.5 0.75 1.0]  1 = full resource-pack texture
#define WATER_CLARITY 0.55  // [0.3 0.45 0.55 0.7 0.85]  alpha looking straight down
#define WATER_REFLECT 0.8   // [0.0 0.4 0.6 0.8 1.0]
#define WAVE_STRENGTH 0.5   // [0.0 0.25 0.5 0.75 1.0]
#define WAVE_SPEED 1.0      // [0.5 0.75 1.0 1.5]
#define SUN_GLINT 1.0       // [0.0 0.5 1.0 1.5]

uniform sampler2D texture;
uniform vec3 fogColor;
uniform vec3 skyColor;
uniform vec3 sunPosition;
uniform vec3 moonPosition;
uniform mat4 gbufferModelView;
uniform float frameTimeCounter;
uniform float rainStrength;

varying vec2 texcoord;
varying vec2 lmcoord;
varying vec4 tint;
varying vec3 viewPos;
varying vec3 worldPos;
varying vec3 normalView;
varying float isWater;

#include "/lib/lighting.glsl"

// Height field = a few directional sines. Returns d(height)/d(x,z).
vec2 waveSlope(vec2 p, float t) {
    vec2 s = vec2(0.0);
    // dir, frequency, amplitude, speed
    vec2 d; float k, a, w, ph;
    d = normalize(vec2( 1.0,  0.3)); k = 1.1; a = 0.050; w = 1.0;
    ph = dot(d, p) * k + t * w; s += d * k * a * cos(ph);
    d = normalize(vec2(-0.4,  1.0)); k = 1.9; a = 0.030; w = 1.3;
    ph = dot(d, p) * k + t * w; s += d * k * a * cos(ph);
    d = normalize(vec2( 0.8, -0.9)); k = 3.7; a = 0.012; w = 2.1;
    ph = dot(d, p) * k + t * w; s += d * k * a * cos(ph);
    d = normalize(vec2(-1.0, -0.2)); k = 6.3; a = 0.006; w = 2.9;
    ph = dot(d, p) * k + t * w; s += d * k * a * cos(ph);
    return s;
}

void main() {
    vec4 albedo = texture2D(texture, texcoord) * tint;
    vec3 light = coloredLight(lmcoord);

    if (isWater < 0.5) {
        if (albedo.a < 0.02) discard;
        vec3 c = applyFog(albedo.rgb * light, viewPos, fogColor);
/* DRAWBUFFERS:0 */
        gl_FragData[0] = vec4(c, albedo.a);
        return;
    }

    // Base color: blend the pack texture toward the biome water tint.
    vec3 flatCol = tint.rgb * 0.55;
    vec3 base = mix(flatCol, albedo.rgb, WATER_TEXTURE) * light;

    // Normal: perturb only upward-facing surfaces (the visible water top).
    vec3 n = normalView;
    vec3 upView = mat3(gbufferModelView) * vec3(0.0, 1.0, 0.0);
    float top = smoothstep(0.7, 0.95, dot(n, upView));
    vec2 slope = waveSlope(worldPos.xz, frameTimeCounter * WAVE_SPEED) * WAVE_STRENGTH * (1.0 + rainStrength);
    vec3 nWorld = normalize(vec3(-slope.x, 1.0, -slope.y));
    n = normalize(mix(n, mat3(gbufferModelView) * nWorld, top));

    vec3 V = normalize(-viewPos);

    // Seen from below (or underwater): no sky reflection, just a clear window
    // up to the surface. Without this the back face reads as full fresnel = opaque.
    if (isEyeInWater == 1 || dot(normalView, V) < 0.0) {
        vec3 cu = applyFog(base, viewPos, fogColor);
/* DRAWBUFFERS:0 */
        gl_FragData[0] = vec4(cu, WATER_CLARITY * 0.6);
        return;
    }

    float NdotV = clamp(dot(n, V), 0.0, 1.0);
    float fresnel = 0.02 + 0.98 * pow(1.0 - NdotV, 5.0);

    // Sky reflection: vanilla sky color toward fog color at the horizon;
    // scaled by sky light so covered/cave water doesn't reflect a sky.
    float skyVis = smoothstep(0.3, 0.95, lmcoord.y);
    vec3 R = reflect(-V, n);
    float up = clamp(dot(R, upView), 0.0, 1.0);
    vec3 sky = mix(fogColor, skyColor, sqrt(up));
    sky *= mix(1.0, 0.25, nightFactor()) * (1.0 - 0.4 * rainStrength);
    vec3 refl = mix(base, sky, skyVis);

    vec3 c = mix(base, refl, fresnel * WATER_REFLECT);

    // Glint off the waves: sun by day, dimmer moon by night.
    float night = nightFactor();
    vec3 L = normalize(mix(sunPosition, moonPosition, step(0.5, night)));
    float spec = pow(max(dot(R, L), 0.0), 220.0) * mix(3.0, 0.6, night);
    c += spec * SUN_GLINT * skyVis * (1.0 - rainStrength) * mix(vec3(1.0, 0.95, 0.85), vec3(0.7, 0.8, 1.0), night);

    float alpha = mix(WATER_CLARITY, 1.0, fresnel);
    c = applyFog(c, viewPos, fogColor);

/* DRAWBUFFERS:0 */
    gl_FragData[0] = vec4(c, alpha);
}
