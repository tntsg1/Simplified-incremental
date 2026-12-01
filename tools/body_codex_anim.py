"""Turns the firing clips from tests/body_anim_shots.gd into animated WebP for the codex page
(TODO 362). Usage: python tools/body_codex_anim.py <clip dir> <out dir>"""
import os, sys
from PIL import Image

src, out = sys.argv[1], sys.argv[2]
os.makedirs(out, exist_ok=True)
total = 0
for name in sorted(os.listdir(src)):
    folder = os.path.join(src, name)
    if not os.path.isdir(folder):
        continue
    frames = [Image.open(os.path.join(folder, f)).convert("RGB").resize((200, 200), Image.LANCZOS)
              for f in sorted(os.listdir(folder)) if f.endswith(".png")]
    if not frames:
        continue
    path = os.path.join(out, name + ".webp")
    # 12 fps, looping; a short hold on the last frame so the loop reads as a new shot.
    durations = [83] * (len(frames) - 1) + [400]
    frames[0].save(path, "WEBP", save_all=True, append_images=frames[1:], duration=durations, loop=0, quality=55, method=4)
    total += os.path.getsize(path)
print(len(os.listdir(out)), "clips,", total // 1024, "KB")
