#!/usr/bin/env bash
# No code of protoBaseST, its tests or its examples uses the value of an ensure: (decision P5-34). protoST 0.19.0's
# BlockClosure >> ensure: (prim_Block_ensure, src/primitives/exception_prims.cpp) held the value of its
# receiver block in a C++ local, which no collection traces, while it ran the cleanup block. protoST 0.19.1 pins
# it, and 0.20.0 is the floor (decisions P5-50 and V-33); the rule and this check stay, so that no value depends on the
# runtime's fix either. A cleanup that
# reaches a safepoint (every block call is one) can then free that value: the caller receives a freed cell,
# reused by whatever is allocated next. This is how `db run: [...]` once answered a version whose entity was
# nil (phase 5, Task 10): the commit in run:'s cleanup collected the block's answer. A value is therefore kept
# in a temporary assigned inside the protected block, `[answer := ...] ensure: [...]. ^ answer`, whose frame
# slot is traced, never taken from the ensure: (`^ [...] ensure: [...]`, `x := [...] ensure: [...]`,
# `^ aBlock ensure: [...]`).
#
# The check reads every .st file under src/, tests/ and examples/ of the repository (or of the root given as the
# first argument; the work directories tests/*/out are skipped),
# comments and string literals blanked out, and fails on each ensure: whose receiver is preceded by `^`, `:=`
# or `(`, or that is the last statement of a block whose answer is used: a block sent value, stored, returned,
# or given to a keyword that answers what it answers (`collect: [:x | [...] ensure: [...]]`), followed through
# ifTrue:, ifNil:, on:do:, ifCurtailed: and ensure:, which answer it on, and into during: (ScopedValue
# value:during:, PBRootHeld during:), which answers it; only the tests' Check that:signals:during: drops it. A statement whose value is dropped (a do:, while or ensure:
# block, a statement-level ifTrue:) is fine. It first checks itself on two snippets: one that uses the
# value (it must be found) and the held form (it must pass).
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "${1:-$HERE/../..}" && pwd)" || exit 1
command -v python3 >/dev/null 2>&1 || { echo "FAIL: python3 not found"; exit 1; }
python3 -I - "$ROOT" <<'PY'
import pathlib, sys

def blank(text):
    """The text with Smalltalk comments ("...") and string literals ('...', '' inside) replaced by spaces, newlines kept."""
    out, i, n = [], 0, len(text)
    while i < n:
        c = text[i]
        if c == '$' and i + 1 < n:
            out.append('  '); i += 2; continue
        if c in '"\'':
            j = i + 1
            while j < n:
                if text[j] == c:
                    if c == "'" and j + 1 < n and text[j + 1] == "'":
                        j += 2; continue
                    break
                j += 1
            out.append(''.join('\n' if ch == '\n' else ' ' for ch in text[i:j + 1])); i = j + 1; continue
        out.append(c); i += 1
    return ''.join(out)

DROP = {'do:', 'ensure:', 'ifCurtailed:', 'whileTrue:', 'whileFalse:', 'timesRepeat:',
        'keysAndValuesDo:', 'reverseDo:', 'doWithIndex:', 'withIndexDo:', 'keysDo:', 'valuesDo:', 'associationsDo:'}
# Whole selectors that drop their block argument's answer although their last keyword does not: the tests' Check
# runs the block for its signal only (tests/unit/_check.st: [aBlock value. 'no error']). during: in general answers
# the block's value (ScopedValue value:during:, PBRootHeld during:, _holding:during:) and stays a use.
DROP_SELECTORS = {'that:signals:during:', 'that:signals:containing:during:'}
PASS = {'ifTrue:', 'ifFalse:', 'ifNil:', 'ifNotNil:', 'ifEmpty:', 'ifNotEmpty:', 'ifAbsent:', 'ifNone:', 'and:', 'or:'}

def ident(ch):
    return ch.isalnum() or ch == '_'

class Code:
    """The blanked text of a file, with the few parsing steps the check needs."""
    def __init__(self, text):
        self.s = blank(text)
        self.n = len(self.s)

    def prev(self, i):
        i -= 1
        while i >= 0 and self.s[i].isspace():
            i -= 1
        return i

    def next(self, i):
        while i < self.n and self.s[i].isspace():
            i += 1
        return i

    def opener(self, i):
        close = self.s[i]; open_ = '[' if close == ']' else '('
        depth = 0
        while i >= 0:
            if self.s[i] == close: depth += 1
            elif self.s[i] == open_:
                depth -= 1
                if depth == 0: return i
            i -= 1
        return -1

    def closer(self, i):
        open_ = self.s[i]; close = ']' if open_ == '[' else ')'
        depth = 0
        while i < self.n:
            if self.s[i] == open_: depth += 1
            elif self.s[i] == close:
                depth -= 1
                if depth == 0: return i
            i += 1
        return self.n

    def decimal(self, i):
        return 0 < i < self.n - 1 and self.s[i - 1].isdigit() and self.s[i + 1].isdigit()

    def start_stop(self, i):
        """The token before the statement holding position i: an unmatched [ or (, a period, ^, := or |; -1 at the start."""
        i -= 1
        while i >= 0:
            c = self.s[i]
            if c in '])':
                i = self.opener(i) - 1; continue
            if c in '[(^|' or (c == '.' and not self.decimal(i)) or (c == '=' and i > 0 and self.s[i - 1] == ':'):
                return i
            i -= 1
        return -1

    def end_stop(self, i):
        """The token after the statement holding position i: an unmatched ] or ), a period; n at the end."""
        while i < self.n:
            c = self.s[i]
            if c in '[(':
                i = self.closer(i) + 1; continue
            if c in '])' or (c == '.' and not self.decimal(i)):
                return i
            i += 1
        return self.n

    def keywords(self, a, b):
        """The keywords at depth 0 between a and b."""
        out, i = [], a
        while i < b:
            if self.s[i] in '[(':
                i = self.closer(i) + 1; continue
            if self.s[i] == ':' and i > 0 and ident(self.s[i - 1]) and (i + 1 >= self.n or self.s[i + 1] != '='):
                k = i - 1
                while k >= 0 and ident(self.s[k]): k -= 1
                out.append(self.s[k + 1:i + 1])
            i += 1
        return out

    def used(self, pos):
        """Whether the value of the statement holding pos is used."""
        a, b = self.start_stop(pos), self.end_stop(pos)
        c = self.s[a] if a >= 0 else ''
        if c in '^(' and c: return True
        if c == '=': return True
        e = self.s[b] if b < self.n else ''
        if e == ']': return self.block_used(self.opener(b), b)
        if e == ')': return True
        return False

    def block_used(self, o, cl):
        """Whether the value the block [o..cl] answers is used where the block is written."""
        n = self.next(cl + 1)
        k = n
        while k < self.n and ident(self.s[k]): k += 1
        word = self.s[n:k] + (':' if k < self.n and self.s[k] == ':' else '')
        if word:
            if word.startswith('value'):
                # [...] value answers the block's answer: used when that expression is an argument, else as its
                # statement is.
                p = self.prev(o)
                if p >= 0 and (self.s[p] not in '[.|^(=' or (self.s[p] == ':' and p > 0 and ident(self.s[p - 1]))):
                    return True
                return self.used(o)
            if word in ('ensure:', 'ifCurtailed:'): return self.used(o)
            if word == 'on:': return self.used(o)
            return True
        p = self.prev(o)
        if p < 0: return False
        c = self.s[p]
        if c == '=' and p > 0 and self.s[p - 1] == ':': return True
        if c in '^(': return True
        if c == ':' and p > 0 and ident(self.s[p - 1]):
            q = p - 1
            while q >= 0 and ident(self.s[q]): q -= 1
            kw = self.s[q + 1:p + 1]
            if ''.join(self.keywords(self.start_stop(o) + 1, self.end_stop(o))) in DROP_SELECTORS:
                return False
            if kw == 'do:' and 'on:' in self.keywords(self.start_stop(o) + 1, o):
                return self.used(o)
            if kw in DROP: return False
            if kw in PASS: return self.used(o)
            return True
        return True

def findings(text):
    code = Code(text)
    s = code.s
    found = []
    start = 0
    while True:
        k = s.find('ensure:', start)
        if k < 0:
            return found
        start = k + 7
        if k > 0 and ident(s[k - 1]):
            continue
        i = code.prev(k)
        if i < 0:
            continue
        if s[i] == ']':
            i = code.opener(i)
        else:
            while i > 0 and ident(s[i - 1]):
                i -= 1
        if i >= 0 and code.used(i):
            found.append(s.count('\n', 0, k) + 1)

bad = ("X >> m: aBlock\n  ^ [aBlock value] ensure: [self done].\nX >> n\n  | v |\n  v := self ensure: [1].\n"
       "  ^ (aBlock ensure: [2]) size.\n  ^ c collect: [:x | [x value]\n    ensure: [x close]].\n"
       "  c that: 1 is: [[x a] ensure: [x b]] value equals: 2.\n  ^ ok ifTrue: [[x a] ensure: [x b]] ifFalse: [0].\n"
       "  h := [:s | [s a] ensure: [s close]].\n  ^ PBRootHeld during: [[x a] ensure: [x b]].\n"
       "  ^ [[x a] ensure: [x b]] ifCurtailed: [x c].\n  r := S value: 1 during: [[x a] ensure: [x b]].\n"
       "  ^ [[x a] ensure: [x b]] ensure: [x c].\n")
good = ("X >> m: aBlock\n  | answer |\n  \"^ [x] ensure: [y]\"\n  [answer := aBlock value] ensure: [self done].\n"
        "  [self a] ensure: [self b].\n  ok ifTrue: [[self a] ensure: [self b]].\n  xs do: [:x | [x a] ensure: [x b]].\n"
        "  [[self a] ensure: [self b]] ensure: [self c].\n  [[x a] ensure: [x b]] on: Error do: [:e | nil].\n"
        "  [:s | [s a] ensure: [s close]] value: 3.\n  c that: 1 signals: E during: [[x a] ensure: [x b]].\n"
        "  c that: 1 signals: E containing: 2 during: [[x a] ensure: [x b]].\n  ^ answer.\n")
if findings(bad) != [2, 5, 6, 8, 9, 10, 11, 12, 13, 14, 15, 15] or findings(good) != []:
    print('FAIL: the check does not find what it must (self-check: %r %r)' % (findings(bad), findings(good)))
    sys.exit(1)

root = pathlib.Path(sys.argv[1])
problems = []
files = sorted(p for top in ('src', 'tests', 'examples') for p in (root / top).rglob('*.st')
               if 'out' not in p.relative_to(root).parts)
for path in files:
    for line in findings(path.read_text(encoding='utf-8')):
        problems.append('%s:%d: the value of an ensure: is used; keep it in a temporary assigned inside the protected block (P5-34)'
                        % (path.relative_to(root), line))
for p in problems:
    print('FAIL: ' + p)
if problems:
    sys.exit(1)
print('ok: %d files, no ensure: value used' % len(files))
PY
