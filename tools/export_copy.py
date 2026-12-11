#!/usr/bin/env python3
"""Export every piece of text the player reads in the expedition mode into design/文案/*.txt.

    python tools/export_copy.py [--root DIR] [--out DIR] [--dry-run]

One line per text: `key | text`, optionally `| 限 N 字` (the UI is only that wide). The text is exactly what
stands between the quotes in the source (\\n, \\t, %d stay as typed). Run it again whenever text is added:
a key already in the files keeps the text you gave it; only new keys are appended; a key whose source text
changed since the last export is listed in _源码已变更.txt; a key whose source is gone goes to _已失效键.txt.
tools/apply_copy.py writes the files back into the game.
"""
import argparse
import glob
import json
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import copy_lib as L

HERE = os.path.dirname(os.path.abspath(__file__))
DEFAULT_ROOT = os.path.dirname(HERE)
MANIFEST = '_manifest.json'

CATEGORIES = ['武器', '模块', '天体炮', 'Boss规则', 'Boss招式', '成长与解锁', '商店与补给站', '跃迁与发动机',
              '存档与菜单', '结算与提示', '星图与战斗界面', '其他']

PREFIX = {'WEAPONS': 'weapon', 'MODULES': 'module', 'BODY_NAMES': 'body_name', 'BODY_TEXT': 'body_text',
          'BLINDS': 'blind', 'TAGS': 'tag', 'TRAITS': 'trait', 'RULES': 'rule', 'PACKS': 'pack', 'ORDERS': 'order',
          'SCALE_NAMES': 'scale', 'KIND_NAMES': 'kind', 'RARITY_NAMES': 'rarity', 'LOCKS': 'lock', 'PERKS': 'perk',
          'WARN': 'warn'}

# Literals the code compares or searches with although they look like text: never exported.
LOGIC_DENY = {('scripts/run/run_main.gd', '防线恢复'), ('scripts/run/run_main.gd', '防线突破'),
              ('scripts/run/run_main.gd', '尺度跃迁'), ('scripts/run/run_main.gd', '余晖'),
              # (TODO 525: the classic's own lines, looked up to filter them out of the expedition's notices)
              ('scripts/run/run_main.gd', '挑战完成 · 余晖奖励已结算'), ('scripts/run/run_main.gd', '尺度跃迁 · 下一防御阶段：'),
              ('scripts/run/run_main.gd', '防线突破 · 资金、升级和武器全部保留'), ('scripts/run/run_main.gd', '第 %d 波已完成 · 防线恢复完毕')}

# The expedition's additions to classic files (the classic's own text is not exported).
EXTRA_LITERALS = [
    # (file, literal as typed, key, category, note)
    ('scripts/battlefield.gd', '撞击倒计时缩短 %s 秒', 'battlefield.siege_penalty', 'Boss招式', '攻城主炮预警里的提示'),
    ('scripts/title_screen.gd', '远征', 'title.expedition.name', '存档与菜单', '主菜单“远征”入口（英文另有一份，不在此处）'),
    ('scripts/title_screen.gd', '新模式 · 构筑跑团  ↗', 'title.expedition.sub', '存档与菜单', '主菜单“远征”入口的副标题'),
]
# Texts of those literals after they were rewritten through apply_copy (the old manifest may no longer know them).
EXTRA_ALTS = {'title.expedition.sub': ['新模式 · 随机构筑  ↗']}
# Boss skills the expedition added to combat.gd's SKILL_NAMES (the classic's own are not exported).
CLASSIC_KINDS = {'meteor_rain', 'tidal_tear', 'tidal_tear3', 'tidal_shield', 'siege_beam', 'corona', 'summon',
                 'devour', 'magnetic_field'}

# How wide a text may be before the UI clips it or crowds out its neighbour (full-width characters).
# (pattern on the key, characters, why)
LIMITS = [
    (r'^weapon\.[^.]+\.name$', 6, '炮位芯片标题：芯片宽 160，字号 15，标题区约 96 像素'),
    (r'^module\.[^.]+\.name$', 5, '模块芯片标题：芯片宽 150（槽多时更窄），字号 15，标题区约 86 像素'),
    (r'^body_name\.', 4, '天体炮芯片标题：芯片宽 128，字号 15，标题区约 64 像素（截图核对：8 字的“宇宙微波背景冷斑”在电路栏上只露出前 4 字；卡面和三选一上可更长）'),
    (r'^body_text\.', 16, '三选一/换炮的卡：说明一行 240 像素、字号 15；超一行会挤掉下面“单发 N”一行'),
    (r'^(card|main)\.kind\.', 5, '芯片副标题（类型）：字号 13，约 86 像素'),
    (r'^card\.rarity\.', 2, '说明弹窗里标题右侧的稀有度'),
    (r'^module\.(gambler|roulette|lottery|fuse|dice|jackpot)\.text$', 13, '赌博芯片卡面第一行：卡宽约 13 个字，再长会折行挤掉“期望”那一行（TODO 474）'),
    (r'^module\.[^.]+\.expect$', 11, '赌博芯片卡面第二行（前面自动加“期望 ”）：约 15 字一行，去掉前缀剩 11 字（TODO 474）'),
    (r'^pack\.[^.]+\.name$', 4, '补充包的卡名与撕包动画上的名字（TODO 474）'),
    (r'^market\.', 14, '补给站左上角的行情一句话，不加边框（TODO 474）'),
]

SCREENS = {
    '武器': '武器的名字、一句话说明、弱点。名字在底部电路栏的炮位芯片和货架卡上；说明和弱点在悬停弹窗和补给站货架卡上。',
    '模块': '模块（芯片）的名字和说明、类型名、稀有度、算式浮窗里的字、战斗里芯片触发时弹出的短字。名字在电路栏芯片上，说明在悬停弹窗，算式在悬停炮位芯片时出现。',
    '天体炮': '天体炮（月球、空间站、行星……）的名字和说明、尺度奖励三选一与换炮界面、卡面上的“单发”提示。三选一在跃迁之后；换炮在两个天体炮位已满时。',
    'Boss规则': '巨型威胁（Boss）带的规则：名字、说明、克制谁；星图上点开 Boss 地点时看到；战斗里规则触发的提示；补给站里“单发未破重装甲”的红字警告。',
    'Boss招式': 'Boss 的招式名、战斗中的预警提示字（停火、反弹、重播、射速下降等）、攻城主炮的倒计时提示。战斗里 Boss 出招前后看到。',
    '成长与解锁': '局外成长页：永久加成的名字和说明、锁住的卡要做到的条件、成长点。从结算页或主菜单进入。',
    '商店与补给站': '补给站（每场胜利之后）：货架、补给箱、常备订单、各按钮、卖出/拆解/刷新/抢修的提示、换炮换模块的选择页、一整行小提示。',
    '跃迁与发动机': '尺度名字，和从一个尺度跃迁到下一个的过场文字。',
    '存档与菜单': '远征入口页（继续/新远征）、Esc 暂停菜单、存档读不出来时的提示、主菜单上的“远征”入口。',
    '结算与提示': '每场胜利后的结算条（击落、无损、利息……）、整局结束的结算页、时间回溯的提示。',
    '星图与战斗界面': '星图上的字（地点、图例、操作提示）、战斗界面上的文字（顶栏、倒计时、护卫提示）、电路栏上的计数和空槽。',
    '其他': '没有归进上面各类的字：战斗类型名（普通战/精英战/巨型威胁）、敌群特征、数字单位等。',
}


def rel(root, path):
    return os.path.relpath(path, root).replace('\\', '/')


def classify(key, file, func, top, raw):
    p = key.split('.')[0]
    if key.startswith('weapon.'):
        return '武器'
    if key.startswith(('module.', 'card.kind.', 'main.kind.', 'card.rarity.')):
        return '模块'
    if key.startswith(('body_name.', 'body_text.')):
        return '天体炮'
    if key.startswith('rule.') or key.startswith('card.warn'):
        return 'Boss规则'
    if key.startswith(('pack.', 'order.', 'tag.')):
        return '商店与补给站'
    if key.startswith(('lock.', 'perk.')):
        return '成长与解锁'
    if key.startswith('scale.'):
        return '跃迁与发动机'
    if key.startswith(('blind.', 'trait.')):
        return '其他'
    name = os.path.basename(file)
    if '天体' in raw and name in ('run_card.gd', 'run_main.gd', 'run_shop.gd', 'run_chips.gd'):
        return '天体炮'
    if name == 'run_profile.gd':
        return '成长与解锁'
    if name == 'run_save.gd':
        return '存档与菜单'
    if name == 'run_cashout.gd':
        return '结算与提示'
    if name == 'run_shop.gd':
        return '商店与补给站'
    if name in ('run_map.gd', 'run_chips.gd'):
        return '星图与战斗界面'
    if name == 'run_modules.gd':
        return '模块'
    if name == 'run_fx.gd':
        if any(w in raw for w in ('停火', '此刻打它', '射速', '重播')):
            return 'Boss招式'
        return '星图与战斗界面'
    if name == 'run_combat.gd':
        if '压制脉冲' in raw:
            return 'Boss招式'
        if any(w in raw for w in ('吞金', '分裂护盾')):
            return 'Boss规则'
        return '模块'
    if name == 'run_card.gd':
        if func in ('formula_text', 'step_text', 'popup_text', 'draw_popup', 'mod_info'):
            return '模块'
        if func in ('draw_chip_block',):
            return '天体炮'
        if func in ('draw_price_tag',):
            return '商店与补给站'
        if any(w in raw for w in ('局外',)):
            return '成长与解锁'
        if any(w in raw for w in ('补给箱', '永久强化', '抢修', '核心')):
            return '商店与补给站'
        if '模块' in raw:
            return '模块'
        if any(w in raw for w in ('武器', '升级', '伤害')):
            return '武器'
        return '其他'
    if name == 'run_main.gd':
        if func in ('show_entry', 'build_entry', 'toggle_pause', 'save_and_leave', 'resume_run', 'new_run', 'wire'):
            return '存档与菜单'
        if func in ('on_rewound', 'build_result'):
            return '结算与提示'
        if func in ('build_growth', 'buy_perk', 'open_growth'):
            return '成长与解锁'
        if func == 'build_leap':
            return '跃迁与发动机'
        if func in ('build_pick', 'take_body'):
            return '天体炮'
        if func in ('build_replace', 'build_shop', 'shop_buy', 'build_cashout', 'after_cashout'):
            return '商店与补给站'
        if func in ('card_title', 'card_kind', 'card_text', 'big_card'):
            if '模块' in raw:
                return '模块'
            if '武器' in raw or '弱点' in raw or '伤害' in raw:
                return '武器'
            return '商店与补给站'
        return '星图与战斗界面'
    if name == 'run_data.gd':
        if func == 'rule_text':
            return 'Boss规则'
        return '其他'
    return '其他'


def build_key(item, tag):
    """A stable key from where the text stands in a table; None for a text in code (it gets an ordinal)."""
    top = item['top']
    if item['func'] is None and top is not None:
        chain = list(item['chain'])
        if chain and chain[0] == top:
            chain = chain[1:]
        parts = [str(c).lstrip('#') for c in chain]
        if item['field'] is not None:
            parts.append(str(item['field']))
        elif item['elem'] is not None:
            parts.append(str(item['elem']))
        key = PREFIX.get(top, top.lower()) + ('.' + '.'.join(parts) if parts else '')
        return key if tag == 'data' else tag + '.' + key
    if item['field'] is not None and not item['in_call']:
        return '%s.%s.%s' % (tag, item['func'] or 'top', item['field'])
    return None


def scan_project(root, old_manifest=None):
    old_manifest = old_manifest or {}
    claimed = set()
    top_ordinal = {}
    for ok in old_manifest:
        m = re.match(r'^(.*)\.(\d+)$', ok)
        if m:
            top_ordinal[m.group(1)] = max(top_ordinal.get(m.group(1), 0), int(m.group(2)))
    entries = {}      # key -> dict(orig, cat, refs, note)
    order = []
    skipped = []
    ordinals = {}
    seen_text = {}    # (file-independent) code text -> key, to give a text with several places one entry
    files = sorted(glob.glob(os.path.join(root, 'scripts', 'run', '*.gd'))) + sorted(glob.glob(os.path.join(root, 'scripts', 'feedback', '*.gd')))   # (TODO 491: the feedback page's words too)
    for path in files:
        fr = rel(root, path)
        tag = os.path.basename(path)[:-3]
        tag = tag[4:] if tag.startswith('run_') else tag
        src = L.read_text(path)
        for it in L.scan_source(src, unwrap=True):
            if it['top'] is not None and it['top'].endswith('_ZH'):
                it['top'] = it['top'][:-3]   # (TODO 525: a table's Chinese original keys the copy as the table did)
                it['chain'] = [it['top'] if c == it['top'] + '_ZH' else c for c in it['chain']]
            raw = it['raw']
            if (fr, raw) in LOGIC_DENY or L.is_logic(it):
                skipped.append((fr, it['line'], raw))
                continue
            is_table = it['func'] is None and it['top'] is not None
            ref = {'file': fr, 'line': it['line'], 'start': it['start'], 'end': it['end'], 'q': it['quote'][0]}
            if not is_table and raw in seen_text:
                entries[seen_text[raw]]['refs'].append(ref)   # one text, several places: one entry
                continue
            key = build_key(it, tag)
            if key is None:
                stem = '%s.%s' % (tag, it['func'] or 'top')
                for ok, om in old_manifest.items():
                    if ok.startswith(stem + '.') and re.match(r'^\d+$', ok[len(stem) + 1:]) and om.get('orig') == raw and ok not in claimed:
                        key = ok
                        claimed.add(ok)
                        break
                if key is None:
                    top_ordinal[stem] = top_ordinal.get(stem, 0) + 1
                    key = '%s.%d' % (stem, top_ordinal[stem])
                    claimed.add(key)
            base = key
            n = 2
            while key in entries:
                key = '%s_%d' % (base, n)
                n += 1
            entries[key] = {'orig': raw, 'cat': classify(key, fr, it['func'], it['top'], raw), 'refs': [ref],
                            'func': it['func'] or it['top'] or '', 'note': ''}
            order.append(key)
            if not is_table:
                seen_text[raw] = key
    # the skills the expedition added to combat.gd's SKILL_NAMES
    cpath = os.path.join(root, 'scripts', 'combat.gd')
    if os.path.exists(cpath):
        src = L.read_text(cpath)
        for it in L.scan_source(src):
            if it['top'] == 'SKILL_NAMES' and it['field'] and it['field'] not in CLASSIC_KINDS:
                key = 'skill.' + it['field']
                ref = {'file': 'scripts/combat.gd', 'line': it['line'], 'start': it['start'], 'end': it['end'], 'q': it['quote'][0]}
                entries[key] = {'orig': it['raw'], 'cat': 'Boss招式', 'refs': [ref], 'func': 'SKILL_NAMES', 'note': 'Boss 招式名（战斗里 Boss 出招时显示）'}
                order.append(key)
    for fpath, literal, key, cat, note in EXTRA_LITERALS:
        p = os.path.join(root, fpath)
        if not os.path.exists(p):
            continue
        src = L.read_text(p)
        wanted = {literal} | set(EXTRA_ALTS.get(key, []))
        if key in old_manifest:
            wanted.add(old_manifest[key]['orig'])   # the text may have been rewritten by apply_copy
        hits = [it for it in L.scan_source(src) if it['raw'] in wanted]
        if not hits:
            continue
        refs = [{'file': fpath, 'line': h['line'], 'start': h['start'], 'end': h['end'], 'q': h['quote'][0]} for h in hits[:1]]
        entries[key] = {'orig': hits[0]['raw'], 'cat': cat, 'refs': refs, 'func': 'extra', 'note': note}
        order.append(key)
    return entries, order, skipped


def limit_for(key):
    for pat, n, why in LIMITS:
        if re.search(pat, key):
            return n, why
    return None, ''


def header(cat):
    return ['# 改法：只改 “ | ” 后面的文案，键（行首）不要动；UTF-8 无 BOM，LF 换行。换行写 \\n；%d %s 这类占位符、\\t 要原样留着。',
            '# 字数：行尾有 “| 限 N 字” 的，界面只有这么宽，超了会被裁掉或挤掉别的信息；没有标的会自动换行。算字数时 \\n 不算、一个 %d 算 2 个字。',
            '# 写回：python tools/apply_copy.py（先加 --dry-run 看一遍）；以后新增了字，跑 python tools/export_copy.py，你改过的条目不会被覆盖。出现位置见 README.txt 和 _位置索引.txt。']


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--root', default=DEFAULT_ROOT)
    ap.add_argument('--out', default=None)
    ap.add_argument('--dry-run', action='store_true')
    a = ap.parse_args()
    root = os.path.abspath(a.root)
    out = os.path.abspath(a.out) if a.out else os.path.join(root, 'design', '文案')
    old_manifest = {}
    mpath = os.path.join(out, MANIFEST)
    if os.path.exists(mpath):
        old_manifest = json.loads(L.read_text(mpath))
    entries, order, skipped = scan_project(root, old_manifest)

    # what the files and the last export say
    old_text = {}
    old_order = {}
    for cat in CATEGORIES + ['_已失效键']:
        texts, ordr = L.parse_copy_file(os.path.join(out, cat + '.txt'))
        for k in ordr:
            old_text[k] = texts[k][0]
        old_order[cat] = ordr

    final_text = {}
    changed_src = []
    new_keys = []
    for key in order:
        e = entries[key]
        if key in old_text and key in old_manifest:
            user = old_text[key]
            last = old_manifest[key].get('orig')
            if e['orig'] == last:
                final_text[key] = user
            elif user == e['orig']:
                final_text[key] = user                # the file already says what the source now says
            elif user == last:
                final_text[key] = e['orig']          # not edited by the user: follow the source
            else:
                final_text[key] = user               # edited, and the source moved: keep the user's, report
                changed_src.append((key, last, e['orig'], user))
        elif key in old_text:
            final_text[key] = old_text[key]
            if old_text[key] != e['orig']:
                pass
        else:
            final_text[key] = e['orig']
            new_keys.append(key)
    gone = [k for k in old_text if k not in entries and not k.startswith('#')]

    # lay out the files: the old order first, then what is new
    by_cat = {c: [] for c in CATEGORIES}
    placed = set()
    for cat in CATEGORIES:
        for k in old_order.get(cat, []):
            if k in entries and entries[k]['cat'] == cat and k not in placed:
                by_cat[cat].append(k)
                placed.add(k)
    for k in order:
        if k not in placed:
            by_cat[entries[k]['cat']].append(k)
            placed.add(k)

    lines_out = {}
    over = []
    limit_count = 0
    for cat in CATEGORIES:
        lines = header(cat)
        for k in by_cat[cat]:
            text = final_text[k]
            n, why = limit_for(k)
            line = '%s | %s' % (k, text)
            if n:
                line += ' | 限 %d 字' % n
                limit_count += 1
                if L.visible_len(text) > n:
                    over.append((k, L.visible_len(text), n))
            lines.append(line)
        lines_out[cat] = lines

    index_lines = ['# 键 | 出现位置（文件:行）| 说明']
    for cat in CATEGORIES:
        for k in by_cat[cat]:
            e = entries[k]
            places = ', '.join('%s:%d' % (r['file'].replace('scripts/', ''), r['line']) for r in e['refs'])
            index_lines.append('%s | %s%s' % (k, places, (' | ' + e['note']) if e.get('note') else ''))

    readme = ['远征文案（TODO 473）', '',
              '这里是玩家在远征模式里能看到的所有新文字，按类分在各个 .txt 里。每行一条：  键 | 文案  （行尾可能有 | 限 N 字）。',
              '你改完文案，运行  python tools/apply_copy.py --dry-run  看一遍，再去掉 --dry-run 写回游戏。',
              '文字的出现位置、读到它的界面，见下面各类说明；每个键对应的源码位置见 _位置索引.txt。', '',
              '规矩：',
              '  1. 键（行首到第一个 “ | ” 之前）不要改。',
              '  2. 换行写成 \\n；%d、%s、%.1f 这类占位符和 \\t 要原样保留，个数和种类都不能变（工具会拒绝对不上的）。',
              '  3. 有 “| 限 N 字” 的，是界面宽度所限（数据是按字号和控件宽度算的，写在下面）；超了工具会提醒但仍写回，加 --strict 则拒绝。',
              '  4. 一段文字在源码里有多处引用时只出一条（改一处，处处生效），引用处见 _位置索引.txt。',
              '  5. 新增了文字后，运行  python tools/export_copy.py ，你改过的条目不会被覆盖；源码里被别人改动的旧键会列在 _源码已变更.txt。',
              '  6. 经典模式原有的文字不在这里；英文等其他语言的版本不在这里（远征的字目前没有翻译）。',
              '  7. 有些字只在“逻辑”里用（比较、查找），没有导出，免得改了出问题。', '']
    for cat in CATEGORIES:
        readme.append('【%s.txt】 %d 条' % (cat, len(by_cat[cat])))
        readme.append('  ' + SCREENS[cat])
    readme.append('')
    readme.append('字数上限依据（全角字，一个 %d 算 2 字）：')
    for pat, n, why in LIMITS:
        readme.append('  %s  限 %d 字：%s' % (pat, n, why))
    readme.append('')
    readme.append('特别提醒：')
    readme.append('  - 说明浮窗的算式标题“算式 · 一般目标…”开头必须是“算式”，“条件全满足：”开头必须是“条件全满足”——代码靠开头认样式。（card.formula_text 里的两条）')
    readme.append('  - 带 \\t 的条目（算式里的列分隔）个数必须不变。')

    changed_lines = ['# 这些键的源码文字在你上次导出之后被改动了，而你也改过它的文案：文件里保留的是你的文案。请对照后自己决定。',
                     '# 键 | 上次导出的原文 | 源码里现在的原文 | 你的文案']
    for k, last, cur, user in changed_src:
        changed_lines.append('%s | %s | %s | %s' % (k, last, cur, user))
    gone_lines = ['# 这些键在源码里已经没有了（文字被删或改了位置）。你的文案留在这里，需要的话手工搬走。', '# 键 | 你的文案']
    for k in gone:
        gone_lines.append('%s | %s' % (k, old_text[k]))

    manifest = {k: {'orig': entries[k]['orig'], 'cat': entries[k]['cat'], 'refs': entries[k]['refs'],
                    'func': entries[k]['func'], 'text_now': final_text[k]} for k in order}

    print('远征文案导出：%d 条，其中新键 %d、源码已变更 %d、已失效 %d、限字数 %d 条、不导出的逻辑字 %d 个' % (
        len(order), len(new_keys), len(changed_src), len(gone), limit_count, len(skipped)))
    for cat in CATEGORIES:
        print('  %-8s %d' % (cat, len(by_cat[cat])))
    if over:
        print('超过字数上限的现有条目 %d 条：' % len(over))
        for k, n, lim in over[:80]:
            print('  %s  %d > %d' % (k, n, lim))
    if a.dry_run:
        print('（--dry-run：没有写任何文件）')
        return 0
    os.makedirs(out, exist_ok=True)
    for cat in CATEGORIES:
        L.write_text(os.path.join(out, cat + '.txt'), '\n'.join(lines_out[cat]) + '\n')
    L.write_text(os.path.join(out, 'README.txt'), '\n'.join(readme) + '\n')
    L.write_text(os.path.join(out, '_位置索引.txt'), '\n'.join(index_lines) + '\n')
    L.write_text(os.path.join(out, '_源码已变更.txt'), '\n'.join(changed_lines) + '\n')
    L.write_text(os.path.join(out, '_已失效键.txt'), '\n'.join(gone_lines) + '\n')
    L.write_text(os.path.join(out, '_不导出的逻辑字.txt'), '# 文件:行 | 字（代码拿它做比较或查找，不是给玩家看的）\n' + '\n'.join('%s:%d | %s' % s for s in skipped) + '\n')
    L.write_text(os.path.join(out, MANIFEST), json.dumps(manifest, ensure_ascii=False, indent=1))
    return 0


if __name__ == '__main__':
    sys.exit(main())
