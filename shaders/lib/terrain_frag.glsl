// Shared fragment body for gbuffers_terrain{,_solid,_cutout}.
// Writes alpha 1: vanilla terrain is alpha-*tested*, never blended (passing a
// texture's partial alpha through let the sky show through e.g. cactus spines).
// Only the cutout pass may discard: a discard anywhere in a program disables
// Apple GPUs' hidden-surface removal for it, so solid terrain behind it got
// shaded anyway (big FPS loss with a cutout block like a cactus up close).

uniform sampler2D texture;   // block atlas
uniform vec3 fogColor;

varying vec2 texcoord;
varying vec2 lmcoord;
varying vec4 tint;
varying vec3 viewPos;

#include "/lib/lighting.glsl"

void main() {
    vec4 albedo = texture2D(texture, texcoord) * tint;
#ifdef TERRAIN_CUTOUT
    if (albedo.a < 0.1) discard;  // leaves, grass, flowers, cactus
#endif

    vec3 c = albedo.rgb * coloredLight(lmcoord);
    c = applyFog(c, viewPos, fogColor);

/* DRAWBUFFERS:0 */
    gl_FragData[0] = vec4(c, 1.0);
}
