#!/usr/bin/env python3
"""Verify exact outputs and turn the observed local measurements into a chart."""
from __future__ import annotations

import csv
import hashlib
import html
import json
import re
import statistics
import sys
from pathlib import Path

source, out = map(Path, sys.argv[1:])
screens = ("raw-b1","raw-c1","raw-c2","raw-b2","import-b","import-c")
rows = {}
for name in screens:
    raw=(source/name/"runtime.log").read_bytes()
    text=raw.decode()
    assert not re.search(r"^(SCRIPT ERROR|ERROR|WARNING):",text,re.M), name
    assert text.count("ASSET_PROBE_COMPLETE ")==1, name
    results={p["phase"]:p for p in (json.loads(l.removeprefix("ASSET_PHASE ")) for l in text.splitlines() if l.startswith("ASSET_PHASE "))}
    assert all(t["readback"] and len(t["pixels_sha256"])==64 for phase in results.values() for t in phase["textures"].values())
    row=results["map_optional_after_art"]
    before=row["memory_before"]
    after=row["memory_after"]
    warm=results["map_warm"]
    rows[name] = {
        "mode": "исходники WebP" if name.startswith("raw") else "только импорт .ctex",
        "revision": "до" if "-b" in name else "после",
        "mirage_us": row["samples_us"][0], "ancient_us": row["samples_us"][1],
        "pair_total_us": sum(row["samples_us"]),
        "warm_map_median_us": statistics.median(warm["samples_us"]),
        "additional_cache_entries":after["avatar_card"]["entries"]-before["avatar_card"]["entries"],
        "additional_estimated_cache_bytes":after["avatar_card"]["estimated_bytes"]-before["avatar_card"]["estimated_bytes"],
        "engine_static_delta_bytes":after["engine_static"]-before["engine_static"],
        "process_rss_delta_bytes":after["process"]["VmRSS"]-before["process"]["VmRSS"],
        "log_sha256":hashlib.sha256(raw).hexdigest(),
        "_signatures":{p:r["textures"] for p,r in results.items()},
    }

for baseline,candidate in (("raw-b1","raw-c1"),("raw-b2","raw-c2"),("import-b","import-c")):
    signatures=rows[baseline]["_signatures"]
    assert signatures==rows[candidate]["_signatures"]
    assert sum(map(len,signatures.values()))==97
for name in ("raw-regression","import-regression"):
    text=(source/name/"runtime.log").read_text()
    assert not re.search(r"^(SCRIPT ERROR|ERROR|WARNING):",text,re.M)
    assert "PASS: one texture per bundled map photograph" in text
out.mkdir(parents=True,exist_ok=False)
with (out/"map-asset-metrics.csv").open("w",encoding="utf-8",newline="") as fd:
    cols=["trial"]+[k for k in rows["raw-b1"] if not k.startswith("_")]
    writer=csv.DictWriter(fd,cols)
    writer.writeheader()
    for name,row in rows.items():
        writer.writerow({"trial":name,**{k:v for k,v in row.items() if not k.startswith("_")}})

parts=['<svg xmlns="http://www.w3.org/2000/svg" width="1060" height="680" viewBox="0 0 1060 680">']
def box(x,y,w,h,fill,rx=0):
    parts.append(f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{rx}" fill="{fill}"/>')
def label(x,y,content,size=18,color="#EDF3F9",bold=False,anchor="start"):
    w=700 if bold else 400
    parts.append(f'<text x="{x}" y="{y}" font-family="Noto Sans" font-size="{size}" fill="{color}" font-weight="{w}" text-anchor="{anchor}">{html.escape(content)}</text>')
def fmt(value,nd=3):
    return f"{value:.{nd}f}".replace(".",",")

box(0,0,1060,680,"#0E141B")
box(28,27,6,43,"#FA8A55",3)
label(48,58,"Один снимок карты на два экрана",31,bold=True)
label(30,91,"FROM FACEIT TO LEGEND   /   Облачный A/B · Godot 4.8 headless · Mirage и Ancient",16,"#A7B8C8")

box(29,114,1002,267,"#17212D",18)
label(53,150,"Повторное открытие двух изображений из исходников",21,bold=True)
label(53,176,"Время синхронных вызовов, мс · по два прогона на вариант",15,"#A9BBCD")
before=[rows[t]["pair_total_us"]/1000 for t in ("raw-b1","raw-b2")]
after=[rows[t]["pair_total_us"]/1000 for t in ("raw-c1","raw-c2")]
for yy,obs,name,color in [(216,before,"До","#FA8A55"),(275,after,"После","#66E1C5")]:
    label(52,yy+13,name,17,"#EDF3F9",True)
    x=165
    scale=6.7
    box(x,yy,670,20,"#233244",9)
    m=statistics.mean(obs)
    box(x,yy,max(2,m*scale),20,color,5)
    lo,hi=min(obs),max(obs)
    parts.append(f'<path d="M {x+lo*scale} {yy+24} H {x+hi*scale}" stroke="{color}" stroke-width="2"/>')
    label(1003,yy+16,f"{fmt(lo)}–{fmt(hi)} мс",18,color,True,"end")
for step in range(0,101,20):
    x=165+step*6.7
    label(x,330,str(step),13,"#9DB1C5",False,"middle")
label(52,358,"В релизоподобном пути через импорт .ctex повтор и раньше был быстрым.",15,"#9DB1C5")

box(29,398,472,174,"#17212D",18)
label(52,430,"Кэш после перехода",21,bold=True)
estimated=rows["raw-b1"]["additional_estimated_cache_bytes"]/(1024**2)
label(52,472,f"+{fmt(estimated,2)} → +0 МиБ",29,"#66E1C5",True)
label(52,503,"Лишний расчётный вес исчез и у WebP, и у .ctex.",14,"#A9BBCD")
label(52,529,"Это оценка LRU, не объём видеопамяти.",14,"#A9BBCD")
box(519,398,512,174,"#17212D",18)
label(542,430,"Импортированные текстуры",21,bold=True)
label(542,472,f"{rows['import-b']['pair_total_us']} → {rows['import-c']['pair_total_us']} мкс",29,"#EDF3F9",True)
label(542,503,"Один замер: системный кэш уже делил ресурс.",14,"#A9BBCD")
label(542,529,"Заметного ускорения релизного пути не заявляем.",14,"#A9BBCD")
label(29,618,"Пиксели, размер, формат, alpha и мип-карты: 97/97 подписей совпали в каждой паре.",16,"#66E1C5",True)
label(29,648,"Это вызовы загрузчиков без 3D-окна. FPS, GPU-передача и VRAM не измерялись.",15,"#A9BBCD")
parts.append("</svg>")
(out/"FTL-map-cache-bench.svg").write_text("\n".join(parts)+"\n",encoding="utf-8")
