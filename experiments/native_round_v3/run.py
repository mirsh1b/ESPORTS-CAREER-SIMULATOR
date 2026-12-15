#!/usr/bin/env python3
"""Linux and Windows x86_64 opt-in GDExtension experiment; never edits the input checkout."""
import argparse
import json
import os
import platform
import re
import shutil
import subprocess
import tempfile
from pathlib import Path

from patch_round import patch_round

HERE = Path(__file__).resolve().parent
DESCRIPTOR = '''[configuration]
entry_symbol = "next_round_match_kernel_init"
compatibility_minimum = "4.7"
reloadable = false
[libraries]
linux.debug.x86_64 = "res://libmatch_kernel.so"
linux.release.x86_64 = "res://libmatch_kernel.so"
windows.debug.x86_64 = "res://libmatch_kernel.dll"
windows.release.x86_64 = "res://libmatch_kernel.dll"
'''


def run(cmd, cwd, env, timeout, log):
    p = subprocess.run([str(x) for x in cmd], cwd=cwd, env=env, text=True,
                       stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=timeout)
    log.write_text(p.stdout, encoding="utf-8")
    if p.returncode or re.search(r"SCRIPT ERROR:|Parse Error:|Compile Error:|Failed to load script|Native (power|duel|combat) rejected", p.stdout):
        print(p.stdout[-12000:])
        raise RuntimeError(f"Command failed: {cmd}; see {log}")
    return p.stdout


def verify_api(path):
    api = json.loads(path.read_text(encoding="utf-8"))
    h = api["header"]
    if (h["version_major"], h["version_minor"], h["version_patch"], h["precision"]) != (4, 7, 2, "single"):
        raise RuntimeError("Only the tested Godot 4.7.2 single-precision ABI is accepted")
    sizes = next(x["sizes"] for x in api["builtin_class_sizes"] if x["build_configuration"] == "float_64")
    sizes = {x["name"]: x["size"] for x in sizes}
    if any(sizes[n]!=16 for n in ("PackedFloat64Array","PackedInt32Array","PackedInt64Array")) or sizes["String"] != 8 or sizes["StringName"] != 8 or sizes["float"] != 8 or sizes["int"] != 8:
        raise RuntimeError("Godot built-in ABI changed")
    for name in ("PackedFloat64Array", "PackedInt32Array", "PackedInt64Array"):
        klass = next(x for x in api["builtin_classes"] if x["name"] == name)
        if next(m["hash"] for m in klass["methods"] if m["name"] == "size") != 3173160232:
            raise RuntimeError("Packed-array method ABI changed")
    for name, expected in (("exp",2140049587),("snappedf",92296394)):
        if next(m["hash"] for m in api["utility_functions"] if m["name"] == name) != expected:
            raise RuntimeError(f"Godot utility ABI changed: {name}")
    for cls, methods in (("RandomNumberGenerator", {"randf":191475506,"randi_range":50157827,"get_state":3905245786,"set_state":1286410249}),("WorkerThreadPool",{"wait_for_group_task_completion":1286410249})):
        found={m["name"]:m.get("hash") for m in next(c for c in api["classes"] if c["name"]==cls)["methods"]}
        if any(found.get(name)!=value for name,value in methods.items()):
            raise RuntimeError(f"Godot method ABI changed: {cls}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", required=True, type=Path)
    parser.add_argument("--project", type=Path, default=HERE.parent.parent)
    parser.add_argument("--logs", type=Path, required=True)
    parser.add_argument("--optimization", choices=("portable", "lto", "pgo"), default="portable")
    args = parser.parse_args()
    if platform.system() not in ("Linux", "Windows") or platform.machine() not in ("x86_64", "AMD64"):
        raise SystemExit("The native experiment requires Linux or Windows x86_64")
    godot = args.godot.resolve(strict=True)
    project = args.project.resolve(strict=True)
    logs = args.logs.resolve()
    if logs == project or project in logs.parents:
        raise SystemExit("Keep experiment logs outside the input checkout")
    logs.mkdir(parents=True, exist_ok=True)
    generated = patch_round((project / "scripts/match_simulator.gd").read_text(encoding="utf-8"))
    with tempfile.TemporaryDirectory(prefix="nr-native-match-") as temp:
        work = Path(temp)
        clone = work / "project"
        env = os.environ.copy()
        for key in ("XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME"):
            env[key] = str(work / key.lower())
            Path(env[key]).mkdir()
        env["GODOT_SILENCE_ROOT_WARNING"] = "1"
        # Do not touch the user's game, .godot cache, or real career saves.
        shutil.copytree(project, clone, ignore=shutil.ignore_patterns(".git", ".godot", "__pycache__", "builds", "test-output", "libmatch_kernel.so", "libmatch_kernel.dll", "native_match_kernel.gdextension", "native_match_kernel.gdextension.uid"))
        run([godot, "--headless", "--dump-gdextension-interface"], work, env, 60, logs / "interface.log")
        run([godot, "--headless", "--dump-extension-api"], work, env, 60, logs / "api.log")
        verify_api(work / "extension_api.json")
        flags = ["g++", "-std=c++17", "-O3", "-march=x86-64", "-mtune=generic", "-Wall", "-Wextra", "-Werror", "-fPIC", "-shared", "-pthread", "-fno-fast-math", "-ffp-contract=off", "-fvisibility=hidden", "-I", work]
        library = "libmatch_kernel.so"
        if os.name == "nt":
            library = "libmatch_kernel.dll"
            flags.remove("-fPIC")
            flags.remove("-fvisibility=hidden")
            flags.append("-static")
            env.update(APPDATA=str(work / "roaming"), LOCALAPPDATA=str(work / "local"))
        if args.optimization != "portable": flags.append("-flto")
        profile = work / "profile"
        def build(extra, name):
            run([*flags, *extra, HERE / "kernel.cpp", "-o", clone / library], work, env, 120, logs / name)
        env["NR_NATIVE_FORCE_SCALAR"] = "0"
        build([f"-fprofile-generate={profile}", "-fprofile-update=atomic"] if args.optimization == "pgo" else [], "build.log")
        (clone / "native_match_kernel.gdextension").write_text(DESCRIPTOR, encoding="utf-8")
        (clone / "tests/native_round_engine.gd").write_text(generated, encoding="utf-8")
        shutil.copyfile(HERE / "match_probe.gd", clone / "tests/native_match_probe.gd")
        shutil.copyfile(HERE / "power_probe.gd", clone / "tests/native_power_probe.gd")
        shutil.copyfile(HERE / "batch_bench.gd", clone / "tests/native_batch_bench.gd")
        run([godot, "--headless", "--editor", "--path", clone, "--import", "--quit"], work, env, 300, logs / "import.log")
        def check(script, marker, suffix):
            output = run([godot, "--headless", "--path", clone, "--script", "res://tests/" + script], work, env, 240, logs / (script + suffix + ".log"))
            if marker not in output:
                raise RuntimeError(f"Missing success marker for {script}")
            print(output)
        if args.optimization == "pgo":
            check("native_match_probe.gd", "PASS: exact full results", "-profile")
            build([f"-fprofile-use={profile}", "-fprofile-correction", "-fprofile-partial-training"], "build-pgo.log")
        check("native_power_probe.gd", "PASS 4096 exact power values", "")
        check("native_match_probe.gd", "PASS: exact full results", "-auto")
        check("native_batch_bench.gd", "PASS 128-room exact round batch", "")
        env["NR_NATIVE_FORCE_SCALAR"] = "1"
        check("native_match_probe.gd", "PASS: exact full results", "-scalar")
    print("PASS: isolated native match experiment; input checkout unchanged")


if __name__ == "__main__":
    main()
