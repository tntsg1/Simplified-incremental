#!/usr/bin/env python3
"""Write the hand-edited copy (design/文案/*.txt) back into the game's scripts.

    python tools/apply_copy.py [--dry-run] [--strict] [--no-check]
                               [--root DIR] [--copy-dir DIR] [--project DIR] [--godot PATH]

For every key whose text differs from the source text recorded by tools/export_copy.py, the literal is found
in the source (where it was recorded, else by searching for the exact text) and replaced. Files are read and
written as bytes, so CRLF stays CRLF. A key whose original text cannot be found, whose placeholders (%d %s ...)
or \\t or leading/trailing \\n or spaces differ from the original, or that has a stray escape, is reported and
left alone. Texts over their 限 N 字 are reported (and refused with --strict). After writing, every changed
script is checked with `godot --headless --check-only`. --dry-run changes nothing.
"""
import argparse
import glob
import json
import os
import re
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import copy_lib as L

HERE = os.path.dirname(os.path.abspath(__file__))
DEFAULT_ROOT = os.path.dirname(HERE)
MANIFEST = '_manifest.json'
GODOT = os.environ.get('GODOT', 'E:/godot/godot47/Godot_v4.7-stable_win64_console.exe')


def find_literal(src, ref, orig):
    """Where the literal now is: (start, end) or None. Tries the recorded place, then the unique match."""
    q = ref['q']
    target = q + orig + q
    s, e = ref['start'], ref['end']
    if src[s:e] == target:
        return s, e
    hits = []
    pos = src.find(target)
    while pos >= 0:
        hits.append(pos)
        pos = src.find(target, pos + 1)
    if not hits:
        return None
    if len(hits) == 1:
        return hits[0], hits[0] + len(target)
    near = min(hits, key=lambda h: abs(h - s))
    return near, near + len(target)


def read_edits(copy_dir):
    texts = {}
    limits = {}
    for path in sorted(glob.glob(os.path.join(copy_dir, '*.txt'))):
        base = os.path.basename(path)
        if base.startswith('_') or base.lower().startswith('readme'):
            continue
        t, order = L.parse_copy_file(path)
        for k in order:
            texts[k] = t[k][0]
            limits[k] = t[k][1]
    return texts, limits


def run_check(project, root, files, godot):
    bad = []
    for f in files:
        if os.path.abspath(root) == os.path.abspath(project):
            script = 'res://' + f
        else:
            script = os.path.join(root, f).replace('\\', '/')
        try:
            r = subprocess.run([godot, '--headless', '--path', project, '--check-only', '--script', script],
                               capture_output=True, timeout=180)
        except Exception as ex:   # no godot: say so, do not pretend it passed
            bad.append((f, '无法运行 godot：%s' % ex))
            continue
        out = (r.stdout + r.stderr).decode('utf-8', 'replace')
        errs = [ln for ln in out.split('\n') if 'Parse Error' in ln or 'SCRIPT ERROR' in ln]
        if r.returncode != 0 or errs:
            bad.append((f, '; '.join(errs[:3]) or '退出码 %d' % r.returncode))
    return bad


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--root', default=DEFAULT_ROOT)
    ap.add_argument('--copy-dir', default=None)
    ap.add_argument('--project', default=None, help='the Godot project for --check-only (default: --root)')
    ap.add_argument('--godot', default=GODOT)
    ap.add_argument('--dry-run', action='store_true')
    ap.add_argument('--strict', action='store_true', help='refuse texts over their 限 N 字')
    ap.add_argument('--no-check', action='store_true')
    ap.add_argument('--baseline', default=None, help='a copy of design/文案 as it was before the editing: a key whose source text is no longer what the editor started from is a conflict, reported and left alone')
    ap.add_argument('--skip', default='', help='comma-separated keys to leave alone')
    a = ap.parse_args()
    root = os.path.abspath(a.root)
    copy_dir = os.path.abspath(a.copy_dir) if a.copy_dir else os.path.join(root, 'design', '文案')
    project = os.path.abspath(a.project) if a.project else root
    mpath = os.path.join(copy_dir, MANIFEST)
    if not os.path.exists(mpath):
        print('找不到 %s：先运行 python tools/export_copy.py' % mpath)
        return 2
    manifest = json.loads(L.read_text(mpath))
    texts, limits = read_edits(copy_dir)

    unknown = [k for k in texts if k not in manifest]
    skip = set(x.strip() for x in a.skip.split(',') if x.strip())
    baseline = {}
    if a.baseline:
        baseline, _ = read_edits(os.path.abspath(a.baseline))
    conflicts = []    # (key, baseline text, source now, edited text)
    candidates = [k for k in texts if k in manifest and texts[k] != manifest[k]['orig'] and k not in skip]
    for k in list(candidates):
        if k in baseline and baseline[k] != manifest[k]['orig']:
            conflicts.append((k, baseline[k], manifest[k]['orig'], texts[k]))
            candidates.remove(k)
    refused = []      # (key, why)
    over = []         # (key, n, limit)
    mismatch = []     # (key, where)
    plan = {}         # file -> list of (start, end, new literal incl. quotes, key)
    applied = {}      # key -> new text

    sources = {}
    for key in candidates:
        orig = manifest[key]['orig']
        new = texts[key]
        why = L.check_text(orig, new)
        if why:
            refused.append((key, why))
            continue
        n = limits.get(key)
        if n and L.visible_len(new) > n:
            over.append((key, L.visible_len(new), n))
            if a.strict:
                refused.append((key, '超过 限 %d 字（--strict）' % n))
                continue
        found = []
        ok = True
        for ref in manifest[key]['refs']:
            path = os.path.join(root, ref['file'])
            if not os.path.exists(path):
                mismatch.append((key, '%s 不存在' % ref['file']))
                ok = False
                break
            if ref['file'] not in sources:
                sources[ref['file']] = L.read_text(path)
            span = find_literal(sources[ref['file']], ref, orig)
            if span is None:
                mismatch.append((key, '%s:%d 找不到原文' % (ref['file'], ref['line'])))
                ok = False
                break
            q = ref['q']
            found.append((ref['file'], span[0], span[1], q + L.escape_quote(new, q) + q))
        if not ok:
            continue
        for f, s0, e0, lit in found:
            plan.setdefault(f, []).append((s0, e0, lit, key))
        applied[key] = new

    # overlapping replacements would corrupt a file: drop the later key
    for f, reps in plan.items():
        reps.sort()
        for i in range(1, len(reps)):
            if reps[i][0] < reps[i - 1][1]:
                refused.append((reps[i][3], '与另一处替换重叠'))
    changed_files = []
    delta_by_file = {}
    for f, reps in plan.items():
        reps.sort()
        src = sources[f]
        out = []
        pos = 0
        shifts = []        # (old_start, delta_after)
        total = 0
        for s0, e0, lit, key in reps:
            out.append(src[pos:s0])
            out.append(lit)
            pos = e0
            total += len(lit) - (e0 - s0)
            shifts.append((s0, e0, len(lit)))
        out.append(src[pos:])
        delta_by_file[f] = shifts
        if not a.dry_run:
            L.write_text(os.path.join(root, f), ''.join(out))
        changed_files.append(f)

    # keep the manifest's texts in step (positions are only hints; the next export refreshes them)
    if not a.dry_run and applied:
        for key, new in applied.items():
            manifest[key]['orig'] = new
            manifest[key]['text_now'] = new
        L.write_text(mpath, json.dumps(manifest, ensure_ascii=False, indent=1))

    bad = []
    if changed_files and not a.dry_run and not a.no_check:
        bad = run_check(project, root, sorted(changed_files), a.godot)

    refs_n = sum(len(v) for v in plan.values())
    print('%s：改了 %d 条文案（%d 处引用），涉及 %d 个文件' % ('预演（--dry-run，没有写任何文件）' if a.dry_run else '写回完成', len(applied), refs_n, len(changed_files)))
    for f in sorted(changed_files):
        print('  ' + f)
    if over:
        print('超过字数上限 %d 条%s：' % (len(over), '（已拒绝）' if a.strict else '（不加 --strict 就照写，请自己看会不会被裁）'))
        for k, n, lim in over:
            print('  %s  %d > %d' % (k, n, lim))
    if conflicts:
        print('冲突 %d 条（源码文字在你开始改之后又被动过，或键错位；没有动，请对照）：' % len(conflicts))
        for k, b0, cur0, new0 in conflicts:
            print('  %s' % k)
            print('    你开始改的原文：%s' % b0)
            print('    源码现在：%s' % cur0)
            print('    你的文案：%s' % new0)
    if skip:
        print('按 --skip 没有动：%s' % ', '.join(sorted(skip)))
    if refused:
        print('被拒绝 %d 条（没有动）：' % len(refused))
        for k, why in refused:
            print('  %s  %s' % (k, why))
    if mismatch:
        print('原文对不上 %d 条（源码在导出之后被改过？没有动）：' % len(mismatch))
        for k, why in mismatch:
            print('  %s  %s' % (k, why))
    if unknown:
        print('不认识的键 %d 个（键被改过或写错了？没有动）：' % len(unknown))
        for k in unknown[:50]:
            print('  ' + k)
    if changed_files and not a.dry_run:
        if a.no_check:
            print('语法检查：已跳过（--no-check）')
        elif bad:
            print('语法检查：有 %d 个文件没过：' % len(bad))
            for f, why in bad:
                print('  %s  %s' % (f, why))
        else:
            print('语法检查：%d 个文件 godot --check-only 全部通过' % len(changed_files))
        print('提示：写回之后运行一次 python tools/export_copy.py，把位置信息也刷新。')
    return 1 if (bad or refused or mismatch or unknown or conflicts) else 0


if __name__ == '__main__':
    sys.exit(main())
