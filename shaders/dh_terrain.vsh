#version 120
// Distant Horizons LOD terrain. No textures: gl_Color is the flat block color,
// gl_MultiTexCoord1 is (block, sky) light at lightmap texel centers,
// gl_Normal is one of the six axis normals (world space), dhMaterialId the
// DH material (12 = water, 6 = lava, 15 = illuminated, ...).

varying vec4 tint;
varying vec2 lmcoord;
varying vec3 viewPos;
varying vec3 normalWorld;
varying float matId;

void main() {
    gl_Position = ftransform();
    tint        = gl_Color;
    lmcoord     = gl_MultiTexCoord1.xy;
    viewPos     = (gl_ModelViewMatrix * gl_Vertex).xyz;
    normalWorld = gl_Normal;
    matId       = float(dhMaterialId);
}
