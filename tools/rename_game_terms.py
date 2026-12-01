"""Give each thing in the game one name: replace the words below inside every string on screen, in the
scripts, data, scenes and tests, and in the keys of every language's catalogue.

Usage: python tools/rename_game_terms.py
"""
import json
import os
import re

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
LITERAL = re.compile(r'"((?:[^"\\\n]|\\.)*)"')
HAN = re.compile(r"[一-鿿]")
# In this order: the longer form goes first, so nothing is replaced twice.
TERMS = [
    ("主动技能", "终极技能"), ("大招", "终极技能"),
    ("手拉飞轮", "手动飞轮"),
    ("打楔大锤", "重锤"), ("大锤", "重锤"),
    ("弹头贯穿能力", "弹头贯穿"), ("贯穿能力", "弹头贯穿"),
    ("火力范围", "火力覆盖"),
]
WHOLE = {
    "战术建议：切换单发模式，搭配破甲弹或处决效果提高伤害。冰霜叠层可延缓撞击倒计时；持有能量流时，可在它出现时直接释放大招。":
    "战术建议：切换单发模式，搭配破甲弹或处决效果提高伤害。冰霜叠层可延缓撞击倒计时，也可以选择预留能量流，在目标出现时释放。",
}
DAMAGE = re.compile(r"弹头(?<!基础)伤害")  # 弹头基础伤害 itself never matches


def renamed(text):
    text = WHOLE.get(text, text)
    if not HAN.search(text):
        return text
    for old, new in TERMS:
        text = text.replace(old, new)
    return DAMAGE.sub("弹头基础伤害", text)


def swap(match):
    return '"' + renamed(match.group(1)) + '"'


def code_end(line):
    in_string = False
    i = 0
    while i < len(line):
        c = line[i]
        if c == "\\" and in_string:
            i += 2
            continue
        if c == '"':
            in_string = not in_string
        elif c == "#" and not in_string:
            return i
        i += 1
    return len(line)


def main():
    touched = 0
    files = []
    for folder, ext in (("scripts", ".gd"), ("tests", ".gd"), ("data", ".tres"), ("data", ".json"), ("scenes", ".tscn"), ("assets/achievements", ".json")):
        for base, _, names in os.walk(os.path.join(ROOT, folder)):
            files += [os.path.join(base, n) for n in names if n.endswith(ext)]
    for path in sorted(set(files)):
        raw = open(path, encoding="utf-8", newline="").read()
        if path.endswith(".gd"):
            lines = raw.split("\n")
            done = "\n".join(LITERAL.sub(swap, l[:code_end(l)]) + l[code_end(l):] for l in lines)
        else:
            done = LITERAL.sub(swap, raw)
        if done != raw:
            open(path, "w", encoding="utf-8", newline="").write(done)
            touched += 1
    locales = os.path.join(ROOT, "locales")
    for name in os.listdir(locales):
        if name.endswith(".json"):
            path = os.path.join(locales, name)
            data = json.load(open(path, encoding="utf-8"))
            moved = {}
            for key, value in data.items():
                moved.setdefault(renamed(key), value)
            json.dump(moved, open(path, "w", encoding="utf-8", newline="\n"), ensure_ascii=False, indent=1)
    print("files", touched)


main()
