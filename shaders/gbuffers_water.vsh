#version 120
// Translucent geometry: water, stained glass, ice.

attribute vec4 mc_Entity;

uniform mat4 gbufferModelViewInverse;
uniform vec3 cameraPosition;

varying vec2 texcoord;
varying vec2 lmcoord;
varying vec4 tint;
varying vec3 viewPos;
varying vec3 worldPos;
varying vec3 normalView;
varying float isWater;

void main() {
    gl_Position = ftransform();
    texcoord   = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    lmcoord    = (gl_TextureMatrix[1] * gl_MultiTexCoord1).xy;
    tint       = gl_Color;
    viewPos    = (gl_ModelViewMatrix * gl_Vertex).xyz;
    worldPos   = (gbufferModelViewInverse * vec4(viewPos, 1.0)).xyz + cameraPosition;
    normalView = normalize(gl_NormalMatrix * gl_Normal);

    float id = mc_Entity.x;
    isWater = (abs(id - 10001.0) < 0.5 || abs(id - 8.0) < 0.5 || abs(id - 9.0) < 0.5) ? 1.0 : 0.0;
}
