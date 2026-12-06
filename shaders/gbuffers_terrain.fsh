#version 120
// Fallback for any terrain pass without its own program: cutout-safe.
#define TERRAIN_CUTOUT
#include "/lib/terrain_frag.glsl"
