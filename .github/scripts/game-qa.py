"""One bounded playtest on GitHub-hosted Linux or Windows. No network or uploads here."""
import hashlib
import json
import os
import platform
from pathlib import Path
import re
import shutil
import signal
import struct
import subprocess
import threading
import time

env = os.environ
case, target, sha = env["QA_CASE"], env["QA_TARGET"], env["GITHUB_SHA"]
windows = os.name == "nt"
temp = Path(env["RUNNER_TEMP"])
out = temp / "nr-game-qa"
home = temp / "nr-game-home"
payload = {"sha": sha, "scenario": case, "os": env["RUNNER_OS"], "status": "failed",
           "run": env["GITHUB_RUN_ID"], "attempt": env["GITHUB_RUN_ATTEMPT"],
           "mode": "headless" if windows else "Xvfb / OpenGL", "durations_s": {}}
started = time.monotonic()
logs = ("engine.log", "import.log", "play.log")
shots = {"faceit": ("roles", "live", "final"), "cybershoke": ("roster", "arena", "camera"),
         "history": ("history", "history-filter", "history-compact", "history-detail"),
         "stats": ("stats-overview", "stats-metrics", "stats-maps", "stats-records", "stats-last", "stats-last-full"),
         "leaderboards": ("season-B2", "season-filter", "rating-B", "rating-B-own-position")}


def check(ok, text):
    if not ok:
        raise RuntimeError(text)


def run(name, args, limit, child_env):
    start = time.monotonic()
    print(f"QA: {name} ({limit}s)", flush=True)
    file = out / name
    with file.open("xb") as log:
        proc = subprocess.Popen(args, env=child_env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                start_new_session=not windows)
        def tee():
            for line in proc.stdout:
                log.write(line)
                log.flush()
                print(f"[{name}] " + line.decode("utf-8", "replace").rstrip(), flush=True)
        stream = threading.Thread(target=tee, daemon=True)
        stream.start()
        try:
            code = proc.wait(timeout=limit)
        except subprocess.TimeoutExpired:
            if windows:
                proc.kill()
            else:
                os.killpg(proc.pid, signal.SIGKILL)
            proc.wait(timeout=5)
            raise RuntimeError(f"{name}: timeout after {limit}s") from None
        finally:
            stream.join(timeout=3)
            payload["durations_s"][name] = round(time.monotonic() - start, 2)
    check(code == 0, f"{name}: exit {code}")
    text = file.read_text(encoding="utf-8", errors="replace")
    check(not re.search(r"SCRIPT ERROR:|Parse Error:|Compile Error:|Assertion failed|Failed to load script|^FAIL:", text, re.M),
          f"{name}: Godot reported an error")
    return text


def main():
    allowed = ("both", "windows" if windows else "cloud")
    check(case in shots and target in allowed, "Unknown scenario or runner")
    check(case not in ("history", "stats", "leaderboards") or (not windows and target == "cloud"), "Visual fixture requires graphical Linux")
    check((env["GITHUB_EVENT_NAME"] == "workflow_dispatch" or
           (env["GITHUB_EVENT_NAME"] == "push" and case in ("history", "stats", "leaderboards") and target == "cloud"))
          and env["GITHUB_REF"] == "refs/heads/main", "Only a bounded main run is allowed")
    revision = subprocess.check_output(["git", "rev-parse", "HEAD"], text=True).strip()
    check(revision == sha, "Checkout does not match the requested SHA")
    exe = shutil.which("godot")
    if windows:
        # The console build used by startup-diagnostic reliably returns stdout and an exit code.
        exe = temp / "nr-engine" / "Godot_v4.8-stable_win64_console.exe"
    check(exe and Path(exe).is_file(), "Godot executable missing")
    runner_os = "Windows" if windows else "Linux"
    hosted = (env.get("GITHUB_ACTIONS") == "true"
              and env.get("GITHUB_REPOSITORY_ID") == "1488523740"
              and env.get("RUNNER_ENVIRONMENT") == "github-hosted"
              and env.get("QA_RUNNER") == "github-hosted"
              and env.get("RUNNER_OS") == runner_os == platform.system()
              and env.get("RUNNER_ARCH") == "X64"
              and platform.machine().lower() in {"amd64", "x86_64"})
    check(hosted, "Expected the authorized GitHub-hosted x64 runner")
    inherit = ("PATH", "SystemRoot", "WINDIR", "PATHEXT", "ComSpec", "TEMP", "TMP", "LANG",
               "GITHUB_ACTIONS", "GITHUB_REPOSITORY_ID", "GITHUB_EVENT_NAME", "GITHUB_REF",
               "QA_RUNNER", "QA_CASE", "RUNNER_ENVIRONMENT", "RUNNER_OS", "RUNNER_ARCH")
    child = {k: env[k] for k in inherit if k in env}
    home.mkdir()
    for key in ("HOME", "USERPROFILE", "APPDATA", "LOCALAPPDATA", "XDG_DATA_HOME",
                "XDG_CONFIG_HOME", "XDG_CACHE_HOME", "XDG_STATE_HOME"):
        folder = home / key
        folder.mkdir()
        child[key] = str(folder)
    child.update(NR_QA_OUT=str(out), NR_CUDA_MODE="off", LIBGL_ALWAYS_SOFTWARE="1",
                 NR_QA_FFMPEG="" if windows else (shutil.which("ffmpeg") or ""))
    version = run("engine.log", [exe, "--version"], 10, child).strip()
    check("4.8.stable" in version, "Expected Godot 4.8 stable")
    payload["engine"] = version
    # Keep the new QA files out of the game's export and push-trigger paths.
    driver = Path("tests/nr_game_qa.gd")
    check(not driver.exists(), "Refusing to overwrite an existing test")
    shutil.copyfile(".github/scripts/game-qa.gd", driver)
    if case == "stats":
        helper = Path("tests/nr_game_qa_stats.gd")
        check(not helper.exists(), "Refusing to overwrite an existing stats test")
        shutil.copyfile(".github/scripts/game-qa-stats.gd", helper)
    if case == "leaderboards":
        for name in ("season", "rating"):
            helper = Path(f"tests/nr_game_qa_{name}.gd")
            check(not helper.exists(), f"Refusing to overwrite an existing leaderboard test: {name}")
            shutil.copyfile(f".github/scripts/game-qa-{name}.gd", helper)
    run("import.log", [exe, "--headless", "--path", ".", "--import"], 120, child)
    command = [exe, "--headless"] if windows else [
        "xvfb-run", "-a", "-s", "-screen 0 1920x1080x24 -nolisten tcp", exe,
        "--display-driver", "x11", "--rendering-method", "gl_compatibility",
        "--rendering-driver", "opengl3", "--max-fps", "30"]
    if case in ("history", "stats", "leaderboards"):
        command += ["--resolution", "1920x1080", "--position", "0,0", "--windowed"]
    command += ["--audio-driver", "Dummy", "--path", ".", "--script", "res://" + driver.as_posix()]
    text = run("play.log", command, 360, child)
    check(f"CHECKPOINT: QA {case}" in text, "Missing final success marker")
    data = json.loads((out / "result.json").read_text(encoding="utf-8"))
    check(data["scenario"] == case and data["reloaded"] is True, "Save reload not verified")
    check(data["scene"] == "res://scenes/main.tscn" and data["graphical"] == (not windows),
          "Wrong scene or display mode")
    save = out / "career_1.json"
    check(save.stat().st_size > 0 and digest(save) == data["save_sha256"], "Save changed after verification")
    expected = () if windows else shots[case]
    received = set(data["frames"])
    optional = {"season-compact"} if case == "leaderboards" and not windows else set()
    check(set(expected) <= received <= set(expected) | optional, "Missing or unexpected captures")
    for tag in received:
        path = out / (tag + ".png")
        with path.open("rb") as f:
            header = f.read(24)
        check(header.startswith(b"\x89PNG\r\n\x1a\n\x00\x00\x00\rIHDR"), f"{tag}: invalid PNG")
        frame = data["frames"][tag]
        check(list(struct.unpack(">II", header[16:])) == frame["size"] and
              digest(path) == frame["sha256"] and frame["colors"] >= 16, f"{tag}: invalid frame")
    if case in ("history", "stats", "leaderboards"):
        for tag in expected:
            wanted = [1280, 720] if tag in ("history-compact", "season-compact") else [1920, 1080]
            check(data["frames"][tag]["size"] == wanted, f"{tag}: wrong physical capture size")
    if case == "leaderboards":
        compact_frame = data["frames"].get("season-compact")
        payload["compact_verified"] = bool(data.get("compact_verified")) and bool(compact_frame) and compact_frame["size"] == [1280, 720]
        if data.get("compact_verified"):
            check(payload["compact_verified"], "Compact claimed without matching physical capture")
    payload["result"] = data["state"]


def digest(path):
    with path.open("rb") as file:
        sha256 = hashlib.sha256()
        for block in iter(lambda: file.read(1 << 20), b""):
            sha256.update(block)
        return sha256.hexdigest()


def video():
    movie = out / "play.mp4"
    check(movie.is_file() and movie.stat().st_size > 1024, "No real recording; inspect PNGs and encoder setup")
    # Decode the actual stream rather than treating an MP4 header as evidence.
    probe = subprocess.check_output([
        "ffprobe", "-v", "error", "-show_entries",
        "stream=codec_type,width,height,codec_name:format=duration", "-of", "json", movie], timeout=5)
    info = json.loads(probe)
    track, = info["streams"]
    duration = float(info["format"]["duration"])
    payload["video"] = {"duration_s": duration, **track}
    check(track["codec_type"] == "video" and track["codec_name"] == "h264" and
          (track["width"], track["height"]) == (1280, 720), "Unexpected video stream")
    decode = subprocess.run([
        "ffmpeg", "-nostdin", "-hide_banner", "-xerror", "-i", movie,
        "-vf", "select=not(mod(n\\,60)),scale=640:360,signalstats,metadata=mode=print",
        "-vsync", "vfr", "-threads", "1", "-start_number", "0", "-frames:v", "6",
        out / "sample-%d.png"], capture_output=True, timeout=16, check=True)
    stats = decode.stderr.decode("utf-8", "replace")
    high = [int(x) for x in re.findall(r"signalstats.YMAX=(\d+)", stats)]
    low = [int(x) for x in re.findall(r"signalstats.YMIN=(\d+)", stats)]
    for i in range(6):
        sample = out / f"sample-{i}.png"
        if sample.is_file():
            sample.rename(out / f"frame-{4*i:02d}s.png")
    check(23 <= duration <= 25 and len(list(out.glob("frame-*.png"))) == 6 and
          sum(a-b > 24 for a, b in zip(high, low)) >= 5,
          "Truncated or blank recording")
    check(len({digest(p) for p in out.glob("frame-*.png")}) > 1, "No visible frame change")


try:
    try:
        main()
    except Exception as exc:
        # Keep the original error even if the partial movie is unplayable.
        payload["failure"] = str(exc)
        if not windows and (out / "play.mp4").is_file():
            try:
                video()
            except Exception as partial:
                payload["partial_video_error"] = str(partial)
        raise
    if not windows and case not in ("history", "stats", "leaderboards"):
        video()
    payload["status"] = "passed"
    print(f"PASS: QA {case} {payload['mode']}")
except Exception as exc:
    payload["failure"] = str(exc)
    raise
finally:
    payload["elapsed_s"] = round(time.monotonic() - started, 2)
    payload["files"] = {p.name: {"bytes": p.stat().st_size, "sha256": digest(p)}
                        for p in out.iterdir() if p.is_file() and not p.is_symlink() and
                        (p.name in (*logs, "career_1.json", "result.json", "events.jsonl", "play.mp4") or p.suffix == ".png")}
    (out / "manifest.json").write_text(json.dumps(payload, ensure_ascii=False, indent=2), encoding="utf-8")
    with open(env["GITHUB_STEP_SUMMARY"], "a", encoding="utf-8") as summary:
        print(f"### {case} · {payload['mode']} · {payload['status']}\n\n"
              f"SHA: {sha} · {payload['elapsed_s']} s\n\n"
              + ", ".join(sorted(payload["files"])), file=summary)
