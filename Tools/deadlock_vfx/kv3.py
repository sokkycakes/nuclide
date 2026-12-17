"""Minimal KV3 text reader for decompiled Source 2 files (vpcf/vmat/vdata)."""
import re

_TOK = re.compile(r'''
    (?P<ws>\s+|//[^\n]*|/\*.*?\*/|<!--.*?-->)
  | (?P<str>(?:[a-z_]+:)?"(?:[^"\\]|\\.)*")
  | (?P<ml>""".*?""")
  | (?P<punc>[{}\[\]=,])
  | (?P<atom>[^\s{}\[\]=,"]+)
''', re.S | re.X)


def _tokens(s):
    for m in _TOK.finditer(s):
        k = m.lastgroup
        if k == 'ws':
            continue
        yield k, m.group(k)


def loads(s):
    toks = list(_tokens(s))
    pos = 0

    def val():
        nonlocal pos
        k, t = toks[pos]
        pos += 1
        if t == '{':
            d = {}
            while toks[pos][1] != '}':
                key = toks[pos][1].strip('"')
                pos += 1
                assert toks[pos][1] == '=', (key, toks[pos])
                pos += 1
                d[key] = val()
            pos += 1
            return d
        if t == '[':
            a = []
            while toks[pos][1] != ']':
                a.append(val())
                if toks[pos][1] == ',':
                    pos += 1
            pos += 1
            return a
        if k == 'str':
            return t[t.index('"') + 1:-1]
        if k == 'ml':
            return t[3:-3]
        if t in ('true', 'false'):
            return t == 'true'
        if t == 'null':
            return None
        if t.endswith(':') and pos < len(toks):  # e.g. subclass: { ... }
            return val()
        try:
            return int(t)
        except ValueError:
            try:
                return float(t)
            except ValueError:
                return t

    return val()


def load(path):
    with open(path, encoding='utf-8', errors='replace') as f:
        return loads(f.read())
