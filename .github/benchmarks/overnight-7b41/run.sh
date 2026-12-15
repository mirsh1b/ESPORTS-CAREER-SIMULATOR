#!/usr/bin/env bash
# Exact temporary hosted benchmark: no production publication, no personal state.
set -euo pipefail
export LC_ALL=C.UTF-8 TZ=UTC PYTHONDONTWRITEBYTECODE=1
base_pin=7b41f5e2e6cd0aecd6c291784ea691daea8e5293
repo_id=1488523740
expected_ref=refs/heads/benchmark/overnight-ab-7b41
[[ "$GITHUB_ACTIONS" = true && "$RUNNER_ENVIRONMENT" = github-hosted && "$RUNNER_OS" = Linux && "$RUNNER_ARCH" = X64 ]]
[[ "$(uname -m)" = x86_64 && "$GITHUB_REPOSITORY_ID" = "$repo_id" && "$GITHUB_EVENT_NAME" = push && "$GITHUB_REF" = "$expected_ref" ]]
control="$(realpath "$1")"
base="$(realpath "$2")"
payload="$control/.github/benchmarks/overnight-7b41"
[[ "$(git -C "$control" rev-parse HEAD)" = "$GITHUB_SHA" && "$(git -C "$base" rev-parse HEAD)" = "$base_pin" ]]
test -z "$(git -C "$base" status --porcelain)"
work="$RUNNER_TEMP/overnight-ab-work"
reports="$RUNNER_TEMP/overnight-ab-reports"
mkdir "$work" "$reports"
mkdir "$work"/{download,home,data,cache,config,tmp}
export HOME="$work/home" XDG_DATA_HOME="$work/data" XDG_CACHE_HOME="$work/cache" XDG_CONFIG_HOME="$work/config" TMPDIR="$work/tmp"
export NR_CUDA_MODE=off NR_CUDA_LOG=0 NR_DISABLE_NATIVE=0
printf 'BASE=%s\nBENCHMARK=%s\nRUN_ID=%s\nRUNNER=github-hosted Linux X64\n' "$base_pin" "$GITHUB_SHA" "$GITHUB_RUN_ID" | tee "$reports/provenance.txt"
{ getconf _NPROCESSORS_ONLN; uname -sm; g++ --version | head -1; } >> "$reports/provenance.txt"

zip="$work/download/Godot_v4.8-stable_linux.x86_64.zip"
g="$work/download/Godot_v4.8-stable_linux.x86_64"
curl --fail --location --silent --show-error --proto '=https' --proto-redir '=https' --retry 2 --retry-max-time 75 --max-time 100 \
  https://github.com/godotengine/godot-builds/releases/download/4.8-stable/Godot_v4.8-stable_linux.x86_64.zip -o "$zip"
printf '%s  %s\n' df6cc1aa1dab73ae61bfe9607a4cbcd8e9d8312f1c2792bc7234c2c3bb3b8893 "$zip" | sha256sum --strict -c -
unzip -p "$zip" Godot_v4.8-stable_linux.x86_64 > "$g"
printf '%s  %s\n' 282e94c68452b889e85f8ce42bc08ddc3bab8fce0633c567ddd4856c02e1942a "$g" | sha256sum --strict -c -
chmod 0700 "$g"
[[ "$("$g" --version)" = 4.8.stable.official.6b1d9928d ]]
"$g" --version >> "$reports/provenance.txt"

project="$work/candidate"
git -C "$base" worktree add --detach "$project" "$base_pin"
( cd "$payload"; sha256sum --strict -c payload.sha256 )
printf '%s  %s\n' \
   7bee0cb347e2e127b0f2fd23ea5e2bc92227c23b4e279d01094f24961551242f "$payload/anyelo.patch" \
   cdf7cb931fba05c5d9932e7b964ea94a9fde6fe2bf877b27074c9554f8ccc3bb "$payload/map-cache.patch" \
   | sha256sum --strict -c -
git -C "$project" apply --check --index --whitespace=error-all "$payload/anyelo.patch" "$payload/map-cache.patch"
git -C "$project" apply --index --whitespace=error-all "$payload/anyelo.patch" "$payload/map-cache.patch"
printf '%s\n' scripts/darknet_service.gd scripts/darknet_shift_plan.gd scripts/darknet_work_history.gd scripts/visual_assets.gd tests/darknet_capacity_projection_test.gd tests/map_art_source_cache_test.gd > "$work/expected-paths"
git -C "$project" diff --cached --name-only > "$work/actual-paths"
cmp "$work/actual-paths" "$work/expected-paths"
git -C "$project" diff --cached --check
while read -r path pre post; do
  test "$(git -C "$project" hash-object "$path")" = "$post"
  if [[ "$pre" = new ]]; then
    if git -C "$base" cat-file -e "$base_pin:$path" 2>/dev/null; then
      printf 'Unexpected pre-existing fixture: %s\n' "$path" >&2
      exit 1
    fi
  else
    test "$(git -C "$base" rev-parse "$base_pin:$path")" = "$pre"
  fi
  printf '%s %s %s\n' "$path" "$pre" "$post"
done <<'PINNED_GIT_BLOBS' >> "$reports/provenance.txt"
scripts/darknet_service.gd 52cb5216b5b994c67e2b817dfc014145c00f5c3f 200238e5e45d9ff65bfbe7ea8c63259c8cd62db7
scripts/darknet_shift_plan.gd 07dff9a048f78bda31f7a725ccb212f6b852277d c9027611b6100c34af3ed08008c4a19feba0f851
scripts/darknet_work_history.gd 11bdf1feaa4f5a97c83d0cba6c533604f2f61a2a 816f1c38b23ad20a674759cbed793bd664744a9a
scripts/visual_assets.gd 77e2e3c6ab3520f62d94ce00c0597efb75375867 07ab358200b86ed61619ecf77dc5eed92049a3f4
tests/darknet_capacity_projection_test.gd new f4c686ee6035c48882ef77a8bcd6efae118b894b
tests/map_art_source_cache_test.gd new 47684ac928478a59282e988c13cdb666d37d4e09
PINNED_GIT_BLOBS

# The exact AnyELO fixture compares candidate and original Work/Service
# in one engine instance. Only the original Work preload is redirected.
cp "$base/scripts/darknet_work_history.gd" "$project/tests/_capacity_ab_original_work_history.gd"
python3 - "$base/scripts/darknet_service.gd" "$project/tests/_capacity_ab_original_service.gd" <<'PY_ORIGINAL_SERVICE'
from pathlib import Path
import sys
a, b = map(Path, sys.argv[1:])
src = a.read_bytes()
old = b'preload("res://scripts/darknet_work_history.gd")'
new = b'preload("res://tests/_capacity_ab_original_work_history.gd")'
assert src.count(old) == 1 and not b.exists()
b.write_bytes(src.replace(old, new))
PY_ORIGINAL_SERVICE

# Trusted native CPU build. Both sides of the comparison share this exact backend.
( cd "$project"; timeout -k 3s 165s python3 tools/build_native_payload.py --godot "$g" --platform Linux ) 2>&1 | tee "$reports/native-build.log"
timeout -k 3s 145s "$g" --headless --editor --path "$project" --import --quit 2>&1 | tee "$reports/anyelo-import.log"
if grep -Eq 'SCRIPT ERROR:|Parse Error:|Compile Error:|Assertion failed|Failed to load script|^ERROR:' "$reports/anyelo-import.log"; then exit 1; fi
timeout -k 3s 112s "$g" --headless --path "$project" --script res://tests/darknet_capacity_projection_test.gd -- capacity-ab 2>&1 | tee "$reports/anyelo-ab.log"
if grep -Eq 'SCRIPT ERROR:|Parse Error:|Compile Error:|Assertion failed|Failed to load script|RUNTIME_ERROR|^ERROR:|^WARNING:' "$reports/anyelo-ab.log"; then exit 1; fi
grep -Fx 'PASS: AnyELO capacity grid and production quotes.' "$reports/anyelo-ab.log"
grep -Fx 'NATIVE CORE READY: verified core and round libraries' "$reports/anyelo-ab.log"

# Reuse the validated asset-only harness, with the exact current baseline pin.
map="$work/map"
mkdir "$map"
cp "$payload/asset_baseline_probe.gd" "$map/asset_baseline_probe.gd"
python3 "$payload/prepare_probe.py" "$base" "$base_pin" "$map" "$map/base"
cmp "$map/pinned-inputs.sha256" "$payload/pinned-inputs.sha256"
timeout -k 3s 110s bash "$payload/run_baseline.sh" "$map/base" "$g" 2>&1 | tee "$reports/map-setup.log"
timeout -k 3s 105s bash "$payload/run_map_ab.sh" "$map/base" "$project" "$g" 2>&1 | tee "$reports/map-ab.log"
python3 "$payload/report_map_ab.py" "$map/map-ab-v1" "$reports/map"
for log in "$map"/map-ab-v1/*/runtime.log; do
  name="$(basename "$(dirname "$log")")"
  cp "$log" "$reports/map/$name.log"
done
cp "$map/pinned-inputs.sha256" "$reports/map/pinned-inputs.sha256"
python3 "$payload/summarize.py" "$reports"
printf '%s\n' 'Both exact candidates passed the hosted synthetic parity baselines.'
