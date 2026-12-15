#!/usr/bin/env python3
"""Materialize only the selected evidence inputs from a pinned Git tree."""
from __future__ import annotations

import hashlib
import re
import shutil
import subprocess
import sys
from pathlib import Path

repo, revision, harness, output = sys.argv[1:]
repo, harness, output = Path(repo), Path(harness), Path(output)
revision = revision.lower()
assert re.fullmatch(r"[a-f0-9]{40}", revision)
assert not output.exists()

def git(*args: str) -> bytes:
    return subprocess.check_output(["git", "-C", str(repo), *args])

assert git("rev-parse", "HEAD").decode().strip() == revision
assert not git("status", "--porcelain")
files = set(git("ls-tree", "-r", "--name-only", revision).decode().splitlines())
probe_src = (harness / "asset_baseline_probe.gd").read_bytes()
assets = {
    *(f"assets/cybershoke/weapons/{p}.png" for p in ("ak47","m4a1_silencer","m4a1","awp","deagle","usp_silencer","glock")),
    *(f"assets/characters/{p}.webp" for p in ("stage_identity","arena_identity","roster_studio","npc_900351")),
    *(f"assets/facepack/npc_{i:04d}.webp" for i in [*range(16),915]),
    "assets/maps/mirage.webp", "assets/maps/ancient.webp", "assets/maps/inferno.png",
}
# The script roots include production cache, crop and routing code. Copy
# exact source dependencies, never an old runtime cache or a personal save.
resource_decl = re.compile(rb"(?:preload\(\s*|extends\s+|load\(\s*)\"res://([^\"]+)\"")
queue = sorted(assets | {m.decode() for m in resource_decl.findall(probe_src)})
output.mkdir()
digests = []
seen = set()
while queue:
    path = queue.pop()
    if path in seen:
        continue
    seen.add(path)
    if path not in files:
        # Conditional asset paths not present in the shipping tree stay absent.
        if path in assets or path.endswith(".gd"): raise AssertionError(path)
        continue
    data = git("cat-file", "blob", f"{revision}:{path}")
    dest = output / path
    dest.parent.mkdir(parents=True, exist_ok=True)
    dest.write_bytes(data)
    digests.append((path, hashlib.sha256(data).hexdigest()))
    if path.endswith(".gd"):
        queue.extend(m.decode() for m in resource_decl.findall(data)
                     if m.decode().startswith(("scripts/","assets/","data/")))
    if path + ".import" in files:
        queue.append(path + ".import")
assert assets <= {row[0] for row in digests}
(output / "project.godot").write_text('''config_version=5
[application]
config/name="FTL isolated asset probe"
config/features=PackedStringArray("4.8", "GL Compatibility")
[rendering]
renderer/rendering_method="gl_compatibility"
''', encoding="utf-8")
(output / "baseline_revision.txt").write_text(revision + "\n", encoding="ascii")
(output / "asset_baseline_probe.gd").write_bytes(probe_src)
(output.parent / "pinned-inputs.sha256").write_text(
    "".join(f"{digest}  {path}\n" for path, digest in sorted(digests)),
    encoding="utf-8",
)
print(f"PINNED {len(digests)} input files at {revision}; {len(assets)} explicit binary assets")
