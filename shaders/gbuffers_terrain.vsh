#version 120
// v2: lit world geometry (terrain, water, entities, hand fall back to this).
// Vanilla-equivalent lighting, but every varying is smoothly interpolated.
// Angelica's built-in fallback showed per-triangle lighting on the SDL/Metal
// backend (diagonal splits, per-block gradients), consistent with a `flat`
// varying + GL-vs-Metal provoking-vertex mismatch. No `flat` here.

varying vec2 texcoord;
varying vec2 lmcoord;
varying vec4 tint;      // vertex color: biome tint * face shade * smooth-light AO
varying vec3 viewPos;

void main() {
    gl_Position = ftransform();
    texcoord = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    lmcoord  = (gl_TextureMatrix[1] * gl_MultiTexCoord1).xy;
    tint     = gl_Color;
    viewPos  = (gl_ModelViewMatrix * gl_Vertex).xyz;
}
