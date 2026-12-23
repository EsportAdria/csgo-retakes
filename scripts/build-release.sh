#!/usr/bin/env bash
# Builds the release zip a CS:GO server installs from the panel.
# Usage: scripts/build-release.sh <sourcemod dir> <version> <output dir>
# <sourcemod dir> is addons/sourcemod of a SourceMod 1.12 package.
set -euo pipefail
sm=$(realpath "$1") version=$2; mkdir -p "$3"; out=$(realpath "$3")
root=$(realpath "$(dirname "$0")/..")
stage=$(mktemp -d); trap 'rm -rf "$stage"' EXIT
base=$stage/addons/sourcemod
mkdir -p "$base"/{plugins,scripting,configs} "$stage/cfg/sourcemod"
cd "$root/scripting"
for plugin in retakes retakes_allocator retakes_sitepicker; do
  "$sm/scripting/spcomp64" "$plugin.sp" -E -i include -i . -i "$sm/scripting/include" -o "$base/plugins/$plugin.smx"
done
cp -r retakes*.sp retakes include "$base/scripting/"
cp "$root/LICENSE" "$base/scripting/retakes/LICENSE"
cp -r "$root/translations" "$base/"
cp -r "$root/configs/." "$base/configs/"
cp -r "$root/cfg/sourcemod/retakes" "$stage/cfg/sourcemod/"
find "$stage" -exec touch -d "@$(git -C "$root" log -1 --format=%ct)" {} +
zip=$out/csgo-retakes-$version.zip; rm -f "$zip"
cd "$stage" && find addons cfg -type f | LC_ALL=C sort | zip -q -X "$zip" -@
sha256sum "$zip"; stat -c %s "$zip"
