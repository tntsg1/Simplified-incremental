"""Lays out tests/body_codex_shots.gd crops: one sheet per two chapters, a row per body,
columns 0-3 stars. Usage: python tools/body_codex_sheet.py <crop dir> <out dir> <font.ttf>"""
import json, sys
from PIL import Image, ImageDraw, ImageFont

src, out, font_path = sys.argv[1], sys.argv[2], sys.argv[3]
items = json.load(open(f"{src}/manifest.json", encoding="utf-8"))
CELL, LABEL, HEAD = 190, 230, 46
f_big = ImageFont.truetype(font_path, 22)
f_mid = ImageFont.truetype(font_path, 17)
f_small = ImageFont.truetype(font_path, 14)
AMBER, INK, DIM = (255, 201, 77), (236, 236, 230), (150, 150, 145)
for pair in range(5):
    rows = [it for it in items if it["stage"] // 2 == pair]
    if not rows:
        continue  # a partial run (some chapters only) leaves the other sheets as they were
    chapters = sorted({it["stage"] for it in rows})
    h = HEAD + sum(HEAD + sum(CELL + 8 for it in rows if it["stage"] == c) for c in chapters) + 20
    sheet = Image.new("RGB", (LABEL + 4 * (CELL + 8) + 20, h), (14, 14, 14))
    d = ImageDraw.Draw(sheet)
    for i, t in enumerate(["未升星", "1 星", "2 星", "3 星"]):
        d.text((LABEL + i * (CELL + 8) + CELL // 2, 14), t, font=f_mid, fill=AMBER if i else DIM, anchor="mt")
    y = HEAD
    for c in chapters:
        first = next(it for it in rows if it["stage"] == c)
        d.text((16, y + 10), f"第 {c + 1} 章 · {first['chapter']}", font=f_big, fill=AMBER)
        y += HEAD
        for it in [r for r in rows if r["stage"] == c]:
            d.text((16, y + 60), it["weapon"], font=f_mid, fill=INK)
            d.text((16, y + 86), it["name"], font=f_small, fill=DIM)
            d.text((16, y + 108), it["attack"], font=f_small, fill=DIM)
            for n in range(4):
                im = Image.open(f"{src}/s{it['stage']}_k{it['slot']}_star{n}.png").convert("RGB").resize((CELL, CELL))
                sheet.paste(im, (LABEL + n * (CELL + 8), y))
            y += CELL + 8
    sheet.save(f"{out}/天体图鉴_第{pair * 2 + 1}-{pair * 2 + 2}章.png")
    print("sheet", pair, sheet.size)
