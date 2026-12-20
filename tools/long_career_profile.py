"""Read existing weekly checkpoints or one NR_PROFILE_MAX log. No game launch."""
import argparse
import csv
import json
import re
from collections import Counter, defaultdict
from pathlib import Path
from statistics import mean, median

WINDOWS = [(246, 315), (316, 385), (386, 455), (456, 525)]
MARKER = re.compile(r"(MAX|AUTOSAVE|CHECKPOINT|CAREER_DAY)_PROFILE ([{].*[}])")


def weekly(path):
    runs = defaultdict(dict)
    with path.open(encoding="utf-8-sig") as file:
        for row in csv.DictReader(file):
            runs[row["target_days"]][int(row["elapsed_days"])] = row
    for target, rows in runs.items():
        seconds = {d: float(row["wall_seconds_per_day"]) for d, row in rows.items() if d}
        steady = []
        for lo, hi in WINDOWS:
            values = [seconds[d] for d in range(lo + 6, hi + 1, 7)
                      if d % 28 and rows[d]["npc_newcomers"] == rows[d - 7]["npc_newcomers"]]
            steady.append(round(mean(values), 2))
        # Weekly checkpoint timestamps precede the save on that day.
        # A save/reload therefore belongs to [d-7,d), not (d-7,d].
        clean = []
        for lo, hi in WINDOWS:
            weeks = [d for d in range(lo + 6, hi + 1, 7)
                     if d % 28 and (d - 1) // 30 == (d - 8) // 30
                     and rows[d]["npc_newcomers"] == rows[d - 7]["npc_newcomers"]]
            clean.append((len(weeks), round(median(seconds[d] for d in weeks), 2),
                          round(mean(int(rows[d]["matches"]) - int(rows[d-7]["matches"])
                                     for d in weeks), 2)))
        print(target, "clean_weeks_count_median_seconds_mean_matches", clean)
        peaks = {d: round(seconds[d] - mean([seconds[d - 7], seconds[d + 7]]), 2)
                 for d in range(336, 525, 28)}
        print(target, "steady_s_per_day", steady, "review_week_delta_s_per_day", peaks)


def report(path):
    totals = defaultdict(Counter)
    saves = defaultdict(Counter)
    samples = defaultdict(Counter)
    days = defaultdict(list)
    skipped = 0
    with path.open(encoding="utf-8-sig", errors="replace") as file:
        for line in file:
            match = MARKER.search(line)
            if not match:
                continue
            try:
                row = json.loads(match[2])
                day = int(row["day"])
            except (ValueError, KeyError, TypeError):
                skipped += 1
                continue
            period = next((w for w in WINDOWS if w[0] <= day <= w[1]), None)
            if period is None:
                continue
            if match[1] == "CAREER_DAY":
                if not all(isinstance(row.get(k), (int, float)) for k in ("total_us", "rounds", "room_rounds", "faceit_us")):
                    skipped += 1
                    continue
                days[period].append(row)
                continue
            if match[1] != "MAX":
                if not row.get("ok", True) or not row.get("queued", True):
                    skipped += 1
                    continue
                for name, value in row.items():
                    if name.endswith("_us"):
                        saves[period][name] += value
                        samples[period][name] += 1
                continue
            if row.get("minutes", 0) <= 0:
                skipped += 1
                continue
            total = totals[period]
            total["steps"] += 1
            total.update({k: v for k, v in row.items() if k.endswith("_us") or
                          k in ("minutes", "aim_duels", "rounds")})
            total["scope_prune_us"] += row.get("dm", {}).get("scope_prune_us", 0)
            total["peak_bytes"] = max(total["peak_bytes"], row["memory_bytes"])
    for period in WINDOWS:
        if days[period]:
            daily = days[period]
            metrics = {k for row in daily for k in row if k.endswith("_us")}
            # Sparse costs such as save/reload: include zero on ordinary days.
            times = {k[:-3]: round(mean(row.get(k, 0) for row in daily) / 1000, 3)
                     for k in sorted(metrics)}
            workload = {k: max(row.get(k, 0) for row in daily) for k in
                        ("growth_rows", "form_rows", "hot_maps", "cold_maps", "cold_pages", "memory_bytes")}
            rooms = sum(row["room_rounds"] for row in daily)
            cost = round(sum(row["faceit_us"] for row in daily) / rooms, 2) if rooms else None
            print(period, "days", len(daily), "room_rounds", rooms,
                  "faceit_us_per_room_round", cost, "daily_mean_ms", times, "peak", workload)
        total = totals[period]
        if total:
            ms = {k[:-3]: round(v / total["minutes"] / 1000, 4)
                  for k, v in total.items() if k.endswith("_us")}
            counts = {k: v for k, v in total.items() if not k.endswith("_us")}
            print(period, counts, "ms_per_game_minute", ms)
        if saves[period]:
            print(period, "ms_per_save_section", {k[:-3]: round(v / samples[period][k] / 1000, 2)
                                                  for k, v in saves[period].items()})
    if skipped:
        print("Skipped incomplete, failed or incompatible samples", skipped)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("log", nargs="?", type=Path)
    args = parser.parse_args()
    if args.log:
        report(args.log)
    else:
        weekly(Path(__file__).resolve().parents[1] / "docs" / "long-career-checkpoints.csv")
