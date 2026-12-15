#!/usr/bin/env bash
set -euo pipefail
project="$(realpath "$1")"
godot="$(realpath "$2")"
evidence="$(dirname "$project")"
export HOME="$evidence/home" XDG_DATA_HOME="$evidence/data" XDG_CACHE_HOME="$evidence/cache" XDG_CONFIG_HOME="$evidence/config" TMPDIR="$evidence/tmp"
mkdir -p "$HOME" "$XDG_DATA_HOME" "$XDG_CACHE_HOME" "$XDG_CONFIG_HOME" "$TMPDIR"
test -x "$godot"
test -f "$project/project.godot"
test ! -f "$evidence/baseline-runtime.log"
if grep -Eq '^run/main_scene=|^\[autoload\]' "$project/project.godot"; then exit 2; fi
(cd "$project"; sha256sum --status -c "$evidence/pinned-inputs.sha256")
sha256sum "$evidence/pinned-inputs.sha256" "$project/asset_baseline_probe.gd"
"$godot" --headless --editor --recovery-mode --path "$project" --import --log-file "$evidence/baseline-import-engine.log" 2>&1 | tee "$evidence/baseline-import.log"
if grep -Eq 'SCRIPT ERROR:|^ERROR:' "$evidence/baseline-import.log"; then exit 3; fi
"$godot" --headless --disable-render-loop --path "$project" --script res://asset_baseline_probe.gd --log-file "$evidence/baseline-runtime-engine.log" 2>&1 | tee "$evidence/baseline-runtime.log"
if grep -Eq 'SCRIPT ERROR:|^ERROR:|^WARNING:' "$evidence/baseline-runtime.log"; then exit 4; fi
test "$(grep -c '^ASSET_PROBE_COMPLETE ' "$evidence/baseline-runtime.log")" -eq 1
sha256sum "$evidence/baseline-runtime.log"
