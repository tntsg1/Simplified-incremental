"""Shared by tools/export_copy.py and tools/apply_copy.py: reading GDScript string literals.

Everything works on bytes decoded as UTF-8 with the line breaks left alone (CRLF stays CRLF).
A "literal" is the raw text between the quotes, exactly as it stands in the source (so \\n, \\t,
\\" and %d stay as typed).
"""
import os
import re

BS = chr(92)
CJK = re.compile('[' + chr(0x4e00) + '-' + chr(0x9fff) + ']')
FORMAT = re.compile(r'%%|%[-+ #0]*\d*(?:\.\d+)?[sdfxXobceg]')
VALID_ESCAPES = set('\\"\'nrtabfv0')
CONTAINER_OPEN = '{[('
CONTAINER_CLOSE = '}])'
LOGIC_CALLS = re.compile(r'(begins_with|ends_with|find|rfind|contains|trim_prefix|trim_suffix|split|count|erase|has)\(\s*$')


def read_text(path):
    with open(path, 'rb') as f:
        return f.read().decode('utf-8')


def write_text(path, text):
    with open(path, 'wb') as f:
        f.write(text.encode('utf-8'))


def tokenize(src):
    """Tokens: ('S', start, end, raw, quote), ('P', pos, pos+1, char), ('W', start, end, word),
    ('N', pos, pos+1, indent_of_next_line)."""
    toks = []
    i = 0
    n = len(src)
    while i < n:
        c = src[i]
        if c == '#':
            while i < n and src[i] != '\n':
                i += 1
            continue
        if c == '\n':
            j = i + 1
            col = 0
            while j < n and src[j] in ' \t':
                col += 1
                j += 1
            toks.append(('N', i, i + 1, col))
            i += 1
            continue
        if c in '"\'':
            if src.startswith(c * 3, i):
                k = src.index(c * 3, i + 3)
                toks.append(('S', i, k + 3, src[i + 3:k], c * 3))
                i = k + 3
                continue
            j = i + 1
            while j < n and src[j] != c:
                j += 2 if src[j] == BS else 1
            toks.append(('S', i, j + 1, src[i + 1:j], c))
            i = j + 1
            continue
        if c in '{}[]():,':
            toks.append(('P', i, i + 1, c))
            i += 1
            continue
        if c.isalnum() or c == '_':
            j = i
            while j < n and (src[j].isalnum() or src[j] in '_.'):
                j += 1
            toks.append(('W', i, j, src[i:j]))
            i = j
            continue
        i += 1
    return toks


WRAPPER = re.compile(r'(?<![\w.])(?:[DL]\.t|t|TranslationServer\.translate)\(\s*(?=["\'])')


def unwrap_translation(src):
    """The source with every translation call around a single literal blanked out (TODO 525): D.t("x"),
    L.t("x"), t("x") and TranslationServer.translate("x") read as "x" padded with spaces, so a literal keeps
    its place, its table field and its position in the file."""
    out = list(src)
    for m in WRAPPER.finditer(src):
        q = src[m.end()]
        i = m.end() + 1
        while i < len(src) and src[i] != q:
            i += 2 if src[i] == BS else 1
        j = i + 1
        while j < len(src) and src[j] in ' \t':
            j += 1
        if j < len(src) and src[j] == ')':
            for k in range(m.start(), m.end()):
                out[k] = ' '
            out[j] = ' '
    return ''.join(out)


def scan_source(src, unwrap=False):
    """Every CJK string literal outside comments, with where it stands:
    dict(start, end, quote, raw, line, func, top, path, field, in_call, before, after).
    unwrap: see through translation calls (unwrap_translation), as the copy files have always keyed them."""
    if unwrap:
        src = unwrap_translation(src)
    toks = tokenize(src)
    # matching brackets and the "id" of each dict, looked ahead
    ids = {}
    stack_idx = []
    for ti, t in enumerate(toks):
        if t[0] == 'P' and t[3] in '{[(':
            stack_idx.append(ti)
        elif t[0] == 'P' and t[3] in '}])':
            if stack_idx:
                open_ti = stack_idx.pop()
                if toks[open_ti][3] == '{':
                    depth = 0
                    for tj in range(open_ti + 1, ti):
                        u = toks[tj]
                        if u[0] == 'P' and u[3] in '{[(':
                            depth += 1
                        elif u[0] == 'P' and u[3] in '}])':
                            depth -= 1
                        elif depth == 0 and u[0] == 'S' and u[3] == 'id' and tj + 2 < ti and toks[tj + 1][:4] == ('P', toks[tj + 1][1], toks[tj + 1][2], ':') and toks[tj + 2][0] == 'S':
                            ids[open_ti] = toks[tj + 2][3]
                            break
    items = []
    stack = []
    func = None
    top = None
    prev = []          # last significant tokens as (type, value)
    at_line_start = True
    line = 1
    line_of = {}
    # line numbers by position
    newline_pos = [m.start() for m in re.finditer('\n', src)]
    import bisect

    def line_at(pos):
        return bisect.bisect_left(newline_pos, pos) + 1

    stmt_words = []
    for ti, t in enumerate(toks):
        kind = t[0]
        if kind == 'N':
            at_line_start = True
            stmt_words = []
            if not stack and t[3] == 0:
                pass
            continue
        # a statement start at column 0 with nothing open
        if at_line_start:
            col = 0
            ls = src.rfind('\n', 0, t[1]) + 1
            col = t[1] - ls
            at_line_start = False
            if not stack and col == 0 and kind == 'W':
                # look at the first words of the statement
                words = []
                tj = ti
                while tj < len(toks) and toks[tj][0] == 'W' and len(words) < 4:
                    words.append(toks[tj][3])
                    tj += 1
                if words and words[0] == 'func' and len(words) > 1:
                    func = words[1]
                    top = None
                elif words and words[0] == 'static' and len(words) > 2 and words[1] == 'func':
                    func = words[2]
                    top = None
                elif words and words[0] in ('const', 'var') and len(words) > 1:
                    top = words[1]
                    func = None
                elif words and words[0] == 'static' and len(words) > 2 and words[1] == 'var':
                    top = words[2]
                    func = None
                elif words and words[0] == 'enum':
                    top = words[1] if len(words) > 1 else 'enum'
                    func = None
        if kind == 'P':
            ch = t[3]
            if ch in '{[(':
                ident = None
                if len(prev) >= 2 and prev[-1] == ('P', ':') and prev[-2][0] in ('S', 'W'):
                    ident = prev[-2][1]
                elif stack and stack[-1]['k'] == '[':
                    ident = '#%d' % stack[-1]['idx']
                if ch == '{' and ti in ids:
                    ident = ids[ti]
                stack.append({'k': ch, 'ident': ident, 'idx': 0})
            elif ch in '}])':
                if stack:
                    stack.pop()
            elif ch == ',':
                if stack and stack[-1]['k'] == '[':
                    stack[-1]['idx'] += 1
            prev.append(('P', ch))
            if len(prev) > 4:
                prev.pop(0)
            continue
        if kind == 'W':
            prev.append(('W', t[3]))
            if len(prev) > 4:
                prev.pop(0)
            continue
        # a string
        raw = t[3]
        field = None
        if len(prev) >= 2 and prev[-1] == ('P', ':') and prev[-2][0] in ('S', 'W') and stack and stack[-1]['k'] == '{':
            field = prev[-2][1]
        if CJK.search(raw):
            ls = src.rfind('\n', 0, t[1]) + 1
            le = src.find('\n', t[2])
            if le < 0:
                le = len(src)
            chain = [c['ident'] for c in stack if c['k'] in '{[' and c['ident'] is not None]
            in_call = any(c['k'] == '(' for c in stack)
            elem = None
            if stack and stack[-1]['k'] == '[' and field is None:
                elem = stack[-1]['idx']
            items.append({'start': t[1], 'end': t[2], 'quote': t[4], 'raw': raw, 'line': line_at(t[1]),
                          'func': func, 'top': top, 'chain': chain, 'field': field, 'elem': elem,
                          'in_call': in_call, 'before': src[ls:t[1]], 'after': src[t[2]:le],
                          'is_key': (len(toks) > ti + 1 and toks[ti + 1][:1] == ('P',) and toks[ti + 1][3] == ':')})
        prev.append(('S', raw))
        if len(prev) > 4:
            prev.pop(0)
    return items


def is_logic(item):
    """A literal the code compares or searches with: not text the player reads."""
    before = item['before'].rstrip()
    after = item['after'].lstrip()
    if item['is_key']:
        return True
    if LOGIC_CALLS.search(item['before']):
        return True
    if before.endswith('==') or before.endswith('!=') or after.startswith('==') or after.startswith('!='):
        return True
    return False


def visible_len(text):
    """Characters the player counts: line breaks do not count, a number placeholder counts two."""
    t = text.replace(BS + 'n', '').replace(BS + 't', '').replace(BS + '"', '"').replace(BS + BS, BS)
    out = 0
    pos = 0
    for m in FORMAT.finditer(t):
        out += m.start() - pos
        out += 1 if m.group(0) == '%%' else 2
        pos = m.end()
    out += len(t) - pos
    return out


def check_text(old, new, quote='"'):
    """None if `new` can stand where `old` stood; else why not."""
    a = sorted(m.group(0) for m in FORMAT.finditer(old))
    b = sorted(m.group(0) for m in FORMAT.finditer(new))
    if a != b:
        return '占位符不一致（原文 %s，现在 %s）' % (' '.join(a) or '无', ' '.join(b) or '无')
    if old.count(BS + 't') != new.count(BS + 't'):
        return '制表符转义的个数不一致（它是栏位分隔，要原样保留）'

    def edges(s):
        lead = 0
        while s.startswith(BS + 'n'):
            s = s[2:]
            lead += 1
        trail = 0
        while s.endswith(BS + 'n'):
            s = s[:-2]
            trail += 1
        return lead, trail
    if edges(old) != edges(new):
        return '开头或结尾的换行转义个数不一致（它们是版面的一部分）'
    if len(old) - len(old.lstrip(' ')) != len(new) - len(new.lstrip(' ')) or len(old) - len(old.rstrip(' ')) != len(new) - len(new.rstrip(' ')):
        return '开头或结尾的空格个数不一致（这条文字是拼接用的碎片，首尾空格要保留）'
    i = 0
    while i < len(new):
        if new[i] == BS:
            if i + 1 >= len(new):
                return '末尾有孤立的反斜杠'
            nxt = new[i + 1]
            if nxt not in VALID_ESCAPES and nxt not in 'ux':
                return '不认识的转义序列（反斜杠后接 %s）' % nxt
            i += 2
            continue
        i += 1
    return None


def escape_quote(text, quote='"'):
    """Make a typed text safe inside the quotes: a bare quote of the same kind gets its backslash."""
    out = []
    i = 0
    while i < len(text):
        c = text[i]
        if c == BS and i + 1 < len(text):
            out.append(text[i:i + 2])
            i += 2
            continue
        if c == quote[0]:
            out.append(BS + c)
        else:
            out.append(c)
        i += 1
    return ''.join(out)


def parse_copy_file(path):
    """{key: (text, limit or None)} from a copy .txt (lines 'key | text [| 限 N 字]')."""
    out = {}
    order = []
    if not os.path.exists(path):
        return out, order
    for line in read_text(path).lstrip('\ufeff').replace('\r\n', '\n').split('\n'):
        if not line.strip() or line.startswith('#'):
            continue
        if ' | ' not in line:
            continue
        key, rest = line.split(' | ', 1)
        limit = None
        m = re.match(r'^(.*) \| 限 (\d+) 字$', rest)
        if m:
            rest = m.group(1)
            limit = int(m.group(2))
        key = key.strip()
        out[key] = (rest, limit)
        order.append(key)
    return out, order
