"""One read-only hosted QA run; never a release, a real save, or a dispatch."""
from __future__ import annotations

import csv
import hashlib
from html import escape
import json
from math import ceil
import os
from pathlib import Path
import platform
import re
import shutil
import signal
import statistics
import struct
import subprocess
import threading
import time

ROOT = Path.cwd()
PREFIX = ".github/benchmarks/ui-progress-7b41"
BUNDLE = ROOT / PREFIX
WORKFLOW = ".github/workflows/ui-progress-xvfb-7b41.yml"
FILES = {WORKFLOW, *(f"{PREFIX}/{x}" for x in ("run.py", "probe.gd", "candidate.patch", "input.json"))}
REF = "refs/heads/benchmark/ui-xvfb-progress-7b41"
BASE = "7b41f5e2e6cd0aecd6c291784ea691daea8e5293"
BASE_TREE = "8cfb4af46db567ce8ff348d2f0f13949368bcc36"
PREP = "2f3a94fef21983836367d394ffe9a63349aefee7"
REVIEWED = "7b45a56c86183732164777f7207c8a6701f6fa58"
ENGINE = "4.8.stable.official.6b1d9928d"
ENGINE_SHA256 = "282e94c68452b889e85f8ce42bc08ddc3bab8fce0633c567ddd4856c02e1942a"
PATCH_FILES = {"scripts/main.gd", "scripts/cyber_career_ui.gd"}
NATIVE = {"native-1280x720.png": (1280,720), "native-1920x1080.png": (1920,1080)}
SHOTS = {**NATIVE, **{f"{x}.png": (530,900) for x in ("logical-530", "logical-530-keyboard", "logical-530-editor")}}
BAD_LOG = re.compile(r"SCRIPT ERROR|Parse Error|Compile Error|Assertion failed|Failed to load script|^ERROR:", re.M)


def require(ok: bool, message: str) -> None:
    if not ok:
        raise RuntimeError(message)


def digest(path: Path) -> str:
    with path.open("rb") as file:
        return hashlib.file_digest(file, "sha256").hexdigest()


def git(*args: str, cwd: Path = ROOT) -> str:
    return subprocess.check_output(["git", *args], cwd=cwd, text=True, timeout=30).strip()


def png_dimensions(path: Path) -> tuple[int,int]:
    with path.open("rb") as file:
        header = file.read(24)
    require(header.startswith(b"\x89PNG\r\n\x1a\n\x00\x00\x00\rIHDR") and len(header)==24, f"Invalid PNG: {path.name}")
    return struct.unpack(">II", header[16:])


def child_env(base: Path, phase: str) -> dict[str,str]:
    kept = {key: os.environ[key] for key in ("PATH", "LANG", "LC_ALL", "GITHUB_ACTIONS") if key in os.environ}
    for key in ("HOME", "XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME", "XDG_STATE_HOME", "XDG_RUNTIME_DIR"):
        folder = base / phase / key
        folder.mkdir(parents=True, mode=0o700)
        kept[key] = str(folder)
    userdata = Path(kept["XDG_DATA_HOME"]) / "godot/app_userdata/From FACEIT to Legend"
    userdata.mkdir(parents=True, mode=0o700)
    (userdata / "next_round_music.cfg").write_text("[music]\nenabled=false\n", encoding="utf-8")
    return {**kept, "NR_DISABLE_NATIVE":"1", "NR_CUDA_MODE":"off", "LIBGL_ALWAYS_SOFTWARE":"1"}


def logged(label: str, log: Path, args: list[str], env: dict, cwd: Path, timeout: int, manifest: dict) -> str:
    started=time.monotonic()
    print(f"UI_QA: {label} (limit {timeout}s)", flush=True)
    manifest["phases"][label] = {"status": "started", "timeout_seconds": timeout}
    proc: subprocess.Popen | None = None
    reader: threading.Thread | None = None
    with log.open("xb") as stream:
        try:
            proc = subprocess.Popen(args, cwd=cwd, env=env, stdout=subprocess.PIPE,
                                    stderr=subprocess.STDOUT, start_new_session=True)
            def tee():
                assert proc.stdout is not None
                for line in proc.stdout:
                    stream.write(line)
                    stream.flush()
                    print(f"[{label}] " + line.decode("utf-8", "replace").rstrip(), flush=True)
            reader=threading.Thread(target=tee, daemon=True)
            reader.start()
            try:
                code=proc.wait(timeout=timeout)
            except subprocess.TimeoutExpired as exc:
                os.killpg(proc.pid, signal.SIGKILL)
                proc.wait(timeout=5)
                raise RuntimeError(f"{label}: bounded timeout") from exc
        finally:
            if reader is not None:
                reader.join(timeout=3)
            manifest["phases"][label]["seconds"] = round(time.monotonic()-started,3)
    text=log.read_text(encoding="utf-8", errors="replace")
    require(code==0 and not BAD_LOG.search(text), f"{label}: engine error or nonzero exit {code}")
    manifest["phases"][label]["status"]="passed"
    return text


def validate_report(out: Path, strict: bool, text: str) -> dict:
    require("UI_PROGRESS_RESULT " in text, "No verified result from actual menu/slot/career route")
    data=json.loads((out/"probe.json").read_text(encoding="utf-8"))
    require(data["scene"]=="res://scenes/main.tscn" and data["passed"] and data["clock_unchanged"] and data["graphics"] is True,
            "No clean graphical scene evidence or world clock moved")
    require(str(data["display"]).lower()=="x11" and data["renderer"]=="gl_compatibility", "Not X11 / OpenGL compatibility")
    build=data["engine"]
    require([build[key] for key in ("major","minor","patch","status","build")]==[4,8,0,"stable","official"] and
            re.fullmatch(r"6b1d9928d[0-9a-f]{0,31}",str(build.get("hash",""))) is not None,
            "Scene did not report the pinned Godot major/minor/patch/status/build/hash")
    adapter=data["video_adapter"]
    require(adapter["driver"]=="opengl3" and bool(adapter["api_version"]) and
            re.search(r"llvmpipe|softpipe",adapter["name"],re.I) is not None,
            "Scene did not use the private software OpenGL driver")
    require(data["scale_size"]==[2133,1200] and data["scale_factor"]==1.0, "Different shipping scale")
    require(data["mode"]==("candidate" if strict else "baseline observation"), "Unexpected assertions mode")
    by_tag={row["file"]:row for row in data["screenshots"]}
    require(set(by_tag)==set(SHOTS) and len(data["screenshots"])==len(SHOTS), "Missing or repeated frames")
    for key,expected in SHOTS.items():
        path=out/key
        receipt=by_tag[key]
        require(png_dimensions(path)==expected and (receipt["width"],receipt["height"])==expected and
                digest(path)==receipt["sha256"] and receipt["colors"]>=16, f"Mismatched or blank frame {key}")
    sweep=[row for row in data["samples"] if row["stage"]=="logical-sweep"]
    require([i["sample"] for i in sweep]==list(range(20)), "Missing or duplicate logical sweep trials")
    for i,row in enumerate(sweep):
        wanted=[530,900] if i%2==0 else [1680,900]
        require(row["target"]==wanted and row["geometry"]["viewport"]==wanted and row["status"]=="settled",
                "Sample did not reach the exact requested logical size")
    if strict:
        require(all(check["fit"] and check["defects"]==[] and check.get("retained_focus",True) for check in data["checks"]),
                "Candidate lost layout, focus, or content")
    return data


def ms(value: float) -> str:
    return f"{value/1000:.2f}"


def summarize(before: dict, after: dict, out: Path, manifest: dict) -> None:
    phases={"baseline": before, "candidate": after}
    rows=[(variant,i) for variant,data in phases.items() for i in data["samples"] if i["stage"]=="logical-sweep"]
    with (out/"resize-samples.csv").open("w", encoding="utf-8", newline="") as file:
        writer=csv.writer(file)
        writer.writerow(("variant","sample","logical_width","settle_us","longest_frame_us","desk_mounts","horizontal_overflow_logical_px","fit_ok"))
        for variant,i in rows:
            writer.writerow((variant,i["sample"],i["target"][0],i["settle_us"],i["longest_frame_us"],
                             i["desk_mounts"],i["geometry"]["horizontal_overflow"],i["fit_ok"]))
    summary=[]
    for width in (530,1680):
        for variant in phases:
            data=[i for v,i in rows if v==variant and i["target"][0]==width]
            spans=sorted(i["settle_us"] for i in data)
            summary.append({"variant":variant,"width":width,"samples":len(spans),
                            "median_us":statistics.median(spans),"p95_nearest_rank_us":spans[ceil(.95*len(spans))-1],
                            "max_frame_us":max(i["longest_frame_us"] for i in data),
                            "fit_count":sum(bool(i["fit_ok"]) for i in data),"desk_mounts":sum(i["desk_mounts"] for i in data)})
    manifest["resize_summary"]=summary
    limit=max(r["p95_nearest_rank_us"] for r in summary)
    parts=['<svg xmlns="http://www.w3.org/2000/svg" width="1060" height="480" viewBox="0 0 1060 480">',
           '<rect width="1060" height="480" rx="18" fill="#142030"/>']
    def txt(x,y,label,size=18,color="#edf5ff"):
        parts.append(f'<text x="{x}" y="{y}" font-family="Noto Sans,DejaVu Sans,sans-serif" font-size="{size}" fill="{color}">{escape(str(label))}</text>')
    txt(35,47,"Карьера → Прогресс: задержка при изменении ширины",28)
    txt(35,78,"Один Linux / Xvfb / OpenGL · 10 замеров на вариант и ширину · единицы: мс",17,"#acc5dd")
    for ix,r in enumerate(summary):
        y=114+ix*68
        color="#ee9477" if r["variant"]=="baseline" else "#89ddd2"
        txt(37,y+23,f'{r["width"]} px · '+("до" if r["variant"]=="baseline" else "после"),18,color)
        width=670*r["p95_nearest_rank_us"]/max(1,limit)
        parts.append(f'<rect x="210" y="{y}" width="{width:.3f}" height="25" rx="4" fill="{color}"/>')
        txt(220+width,y+19,ms(r["p95_nearest_rank_us"]),16,color)
        txt(210,y+45,f'p50 {ms(r["median_us"])} мс · пересборок {r["desk_mounts"]} · корректная геометрия {r["fit_count"]}/{r["samples"]}',15,"#c9dded")
    txt(35,428,"p95 по ближайшему рангу. Замер: resize → стабильные координаты после отрисовки.",16,"#acc5dd")
    txt(35,456,"5 PNG на вариант. Программный рендер; не показатель FPS Windows или видеокарты игрока.",15,"#acc5dd")
    (out/"resize-comparison.svg").write_text("\n".join(parts+["</svg>"])+"\n", encoding="utf-8")


def review(out: Path, manifest: dict) -> None:
    env=os.environ
    require(env.get("GITHUB_ACTIONS")=="true" and env.get("GITHUB_EVENT_NAME")=="push" and env.get("GITHUB_REF")==REF and
            env.get("GITHUB_REPOSITORY_ID")=="1488523740" and env.get("UI_QA_RUNNER")==env.get("RUNNER_ENVIRONMENT")=="github-hosted" and
            env.get("RUNNER_OS")=="Linux" and platform.system()=="Linux" and
            env.get("RUNNER_ARCH")=="X64" and platform.machine()=="x86_64" and env.get("GITHUB_RUN_ATTEMPT")=="1",
            "Not the one approved branch-only GitHub-hosted Linux run")
    head=env["GITHUB_SHA"]
    manifest.update({"baseline_sha":BASE,"baseline_tree":BASE_TREE,"workflow_sha":head,"engine_expected":ENGINE,
                     "runner":"GitHub-hosted ubuntu-24.04","details":"Xvfb 1920x1080x24, software OpenGL; no live data", 
                     "cpu_arch":platform.machine(),"logical_cpus":os.cpu_count(),"run_id":env["GITHUB_RUN_ID"],
                     "runner_image_os":env.get("ImageOS","unavailable"),"runner_image_version":env.get("ImageVersion","unavailable")})
    require(re.fullmatch(r"[0-9a-f]{40}",head) is not None and git("rev-parse","HEAD")==head and
            git("rev-parse","HEAD^")==REVIEWED and git("rev-parse","HEAD^^")==PREP and
            git("rev-parse","HEAD^^^")==BASE and git("rev-parse",BASE+"^{tree}")==BASE_TREE,
            "Wrong checkout, reviewed preparation chain or base tree")
    require(set(git("diff","--name-only",BASE,head).splitlines())==FILES, "Unexpected change(s) in benchmark branch")
    repair_files={WORKFLOW,f"{PREFIX}/run.py"}
    require(set(git("diff","--name-only",PREP,REVIEWED).splitlines())==repair_files and
            set(git("diff","--name-only",REVIEWED,head).splitlines())==repair_files,
            "The workflow harness repairs must not change the probe or candidate")
    pinned=json.loads((BUNDLE/"input.json").read_text(encoding="utf-8"))
    require(set(pinned["inputs"])=={"candidate.patch","probe.gd"} and all(digest(BUNDLE/name)==check for name,check in pinned["inputs"].items()),
            "Payload digest mismatch")
    require(set(pinned["candidate_blobs"])==PATCH_FILES and re.fullmatch(r"[0-9a-f]{40}",pinned["candidate_tree"]) is not None,
            "Unreviewed production path or invalid tree")
    work=out.parent/"nr-ui-progress-work"
    work.mkdir(mode=0o700)
    before,after=(work/x for x in ("before","after"))
    for folder in (before,after):
        git("worktree","add","--detach",str(folder),BASE)
        fixture=folder/"tests/ui_progress_resize_probe.gd"
        require(not fixture.exists(),"Benchmark must not replace a project test")
        shutil.copyfile(BUNDLE/"probe.gd",fixture)
    patch=BUNDLE/"candidate.patch"
    git("apply","--check","--index","--whitespace=error-all",str(patch),cwd=after)
    git("apply","--index","--whitespace=error-all",str(patch),cwd=after)
    require(set(git("diff","--cached","--name-only",cwd=after).splitlines())==PATCH_FILES,"Candidate package affects unintended paths")
    tree=git("write-tree",cwd=after)
    require(tree==pinned["candidate_tree"] and all(git("hash-object",name,cwd=after)==value for name,value in pinned["candidate_blobs"].items()),
            "Candidate bytes or effective Git tree changed")
    manifest.update({"candidate_tree":tree,"candidate_sha256":pinned["inputs"]["candidate.patch"],"probe_sha256":pinned["inputs"]["probe.gd"]})
    exe=shutil.which("godot")
    xvfb=shutil.which("xvfb-run")
    glx=shutil.which("glxinfo")
    require(bool(exe and xvfb and glx),"Missing trusted Godot/Xvfb/GLX tools")
    measured_exe_sha=digest(Path(exe).resolve(strict=True))
    manifest["engine_binary_sha256"]=measured_exe_sha
    require(measured_exe_sha==ENGINE_SHA256,"Installed Godot binary digest is not the vetted official Linux x86_64 build")
    importer=child_env(work,"env-import")
    distro=subprocess.check_output(["dpkg-query","-W","-f=${binary:Package} ${Version}\n","xvfb","xauth","mesa-utils","libgl1-mesa-dri"],
                                  env=importer,cwd=before,text=True,timeout=10).splitlines()
    require(len(distro)==4,"Cannot identify exact distro Mesa/Xvfb dependencies")
    manifest["display_packages"]=distro
    ver=logged("version",out/"engine.log",[exe,"--version"],importer,before,10,manifest)
    require(ver.strip()==ENGINE,"Not the pinned Godot build")
    xargs=[xvfb,"-a","-s","-screen 0 1920x1080x24 -nolisten tcp"]
    gpu=logged("display",out/"glx.log",xargs+[glx,"-B"],importer,before,12,manifest)
    require("OpenGL renderer string:" in gpu and ("llvmpipe" in gpu.lower() or "softpipe" in gpu.lower()),"No verified software renderer on private Xvfb")
    logged("import",out/"import.log",[exe,"--headless","--audio-driver","Dummy","--path",str(before),"--editor","--import","--quit"],
           importer,before,118,manifest)
    require((before/".godot/imported").is_dir() and not (after/".godot").exists(),"Import cache precondition")
    # This patch changes only two GDScripts, so imported assets are bit-identical.
    shutil.copytree(before/".godot/imported",after/".godot/imported")
    for name in ("uid_cache.bin","global_script_class_cache.cfg"):
        if (before/".godot"/name).is_file(): shutil.copyfile(before/".godot"/name,after/".godot"/name)
    reports={}
    for variant,project in (("baseline",before),("candidate",after)):
        target=out/variant
        target.mkdir()
        user=child_env(work,"env-"+variant)
        command=xargs+[exe,"--display-driver","x11","--rendering-method","gl_compatibility","--rendering-driver","opengl3",
                       "--max-fps","60","--audio-driver","Dummy","--path",str(project),"--script","res://tests/ui_progress_resize_probe.gd"]
        if variant=="candidate": command += ["--","--expect-retained"]
        try:
            trace=logged(variant,target/"play.log",command,user,project,175,manifest)
        finally:
            captures=project/"test-output/ui-progress"
            for name in {*SHOTS,"probe.json"}:
                if (captures/name).is_file(): shutil.copyfile(captures/name,target/name)
        reports[variant]=validate_report(target,variant=="candidate",trace)
        manifest["phases"][variant]["scene_status"]="verified_menu_slot_career_progress"
    baseline,candidate=reports["baseline"],reports["candidate"]
    require(all(baseline[key]==candidate[key] for key in ("engine","renderer","video_adapter","fps_limit","display")),
            "Mixed graphics adapter/driver, engine or frame pacing settings")
    manifest["validated_video_adapter"]=candidate["video_adapter"]
    summarize(baseline,candidate,out,manifest)


def main() -> None:
    out=Path(os.environ["RUNNER_TEMP"])/"nr-ui-progress-ab"
    require(out.is_dir(),"Missing workflow-owned output directory")
    manifest={"status":"failed", "phases":{}}
    try:
        review(out,manifest)
        manifest["status"]="passed"
        print("PASS verified before/after native Career Progress frames", flush=True)
    except Exception as exc:
        manifest["why"]=str(exc)
        raise
    finally:
        manifest["files"]={str(path.relative_to(out)):digest(path) for path in sorted(out.rglob("*")) if path.is_file() and path.name!="manifest.json"}
        (out/"manifest.json").write_text(json.dumps(manifest,ensure_ascii=False,indent=2)+"\n",encoding="utf-8")


if __name__=="__main__":
    main()
