#version 120
// Lit world geometry: terrain, entities, hand (and translucents if gbuffers_water is absent).
// Colored lighting lives in lib/lighting.glsl.

uniform sampler2D texture;   // block/entity atlas
uniform vec3 fogColor;
uniform vec4 entityColor;    // hurt/creeper flash; zero for terrain

varying vec2 texcoord;
varying vec2 lmcoord;
varying vec4 tint;
varying vec3 viewPos;

#include "/lib/lighting.glsl"

void main() {
    vec4 albedo = texture2D(texture, texcoord) * tint;
    if (albedo.a < 0.1) discard;  // cutout: leaves, grass, flowers
    albedo.rgb = mix(albedo.rgb, entityColor.rgb, entityColor.a);

    vec3 c = albedo.rgb * coloredLight(lmcoord);
    c = applyFog(c, viewPos, fogColor);

/* DRAWBUFFERS:0 */
    gl_FragData[0] = vec4(c, albedo.a);
}
