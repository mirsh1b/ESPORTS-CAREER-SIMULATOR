"""Download the original Steam catalogue images for optional offline packaging."""
import concurrent.futures
import json
import pathlib
import re
import urllib.request

ROOT = pathlib.Path(__file__).resolve().parents[1]
OUT = ROOT / "assets" / "skins"
OUT.mkdir(parents=True, exist_ok=True)

def catalog_items():
    # Read only files included in Godot, in the same order as SOURCE_ITEMS.
    scripts = ROOT / "scripts"
    catalog = (scripts / "skin_catalog.gd").read_text(encoding="utf-8")
    parts = re.findall(r'preload\("res://scripts/(skins/catalog/[0-9_]+\.gd)"\)\.SOURCE_ITEMS', catalog)
    if not parts or len(parts) != catalog.count('.SOURCE_ITEMS'):
        raise ValueError("Missing or unrecognized skin catalog entry")
    for path in parts:
        text = (scripts / path).read_text(encoding="utf-8")
        data = text.split("const SOURCE_ITEMS := ", 1)[1].strip()
        yield from json.loads(re.sub(r",\s*\]$", "]", data))


def fetch(row):
    key = row["id"]
    url = row["image"]
    if not re.fullmatch(r"skin-[a-f0-9]+", key):
        raise ValueError("Invalid skin ID")
    if not re.fullmatch(r"https://community\.akamai\.steamstatic\.com/economy/image/[A-Za-z0-9_-]+", url):
        raise ValueError("Invalid image URL")
    if any((OUT / (key + "." + ext)).is_file() for ext in ("png", "jpg", "webp")):
        return True
    try:
        req = urllib.request.Request(url, headers={"User-Agent": "SkinMarketCatalog/1.0"})
        with urllib.request.urlopen(req, timeout=12) as res:
            data = res.read(2_000_001)
        if len(data) > 2_000_000:
            raise ValueError("oversized image")
        if data.startswith(b"\x89PNG\r\n\x1a\n"): ext = "png"
        elif data.startswith(b"\xff\xd8\xff"): ext = "jpg"
        elif data.startswith(b"RIFF") and data[8:12] == b"WEBP": ext = "webp"
        else: raise ValueError("not a supported image")
        (OUT / (key + "." + ext)).write_bytes(data)
        return True
    except Exception as exc:
        print(f"Optional artwork {key}: {exc}")
        return False

if __name__ == "__main__":
    rows = list(catalog_items())
    with concurrent.futures.ThreadPoolExecutor(max_workers=10) as pool:
        count = sum(pool.map(fetch, rows))
    print(f"Skin artwork available locally: {count}/{len(rows)}")
