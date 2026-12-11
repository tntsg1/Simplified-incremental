#!/usr/bin/env python3
"""TODO 525: is every piece of expedition text translated?

    python tools/check_run_i18n.py            (G:/audio_library/venv/Scripts/python.exe adds the Traditional check)

1. No Chinese literal in scripts/run/*.gd or scripts/feedback/*.gd is left unwrapped (tools/run_i18n_wrap.py --dry-run).
2. Every expedition key (tools/run_i18n_keys.py) and every classic key (locales/_source.json) is in each catalogue:
   - en, ja, ko, zh_TW are translated;
   - fr, de, es, pt_BR, ru and ar carry at least the English for the expedition.
   English and Korean hold no Chinese characters and no full-width punctuation. Traditional Chinese holds no
   Simplified character (when OpenCC is there to tell). The other six hold no Chinese characters.
Prints every gap and exits 1 when there is one.
"""
import json
import os
import re
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
import run_i18n_keys as K

CJK = re.compile('[\u4e00-\u9fff]')
WIDE = re.compile('[\u3001\u3002\uff08\uff09\uff0c\uff1a\uff1b\u201c\u201d]')
FULL = ['en', 'ja', 'ko', 'zh_TW']
FALLBACK = ['fr', 'de', 'es', 'pt_BR', 'ru', 'ar']
NATIVE = {'中文', '简体中文', '繁體中文', '日本語', '한국어'}   # language names, written in their own language on purpose
TRANSLATE = re.compile(r'(?:TranslationServer\.translate|\btr)\(\s*"((?:[^"\\\n]|\\.)*)"')


def classic_translate_keys():
    # English reads words("中文", "English") pairs as written: only keys looked up through the catalogue need en.json.
    out = []
    for name in sorted(os.listdir(os.path.join(ROOT, 'scripts'))):
        if name.endswith('.gd'):
            for m in TRANSLATE.finditer(open(os.path.join(ROOT, 'scripts', name), encoding='utf-8').read()):
                key = K.unescape(m.group(1))
                if CJK.search(key) and key not in out:
                    out.append(key)
    return out


def main():
    gaps = 0
    wrap = subprocess.run([sys.executable, os.path.join(HERE, 'run_i18n_wrap.py'), '--dry-run'], capture_output=True, text=True, encoding='utf-8')
    left = re.search(r'wrapped (\d+)', wrap.stdout)
    if not left or left.group(1) != '0':
        print('UNWRAPPED literals in the expedition scripts:')
        print(wrap.stdout)
        gaps += 1
    expedition = list(K.keys())
    source = json.load(open(os.path.join(ROOT, 'locales', '_source.json'), encoding='utf-8'))
    try:
        import ast
        import opencc
        to_trad = opencc.OpenCC('s2twp')
        # the term fixes tools/build_zh_tw.py applies after OpenCC
        tree = ast.parse(open(os.path.join(HERE, 'build_zh_tw.py'), encoding='utf-8').read())
        fixes = next(ast.literal_eval(n.value) for n in tree.body if isinstance(n, ast.Assign) and getattr(n.targets[0], 'id', '') == 'FIXES')
        convert = to_trad.convert

        class Trad:
            @staticmethod
            def convert(text):
                out = convert(text)
                for old, new in fixes:
                    out = out.replace(old, new)
                return out
        to_trad = Trad()
    except ImportError:
        to_trad = None
        print('(OpenCC not here: the Traditional Chinese check for Simplified characters is skipped)')
    looked_up = classic_translate_keys()
    for code in FULL + FALLBACK:
        table = json.load(open(os.path.join(ROOT, 'locales', code + '.json'), encoding='utf-8'))
        if code == 'en':
            keys = expedition + [k for k in looked_up if k not in expedition]
        else:
            keys = expedition + ([k for k in source if k not in expedition] if code in FULL else [])
        keys = [k for k in keys if k not in NATIVE]
        missing, chinese, simplified = [], [], []
        for key in keys:
            if key not in table:
                missing.append(key)
                continue
            text = table[key]
            if code in ('en', 'ko') + tuple(FALLBACK) and (CJK.search(text) or (code != 'ja' and WIDE.search(text))):
                chinese.append((key, text))
            if code == 'zh_TW' and to_trad is not None and text == key and to_trad.convert(key) != key:
                simplified.append((key, text, to_trad.convert(key)))   # left as the Simplified source
        for key in missing[:40]:
            print(code, 'MISSING', json.dumps(key, ensure_ascii=False))
        for key, text in chinese[:40]:
            print(code, 'CHINESE LEFT', json.dumps(key, ensure_ascii=False), '->', json.dumps(text, ensure_ascii=False))
        for key, text, fixed in simplified[:40]:
            print(code, 'SIMPLIFIED', json.dumps(text, ensure_ascii=False), '->', json.dumps(fixed, ensure_ascii=False))
        print('%-6s keys %4d  missing %3d  chinese %3d  simplified %3d' % (code, len(keys), len(missing), len(chinese), len(simplified)))
        gaps += len(missing) + len(chinese) + len(simplified)
    print('I18N_RESULT gaps=%d' % gaps)
    sys.exit(1 if gaps else 0)


if __name__ == '__main__':
    main()
