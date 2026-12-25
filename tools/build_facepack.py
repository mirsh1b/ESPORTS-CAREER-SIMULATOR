"""Download only explicitly curated, licensed Commons photos into an offline facepack."""
import argparse
import io
import json
import re
import urllib.parse
import urllib.request
from pathlib import Path
from PIL import Image, ImageOps

ROOT = Path(__file__).resolve().parents[1]
AGENT = "EsportsCareerSimulatorPersonalFacepack/1.0 (Wikimedia Commons licensed portrait import)"

def fetch(url, limit):
    request = urllib.request.Request(url, headers={"User-Agent": AGENT})
    with urllib.request.urlopen(request, timeout=30) as response:
        if urllib.parse.urlsplit(response.geturl()).hostname not in ("commons.wikimedia.org", "upload.wikimedia.org", "thumb.wikimedia.org"):
            raise ValueError("Unexpected download host: " + str(urllib.parse.urlsplit(response.geturl()).hostname))
        data = response.read(limit + 1)
        if len(data) > limit:
            raise ValueError("Download exceeds limit")
        return data

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--output", type=Path, required=True, help="Local Godot user data facepack directory")
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    records = json.loads((ROOT / "data/facepack_sources.json").read_text(encoding="utf-8"))
    errors = 0
    for row in records:
        try:
            if not re.fullmatch(r"npc_[0-9]+", row["id"]):
                raise ValueError("Invalid identity")
            query = urllib.parse.urlencode({"action":"query","titles":"File:"+row["file"],"prop":"imageinfo","iiprop":"url","iiurlwidth":768,"format":"json"})
            info = json.loads(fetch("https://commons.wikimedia.org/w/api.php?"+query, 1000000))
            page = next(iter(info["query"]["pages"].values()))
            image = page["imageinfo"][0]
            try:
                raw = fetch(image.get("thumburl", image["url"]), 16000000)
            except (OSError, ValueError):
                raw = fetch(image["url"], 16000000)
            with Image.open(io.BytesIO(raw)) as original:
                original = ImageOps.exif_transpose(original).convert("RGB")
                result = ImageOps.fit(original, (512,512), method=Image.Resampling.LANCZOS, centering=(0.5,0.38))
                target = args.output / (row["id"]+".webp")
                temporary = target.with_suffix(".tmp")
                result.save(temporary, format="WEBP", quality=88)
                temporary.replace(target)
            credit = dict(row, source="https://commons.wikimedia.org/wiki/File:"+urllib.parse.quote(row["file"].replace(" ","_")), modifications="Cropped, resized and converted to WebP")
            (args.output / (row["id"]+".json")).write_text(json.dumps(credit,ensure_ascii=False,indent=2),encoding="utf-8")
            print("OK",row["id"],row["name"])
        except Exception as exc:
            errors += 1
            print("FAILED",row["id"],row["name"],exc)
    return 1 if errors else 0

if __name__ == "__main__":
    raise SystemExit(main())
