# Recommended client setup (GTNH 2.9)

> Tested only on macOS (Apple Silicon) with Prism Launcher. The script uses bash
> and perl (present on macOS and Linux); on Windows, set the settings by hand.

The settings angelica-dhmlx was tuned with. None are required, but several are
hard to find, so here they are in one place, with what each does and where it
lives. `apply-recommended.sh` sets all of them for you.

## Quick way

Close the game, launch the instance at least once beforehand (so the config files
exist), then:

```sh
./client/apply-recommended.sh /path/to/instance/.minecraft          # everything below
./client/apply-recommended.sh /path/to/instance/.minecraft --metal  # + Metal backend (macOS)
```

It only changes the individual keys listed here and backs up every file it
touches to `.minecraft/angelica-dhmlx-backup-<timestamp>/`. Running it twice
is harmless.

## What it sets

### 1. Custom sky (the tricky one)

GTNH ships the **Realistic Sky GT New Horizons** resource pack, with starfields,
a Milky Way, dusk cloud layers and a sun flare, but its custom sky stays off
until **two** MCPatcher switches are on. Neither is in any in-game menu:

| File | Setting |
|---|---|
| `config/mcpatcherforge.cfg` | `B:enabled=true` inside the `better_skies { }` block |
| `config/mcpatcherforge.cfg` | `B:skybox=true` (same block) |

Every MCPatcher module has its own `B:enabled`, so make sure you edit the one
under `better_skies`. Then enable the resource pack (Options > Resource Packs) and
keep any texture pack you use **above** it. Costs a few seconds of load time
(about 13 MB of sky textures), nearly nothing in-game.

### 2. Clouds

| Where (in-game) | Setting | Why |
|---|---|---|
| Video Settings | **Clouds: Fast** | The pack shapes Fast clouds into soft, natural blobs; Fancy clouds are 3D boxes and stay boxy. |
| Video Settings | **Minimum Cloud Distance: 24** | Despite the name, this is the cloud distance (32 blocks per step). 24 is about 768 blocks, matching the pack's `CLOUD_RANGE` default. |

### 3. Dynamic lights with shaders

Video Settings > Dynamic Lights > **Forced With Shaders: ON**. Angelica turns
dynamic lights off whenever a shader pack is active unless this is set. With
it, held torches and burning mobs light their surroundings, with the pack's warm
torch color.

### 4. No chunk pop-in when turning fast

Video Settings > Performance > **Async Occlusion: Only Shadow**. GTNH ships
*Everything*, which works out what's hidden a frame late, so chunks visibly pop
in on quick camera turns. This pack has no shadow pass, so *Only Shadow* makes
the main view synchronous. File: `config/angelica-options.json`,
`"async_occlusion_mode"`.

### 5. Reload Shaders key

GTNH leaves *Reload Shaders* unbound (and R is NEI's recipe key). The script
binds it to **F10** if it's unbound; otherwise set it under Controls.

### 6. Optional: Metal on macOS (`--metal`)

`config/angelica-modules.cfg`: `S:renderBackend=SDL_GPU`. Angelica's experimental
SDL GPU backend runs on Metal directly instead of Apple's deprecated OpenGL 4.1,
and is much smoother on Apple Silicon. It's experimental: if anything misrenders,
set it back to `OPENGL`.

## Not set by the script (launcher-specific)

- **Memory:** about 6 GB for GTNH (`-Xms6G -Xmx6G`). On a 16 GB machine that
  leaves room for the OS, GPU and shaders.
- **Garbage collector:** on Java 21+, `-XX:+UseZGC` removes the frame-hitch GC
  pauses you get with the default G1.

Set both in your launcher's instance settings (Prism: Edit Instance > Settings > Java).

## Distant Horizons

Install the DH 1.7.10 backport and the pack's DH support switches on by itself.
Medium LOD quality keeps 120 FPS on an M1 Pro. Generation is CPU-heavy the first
time an area loads (GTNH world generation is expensive), so lower DH's thread
count if the game stutters while it fills in.
