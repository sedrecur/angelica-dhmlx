#!/usr/bin/env bash
# Build an installable shader pack zip: dist/angelica-dhmlx-<version>.zip
# with shaders/ at the zip root (what Angelica/Iris/OptiFine expect).
#   ./package.sh            version = latest git tag, else short commit hash
#   ./package.sh 1.0.0      explicit version
set -euo pipefail
cd "$(dirname "$0")"

version="${1:-$(git describe --tags --abbrev=0 2>/dev/null || git rev-parse --short HEAD)}"
out="dist/angelica-dhmlx-${version}.zip"

mkdir -p dist
rm -f "$out"
zip -qr "$out" shaders LICENSE -x '*.DS_Store'
echo "$out"
unzip -l "$out" | tail -1
