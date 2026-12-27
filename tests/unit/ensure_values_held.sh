#!/usr/bin/env bash
# No code of protoBaseST, its tests or its examples uses the value of an ensure: (decision P5-34). protoST 0.19.0's
# BlockClosure >> ensure: (prim_Block_ensure, src/primitives/exception_prims.cpp) holds the value of its
# receiver block in a C++ local, which no collection traces, while it runs the cleanup block. A cleanup that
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
# or `(`. A statement whose value is dropped is fine. It first checks itself on two snippets: one that uses the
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

def findings(text):
    s = blank(text)
    found = []
    start = 0
    while True:
        k = s.find('ensure:', start)
        if k < 0:
            return found
        start = k + 7
        if k > 0 and (s[k - 1].isalnum() or s[k - 1] == '_'):
            continue
        i = k - 1
        while i >= 0 and s[i].isspace():
            i -= 1
        if i < 0:
            continue
        if s[i] == ']':
            depth = 0
            while i >= 0:
                if s[i] == ']':
                    depth += 1
                elif s[i] == '[':
                    depth -= 1
                    if depth == 0:
                        break
                i -= 1
            i -= 1
        else:
            while i >= 0 and (s[i].isalnum() or s[i] == '_'):
                i -= 1
        while i >= 0 and s[i].isspace():
            i -= 1
        if i >= 0 and (s[i] == '^' or s[i] == '(' or (s[i] == '=' and i > 0 and s[i - 1] == ':')):
            found.append(s.count('\n', 0, k) + 1)

bad = "X >> m: aBlock\n  ^ [aBlock value] ensure: [self done].\nX >> n\n  | v |\n  v := self ensure: [1].\n  ^ (aBlock ensure: [2]) size.\n"
good = "X >> m: aBlock\n  | answer |\n  \"^ [x] ensure: [y]\"\n  [answer := aBlock value] ensure: [self done].\n  [self a] ensure: [self b].\n  ^ answer.\n"
if findings(bad) != [2, 5, 6] or findings(good) != []:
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
