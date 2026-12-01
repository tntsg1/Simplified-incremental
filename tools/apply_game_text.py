"""Write the hand-edited game text (docs/GAME_TEXT_edited.txt, a copy of the Google Doc) back into the game.

Numbers are matched to the originals in docs/GAME_TEXT_keys.json. Every exact string literal in the
scripts, data, scenes and tests is replaced, and so is the key of each language's catalogue, so the other
languages keep their (now older) translations until they are redone. Everything replaced is listed in
docs/GAME_TEXT_applied.json; `--undo` turns it back.

Usage: python tools/apply_game_text.py [--dry] [--undo]
"""
import json
import os
import re
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
EDITED = os.path.join(ROOT, "docs", "GAME_TEXT_edited.txt")
KEYS = os.path.join(ROOT, "docs", "GAME_TEXT_keys.json")
APPLIED = os.path.join(ROOT, "docs", "GAME_TEXT_applied.json")
LITERAL = re.compile(r'"((?:[^"\\\n]|\\.)*)"')
NUMBER = re.compile(r"^(\d{4})\s\s?(.*)$")
# Corrections to the edit: format strings that would break, numbers that would swap, and lines that no
# longer say what the game does.
FIXES = {
    1: "%d 秒内所有武器射速提升 100%%，并附带击穿护盾效果。冷却时间 %d 秒。",
    149: "拉动绳索，将飞轮加速至目标转速。激活后持续 %d 秒，所有武器射速提升 %d%%。约每 %d 秒可发动一次。",
    218: "理论单体伤害 $d / s · 齐射发射器 $l · 最大覆盖成员数 $c",
    274: "战术建议：优先提升弹头伤害与暴击，切换单发模式集中输出。保留大招，在巨型威胁出现时集中释放。",
    271: "战术建议：切换单发模式，搭配破甲弹或处决效果提高伤害。冰霜叠层可延缓撞击倒计时；持有能量流时，可在它出现时直接释放大招。",
    548: "战争债券",  # the edit's name is already another card's
    428: "击毁目标时有 20% 概率触发爆炸，对附近最多 4 个敌人造成范围伤害",
    1236: "毁灭打击 · 随战斗时间及击毁目标持续充能  [Q]",
}
SWAPS = {2: ("04  按 Q 发动已充能的大招, 打开保险按钮发射大招，按 F 切换", "04  按 Q 或点大招按钮，操作弹出的装置发射大招；按 F 切换")}


def clean(text):
    return text.replace("\\n", "\n").replace('\\"', '"').replace("\\\\", "\\")


def escape(text):
    return text.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n")


def parsed():
    out = {}
    current = None
    for line in open(EDITED, encoding="utf-8").read().lstrip("\ufeff").replace("\r\n", "\n").split("\n"):
        hit = NUMBER.match(line)
        if hit:
            current = int(hit.group(1))
            out[current] = hit.group(2)
        elif line.startswith("【"):
            current = None
        elif current and line.strip():
            out[current] += " " + line.strip()
    return out


def lines_back(old, new):
    # The export wrote line breaks as " / ": a text that had them gets them back.
    if "\n" not in old:
        return new
    keep = "\0"
    new = new.replace("×1 / ×2", "×1" + keep + "×2")
    new = new.replace(" /  / ", "\n\n").replace("  /  ", "\n").replace(" / ", "\n")
    return re.sub(r"[ \t]+\n", "\n", new).replace(keep, " / ").strip()


def plan():
    keys = {int(k): v for k, v in json.load(open(KEYS, encoding="utf-8")).items()}
    edited = parsed()
    changes = {}
    for number, old in keys.items():
        new = edited.get(number, old)
        if new.startswith("·") and not old.startswith("·"):
            new = re.sub(r"^·\s*", "", new)  # the edit put a dot on most lines; nothing on screen wants one
        new = re.sub(r"[【].*$", "", new).strip()
        if number in SWAPS:
            new = new.replace(*SWAPS[number])
        new = FIXES.get(number, new)
        new = lines_back(old, new).replace("余辉", "余晖")
        if re.sub(r"\s+", " ", new) != re.sub(r"\s+", " ", old.replace("余辉", "余晖")) or "余辉" in old:
            changes[old] = new
    return changes


def swap_literal(table, hits):
    def swap(match):
        text = clean(match.group(1))
        core = text.strip()
        if core not in table:
            return match.group(0)
        hits.add(core)
        lead = text[:len(text) - len(text.lstrip())]
        tail = text[len(text.rstrip()):]
        return '"' + escape(lead + table[core] + tail) + '"'
    return swap


def code_part(line):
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


def rewrite(path, table, hits, dry):
    raw = open(path, encoding="utf-8", newline="").read()
    swap = swap_literal(table, hits)
    if path.endswith(".gd"):
        out = []
        for line in raw.split("\n"):
            cut = code_part(line)
            out.append(LITERAL.sub(swap, line[:cut]) + line[cut:])
        done = "\n".join(out)
    else:
        done = LITERAL.sub(swap, raw)
    if done != raw:
        if not dry:
            open(path, "w", encoding="utf-8", newline="").write(done)
        return True
    return False


def main():
    dry = "--dry" in sys.argv
    if "--undo" in sys.argv:
        table = {v: k for k, v in json.load(open(APPLIED, encoding="utf-8")).items()}
    else:
        table = plan()
    hits = set()
    files = []
    for folder, ext in (("scripts", ".gd"), ("tests", ".gd"), ("data", ".tres"), ("data", ".json"), ("scenes", ".tscn"), ("assets/achievements", ".json")):
        for base, _, names in os.walk(os.path.join(ROOT, folder)):
            files += [os.path.join(base, n) for n in names if n.endswith(ext)]
    touched = sum(rewrite(path, table, hits, dry) for path in sorted(set(files)))
    catalogues = [os.path.join(ROOT, "locales", n) for n in os.listdir(os.path.join(ROOT, "locales")) if n.endswith(".json")]
    for path in catalogues:
        data = json.load(open(path, encoding="utf-8"))
        moved = {}
        for key, value in data.items():
            core = key.strip()
            if core in table:
                hits.add(core)
                lead = key[:len(key) - len(key.lstrip())]
                tail = key[len(key.rstrip()):]
                moved.setdefault(lead + table[core] + tail, value)
            else:
                moved.setdefault(key, value)
        if not dry:
            json.dump(moved, open(path, "w", encoding="utf-8", newline="\n"), ensure_ascii=False, indent=1)
    missing = [k for k in table if k not in hits]
    print("changes", len(table), "files", touched, "catalogues", len(catalogues), "not found", len(missing))
    for text in missing[:40]:
        print("  NOT FOUND:", text[:70].replace("\n", " / "))
    if not dry and "--undo" not in sys.argv:
        json.dump(table, open(APPLIED, "w", encoding="utf-8", newline="\n"), ensure_ascii=False, indent=0)


main()
