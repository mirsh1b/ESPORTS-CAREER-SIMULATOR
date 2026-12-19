"""One interactive Stable window on an approved Linux stand; no gameplay automation."""
import argparse
import hashlib
from http.client import HTTPException
import json
import os
from pathlib import Path
import re
import shutil
import signal
import subprocess
import sys
import tempfile
from urllib.request import Request, urlopen

from published_queue_policy import published_sha

REPO = "mirsh1b/ESPORTS-CAREER-SIMULATOR"
LATEST = f"https://api.github.com/repos/{REPO}/releases/latest"
DOWNLOAD = f"https://github.com/{REPO}/releases/download"
ENGINE = "4.8.stable.official.6b1d9928d"
PACK = "NextRound.pck"


def metadata(url):
    request = Request(url, headers={"Cache-Control": "no-cache", "User-Agent": "FTL-stand"})
    with urlopen(request, timeout=15) as result:
        raw = result.read(2_000_001)
    if len(raw) > 2_000_000:
        raise ValueError("Слишком большой ответ GitHub.")
    return json.loads(raw)


def stable():
    release = metadata(LATEST)
    tag = release["tag_name"]
    if not re.fullmatch(r"nr-game-[a-f0-9]{40}", tag):
        raise ValueError("Latest не указывает на игровой релиз.")
    manifest = metadata(f"{DOWNLOAD}/{tag}/manifest.json")
    sha = published_sha(release, manifest)
    number = manifest.get("stable_number")
    if (not sha or manifest.get("channel") != "windows-smoke-tested"
            or type(number) is not int or number < 1):
        raise ValueError("Публикация Stable не подтверждена.")
    pack = manifest["files"][PACK]
    return sha, number, pack["size"], pack["sha256"]


def local_display():
    display = os.environ.get("DISPLAY", "")
    print(f"DISPLAY={display or 'нет'}; запрос: X11 / gl_compatibility")
    if not re.fullmatch(r":[0-9]+(?:\.[0-9]+)?", display):
        raise ValueError("Нужен готовый локальный X11/Xwayland на выделенном стенде. Рендер не подтверждён.")
    return display


def stand(root, display):
    # Only inherit the stand's display access, never launcher flags, profiles or save paths.
    env = {"DISPLAY": display, "PATH": os.defpath, "LANG": "C.UTF-8"}
    if os.environ.get("XAUTHORITY"):
        env["XAUTHORITY"] = os.environ["XAUTHORITY"]
    for key in ("HOME", "XDG_DATA_HOME", "XDG_CACHE_HOME", "XDG_CONFIG_HOME",
                "XDG_STATE_HOME", "XDG_RUNTIME_DIR", "TMPDIR"):
        path = root / key
        path.mkdir(mode=0o700)
        env[key] = str(path)
    output = subprocess.check_output(["glxinfo", "-B"], cwd=root, env=env, text=True, timeout=10)
    renderer = re.search(r"OpenGL renderer string: (.+)", output)
    versions = re.findall(r"OpenGL (?:core profile )?version string: (\d+)\.(\d+)", output)
    if not renderer or not versions:
        raise ValueError("Не удалось определить рендер и версию OpenGL.")
    major, minor = max((int(a), int(b)) for a, b in versions)
    print(f"GLX: {renderer[1]}; OpenGL {major}.{minor}")
    if (major, minor) < (3, 3):
        raise ValueError("Для этого стенда требуется OpenGL 3.3+.")
    if re.search(r"llvmpipe|softpipe|swrast|swiftshader|software rasterizer|Accelerated: no", output, re.I):
        print("Программный рендер: только интерфейс, не замер производительности GPU.")
    return env


def verify_pack(source, target, size, digest):
    if not source.is_file() or source.stat().st_size != size:
        raise ValueError("Нужен обычный файл PCK точного размера текущего Stable.")
    shutil.copyfile(source, target)
    with target.open("rb") as stream:
        if hashlib.file_digest(stream, "sha256").hexdigest() != digest:
            raise ValueError("SHA-256 изолированной копии PCK не совпадает с текущим Stable.")


def main():
    parser = argparse.ArgumentParser(description=__doc__, allow_abbrev=False)
    parser.add_argument("--godot", default="godot", help="Установленный официальный Godot 4.8")
    parser.add_argument("--pack", type=Path, help="Локальный PCK из текущего Stable")
    parser.add_argument("--run-once", metavar="SHA", help="Только по отдельному запросу владельца")
    parser.add_argument("--seconds", type=int, help="Лимит всего процесса Godot, 1–900 секунд")
    args = parser.parse_args()
    if sys.version_info < (3, 11):
        parser.error("Требуется Python 3.11+.")
    if sys.platform != "linux" or os.environ.get("CI") or os.environ.get("GITHUB_ACTIONS"):
        parser.error("Только выделенный интерактивный Linux-стенд, не CI.")
    if args.run_once is not None:
        if not (args.pack and args.seconds and 1 <= args.seconds <= 900
                and re.fullmatch(r"[a-f0-9]{40}", args.run_once)):
            parser.error("Нужны --run-once <полный SHA> --pack <путь> --seconds <1–900>.")
    elif args.seconds is not None:
        parser.error("Лимит задают только для --run-once.")

    display = local_display()
    with tempfile.TemporaryDirectory(prefix="ftl-stand-", dir="/tmp") as directory:
        root = Path(directory)
        env = stand(root, display)
        engine = shutil.which(args.godot)
        if not engine:
            raise ValueError("Укажите --godot /путь/к/движку.")
        engine = str(Path(engine).resolve(strict=True))
        version = subprocess.check_output([engine, "--version"], cwd=root, env=env, text=True, timeout=10).strip()
        if version != ENGINE:
            raise ValueError(f"Требуется Godot {ENGINE}, найден {version}.")
        current = stable()
        sha, number, size, digest = current
        print(f"Godot {version}; Stable #{number}: {sha}\n{DOWNLOAD}/nr-game-{sha}/{PACK}\n{size} B; SHA-256 {digest}")
        if args.run_once and args.run_once != sha:
            raise ValueError("Запрошенный SHA не является текущим Stable.")
        target = root / PACK
        if args.pack:
            verify_pack(args.pack, target, size, digest)
            print("Локальная копия PCK совпадает с опубликованным Stable.")
        data = Path(env["XDG_DATA_HOME"])
        if any(data.iterdir()) or not os.access(data, os.W_OK):
            raise ValueError("Нет пустого изолированного каталога данных.")
        print(f"Временный каталог данных: {data}")
        if not args.run_once:
            print("Только preflight. Игра не запускалась." if args.pack else
                  "Только preflight. Локальный PCK не задан и не проверен. Игра не запускалась.")
            return 0
        if stable() != current:
            raise ValueError("Stable сменился во время подготовки. Запуск отменён.")
        print(f"Один запуск {sha}, до {args.seconds} с. Локальные данные временные.", flush=True)
        return subprocess.run([engine, "--main-pack", str(target), "--display-driver", "x11",
                               "--rendering-method", "gl_compatibility"],
                              cwd=root, env=env, timeout=args.seconds).returncode


if __name__ == "__main__":
    # Make a terminal disconnect unwind subprocess.run and its private directory.
    if sys.platform == "linux":
        signal.signal(signal.SIGTERM, signal.default_int_handler)
        signal.signal(signal.SIGHUP, signal.default_int_handler)
    try:
        sys.exit(main())
    except KeyboardInterrupt:
        sys.exit("Сессия прервана, повтор не выполняется.")
    except subprocess.TimeoutExpired:
        sys.exit("Лимит времени исчерпан. Процесс остановлен, повтор не выполняется.")
    except (HTTPException, OSError, ValueError, TypeError, KeyError, AttributeError, subprocess.CalledProcessError) as error:
        sys.exit(f"Остановлено: {error}")
