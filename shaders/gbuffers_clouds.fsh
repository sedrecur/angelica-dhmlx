#version 120
// Clouds: lit tops / shadowed undersides, sunset warmth on the sun side,
// gray in rain, soft fade at the far edge instead of a hard cut.

#define CLOUD_OPACITY 0.8  // [0.4 0.6 0.7 0.8 0.9 1.0]
#define CLOUD_SHADE 0.6    // [0.0 0.3 0.6 0.9]
#define CLOUD_SUNSET 0.8   // [0.0 0.4 0.8 1.2]

uniform sampler2D texture;
uniform vec3 fogColor;
uniform vec3 sunPosition;
uniform vec3 upPosition;
uniform float rainStrength;
uniform float far;

varying vec2 texcoord;
varying vec4 tint;
varying vec3 viewPos;
varying vec3 normalView;

#include "/lib/lighting.glsl"

void main() {
    vec4 albedo = texture2D(texture, texcoord) * tint;
    if (albedo.a < 0.01) discard;

    vec3 up = normalize(upPosition);
    vec3 sunDir = normalize(sunPosition);
    float sunH = sin(sunAngle * 6.2831853);
    float g0 = 1.0 - smoothstep(0.0, 0.35, abs(sunH));
    float night = nightFactor();

    // Face shading: top lit, sides mid, underside shadowed and slightly cool.
    float facing = dot(normalView, up);
    float shade = mix(0.62, 1.0, facing * 0.5 + 0.5);
    vec3 c = albedo.rgb * mix(vec3(1.0), shade * mix(vec3(1.0), vec3(0.92, 0.96, 1.06), step(facing, -0.5)), CLOUD_SHADE);

    // Sunset: warm the side of the sky facing the sun.
    vec3 dir = normalize(viewPos);
    float toward = max(dot(dir, sunDir), 0.0);
    c *= mix(vec3(1.0), vec3(1.15, 0.93, 0.80), g0 * pow(toward, 1.5) * CLOUD_SUNSET * (1.0 - night)); // vanilla already warms clouds; only add near the sun

    // Rain: heavier, grayer.
    c = mix(c, vec3(luma(c)) * 0.8, rainStrength * 0.6);

    float alpha = albedo.a / max(tint.a, 1e-3) * CLOUD_OPACITY * mix(1.0, 1.15, rainStrength);
    // Soft fade where clouds reach the edge of the loaded area.
    float dist = length(viewPos.xz);
    alpha *= 1.0 - smoothstep(far * 2.2, far * 3.2, dist);

    c = mix(c, fogColor, clamp(length(viewPos) / (far * 3.5), 0.0, 1.0) * 0.5);

/* DRAWBUFFERS:0 */
    gl_FragData[0] = vec4(c, clamp(alpha, 0.0, 1.0));
}
