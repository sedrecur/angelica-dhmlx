#version 120
// v0: color grade only. Proves the pack loads and hot-reloads; the world still uses default gbuffers.
#define WARMTH 0.06     // [0.0 0.03 0.06 0.1 0.15]
#define SATURATION 1.08 // [0.9 1.0 1.08 1.15 1.25]
#define VIGNETTE 0.25   // [0.0 0.15 0.25 0.4]

uniform sampler2D colortex0;
varying vec2 texcoord;

void main() {
    vec3 c = texture2D(colortex0, texcoord).rgb;
    float l = dot(c, vec3(0.2126, 0.7152, 0.0722));
    c = mix(vec3(l), c, SATURATION);
    c *= vec3(1.0 + WARMTH, 1.0, 1.0 - WARMTH);
    vec2 d = texcoord - 0.5;
    c *= 1.0 - VIGNETTE * dot(d, d) * 2.0;
    gl_FragColor = vec4(c, 1.0);
}
