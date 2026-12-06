# angelica-dhmlx

A lightweight shader pack for **Angelica** (Minecraft 1.7.10, built for
**GT New Horizons**) that adds atmosphere instead of expensive real-time
lighting, with optional **Distant Horizons** support. It's designed to hold a
high, steady frame rate; it was developed on an M1 MacBook Pro running Angelica's
SDL GPU (Metal) backend at a locked 120 FPS.

No shadow maps, no extra full-screen passes beyond one final grade. Everything
is per-pixel math on geometry the game already draws.

## Features

- **Atmosphere grade:** time-of-day color (golden hour, moonlight), weather,
  caves, underwater, and a light tint from the current fog color (so biomes and
  dimensions get their own cast). Twilight lift keeps terrain readable at dusk.
- **Colored lighting:** block light (torches, lava, dynamic lights) is warm,
  sky light keeps its time-of-day color and cools at night, combined per channel.
- **Water:** fresnel, sky reflection, procedural ripples, sun/moon glint, and a
  clear view of the surface from below.
- **Sky:** sun glow, sunset band with a pink-violet counter-glow, deeper zenith.
- **Clouds:** soft, noise-eroded edges (best with *Clouds: Fast*), thickness
  shading, sunset tint and backlit rims, horizon dissolve, and an atmosphere
  ring when you look down on them from a rocket.
- **Distant Horizons (optional):** LOD terrain and water lit like real chunks,
  aerial perspective, valley mist, directional sun shading on distant slopes, a
  seamless chunk/LOD boundary, and LODs that dissolve into Galacticraft's planet
  view during rocket ascent. All DH code switches on automatically when DH is
  present; without DH the pack behaves exactly the same otherwise.
- **Correct vanilla behavior:** per-face block shading, alpha-tested (not
  blended) cutout blocks, and a solid/cutout terrain split that keeps Apple GPUs'
  hidden-surface removal working.

Nearly every effect has a slider under *Shader Options* (Tone, Atmosphere,
Lighting, Water, Sky, Distant pages).

## Requirements

> **Tested on:** only an M1 MacBook Pro (macOS, Apple Silicon) with **Prism
> Launcher**, GTNH 2.9.2, Angelica 2.2.x on both its SDL GPU (Metal) and OpenGL
> backends. It uses plain GLSL 1.20 and nothing Mac-specific, so it should run
> elsewhere, but Windows/Linux, other GPUs and other launchers are untested.
> Reports welcome.

- Minecraft 1.7.10 with **Angelica** (tested with Angelica 2.2.x in GTNH 2.9.2).
- Optional: the **Distant Horizons** 1.7.10 backport. Without the pack's
  `dh_*` programs Angelica hides DH terrain entirely; this pack provides them.

**Recommended setup:** see [client/README.md](client/README.md) for the client
settings the pack was tuned with (including the two hidden switches that turn on
GTNH's Realistic Sky skybox), or run `client/apply-recommended.sh` to set them.

Optional extras it was tuned with (none are required):

- *Clouds: Fast* and a long *Minimum Cloud Distance* (match `CLOUD_RANGE`, in
  blocks, to about 32 x that setting).
- Angelica *Dynamic Lights: Forced With Shaders* (on), so held torches and
  burning mobs light their surroundings.
- A custom-sky resource pack (MCPatcher `better_skies`); the cloud blending is
  designed to sit alongside painted skybox clouds.

## Install

**From a release zip:** drop `angelica-dhmlx-<version>.zip` into your instance's
`.minecraft/shaderpacks/`, then pick it under *Video Settings > Shaders*.

**From source (for editing):** Angelica won't list a shader pack that is itself
a symlink (its pack discovery walks the folder without following a symlink at
the starting path). Make a real folder and link only its `shaders` subfolder:

```sh
mkdir -p <instance>/.minecraft/shaderpacks/angelica-dhmlx
ln -s /path/to/angelica-dhmlx/shaders <instance>/.minecraft/shaderpacks/angelica-dhmlx/shaders
```

Bind *Reload Shaders* in Controls (GTNH leaves it unbound) to see edits live.

**Build a zip:** `./package.sh` writes `dist/angelica-dhmlx-<version>.zip`.

## Notes and limitations

- **By design, no shadow maps** and no per-light colored propagation: every
  block light gets the same warm color.
- **Don't add `gbuffers_skytextured`.** On Angelica's SDL/Metal path a
  pack-supplied program for sun/moon/skybox layers loses their per-layer blend
  modes (additive layers draw as alpha-over), breaking custom skies.
- Changing shader settings mid-session can degrade Angelica's performance until
  a restart; judge FPS after restarting.

## License

[MIT](LICENSE)
