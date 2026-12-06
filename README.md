# angelica-dhmlx

A forward-only Iris/OptiFine-format shader pack (GLSL 1.20) for Angelica on
Minecraft 1.7.10 / GT New Horizons, with optional Distant Horizons support.
No shadow maps, no deferred or composite passes: only the gbuffer programs and
one `final` pass.

> **Tested on:** only an M1 MacBook Pro (macOS) with Prism Launcher, GTNH 2.9.2,
> Angelica 2.2.x, on both the SDL GPU (Metal) and OpenGL backends. Nothing in it
> is Mac-specific, but other platforms, GPUs and launchers are untested.

## Screenshots

HUD cropped out; captured on Angelica's SDL GPU (Metal) backend at 120 FPS.
The `dh-` shots use Distant Horizons (medium LOD quality).

![River valley with mist, Distant Horizons](docs/screenshots/dh-river-valley-mist.jpg)
*River valley: valley mist and aerial perspective over DH terrain.*

![Sunset with skybox clouds](docs/screenshots/sunset-clouds-skybox.jpg)
*Sunset: sun glow and sunset band with GTNH's Realistic Sky skybox and blended vanilla clouds.*

![Sunset silhouettes over Distant Horizons terrain](docs/screenshots/dh-sunset-silhouettes.jpg)
*Sunset over DH terrain: directional sun shading and haze on distant ridges.*

![Desert and canyon vista](docs/screenshots/dh-desert-canyon-vista.jpg)
*Real chunks blending into DH terrain, with mist in the jungle valley.*

![River water](docs/screenshots/river-water.jpg)
*Water: fresnel, sky reflection, ripples.*

![Dusk sky](docs/screenshots/dusk-pink-sky.jpg)
*Dusk: counter-glow opposite the sunset, sky-colored clouds.*

![Moonrise over night mist](docs/screenshots/moonrise-night-mist.jpg)
*Moonrise: moonlit valley mist.*

![Earth from a Galacticraft rocket](docs/screenshots/orbit-earth-clouds.jpg)
*Galacticraft ascent: LODs dissolve into the planet view, with clouds as an atmosphere ring.*

## Gbuffer programs

- **`terrain_solid` / `terrain_cutout`:** texture × vertex color (vanilla face
  shade and AO via `oldLighting=true`) × colored lightmap, plus fog.
  - Only the cutout program discards (alpha < 0.1). That keeps hidden-surface
    removal working on Apple GPUs.
  - Both write alpha 1, so cutout blocks are alpha-tested, never blended.
  - `gbuffers_terrain` is the cutout-safe fallback.
- **`textured_lit`:** entities and hand. The same lighting, plus `entityColor`
  for the hurt flash.
- **Colored lighting** (`lib/lighting.glsl`):
  - The vanilla lightmap is sampled twice, along each edge, to get block-only
    and sky-only light.
  - Block light uses its brightness with a warm tint. Sky light keeps vanilla's
    color and is cooled at night.
  - The two are combined per channel with `max()`.
- **`water`:** Schlick fresnel, a sky reflection (`skyColor`→`fogColor` by
  reflection angle, scaled by sky light), and analytic sum-of-sines slope normals
  on upward faces. There's a sun/moon specular glint, a texture/biome-tint blend,
  and a fresnel-driven alpha. Seen from below, it's a plain translucent surface.
- **`clouds`** (built for Fast clouds):
  - Coverage is a 16-tap cubic B-spline of `clouds.png` alpha, eroded by rotated
    value noise and soft-thresholded.
  - Shading: thickness shade and internal noise; at golden hour, a blend toward
    sky color plus backlit rims.
  - It cancels the final grade's warmth during the day.
  - Fades with elevation and world-horizontal distance. The radius shrinks above
    Y 300, which gives an atmosphere ring over Galacticraft's planet.

## `final` pass

- **Sky:** pixels with `depthtex0 == 1`, and also `dhDepthTex0 == 1` when DH is
  present. It adds a zenith tint, a sunset band with a counter-glow, and a sun
  halo (from `sunPosition` and `gbufferProjectionInverse`).
- **Grade:**
  - An S-curve, with a shadow lift underwater and at twilight, where twilight
    lifts terrain shadows only.
  - Split toning.
  - Time-of-day, rain, cave and underwater tints, from `sunAngle`,
    `rainStrength`, `eyeBrightnessSmooth` and `isEyeInWater`.
  - A `fogColor` hue tint.
  - Saturation, warmth, vignette, and a 1/255 dither.

## Fog

- **Vanilla:** `gl_Fog` linear fog. Underwater, the range is scaled up. A
  cylindrical border fog over the outer ~15% of render distance hides the square
  chunk edge.
- **With DH (`#ifdef DISTANT_HORIZONS`):** one fog over the whole
  `dhRenderDistance` range, applied to real chunks and LODs alike:
  - **Aerial perspective:** exponential desaturation, lift and blue-shift with
    distance.
  - **Valley mist:** density falling off above `MIST_HEIGHT`, ramping in with
    distance.
  - **An edge fade** at the end of DH range.

## DH programs (`dh_terrain` / `dh_water`)

Without these programs Angelica hides DH terrain entirely. Without DH, they and
all other DH code are simply unused; the pack is the same either way.

- **Culls:**
  - Discard within 0.9 × `far` in 3D distance, so real chunks own the near field.
  - Dither-dissolve by camera Y from 300 to 450, for Galacticraft's planet view.
  - `dh_water` also discards where vanilla depth already exists, so it never
    draws over the hand.
- **Shading:**
  - `pow(color, LOD_GAMMA)` to correct averaged colors toward the textured look.
  - A floor on near-black colors, and per-block hash brightness noise.
  - Vanilla face shade, flattening with distance.
  - Wrap-Lambert sun/moon shading with warm/cool tints and a golden-hour variant.
  - All LOD-only shaping ramps from 0 at the chunk boundary, so the seam matches.
  - Emissive pass-through for DH material IDs 6 (lava) and 15 (illuminated).
- **Water:** the same fresnel and sky-reflection model, without ripples.

## Constraints and choices

- GLSL 1.20 so it runs on Angelica's OpenGL and SDL GPU (Metal) backends.
- No `flat` varyings. Angelica's built-in fallback programs shaded per triangle
  on Metal, so the pack overrides them.
- No `gbuffers_skytextured`: on SDL/Metal, a pack-supplied one breaks the blend
  modes of the sun, moon and skybox layers.
- About 50 `#define` sliders across six option screens (Tone, Atmosphere,
  Lighting, Water, Sky, Distant).

## Install

- **Release zip:** put `angelica-dhmlx-<version>.zip` in `.minecraft/shaderpacks/`.
- **From source:** Angelica won't list a pack that is itself a symlink. Make a
  real folder and link only `shaders/`:
  ```sh
  mkdir -p <instance>/.minecraft/shaderpacks/angelica-dhmlx
  ln -s /path/to/angelica-dhmlx/shaders <instance>/.minecraft/shaderpacks/angelica-dhmlx/shaders
  ```
- **Build a zip:** `./package.sh [version]` writes it to `dist/`.

**Recommended client settings** (including the two hidden switches that turn on
GTNH's Realistic Sky skybox): [client/README.md](client/README.md), or run
`client/apply-recommended.sh /path/to/.minecraft [--metal]`.

## License

[MIT](LICENSE)
