#!/usr/bin/env python3
"""TODO 525: read every piece of expedition text in the player's language.

    python tools/run_i18n_wrap.py [--dry-run]

Every Chinese string literal inside a function of scripts/run/*.gd and scripts/feedback/*.gd is wrapped as
D.t("...") (L.t in scripts without the D alias). Chinese stays the key: locales/game.<code>.translation
holds the other languages. Already wrapped literals, literals the code compares or looks up with, and the
developer-facing feedback report are left alone. Text tables at the top of a script are not touched here:
they are translated copies of their *_ZH originals (run_data.gd relocalize()). Rerun after adding text.
"""
import glob
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
import copy_lib as L

WRAPPED = re.compile(r'(\b[DL]\.t|(?<![\w.])t|\btranslate|\btr|\bwords)\(\s*$')
ALIAS = re.compile(r'^const ([DL]) = preload\("res://scripts/run/run_data.gd"\)', re.M)
# (file, function): strings that are not for the player.
SKIP_FUNCS = {('scripts/feedback/feedback_hub.gd', 'log_tail')}   # the report's header, read by the developer
# (file, literal): compared with what the classic fight says (see the code there).
SKIP_LITERALS = {('scripts/run/run_main.gd', '防线恢复'), ('scripts/run/run_main.gd', '防线突破'),
                 ('scripts/run/run_main.gd', '尺度跃迁'), ('scripts/run/run_main.gd', '余晖'),
                 # the classic's own lines, looked up one by one through TranslationServer.translate(key)
                 ('scripts/run/run_main.gd', '挑战完成 · 余晖奖励已结算'), ('scripts/run/run_main.gd', '尺度跃迁 · 下一防御阶段：'),
                 ('scripts/run/run_main.gd', '防线突破 · 资金、升级和武器全部保留'), ('scripts/run/run_main.gd', '第 %d 波已完成 · 防线恢复完毕')}


def wrap_file(rel, dry):
    path = os.path.join(ROOT, rel)
    raw = open(path, encoding='utf-8', newline='').read()
    alias = ALIAS.search(raw)
    name = alias.group(1) if alias else None
    edits = []
    for it in L.scan_source(raw):
        if it['func'] is None or L.is_logic(it):
            continue
        if (rel, it['func']) in SKIP_FUNCS or (rel, it['raw']) in SKIP_LITERALS:
            continue
        if WRAPPED.search(it['before']):
            continue
        line_start = raw.rfind('\n', 0, it['start']) + 1
        if re.match(r'\s*const\b', raw[line_start:it['start']]):
            print('CONST IN FUNCTION (left):', rel, it['line'], it['raw'][:40])
            continue
        edits.append((it['start'], it['end']))
    if not edits:
        return 0
    own = rel == 'scripts/run/run_data.gd'   # the helper's own script calls it bare
    if name is None and not own:
        name = 'L'
    call = 't(' if own else name + '.t('
    text = raw
    for start, end in sorted(edits, reverse=True):
        text = text[:start] + call + text[start:end] + ')' + text[end:]
    if not alias and not own:
        nl = '\r\n' if '\r\n' in raw else '\n'
        at = re.search(r'^(class_name|extends) [^\r\n]*\r?\n', text, re.M).end()
        text = text[:at] + 'const L = preload("res://scripts/run/run_data.gd")   # (TODO 525: L.t reads text in the player\'s language)' + nl + text[at:]
    if not dry:
        open(path, 'w', encoding='utf-8', newline='').write(text)
    return len(edits)


def main():
    dry = '--dry-run' in sys.argv
    total = 0
    for path in sorted(glob.glob(os.path.join(ROOT, 'scripts', 'run', '*.gd')) + glob.glob(os.path.join(ROOT, 'scripts', 'feedback', '*.gd'))):
        rel = os.path.relpath(path, ROOT).replace('\\', '/')
        n = wrap_file(rel, dry)
        if n:
            print(rel, n)
        total += n
    print('wrapped', total, '(dry run)' if dry else '')


main()
