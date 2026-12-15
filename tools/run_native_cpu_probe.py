#!/usr/bin/env python3
"""Compare current C++ combat to a frozen reference, without changing game files."""
import argparse
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "experiments/native_core"
ENGINE = "4.8.stable.official.6b1d9928d"


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--godot", type=Path, required=True)
    p.add_argument("--reference", type=Path, required=True, help="Unmodified native_round.cpp from the pinned reference")
    p.add_argument("--logs", type=Path, required=True)
    p.add_argument("--optimization", choices=("portable", "lto", "pgo"), default="portable")
    a = p.parse_args()
    godot = a.godot.resolve(strict=True)
    if subprocess.check_output([godot, "--version"], text=True).strip() != ENGINE:
        raise SystemExit("Unverified engine ABI")
    logs = a.logs.resolve()
    logs.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="nr-cpu-probe-") as temp:
        root = Path(temp)
        project = root / "project"
        project.mkdir()
        env = dict(os.environ, XDG_DATA_HOME=str(root / "user"), GODOT_SILENCE_ROOT_WARNING="1", NR_NATIVE_FORCE_SCALAR="0")
        def run(cmd, name, timeout=120):
            result = subprocess.run([str(x) for x in cmd], cwd=root, env=env, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=timeout)
            (logs / name).write_text(result.stdout, encoding="utf-8")
            if result.returncode or any(x in result.stdout for x in ("SCRIPT ERROR:", "Parse Error:", "Assertion failed", "Failed to load script")):
                raise RuntimeError(result.stdout[-10000:])
            return result.stdout
        run([godot, "--headless", "--dump-gdextension-interface"], "interface.log")
        original = a.reference.read_text(encoding="utf-8")
        (root / "reference.cpp").write_text(original.replace("NRNativeRoundV1", "NRNativeRoundRef").replace("nr_native_round_init", "nr_native_ref_init"), encoding="utf-8")
        flags = ["g++", "-std=c++17", "-O3", "-march=x86-64", "-mtune=generic", "-Wall", "-Wextra", "-Werror", "-fPIC", "-shared", "-pthread", "-fno-fast-math", "-ffp-contract=off", "-I", root]
        windows = os.name == "nt"
        suffix = ".dll" if windows else ".so"
        platform = "windows" if windows else "linux"
        if windows:
            flags.remove("-fPIC")
            flags.append("-static")
            env.update(APPDATA=str(root / "roaming"), LOCALAPPDATA=str(root / "local"))
        run([*flags, root / "reference.cpp", "-o", project / ("libreference" + suffix)], "build-reference.log")
        native = project / ("libnative" + suffix)
        if a.optimization != "portable": flags.append("-flto")
        profile = root / "profile"
        def build(extra, name):
            run([*flags, *extra, SOURCE / "native_round.cpp", "-o", native], name)
        build([f"-fprofile-generate={profile}", "-fprofile-update=atomic"] if a.optimization == "pgo" else [], "build.log")
        (project / "project.godot").write_text('config_version=5\n[application]\nconfig/name="NativeCPUProbe"\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n')
        for name, symbol in (("reference", "nr_native_ref_init"), ("native", "nr_native_round_init")):
            (project / (name + ".gdextension")).write_text(f'[configuration]\nentry_symbol="{symbol}"\ncompatibility_minimum="4.7"\n[libraries]\n{platform}.x86_64="res://lib{name}{suffix}"\n')
        (project / ".godot").mkdir()
        (project / ".godot/extension_list.cfg").write_text("res://reference.gdextension\nres://native.gdextension\n")
        shutil.copyfile(SOURCE / "round_cpu_probe.gd.txt", project / "probe.gd")
        def check(name):
            text = run([godot, "--headless", "--path", project, "--script", "res://probe.gd"], name)
            if "PASS exact V1-V4 rounds=12000" not in text: raise RuntimeError("Missing parity marker")
            print(text, end="")
        if a.optimization == "pgo":
            check("profile.log")
            build([f"-fprofile-use={profile}", "-fprofile-correction", "-fprofile-partial-training"], "build-pgo.log")
        check("auto.log")
        env["NR_NATIVE_FORCE_SCALAR"] = "1"
        check("scalar.log")
    print("PASS portable native round probe")


if __name__ == "__main__":
    main()
