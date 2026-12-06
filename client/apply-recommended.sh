#!/usr/bin/env bash
# Apply the client settings angelica-dhmlx was tuned with to a GTNH instance.
#
#   ./apply-recommended.sh /path/to/instance/.minecraft [--metal]
#
# Close the game first (it rewrites these files on exit). Launch the instance
# once before running this, so the config files exist. Every file changed is
# backed up to <.minecraft>/angelica-dhmlx-backup-<timestamp>/.
# Only individual keys are changed; nothing personal is copied in.
#
#   --metal   also switch Angelica to its experimental SDL GPU backend
#             (Metal on macOS). Big smoothness win on Apple Silicon; if you
#             see glitches, set renderBackend back to OPENGL.
set -euo pipefail

MC="${1:?usage: $0 /path/to/.minecraft [--metal]}"
METAL=0; [ "${2:-}" = "--metal" ] && METAL=1
[ -d "$MC/config" ] || { echo "not a .minecraft folder (no config/): $MC" >&2; exit 1; }

BACKUP="$MC/angelica-dhmlx-backup-$(date +%Y%m%d-%H%M%S)"
backup() { [ -f "$BACKUP/$1" ] || { mkdir -p "$(dirname "$BACKUP/$1")"; cp -p "$MC/$1" "$BACKUP/$1"; }; }
need()   { [ -f "$MC/$1" ] || { echo "  skip: $1 not found (launch the game once first)"; return 1; }; }

# Forge .cfg key, optionally inside a `section {` block: cfg FILE [SECTION/]KEY=VALUE
cfg() {
  need "$1" || return 0; backup "$1"
  kv="$2" perl -i -pe '
    BEGIN { ($sec,$k,$v) = $ENV{kv} =~ m{^(?:([^/=]+)/)?([^=]+)=(.*)$} }
    if (/^(\S+)\s*\{/) { $s = $1 } elsif (/^\}/) { $s = "" }
    $_ = "$1$k=$v\n" if (!defined $sec || $s eq $sec) && /^(\s*)\Q$k\E=/;
  ' "$MC/$1"
  echo "  $1: $2"
}

# KEY:VALUE line files (options.txt, optionsnf.txt): colon FILE KEY VALUE
colon() {
  need "$1" || return 0; backup "$1"
  if grep -q "^$2:" "$MC/$1"; then k="$2" v="$3" perl -i -pe 's/^\Q$ENV{k}\E:.*/$ENV{k}:$ENV{v}/' "$MC/$1"
  else echo "$2:$3" >> "$MC/$1"; fi
  echo "  $1: $2:$3"
}

# "key": value in a flat JSON file: json FILE KEY 'RAW_JSON_VALUE'
json() {
  need "$1" || return 0; backup "$1"
  k="$2" v="$3" perl -i -pe 's/("\Q$ENV{k}\E"\s*:\s*)("[^"]*"|[^,\s}]+)/$1$ENV{v}/' "$MC/$1"
  echo "  $1: $2 = $3"
}

echo "Applying angelica-dhmlx recommended settings to: $MC"

# 1. Custom sky (starfields, Milky Way, dusk cloud layers, sun flare) from the
#    "Realistic Sky GT New Horizons" resource pack that ships with GTNH. Needs
#    BOTH MCPatcher switches; neither is exposed in-game.
cfg config/mcpatcherforge.cfg better_skies/B:enabled=true
cfg config/mcpatcherforge.cfg B:skybox=true
if need options.txt && ! grep -q 'Realistic Sky GT New Horizons.zip' "$MC/options.txt"; then
  backup options.txt
  perl -i -pe 's/^resourcePacks:\[\]$/resourcePacks:["Realistic Sky GT New Horizons.zip"]/ or s/^(resourcePacks:\[.*)\]$/$1,"Realistic Sky GT New Horizons.zip"]/' "$MC/options.txt"
  echo "  options.txt: enabled resource pack Realistic Sky GT New Horizons.zip"
fi

# 2. Clouds: Fast (the pack shapes them; Fancy boxes stay boxy) and a long
#    cloud distance (24 -> ~768 blocks, matches the pack's CLOUD_RANGE default).
colon optionsnf.txt MODE_CLOUDS FAST
colon optionsnf.txt RENDER_DISTANCE_CLOUDS 24

# 3. Dynamic lights stay on with a shader pack (Angelica turns them off with
#    shaders by default). Held torches / burning mobs then light the world,
#    warm-tinted by the pack.
colon optionsnf.txt DYNAMIC_LIGHTS_SHADER_FORCE true

# 4. Synchronous occlusion for the main view. GTNH ships EVERYTHING, which
#    culls a frame late: chunks pop in when you turn quickly.
json config/angelica-options.json async_occlusion_mode '"ONLY_SHADOW"'

# 5. Bind Reload Shaders to F10 if it's unbound (GTNH ships it unbound).
if need options.txt && grep -q '^key_iris.keybind.reload:0$' "$MC/options.txt"; then
  colon options.txt key_iris.keybind.reload 68
fi

# 6. Optional: native Metal on macOS via Angelica's SDL GPU backend.
if [ "$METAL" = 1 ]; then cfg config/angelica-modules.cfg S:renderBackend=SDL_GPU; fi

echo "Done. Backups in: $BACKUP"
echo "Next: Video Settings > Shaders > angelica-dhmlx. Resource packs: keep any texture pack ABOVE Realistic Sky."
