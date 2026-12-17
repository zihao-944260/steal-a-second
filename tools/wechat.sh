#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
godot_bin="${GODOT_BIN:-$HOME/Applications/Godot-4.6.1.app/Contents/MacOS/Godot}"
if [[ ! -d godot/addons/godot_mini_game ]]; then
  archive=$(mktemp)
  trap 'rm -f "$archive"' EXIT
  curl -fsSL https://github.com/AnranS/godot_for_minigame/releases/download/v0.3.4/godot_mini_game_v0.3.4.zip -o "$archive"
  echo "66e8a1e2bd0992e96da2fa81b3d335c1be92243cbd14dae65182634355573e9b  $archive" | shasum -a 256 -c -
  unzip -q "$archive" -d godot
fi
stage="$PWD/build/.godot-wechat.export"
runtime="$PWD/build/godot-wechat"
mkdir -p "$stage" "$runtime"
"$godot_bin" --headless --path godot --import
"$godot_bin" --headless --path godot --script "$PWD/tools/export.gd" -- "$stage"
files=$(unzip -Z1 "$stage/engine/godot.zip")
if grep -Eiq '(^chapel/impact\.gdc$|\.(wav|ogg|mp3)(\.import)?$)' <<< "$files"; then
  echo "Unexpected audio in silent game" >&2
  exit 1
fi
if grep -Fxq "chapel/art.gdc" <<< "$files"; then
  echo "Unexpected legacy dungeon renderer" >&2
  exit 1
fi
if grep -Eq '^(hero/cast|fx/(frost-nova|lightning-strike))\.png\.import$' <<< "$files"; then
  echo "Unexpected retired player skill in game" >&2
  exit 1
fi
for item in chapel/hud.png.import pass/mountain.jpg.import hero/{haste,walk,attack,rising,cleave,east,southeast,south,southwest,west,northwest,north,northeast}.png.import hero/facing.gdc chapel/{room,foe,controls,effects}.gdc fx/{laser-grid,glitch,glitch-north,coin-spin,heart-pickup,crystal-shard,level-up,hit-flash,slime,ghost,eyeball,flying-skull,plasma-shot,laser-bolt,scanner,soul-rise,sword-wave,sword-combo}.png.import fx/pixelfx-license.txt; do
  grep -Fxq "$item" <<< "$files" || { echo "Missing Godot resource: $item" >&2; exit 1; }
done
# Keep the signed-off plugin output separate from DevTools-managed settings.
for config in project.config.json project.private.config.json; do
  if [[ ! -f "$runtime/$config" ]]; then cp "$stage/$config" "$runtime/"; fi
done
rsync -a --exclude='project*.json' --exclude='.godot-mini-game-export.json' \
  --exclude='audio/' "$stage/" "$runtime/"
# Cap the backing store on high-DPI phones. Keep adapter input in logical pixels.
grep -Fq 'Number(_global.__godotMaxDpr)' "$stage/adapter.js" || {
  echo "Check the plugin DPR setting after upgrading" >&2
  exit 1
}
sed 's/Number(_global.__godotMaxDpr)/Number(_global.__godotMaxDpr ?? 1.5)/' \
  "$stage/adapter.js" > "$runtime/adapter.js"
rm -f "$runtime/audio/demo-tone.wav" "$runtime/.godot-mini-game-export.json"
if [[ ${1:-} != --build-only ]]; then
  /Applications/wechatwebdevtools.app/Contents/MacOS/cli open --project "$PWD/build/godot-wechat"
fi
