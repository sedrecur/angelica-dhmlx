#version 120
// Distant Horizons LOD water (and other translucents).

uniform mat4 gbufferModelViewInverse;
uniform vec3 cameraPosition;

varying vec4 tint;
varying vec2 lmcoord;
varying vec3 viewPos;
varying vec3 worldPos;
varying vec3 normalView;

void main() {
    gl_Position = ftransform();
    tint       = gl_Color;
    lmcoord    = gl_MultiTexCoord1.xy;
    viewPos    = (gl_ModelViewMatrix * gl_Vertex).xyz;
    worldPos   = (gbufferModelViewInverse * vec4(viewPos, 1.0)).xyz + cameraPosition;
    normalView = normalize(gl_NormalMatrix * gl_Normal);
}
