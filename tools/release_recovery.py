"""Reconcile automatic releases without bypassing any existing test gate."""
import json
import os
import subprocess
from pathlib import Path
from game_recovery_policy import active_game_build, parked_scheduled_run

REPO = os.environ.get("GH_REPO", "")
ACTIVE = {"queued", "pending", "in_progress", "waiting", "requested"}
LAUNCHER = "windows-launcher.yml"
GAME = "windows-every-patch.yml"
STABLE = "windows-stable.yml"


def gh(*args):
    return subprocess.check_output(["gh", *args], text=True)


def api(path):
    return json.loads(gh("api", f"repos/{REPO}/{path}"))


def runs(workflow, status=None):
    suffix = f"&status={status}" if status else ""
    return api(f"actions/workflows/{workflow}/runs?branch=main&per_page=100{suffix}")["workflow_runs"]


def local_commit(sha):
    return isinstance(sha, str) and len(sha) == 40 and all(c in "0123456789abcdef" for c in sha) and subprocess.run(
        ["git", "cat-file", "-e", sha + "^{commit}"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL
    ).returncode == 0


def ancestor(sha, newer="HEAD"):
    return local_commit(sha) and local_commit(newer if newer != "HEAD" else subprocess.check_output(["git", "rev-parse", "HEAD"], text=True).strip()) and subprocess.run(
        ["git", "merge-base", "--is-ancestor", sha, newer]
    ).returncode == 0


def same_game(sha):
    # Mirror the game export path filter; a launcher-only commit does not
    # require a new game binary. Include tests and the build definition.
    return ancestor(sha) and subprocess.run(
        ["git", "diff", "--quiet", sha, "HEAD", "--", "assets/", "data/", "scenes/",
         "scripts/", "tests/", "project.godot", "export_presets.cfg", ".gitattributes",
         "tools/fetch_skin_art.py", "tools/import_athlete_portraits.py", "experiments/native_core/",
         "tools/build_native_payload.py", "tools/run_native_checks.py",
         "experiments/cuda_core/", "tools/package_native_runtime.py",
         ".github/workflows/windows-every-patch.yml", ".github/workflows/windows-stable.yml"]
    ).returncode == 0


def same_launcher(sha):
    return ancestor(sha) and subprocess.run(
        ["git", "diff", "--quiet", sha, "HEAD", "--", "launcher/", ".github/workflows/windows-launcher.yml"]
    ).returncode == 0


def note(message):
    print(message, flush=True)
    summary = os.environ.get("GITHUB_STEP_SUMMARY")
    if summary:
        with Path(summary).open("a", encoding="utf-8") as f:
            f.write("- " + message + "\n")


def trusted(run):
    return (run.get("head_branch") == "main" and
            (run.get("head_repository") or {}).get("full_name") == REPO)


def active(rows):
    return any(r.get("status") in ACTIVE for r in rows)


def retry(run):
    # One automatic retry only, preserving the original run and test gates.
    if run.get("run_attempt", 1) != 1:
        note(f"Run {run['id']} needs a code/CI fix; automatic retry limit reached.")
        return
    fresh = api(f"actions/runs/{run['id']}")
    if not trusted(fresh) or fresh["status"] != "completed" or fresh["run_attempt"] != 1:
        note(f"Run {run['id']} changed; no retry.")
        return
    if fresh["conclusion"] not in {"failure", "cancelled", "timed_out", "action_required", "startup_failure"}:
        note(f"Run {run['id']} does not require retry.")
        return
    # Cancelled runs may not contain any failed jobs to rerun.
    args = ["run", "rerun", str(run["id"])]
    if fresh["conclusion"] == "failure":
        args.append("--failed")
    gh(*args, "--repo", REPO)
    note(f"Requested one retry for {run['id']}.")


def dispatch(workflow):
    args = ["workflow", "run", workflow, "--ref", "main", "--repo", REPO]
    # Run the same two Windows checks as an ordinary main build.
    if workflow == GAME:
        args.extend(["-f", "export_runner=both", "-f", "automatic_request=true"])
    elif workflow == LAUNCHER:
        args.extend(["-f", "export_runner=both"])
    gh(*args)
    note(f"Requested {workflow} on main.")


def release(path):
    # A missing release is allowed on a new repo. Network/auth errors must
    # fail closed instead of being mistaken for a missing publication.
    p = subprocess.run(["gh", "api", f"repos/{REPO}/{path}"], text=True, capture_output=True)
    if p.returncode:
        if "HTTP 404" in p.stderr:
            return {}
        raise RuntimeError(p.stderr)
    return json.loads(p.stdout)


def asset_matches(asset, size, digest):
    return (type(size) is int and 0 < size <= 500000000 and
            isinstance(digest, str) and len(digest) == 64 and
            all(ch in "0123456789abcdef" for ch in digest) and
            asset.get("state") == "uploaded" and asset.get("size") == size and
            (not asset.get("digest") or asset["digest"] == "sha256:" + digest))


def published_launcher():
    rel = release("releases/tags/nr-launcher-v1")
    assets = {a["name"]: a for a in rel.get("assets", []) if a.get("state") == "uploaded"}
    if not {"NextRoundLauncher.exe", "launcher-manifest.json"} <= assets.keys():
        return ""
    # Only the actual manifest consumed by installed launchers is authoritative.
    manifest = json.loads(gh("release", "download", "nr-launcher-v1", "--pattern",
                             "launcher-manifest.json", "--output", "-", "--repo", REPO))
    if not isinstance(manifest, dict):
        return ""
    sha = manifest.get("commit", "")
    digest = manifest.get("sha256", "")
    size = manifest.get("size")
    number, attempt = manifest.get("number"), manifest.get("attempt")
    if not local_commit(sha) or any(type(n) is not int or not 0 < n <= 2147483647 for n in (number, attempt)):
        return ""
    tag = f"nr-launcher-build-{number}-{attempt}"
    if manifest.get("tag") != tag or not asset_matches(assets["NextRoundLauncher.exe"], size, digest):
        return ""
    # Self-update downloads from the immutable tag, not the public pointer.
    immutable = release("releases/tags/" + tag)
    if immutable.get("draft"):
        return ""
    payload = {a["name"]: a for a in immutable.get("assets", [])}
    if not asset_matches(payload.get("NextRoundLauncher.exe", {}), size, digest):
        note(f"Launcher: immutable payload {tag} is incomplete or inconsistent.")
        return ""
    aliases = []
    if manifest.get("brand_asset") is True:
        aliases.append("From-FACEIT-to-Legend-Launcher.exe")
    if manifest.get("ecs_asset") is True:
        aliases.append("ESPORTS-CAREER-SIMULATOR-Launcher.exe")
    for canonical in aliases:
        if not asset_matches(assets.get(canonical, {}), size, digest) or not asset_matches(payload.get(canonical, {}), size, digest):
            note(f"Launcher: branded payload {tag} is incomplete or inconsistent.")
            return ""
    if "compressed_size" in manifest or "compressed_sha256" in manifest:
        packed_size = manifest.get("compressed_size")
        if not asset_matches(payload.get("NextRoundLauncher.exe.gz", {}), packed_size, manifest.get("compressed_sha256")) or packed_size > size:
            note(f"Launcher: compressed payload {tag} is missing or inconsistent.")
            return ""
        if any(not asset_matches(payload.get(name + ".gz", {}), packed_size, manifest.get("compressed_sha256"))
               for name in aliases):
            note(f"Launcher: branded compressed payload {tag} is missing or inconsistent.")
            return ""
    return sha


def launcher():
    if same_launcher(published_launcher()):
        note("Launcher: current launcher source already published.")
        return
    rows = [r for r in runs(LAUNCHER) if trusted(r)]
    if active(rows):
        note("Launcher: existing queued/running build retained.")
        return
    matching = [r for r in rows if same_launcher(r["head_sha"])]
    if not matching:
        dispatch(LAUNCHER)
        return
    last = max(matching, key=lambda r: r["run_number"])
    if last.get("conclusion") == "success":
        # A successfully completed workflow whose pointer is missing or stale:
        # retry publication using the same tested artifact, not a fresh binary.
        # Successful runs cannot rerun failed jobs; dispatch once only if the
        # previous success was a normal push, not a watchdog dispatch.
        if last.get("event") == "workflow_dispatch":
            note("Launcher: successful recovery run but pointer still stale; investigate publication.")
        else:
            dispatch(LAUNCHER)
    else:
        retry(last)


def published_game(latest):
    """A tag alone does not establish a downloadable stable release."""
    tag = latest.get("tag_name", "")
    if not tag.startswith("nr-game-") or latest.get("draft") or latest.get("prerelease"):
        return ""
    sha = tag.removeprefix("nr-game-")
    if len(sha) != 40 or any(c not in "0123456789abcdef" for c in sha):
        return ""
    uploaded = {a["name"] for a in latest.get("assets", [])
                if a.get("state") == "uploaded" and a.get("size", 0) > 0}
    if not {"NextRound.exe", "NextRound.pck", "manifest.json"} <= uploaded:
        note(f"Game: {tag} has missing or incomplete release assets; publication is not healthy.")
        return ""
    return sha


def stable():
    rows = [r for r in runs(GAME) if trusted(r)]
    good = [r for r in runs(GAME, "success") if trusted(r) and r.get("conclusion") == "success" and ancestor(r["head_sha"])]
    latest = release("releases/latest")
    published = published_game(latest)
    if not good:
        note("Game: no successful Windows-tested candidate in recent runs.")
    else:
        # Git history, not workflow run numbers, decides what is newer.
        from rank_release_candidates import rank
        history = subprocess.check_output(["git", "rev-list", "--topo-order", "HEAD"], text=True).splitlines()
        ranked = list(rank([f"{r['id']} {r['head_sha']}" for r in good], history))
        if not ranked:
            raise RuntimeError("No successful candidate reachable from HEAD")
        candidate = next(r for r in good if r["id"] == int(ranked[0].split()[0]))
        sha = candidate["head_sha"]
        if published == sha or (local_commit(published) and ancestor(sha, published)):
            note("Game: latest tested candidate already published.")
        else:
            publications = [r for r in runs(STABLE) if trusted(r)]
            if active(publications):
                note("Game: existing stable publication retained.")
            elif (
                os.environ.get("RECOVERY_EVENT_NAME") == "workflow_run"
                and os.environ.get("RECOVERY_TRIGGER_WORKFLOW") == "Windows EXE - every patch"
                and os.environ.get("RECOVERY_TRIGGER_CONCLUSION") == "success"
            ):
                # A successful Windows EXE completion already starts the
                # Stable workflow via workflow_run. Do not race it with a
                # second workflow_dispatch; scheduled recovery remains the
                # fallback if that publication event is ever missed.
                note("Game: successful Windows build already triggers Stable publication; duplicate dispatch suppressed.")
            else:
                # The candidate's finish time may be later than an older
                # publisher's start. Only reuse attempts for this candidate.
                related = [r for r in publications if r["created_at"] >= candidate["updated_at"]
                           and r.get("conclusion") not in {"skipped", "neutral"}]
                if not related:
                    dispatch(STABLE)
                else:
                    last = max(related, key=lambda r: r["run_number"])
                    if last.get("conclusion") == "success":
                        if last.get("event") == "workflow_dispatch":
                            note("Game: recovery publisher succeeded but stable pointer is stale; investigate.")
                        else:
                            dispatch(STABLE)
                    else:
                        retry(last)
    # Recover a missing/cancelled/failed latest export, without constantly
    # rebuilding a commit that already passed or restarting an older commit.
    if active_game_build(rows, same_game):
        note("Game: matching or recent Windows build retained.")
        return
    # A later cancelled/failed duplicate must not cause another export
    # when an equivalent candidate has already passed.
    if any(same_game(r["head_sha"]) for r in good) or same_game(published):
        note("Game: no runtime or build-input changes since the tested version.")
        return
    head = subprocess.check_output(["git", "rev-parse", "HEAD"], text=True).strip()
    exact = [r for r in rows if r["head_sha"] == head and not parked_scheduled_run(r)]
    if not exact:
        dispatch(GAME)
    else:
        last = max(exact, key=lambda r: r["run_number"])
        if last.get("conclusion") != "success":
            retry(last)


def main():
    if not REPO:
        raise RuntimeError("GH_REPO missing")
    # Attempt the two independent channels even if one API call fails.
    failed = []
    for channel in (launcher, stable):
        try:
            channel()
        except (RuntimeError, subprocess.CalledProcessError, KeyError, ValueError) as exc:
            note(f"{channel.__name__}: reconciliation failed: {exc}")
            failed.append(channel.__name__)
    if failed:
        raise SystemExit("Failed: " + ", ".join(failed))


if __name__ == "__main__":
    main()
