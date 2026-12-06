#version 120
varying vec2 texcoord;
varying vec4 tint;
varying vec3 viewPos;
varying vec3 normalView;

void main() {
    gl_Position = ftransform();
    texcoord   = (gl_TextureMatrix[0] * gl_MultiTexCoord0).xy;
    tint       = gl_Color;   // vanilla cloud color: already tracks time of day / rain
    viewPos    = (gl_ModelViewMatrix * gl_Vertex).xyz;
    normalView = normalize(gl_NormalMatrix * gl_Normal);
}
