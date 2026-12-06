#version 120
// Distant Horizons LOD terrain, lit to match gbuffers_textured_lit:
// vanilla-style face shading (oldLighting) + colored light + DH-range fog.

uniform vec3 fogColor;

varying vec4 tint;
varying vec2 lmcoord;
varying vec3 viewPos;
varying vec3 normalWorld;
varying float matId;

#include "/lib/lighting.glsl"

void main() {
    // Vanilla per-face shade (top 1.0, bottom 0.5, N/S 0.8, E/W 0.6), since
    // LODs don't get oldLighting's baked vertex shading.
    vec3 n = abs(normalWorld);
    float face = normalWorld.y > 0.5 ? 1.0 : (normalWorld.y < -0.5 ? 0.5 : (n.z > 0.5 ? 0.8 : 0.6));

    vec3 c = tint.rgb * face;
    // Emissive materials (lava 6, illuminated 15) glow regardless of light.
    float emissive = (abs(matId - 6.0) < 0.5 || abs(matId - 15.0) < 0.5) ? 1.0 : 0.0;
    c *= mix(coloredLight(lmcoord), vec3(1.0), emissive);

    c = applyFog(c, viewPos, fogColor);

/* DRAWBUFFERS:0 */
    gl_FragData[0] = vec4(c, 1.0);
}
