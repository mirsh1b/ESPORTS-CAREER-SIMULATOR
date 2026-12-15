#!/usr/bin/env bash
# Dedicated GitHub-hosted LifePhase diagnostic, no production or personal state.
set -euo pipefail
export LC_ALL=C.UTF-8 TZ=UTC PYTHONDONTWRITEBYTECODE=1
base_pin=0e1d16b6390b1877d7692d39e3a68a4cf27a19b1
base_tree=bc7e184b8f8aa18a87c7aea8bfcde3640fc73a54
branch_parent=7b41f5e2e6cd0aecd6c291784ea691daea8e5293
branch_parent_tree=8cfb4af46db567ce8ff348d2f0f13949368bcc36
expected_ref=refs/heads/benchmark/lifephase-midnight-paired-7b41
repo_id=1488523740
[[ "$GITHUB_ACTIONS" = true && "$RUNNER_ENVIRONMENT" = github-hosted && "$RUNNER_OS" = Linux && "$RUNNER_ARCH" = X64 ]]
[[ "$(uname -m)" = x86_64 && "$GITHUB_REPOSITORY_ID" = "$repo_id" && "$GITHUB_EVENT_NAME" = push && "$GITHUB_REF" = "$expected_ref" ]]
control="$(realpath "$1")"
base="$(realpath "$2")"
payload="$control/.github/benchmarks/lifephase-midnight-paired-7b41"
test "$(git -C "$control" rev-parse HEAD)" = "$GITHUB_SHA"
# Only controlled normal push, new branch. A failed earlier replay is never rerun here.
python3 - "$GITHUB_EVENT_PATH" "$GITHUB_SHA" <<'PY_GUARD'
from pathlib import Path
import json,sys
v=json.loads(Path(sys.argv[1]).read_bytes())
assert v['ref']=='refs/heads/benchmark/lifephase-midnight-paired-7b41'
assert v['deleted'] is False and v['forced'] is False and v['after']==sys.argv[2]
PY_GUARD
test "$GITHUB_RUN_ATTEMPT" = 1
test "$(git -C "$control" rev-parse 'HEAD^')" = "$branch_parent"
test "$(git -C "$control" rev-parse "${branch_parent}^{tree}")" = "$branch_parent_tree"
test "$(git -C "$base" rev-parse HEAD)" = "$base_pin"
test "$(git -C "$base" rev-parse 'HEAD^{tree}')" = "$base_tree"
test -z "$(git -C "$base" status --porcelain)"
[[ "$RUNNER_TEMP" = /* ]]
work="$RUNNER_TEMP/lifephase-midnight-paired-work"
reports="$RUNNER_TEMP/lifephase-midnight-paired-reports"
mkdir "$work" "$reports"
mkdir "$work"/{download,tmp} "$work/results"
export TMPDIR="$work/tmp" NR_CUDA_MODE=off NR_CUDA_LOG=0 NR_DISABLE_NATIVE=1 GODOT_SILENCE_ROOT_WARNING=1
printf 'BASE=%s\nBENCHMARK=%s\nBRANCH_PARENT=%s\nRUN_ID=%s\nRUN_ATTEMPT=%s\nRUNNER=GitHub-hosted Ubuntu 24.04 X64\nBACKEND=GDScript fallback\n' \
   "$base_pin" "$GITHUB_SHA" "$branch_parent" "$GITHUB_RUN_ID" "$GITHUB_RUN_ATTEMPT" | tee "$reports/provenance.txt"
{ getconf _NPROCESSORS_ONLN; uname -sm; } >> "$reports/provenance.txt"
# Published upstream engine and digest, not a mutable setup action.
zip="$work/download/Godot_v4.8-stable_linux.x86_64.zip"
g="$work/download/Godot_v4.8-stable_linux.x86_64"
curl --fail --location --silent --show-error --proto '=https' --proto-redir '=https' \
  --retry 0 --max-time 60 https://github.com/godotengine/godot-builds/releases/download/4.8-stable/Godot_v4.8-stable_linux.x86_64.zip -o "$zip"
printf '%s  %s\n' df6cc1aa1dab73ae61bfe9607a4cbcd8e9d8312f1c2792bc7234c2c3bb3b8893 "$zip" | sha256sum --strict -c -
unzip -p "$zip" Godot_v4.8-stable_linux.x86_64 > "$g"
printf '%s  %s\n' 282e94c68452b889e85f8ce42bc08ddc3bab8fce0633c567ddd4856c02e1942a "$g" | sha256sum --strict -c -
chmod 0700 "$g"
test "$("$g" --version)" = 4.8.stable.official.6b1d9928d
"$g" --version >> "$reports/provenance.txt"

set_home() {
  local where="$1"
  mkdir -p "$where"/{home,userdata,cache,config}
  export HOME="$where/home" XDG_DATA_HOME="$where/userdata" XDG_CACHE_HOME="$where/cache" XDG_CONFIG_HOME="$where/config"
}
set_home "$work/import-home"
original="$work/original"
mkdir "$original"
git -C "$base" archive "$base_pin" | tar -xf - -C "$original"
test "$(git -C "$base" rev-parse "$base_pin:scripts/npc_life_phase.gd")" = 7ced7fe521fdebac4f0fa6b2d3f428351ff21880
timeout --kill-after=3s 84s "$g" --headless --editor --audio-driver Dummy --path "$original" --import --quit \
   >"$reports/import.stdout" 2>"$reports/import.stderr"
if grep -nE 'SCRIPT ERROR|Parse Error|Compile Error|Assertion failed|Failed to load script|^ERROR:' "$reports/import.stdout" "$reports/import.stderr"; then exit 1; fi

stage_overlay() {
  local target="$1" kind="$2" variant="$3"
  cp -a "$original" "$target"
  if [ "$variant" = B ]; then
    ( cd "$target"; git apply --check "$payload/life-rhythm-single-projection.patch"; git apply "$payload/life-rhythm-single-projection.patch" )
  fi
  ( cd "$target"; git apply --check "$payload/${kind}_observers.patch"; git apply "$payload/${kind}_observers.patch" )
  test ! -e "$target/tests/qa_midnight_probe.gd"
  test ! -e "$target/tests/qa_midnight_probe_meter.gd"
  test ! -e "$target/tests/qa_midnight_probe_host.gd"
  cp "$payload/${kind}_driver.gd" "$target/tests/qa_midnight_probe.gd"
  cp "$payload/${kind}_meter.gd" "$target/tests/qa_midnight_probe_meter.gd"
  cp "$payload/host.gd" "$target/tests/qa_midnight_probe_host.gd"
  python3 "$payload/guard.py" verify-overlay "$payload" "$target" "$kind" "$variant"
}

strict_replay() {
  local proj="$1" label="$2" marker="$3"
  TIMEFORMAT='elapsed real %3R s (%3U user %3S sys)'
  local code=0
  { time "$g" --headless --audio-driver Dummy --path "$proj" \
      --script res://tests/qa_midnight_probe.gd --log-file "$reports/$label.engine.log" \
      >"$reports/$label.stdout" 2>"$reports/$label.stderr"; } 2>"$reports/$label.elapsed" || code=$?
  printf '%s exit=%s\n' "$label" "$code"
  cat "$reports/$label.elapsed"
  if [ "$code" -ne 0 ] || [ -s "$reports/$label.stderr" ]; then tail -n 40 "$reports/$label.stderr"; exit 1; fi
  if grep -nE 'SCRIPT ERROR|Parse Error|Compile Error|Assertion failed|Failed to load script|^ERROR:|^WARNING:' \
       "$reports/$label.stdout" "$reports/$label.engine.log"; then exit 1; fi
  grep -Fx "$marker" "$reports/$label.stdout"
  test "$(grep -c '^MIDNIGHT_RESULT ' "$reports/$label.stdout")" = 2
  grep '^DAY_PROGRESS ' "$reports/$label.stdout"
}

stage_overlay "$work/prepare" profile A
mkdir "$work/generated"
set_home "$work/prepare-home"
export FTL_WORLD_OUT="$work/generated"
# The full reference script intentionally runs weekly before preparing Jan.
# A generation-only shortcut would change global RNG state between fixtures.
export -f strict_replay
export g reports
timeout --kill-after=3s 67s bash -euo pipefail -c 'strict_replay "$1" prep "MIDNIGHT_PROFILE_PASS 2/2"' bash "$work/prepare"
python3 "$payload/guard.py" freeze "$payload" "$work/generated" "$reports/frozen-fingerprints.json" | tee "$reports/frozen-equivalence.log"
printf '%s\n' 'Separate paired same-job A/B. The previous cross-host strict replay did not reach A/B.' >> "$reports/provenance.txt"

stage_overlay "$work/A" replay A
stage_overlay "$work/B" replay B
# Both projects must be byte-identical except for the sealed production file.
python3 - "$work" <<'PY'
from pathlib import Path
import hashlib,sys
p=Path(sys.argv[1]);a=p/'A';b=p/'B'
ap={f.relative_to(a) for f in a.rglob('*') if f.is_file()}
bp={f.relative_to(b) for f in b.rglob('*') if f.is_file()}
assert ap==bp
different=sorted(rel.as_posix() for rel in ap if hashlib.sha256((a/rel).read_bytes()).digest()!=hashlib.sha256((b/rel).read_bytes()).digest())
assert different==['scripts/npc_life_phase.gd'],different
print('EXACT A/B production whitelist:',different)
PY

run_abba() {
 for label in A1 B1 B2 A2; do
   local variant="${label:0:1}" dst="$work/results/$label"
   set_home "$dst"
   mkdir "$dst/record"
   cp "$work/generated/weekly_boundary.input" "$work/generated/annual_boundary.input" "$dst/record/"
   python3 "$payload/guard.py" verify-copy "$payload" "$dst/record" "$reports/frozen-fingerprints.json"
   if [ "$label" = A1 ]; then
     export FTL_WORLD_BASELINE="$work/generated"
   else
     # The exact reference is this job's once-frozen stock A1, not the previous runner.
     export FTL_WORLD_BASELINE="$work/results/A1/record"
   fi
   export FTL_WORLD_OUT="$dst/record"
   strict_replay "$work/$variant" "$label" 'MIDNIGHT_DETAIL_PASS 2/2, exact baseline parity'
   python3 "$payload/guard.py" verify-replay "$payload" "$dst/record" \
      "$reports/frozen-fingerprints.json" "$FTL_WORLD_BASELINE" "$label" | tee "$reports/$label.equivalence.log"
   cp "$dst/record/weekly_boundary.json" "$reports/$label.weekly.json"
   cp "$dst/record/annual_boundary.json" "$reports/$label.annual.json"
 done
 python3 "$payload/calendar_summarize.py" "$work" | tee "$reports/ab-summary.log"
 cp "$work/results/aggregate.json" "$reports/aggregate.json"
}
export work payload
export -f set_home run_abba
TIMEFORMAT='ABBA wall %3R s (%3U user %3S sys)'
{ time timeout --kill-after=3s 156s bash -euo pipefail -c 'run_abba'; } 2>"$reports/ab-total.elapsed"
cat "$reports/ab-total.elapsed"
grep -F 'CALENDAR_ABBA_PASS 8/8 strict exact replay parity' "$reports/ab-summary.log"
python3 "$payload/guard.py" reports-only "$payload" "$reports"
