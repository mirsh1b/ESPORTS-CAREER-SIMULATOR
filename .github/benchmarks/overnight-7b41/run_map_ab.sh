#!/usr/bin/env bash
set -euo pipefail
base_project="$(realpath "$1")"
candidate_repo="$(realpath "$2")"
godot="$(realpath "$3")"
evidence="$(dirname "$base_project")"
root="$evidence/map-ab-v1"
candidate_blob=07ab358200b86ed61619ecf77dc5eed92049a3f4
candidate_test=47684ac928478a59282e988c13cdb666d37d4e09
baseline_commit=7b41f5e2e6cd0aecd6c291784ea691daea8e5293
test "$(git -C "$candidate_repo" rev-parse HEAD)" = "$baseline_commit"
test "$(git -C "$candidate_repo" hash-object scripts/visual_assets.gd)" = "$candidate_blob"
test "$(git -C "$candidate_repo" hash-object tests/map_art_source_cache_test.gd)" = "$candidate_test"
test "$(cat "$base_project/baseline_revision.txt")" = "$baseline_commit"
(cd "$base_project"; sha256sum --status -c "$evidence/pinned-inputs.sha256")
test "$(sha256sum "$evidence/asset_baseline_probe.gd" | cut -d' ' -f1)" = ebb170e30fbc6ef05286281022ad291ab7a18499513e93d4477f8342eb100e9f
test ! -e "$root"
mkdir "$root"
cp -a --reflink=auto "$base_project" "$root/source-base"
cp -a --reflink=auto "$base_project" "$root/source-new"
cp "$candidate_repo/scripts/visual_assets.gd" "$root/source-new/scripts/visual_assets.gd"
cp "$candidate_repo/tests/map_art_source_cache_test.gd" "$root/source-new/map_art_source_cache_test.gd"
echo "$baseline_commit+visual_assets:$candidate_blob" > "$root/source-new/baseline_revision.txt"
cp -a --reflink=auto "$root/source-base" "$root/import-base"
cp -a --reflink=auto "$root/source-new" "$root/import-new"
for project in import-base import-new; do
  mkdir "$root/$project-raw-inputs"
  for filename in mirage.webp ancient.webp inferno.png; do
    test -f "$root/$project/assets/maps/$filename.import"
    mv "$root/$project/assets/maps/$filename" "$root/$project-raw-inputs/$filename"
  done
done
run() {
  local project="$root/$1" tag="$2" script="$3" work="$root/$2"
  mkdir -p "$work"/{home,data,cache,config,tmp}
  if grep -Eq '^run/main_scene=|^\[autoload\]' "$project/project.godot"; then exit 2; fi
  HOME="$work/home" XDG_DATA_HOME="$work/data" XDG_CACHE_HOME="$work/cache" XDG_CONFIG_HOME="$work/config" TMPDIR="$work/tmp" \
    "$godot" --headless --disable-render-loop --path "$project" --script "res://$script" --log-file "$work/engine.log" 2>&1 | tee "$work/runtime.log"
  if grep -Eq 'SCRIPT ERROR:|^ERROR:|^WARNING:' "$work/runtime.log"; then exit 3; fi
}
echo "MAP A/B provenance: baseline $baseline_commit; candidate visual_assets $candidate_blob; regression $candidate_test"
run source-base raw-b1 asset_baseline_probe.gd
run source-new raw-c1 asset_baseline_probe.gd
run source-new raw-c2 asset_baseline_probe.gd
run source-base raw-b2 asset_baseline_probe.gd
run import-base import-b asset_baseline_probe.gd
run import-new import-c asset_baseline_probe.gd
run source-new raw-regression map_art_source_cache_test.gd
run import-new import-regression map_art_source_cache_test.gd
sha256sum "$root"/*/runtime.log
