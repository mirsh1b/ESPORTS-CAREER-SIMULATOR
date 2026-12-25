"""Download the four licensed athlete portraits; build offline square WebP avatars."""
from pathlib import Path
from urllib.request import Request, urlopen
from io import BytesIO
from PIL import Image, ImageOps
import base64
import sys
import time

# Crops are fractions of source width (x, y, side). Keep licenses with the files.
SOURCES = [
 ("npc_900151", "https://upload.wikimedia.org/wikipedia/commons/c/c3/Cristiano_Ronaldo_in_2023.jpg", (.20, .00, .57), "Mehdi Marizad / Fars Media Corporation", "CC BY 4.0", "https://creativecommons.org/licenses/by/4.0/", "https://commons.wikimedia.org/wiki/File:Cristiano_Ronaldo_in_2023.jpg"),
 ("npc_900152", "https://upload.wikimedia.org/wikipedia/commons/c/c8/Lionel_Messi_WC2022.jpg", (.32, .13, .46), "Hossein Zohrevand / Tasnim News Agency", "CC BY 4.0", "https://creativecommons.org/licenses/by/4.0/", "https://commons.wikimedia.org/wiki/File:Lionel_Messi_WC2022.jpg"),
 ("npc_900153", "https://upload.wikimedia.org/wikipedia/commons/2/29/Neymar_2018_(cropped).jpg", (.33, .01, .40), "Balkan Photos", "CC BY-SA 2.0", "https://creativecommons.org/licenses/by-sa/2.0/", "https://commons.wikimedia.org/wiki/File:Neymar_2018_(cropped).jpg"),
 ("npc_900154", "https://upload.wikimedia.org/wikipedia/commons/3/30/LeBron_James,_25_November_2023_02_(cropped_2).jpg", (.24, .00, .49), "Erik Drost", "CC BY 2.0", "https://creativecommons.org/licenses/by/2.0/", "https://commons.wikimedia.org/wiki/File:LeBron_James,_25_November_2023_02_(cropped_2).jpg"),
]
root=Path("assets/characters")
root.mkdir(parents=True,exist_ok=True)
credits=["# Athlete avatar photo credits", "", "Photos cropped to square and resized to 320x320 WebP. No endorsement is implied. Adapted Neymar image is distributed under CC BY-SA 2.0; other images retain their listed licenses.", ""]
preview=Image.new("RGB",(640,640))
for i,(ident,url,box,author,license_name,license_url,page) in enumerate(SOURCES):
    dest=root/(ident+".webp")
    # A truncated cache entry must not permanently poison subsequent exports.
    valid = False
    if dest.is_file():
        try:
            with Image.open(dest) as cached:
                valid = cached.format == "WEBP" and cached.size == (320, 320) and dest.stat().st_size < 200000
                cached.load()
        except (OSError, ValueError):
            valid = False
    if not valid:
        req=Request(url,headers={"User-Agent":"EsportsCareerSimulator/1.0 (licensed avatar asset import; github.com/mirsh1b/ESPORTS-CAREER-SIMULATOR)"})
        for attempt in range(3):
            try:
                with urlopen(req, timeout=60) as response:
                    raw=response.read(12*1024*1024+1)
                break
            except OSError:
                if attempt==2: raise
                time.sleep(3*(attempt+1))
        if len(raw)>12*1024*1024:
            raise ValueError("Oversized source: "+ident)
        with Image.open(BytesIO(raw)) as im:
            im=ImageOps.exif_transpose(im).convert("RGB")
            x,y,side=(round(v*im.width) for v in box)
            assert x>=0 and y>=0 and x+side<=im.width and y+side<=im.height
            im=im.crop((x,y,x+side,y+side)).resize((320,320),Image.Resampling.LANCZOS)
            temporary = dest.with_suffix(".webp.tmp")
            try:
                im.save(temporary,"WEBP",quality=88,method=6)
                with Image.open(temporary) as check:
                    check.load()
                    if check.format != "WEBP" or check.size != (320, 320) or temporary.stat().st_size >= 200000:
                        raise ValueError("Invalid generated portrait: "+ident)
                temporary.replace(dest)
            finally:
                temporary.unlink(missing_ok=True)
    with Image.open(dest) as im:
        assert im.format=="WEBP" and im.size==(320,320)
        preview.paste(im.convert("RGB"),(i%2*320,i//2*320))
    assert dest.stat().st_size<200000
    credits.append(f"- {dest.name}: {author}; {license_name} ({license_url}); source: {page}; cropped and resized.")
    if "--emit-base64" in sys.argv:
        print("AVATAR_B64 "+ident+" "+base64.b64encode(dest.read_bytes()).decode("ascii"),flush=True)
(root/"athlete_photo_credits.txt").write_text("\n".join(credits)+"\n",encoding="utf-8")
Path("test-output").mkdir(exist_ok=True)
preview.save("test-output/athlete-portraits.png")
print("PASS: four local 320x320 licensed athlete photos")
