"""Verify the binary and manifest read-back before trusting a Windows Stable."""

import argparse
import hashlib
import json
import re
import sys
from pathlib import Path


LEGACY = ("NextRound.exe", "NextRound.pck")
CURRENT = ("ESPORTS-CAREER-SIMULATOR.exe", "ESPORTS-CAREER-SIMULATOR.pck")
ALIASES = ("From-FACEIT-to-Legend.exe", "From-FACEIT-to-Legend.pck")


def require(ok, why):
    if not ok:
        raise ValueError(why)


def valid_number(number):
    return type(number) is int and number > 0


def verify(release, raw, sha, draft=False, number=None, run=None):
    """GitHub's asset digests are computed over the stored bytes, not labels."""
    require(isinstance(sha, str) and re.fullmatch(r"[a-f0-9]{40}", sha), "Invalid source SHA")
    require(isinstance(release, dict) and release.get("tag_name") == "nr-game-" + sha, "Release tag/commit mismatch")
    require(release.get("draft") is draft and release.get("prerelease") is False, "Unexpected release visibility")
    manifest = json.loads(raw)
    require(isinstance(manifest, dict) and manifest.get("commit") == sha, "Manifest commit mismatch")
    require(manifest.get("channel") == "windows-smoke-tested", "Unexpected Stable channel")
    require(valid_number(manifest.get("stable_number")), "Missing/invalid Stable number")
    require(valid_number(manifest.get("build_run_id")), "Missing/invalid source run ID")
    if number is not None:
        require(manifest["stable_number"] == number, "Stable number mismatch")
        require(valid_number(manifest.get("build_number")), "Missing/invalid EXE build number")
        require(manifest.get("brand_assets") is True, "Missing current brand assets")
        require(manifest.get("ecs_assets") is True, "Missing ECS assets")
    if run is not None:
        require(manifest["build_run_id"] == run, "Manifest source run mismatch")
    files = manifest.get("files")
    uploaded = release.get("assets")
    require(isinstance(files, dict) and isinstance(uploaded, list), "Missing manifest/release assets")
    require(all(isinstance(a, dict) and isinstance(a.get("name"), str) for a in uploaded), "Invalid release asset list")
    by_name = {a["name"]: a for a in uploaded}
    require(len(by_name) == len(uploaded), "Duplicate release assets")

    def check(name, entry):
        require(isinstance(entry, dict), f"Missing manifest entry for {name}")
        size, digest = entry.get("size"), entry.get("sha256")
        require(valid_number(size) and isinstance(digest, str) and re.fullmatch(r"[a-f0-9]{64}", digest),
                f"Invalid manifest size/digest for {name}")
        asset = by_name.get(name, {})
        require(asset.get("state") == "uploaded" and asset.get("size") == size, f"Upload/size mismatch: {name}")
        require(asset.get("digest") == "sha256:" + digest, f"GitHub asset digest missing or different: {name}")

    for primary, branded, current in zip(LEGACY, ALIASES, CURRENT):
        check(primary, files.get(primary))
        if manifest.get("brand_assets") is True or branded in by_name:
            check(branded, files.get(primary))
        if manifest.get("ecs_assets") is True or current in by_name:
            check(current, files.get(primary))
    check("manifest.json", {"size": len(raw), "sha256": hashlib.sha256(raw).hexdigest()})
    return manifest


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("sha")
    parser.add_argument("manifest", type=Path)
    parser.add_argument("--draft", action="store_true")
    parser.add_argument("--stable-number", type=int)
    parser.add_argument("--source-run", type=int)
    args = parser.parse_args()
    try:
        m = verify(json.load(sys.stdin), args.manifest.read_bytes(), args.sha,
                   args.draft, args.stable_number, args.source_run)
    except (OSError, ValueError, TypeError) as error:
        sys.exit(f"Stable read-back rejected: {error}")
    print(f"PASS: Stable #{m['stable_number']} for {m['commit']} / Windows run {m['build_run_id']} ({m['channel']})")


if __name__ == "__main__":
    main()
