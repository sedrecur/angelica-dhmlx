#version 120
// Distant Horizons LOD water: same fresnel + sky reflection model as
// gbuffers_water, minus waves/glint (sub-pixel at LOD distances anyway).

#define WATER_CLARITY 0.55  // [0.3 0.45 0.55 0.7 0.85]
#define WATER_REFLECT 0.8   // [0.0 0.4 0.6 0.8 1.0]

uniform vec3 fogColor;
uniform vec3 skyColor;
uniform mat4 gbufferModelView;
uniform sampler2D depthtex0;   // vanilla depth (incl. hand)
uniform float viewWidth;
uniform float viewHeight;

varying vec4 tint;
varying vec2 lmcoord;
varying vec3 viewPos;
varying vec3 worldPos;
varying vec3 normalView;

#include "/lib/lighting.glsl"

void main() {
    // Real chunks own the near field. Without this, DH draws LOD copies of
    // nearby blocks over the real ones (a sliding green box around a cactus,
    // LOD water drawn through the hand). Packs must do this cull themselves.
    if (length((gbufferModelViewInverse * vec4(viewPos, 0.0)).xz) < far * DH_NEAR_CULL) discard;
    // DH draws its translucent pass after vanilla geometry and the hand, depth-
    // tested only against DH terrain. Skip pixels vanilla already covered
    // (otherwise distant LOD water paints over the hand and near terrain).
    if (texture2D(depthtex0, gl_FragCoord.xy / vec2(viewWidth, viewHeight)).r < 1.0) discard;

    vec3 base = tint.rgb * 0.55 * coloredLight(lmcoord);

    vec3 V = normalize(-viewPos);
    vec3 n = normalView;
    float NdotV = clamp(dot(n, V), 0.0, 1.0);
    float fresnel = 0.02 + 0.98 * pow(1.0 - NdotV, 5.0);

    vec3 upView = mat3(gbufferModelView) * vec3(0.0, 1.0, 0.0);
    vec3 R = reflect(-V, n);
    vec3 sky = mix(fogColor, skyColor, sqrt(clamp(dot(R, upView), 0.0, 1.0)));
    sky *= mix(1.0, 0.25, nightFactor()) * (1.0 - 0.4 * rainStrength);
    float skyVis = smoothstep(0.3, 0.95, lmcoord.y);

    vec3 c = mix(base, mix(base, sky, skyVis), fresnel * WATER_REFLECT);
    c = applyFog(c, viewPos, fogColor);

/* DRAWBUFFERS:0 */
    gl_FragData[0] = vec4(c, mix(WATER_CLARITY, 1.0, fresnel));
}
