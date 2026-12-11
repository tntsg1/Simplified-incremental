#!/usr/bin/env python3
"""TODO 525: every text key the expedition can ask the translation catalogue for.

    python tools/run_i18n_keys.py [--missing LOCALE]

Keys are the Chinese literals of scripts/run/*.gd and scripts/feedback/*.gd (wrapped in D.t / L.t, or in the
*_ZH text tables), the boss skill names the expedition replays (combat.gd SKILL_NAMES) and the classic notices it
filters. With --missing en it lists the keys locales/en.json does not have yet (one per line, JSON strings).
"""
import glob
import json
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
import copy_lib as L

SKIP_FUNCS = {('scripts/feedback/feedback_hub.gd', 'log_tail')}
SKIP_LITERALS = {'防线恢复', '防线突破', '尺度跃迁', '余晖'}
PUNCT = re.compile('[　-〿＀-￯]')
EXTRA = ['挑战完成 · 余晖奖励已结算', '尺度跃迁 · 下一防御阶段：', '防线突破 · 资金、升级和武器全部保留', '第 %d 波已完成 · 防线恢复完毕']


def unescape(raw):
    out = []
    i = 0
    while i < len(raw):
        c = raw[i]
        if c == '\\' and i + 1 < len(raw):
            n = raw[i + 1]
            out.append({'n': '\n', 't': '\t', '"': '"', "'": "'", '\\': '\\'}.get(n, '\\' + n))
            i += 2
            continue
        out.append(c)
        i += 1
    return ''.join(out)


def keys():
    found = {}
    lit = re.compile(r'(?<![A-Za-z_])"((?:[^"\\\n]|\\.)*)"')
    for path in sorted(glob.glob(os.path.join(ROOT, 'scripts', 'run', '*.gd')) + glob.glob(os.path.join(ROOT, 'scripts', 'feedback', '*.gd'))):
        rel = os.path.relpath(path, ROOT).replace('\\', '/')
        src = open(path, encoding='utf-8').read()
        for it in L.scan_source(src):
            if (rel, it['func']) in SKIP_FUNCS or it['raw'] in SKIP_LITERALS or L.is_logic(it):
                continue
            found.setdefault(unescape(it['raw']), rel)
        # punctuation-only strings read through D.t / L.t (the scanner looks for Chinese characters only)
        for m in re.finditer(r'\b[DL]?\.?t\(\s*"((?:[^"\\\n]|\\.)*)"\s*\)', src):
            text = unescape(m.group(1))
            if PUNCT.search(text):
                found.setdefault(text, rel)
    combat = open(os.path.join(ROOT, 'scripts', 'combat.gd'), encoding='utf-8').read()
    names = re.search(r'const SKILL_NAMES: Dictionary = \{(.*?)\}', combat, re.S).group(1)
    for m in lit.finditer(names):
        if re.search('[一-鿿]', m.group(1)):
            found.setdefault(unescape(m.group(1)), 'scripts/combat.gd')
    for text in EXTRA:
        found.setdefault(text, 'scripts/run/run_main.gd')
    return found


def main():
    found = keys()
    if '--missing' in sys.argv:
        code = sys.argv[sys.argv.index('--missing') + 1]
        have = json.load(open(os.path.join(ROOT, 'locales', code + '.json'), encoding='utf-8'))
        for key, where in found.items():
            if key not in have:
                print(json.dumps(key, ensure_ascii=False), '\t', where)
        return
    print(len(found), 'keys')


if __name__ == '__main__':
    main()
