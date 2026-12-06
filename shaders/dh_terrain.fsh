#version 120
// Distant Horizons LOD terrain, lit to match gbuffers_textured_lit, plus a few
// tricks so untextured LODs don't read as flat and robotic:
//  - per-block brightness noise (a stand-in for texture), fading out once
//    blocks shrink toward a pixel and would just sparkle
//  - face shading that eases off with distance: stair-stepped slopes otherwise
//    alias into a high-contrast checkerboard far away
//  - near-black LOD colors (some modded blocks average to black) lifted a bit
// Atmosphere (aerial perspective, valley mist, edge fade) is in lib applyFog.

#define LOD_NOISE 0.10       // [0.0 0.05 0.1 0.15 0.2]  per-block brightness variation
#define LOD_FACE_FADE 0.6    // [0.0 0.3 0.6 0.9]  how much face shading flattens with distance

#define LOD_SUNLIGHT 0.6     // [0.0 0.3 0.6 0.9]  directional sun shading on LODs (vs flat face shade)
#define LOD_GAMMA 1.05       // [1.0 1.05 1.1 1.15 1.2 1.3]  match LOD average colors to textured blocks (1 = raw DH colors)

uniform vec3 fogColor;
uniform vec3 sunPosition;
uniform vec3 moonPosition;

varying vec4 tint;
varying vec2 lmcoord;
varying vec3 viewPos;
varying vec3 normalWorld;
varying float matId;

#include "/lib/lighting.glsl"

float hash13(vec3 p) {
    p = fract(p * 0.1031);
    p += dot(p, p.zyx + 31.32);
    return fract((p.x + p.y) * p.z);
}

void main() {
    // Real chunks own the near field. Without this, DH draws LOD copies of
    // nearby blocks over the real ones (a sliding green box around a cactus,
    // LOD water drawn through the hand). Packs must do this cull themselves.
    if (length((gbufferModelViewInverse * vec4(viewPos, 0.0)).xz) < far * DH_NEAR_CULL) discard;

    float d = length(viewPos);
    vec3 worldPos = (gbufferModelViewInverse * vec4(viewPos, 1.0)).xyz + cameraPosition;

    // Vanilla per-face shade (top 1.0, bottom 0.5, N/S 0.8, E/W 0.6), flattened
    // toward ~0.8 with distance so stepped slopes don't checkerboard.
    vec3 an = abs(normalWorld);
    float face = normalWorld.y > 0.5 ? 1.0 : (normalWorld.y < -0.5 ? 0.5 : (an.z > 0.5 ? 0.8 : 0.6));
    // LOD-only shaping ramps in from zero at the real-chunk boundary, so LODs
    // match real chunks at the seam and only diverge further out.
    float far01 = smoothstep(far, far * 3.0, d);
    face = mix(face, mix(0.82, 1.0, step(0.5, normalWorld.y)), far01 * LOD_FACE_FADE);

    // Directional sun shading (soft "wrap" Lambert): slopes facing the sun
    // brighter and warmer, slopes facing away cooler. Gives distant mountains
    // form and time of day; blended over the flat face shade above.
    float night = nightFactor();
    vec3 L = normalize(mat3(gbufferModelViewInverse) * mix(sunPosition, moonPosition, step(0.5, night)));
    float wrap = clamp(dot(normalWorld, L) * 0.5 + 0.5, 0.0, 1.0);
    float sunH = sin(sunAngle * 6.2831853);
    float golden = 1.0 - smoothstep(0.0, 0.35, abs(sunH));
    vec3 litTint  = mix(mix(vec3(1.06, 1.02, 0.95), vec3(1.18, 0.98, 0.80), golden), vec3(0.90, 0.95, 1.08), night);
    vec3 shadeTint = mix(vec3(0.80, 0.85, 0.95), vec3(0.72, 0.74, 0.90), golden);
    vec3 sunShade = mix(shadeTint * 0.72, litTint * 1.08, wrap);
    float sunAmt = LOD_SUNLIGHT * (1.0 - rainStrength * 0.7) * mix(1.0, 0.5, night) * far01;

    vec3 c = tint.rgb;
    // DH colors are a block's *average* texture color, which reads lighter and
    // flatter than the textured block (sRGB averaging + texture micro-shadow /
    // detail perceived as a darker, richer surface). One per-channel gamma
    // closes that gap generically: darkens mids and adds saturation together.
    c = pow(c, vec3(LOD_GAMMA));
    c = max(c, vec3(0.06));  // lift pure-black averages

    // Per-block brightness noise (block = cell containing the face, nudged inward).
    vec3 cell = floor(worldPos - normalWorld * 0.01);
    float n = hash13(cell) - 0.5;
    c *= 1.0 + n * 2.0 * LOD_NOISE * (1.0 - smoothstep(96.0, 512.0, d));

    c *= mix(vec3(face), sunShade, sunAmt);

    // Emissive materials (lava 6, illuminated 15) glow regardless of light.
    float emissive = (abs(matId - 6.0) < 0.5 || abs(matId - 15.0) < 0.5) ? 1.0 : 0.0;
    c *= mix(coloredLight(lmcoord), vec3(1.0), emissive);

    c = applyFog(c, viewPos, fogColor);

/* DRAWBUFFERS:0 */
    gl_FragData[0] = vec4(c, 1.0);
}
