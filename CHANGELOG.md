# Changelog

- **v13.1:** LODs dissolve from camera Y 300; clouds shrink to an atmosphere
  ring (`CLOUD_SPACE_RADIUS`) above Y 300; cloud fades use world-horizontal
  distance.
- **v13:** LOD near cull uses 3D distance (no black hole under you at
  altitude); LODs dither-dissolve above `LOD_SPACE_FADE` so they don't fight
  Galacticraft's planet during rocket ascent.
- **v12.2:** LOD-only shading ramps in from zero at the chunk boundary (no
  contrast seam); DH water skips pixels vanilla already drew (not over the hand).
- **v12.1:** `LOD_GAMMA`: per-channel gamma so averaged LOD colors match
  textured blocks.
- **v12:** DH programs discard inside vanilla render distance (no LOD copies
  over real blocks).
- **v11:** terrain split into `gbuffers_terrain_solid` (no discard, keeps Apple
  GPU hidden-surface removal) and `_cutout` (alpha-tested); both write alpha 1
  so the sky no longer shows through semi-transparent texels.
- **v10:** DH atmosphere: aerial perspective and valley mist; LOD per-block
  noise, distance face-shade flattening, directional sun shading.
- **v9:** Distant Horizons support (`dh_terrain`, `dh_water`), shared DH-range
  fog, DH-aware sky detection.
- **v8:** round border fog to hide the jagged chunk edge.
- **v6-v7:** clouds blended toward skybox clouds (B-spline soft edges, noise
  erosion, horizon dissolve, haze); dusk clouds take the sky color with backlit
  rims; twilight terrain lift.
- **v1-v5:** atmosphere grade; own lit pass with smooth varyings (fixes
  per-triangle shading from Angelica's fallback on SDL/Metal); colored
  lighting; water; sky atmosphere and clouds.
- **v0:** final-pass color grade.
