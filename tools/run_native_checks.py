#!/usr/bin/env python3
"""Run exact game-native regression and the opt-out path using isolated saves."""
import argparse
import os
from pathlib import Path
import subprocess
import tempfile

TESTS = (
    ("native_runtime_flags_test", "PASS native runtime flags true"),
    ("dm_past_intervals_native_test", "DM_PAST_INTERVALS "),
    ("npc_age_numeric_noop_test", "AGE_NUMERIC_QA native=true"),
    ("adaptive_archive_resident_test", "ADAPTIVE_ARCHIVE_RESULT checks="),
    ("npc_party_balance_exact_test", "PASS exact 2400 party balance cases"),
    ("late_career_cost_probe", "PASS late career fixed inputs native=true"),
    ("max_arrival_schedule_test", "PASS MAX AIM arrival order"),
    ("native_ranked_exact_test", "PASS 27000 exact native ranked decisions"),
    ("native_round_exact_test", "PASS exact native complete combat"),
    ("native_trace_validator_test", "PASS exact native trace validation"),
    ("native_daily_exact_test", "PASS exact daily routine"),
    ("max_dispatch_exact_test", "PASS MAX dispatch checks="),
    ("faceit_dispatch_exact_test", "PASS FACEIT dispatch checks="),
    ("max_roster_snapshot_test", "PASS MAX roster snapshot"),
    ("max_clock_hotpaths_test", "PASS MAX clock decisions native=true"),
    ("faceit_presence_exact_test", "PASS FACEIT presence and growth native=true"),
    ("live_settlement_batch_test", "LIVE SETTLEMENT checks="),
    ("live_follower_preflight_test", "LIVE FOLLOW PREFLIGHT "),
    ("native_growth_exact_test", "PASS exact integrated training 24000 sessions"),
)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", required=True, type=Path)
    parser.add_argument("--logs", default=Path("test-output/native"), type=Path)
    args = parser.parse_args()
    godot = str(args.godot.resolve(strict=True))
    args.logs.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="nr-native-check-") as temp:
        env = dict(os.environ, XDG_DATA_HOME=temp, APPDATA=temp, GODOT_SILENCE_ROOT_WARNING="1", NR_NATIVE_FORCE_SCALAR="0")
        def run(test, marker, disabled=False, scalar=False):
            env["NR_DISABLE_NATIVE"] = "1" if disabled else "0"
            env["NR_NATIVE_FORCE_SCALAR"] = "1" if scalar else "0"
            log_path = args.logs / (test + ("-fallback" if disabled else ("-scalar" if scalar else "")) + ".log")
            # Integrated growth compares 24,000 full sessions and their ledgers.
            # Keep every case, but allow slower hosted runners more time.
            timeout = 3600 if test == "native_growth_exact_test" else 900
            print(f"Running {test} (timeout={timeout}s)", flush=True)
            with log_path.open("w", encoding="utf-8") as output:
                try:
                    result = subprocess.run([godot, "--headless", "--path", ".", "--script", "res://tests/" + test + ".gd"], env=env, stdout=output, stderr=subprocess.STDOUT, timeout=timeout)
                except subprocess.TimeoutExpired:
                    print(log_path.read_text(encoding="utf-8", errors="replace"), end="")
                    raise SystemExit(f"Native validation timed out: {test} after {timeout}s")
            log = log_path.read_text(encoding="utf-8", errors="replace")
            print(log, end="")
            if result.returncode or marker not in log or any(e in log for e in ("SCRIPT ERROR:", "Parse Error:", "Compile Error:", "Assertion failed", "Failed to load script")):
                raise SystemExit("Native validation failed: " + test)
            if disabled and "NATIVE CORE READY" in log:
                raise SystemExit("Unexpected native activation in fallback test")
            if not disabled and "NATIVE CORE READY" not in log:
                raise SystemExit("Native payload did not load")
        run("native_runtime_flags_test", "PASS native runtime flags false", True)
        run("npc_age_numeric_noop_test", "AGE_NUMERIC_QA native=false", True)
        run("npc_party_balance_exact_test", "native=false", True)
        run("native_ranked_exact_test", "PASS native module absent", True)
        run("faceit_presence_exact_test", "PASS FACEIT presence and growth native=false", True)
        run("live_settlement_batch_test", "LIVE SETTLEMENT checks=", True)
        run("live_follower_preflight_test", "LIVE FOLLOW PREFLIGHT ", True)
        run("late_career_cost_probe", "PASS late career fixed inputs native=false", True)
        run("max_arrival_schedule_test", "PASS MAX AIM arrival order", True)
        run("max_clock_hotpaths_test", "PASS MAX clock decisions native=false", True)
        for test, marker in TESTS:
            run(test, marker)
        run("npc_party_balance_exact_test", "PASS exact 2400 party balance cases", scalar=True)
        run("native_round_exact_test", "PASS exact native complete combat", scalar=True)
        run("native_trace_validator_test", "PASS exact native trace validation", scalar=True)
    print("PASS all integrated native and GDScript fallback checks")


if __name__ == "__main__":
    main()
