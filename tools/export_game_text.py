"""Gather every piece of Chinese text the game can show into one numbered TXT for hand editing.

Reads the translation source, every script and the data files, drops what is only a comment or
developer tooling, and groups the rest by where it comes from. docs/GAME_TEXT.txt is what gets edited;
docs/GAME_TEXT_keys.json holds the original of each number, so edits can be matched back to the game.

Usage: python tools/export_game_text.py
"""
import json
import os
import re

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
HAN = re.compile(r"[一-鿿]")
LITERAL = re.compile(r'"((?:[^"\\\n]|\\.)*)"')
# Only tests and bookkeeping for developers: never on a player's screen.
SKIP_FILES = {"tech_tree_data.gd"}
DEV_WORDS = ("开发：", "开发者", "机关试验场", "原型：", "弹出拉杆", "弹出中微子", "弹出：", "大招冷却", "大招：本章", "无敌：", "上一波", "跳过本波", "击毁 Boss", "上一章", "直达下一章", "（物理）")
GROUPS = [
    ("界面与提示", ("main.gd", "action_dock.gd", "title_screen.gd", "city_tactics.gd", "chapter_select.gd", "field_rigs.gd", "core_lever.gd", "core_forge.gd", "cockpit.gd", "ui_fx.gd", "protocol_ui.gd", "deck_panel.gd")),
    ("防线电路", ("tech_tree.gd",)),
    ("芯片、星图与规则", ("protocol.gd",)),
    ("剧情与结局", ("ending_scene.gd", "campaign.gd")),
]


def clean(text):
    return text.replace("\\n", "\n").replace('\\"', '"').replace("\\\\", "\\")


def strip_comment(line):
    # A # outside a string starts a comment.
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
            return line[:i]
        i += 1
    return line


def wanted(text):
    return bool(HAN.search(text)) and not any(word in text for word in DEV_WORDS)


def main():
    found = {}

    def add(text, where):
        text = clean(text).strip()
        if wanted(text):
            found.setdefault(text, set()).add(where)

    scripts = os.path.join(ROOT, "scripts")
    for name in sorted(os.listdir(scripts)):
        if not name.endswith(".gd") or name in SKIP_FILES:
            continue
        for line in open(os.path.join(scripts, name), encoding="utf-8"):
            for text in LITERAL.findall(strip_comment(line)):
                add(text, name)
    data = os.path.join(ROOT, "data")
    for folder, _, files in os.walk(data):
        for name in files:
            if name.endswith((".tres", ".json")):
                for text in LITERAL.findall(open(os.path.join(folder, name), encoding="utf-8").read()):
                    add(text, "data")
    for item in json.load(open(os.path.join(ROOT, "assets", "achievements", "catalog.json"), encoding="utf-8")):
        add(item["name_zh"], "achievements")
        add(item["description_zh"], "achievements")
    # The catalogue of what is translated knows strings built in ways the patterns above cannot read.
    for text in json.load(open(os.path.join(ROOT, "locales", "en.json"), encoding="utf-8")):
        if not any(text == key for key in found):
            add(text, "other")

    def group_of(places):
        for title, names in GROUPS:
            if places & set(names):
                return title
        if "achievements" in places:
            return "成就"
        if "data" in places:
            return "关卡、武器与升级"
        return "其他"

    order = [title for title, _ in GROUPS] + ["关卡、武器与升级", "成就", "其他"]
    sections = {title: [] for title in order}
    for text, places in found.items():
        sections[group_of(places)].append(text)
    keys = {}
    lines = ["《天穹防线》游戏内全部文字", "改文字时保留每行开头的编号；%s、%d、%.1f 这类占位符要留着，游戏会把数字填进去。", ""]
    number = 0
    for title in order:
        lines.append("【%s】" % title)
        for text in sorted(sections[title]):
            number += 1
            keys[str(number)] = text
            lines.append("%04d  %s" % (number, text.replace("\n", " / ")))
        lines.append("")
    out = os.path.join(ROOT, "docs", "GAME_TEXT.txt")
    open(out, "w", encoding="utf-8", newline="\n").write("\n".join(lines))
    json.dump(keys, open(os.path.join(ROOT, "docs", "GAME_TEXT_keys.json"), "w", encoding="utf-8"), ensure_ascii=False, indent=0)
    print(number, "lines", os.path.getsize(out), "bytes")
    for title in order:
        print(title, len(sections[title]))


main()
