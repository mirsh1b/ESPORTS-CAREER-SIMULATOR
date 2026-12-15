"""Summarize only the measured hosted synthetic cases, not gameplay or FPS."""
import csv
import json
import math
from pathlib import Path
import statistics
import sys

out = Path(sys.argv[1])
raw = (out / "anyelo-ab.log").read_text(encoding="utf-8")
key = "ANYELO_CAPACITY_AB "
lines = [line.removeprefix(key) for line in raw.splitlines() if line.startswith(key)]
assert len(lines) == 1
data = json.loads(lines[0])
assert data["quotes"] == 9 and data["workers"] == 23
for label in ("old_us", "new_us"):
    assert len(data[label]) == 20
    assert all(type(v) is int and v > 0 for v in data[label])
def metrics(values):
    return {"median_us": statistics.median(values), "p95_us": sorted(values)[math.ceil(.95 * len(values)) - 1]}
with (out / "map/map-asset-metrics.csv").open(newline="", encoding="utf-8") as file:
    rows = list(csv.DictReader(file))
assert [r["trial"] for r in rows] == ["raw-b1", "raw-c1", "raw-c2", "raw-b2", "import-b", "import-c"]
record = {
    "runner": "github-hosted Linux x64; one VM; two synthetic fixtures; Godot 4.8 official",
    "anyelo": {
        "backend": "verified native CPU; same for both versions",
        "original": metrics(data["old_us"]),
        "candidate": metrics(data["new_us"]),
        "raw": data,
        "parity_checks": ["public quote order, pool, curves and saved bytes", "20 alternating A/B pairs"],
    },
    "map_cache": {"raw": rows, "parity_checks": ["97 texture signatures per pair", "raw and imported cache identity/clear"]},
    "limits": ["not GPU, VRAM, FPS or shipped runtime claim", "one hosted machine and synthetic data"],
}
(out / "summary.json").write_text(json.dumps(record, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
print("HOSTED_AB_PASS " + json.dumps({k: record[k] for k in ("runner", "limits")}))
