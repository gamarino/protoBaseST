#!/usr/bin/env bash
# Guards the order in which the model track (docs/tutorial/model/) teaches its vocabulary. The
# glossary, docs/tutorial/model/glossary.md, holds one table with the header
# "| Term | Plain definition | Taught in | Smalltalk analogue |". Rules:
#   1. The table parses: four columns, "Taught in" is M0 to M13 or "concepts", "Smalltalk analogue"
#      is not empty, rows are sorted case-insensitively by term, no term is listed twice.
#   2. A chapter docs/tutorial/model/NN-*.md (NN = 00 to 13, taken as Mk) must not use, in its prose,
#      a term taught in a later chapter Mj (j > k). Prose is the text outside fenced blocks, inline
#      code spans and HTML comments; a match is case-insensitive, whole words, the term or a variant
#      listed after a slash, with the plural forms (-s, -es, -ies). README.md of the track counts as M0.
#   3. A term taught in Mk, whose chapter file exists, must occur in the prose of that chapter.
# docs/concepts/ and the glossary itself are not checked. An optional argument names another
# repository root (used by the negative test of the guard).
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
ROOT="$(cd "${1:-$REPO}" && pwd)" || exit 1
command -v python3 >/dev/null 2>&1 || { echo "FAIL: python3 not found, the glossary guard cannot run"; exit 1; }
python3 -I - "$ROOT" <<'PY'
import glob, os, re, sys
root = sys.argv[1]
model = os.path.join(root, "docs", "tutorial", "model")
rel = lambda p: os.path.relpath(p, root)
gloss = os.path.join(model, "glossary.md")
if not os.path.isfile(gloss):
    print("%s: no such file" % rel(gloss)); sys.exit(1)
HEADER = ["Term", "Plain definition", "Taught in", "Smalltalk analogue"]
bad, terms, seen, rows = [], [], set(), None
lines = open(gloss, encoding="utf-8").read().split("\n")
def cells(line):
    return [c.strip() for c in re.split(r"(?<!\\)\|", line.strip().strip("|"))]
for n, line in enumerate(lines, 1):
    if line.strip().startswith("|") and cells(line) == HEADER:
        rows = n; break
if rows is None:
    print("%s: no table with the header | %s |" % (rel(gloss), " | ".join(HEADER))); sys.exit(1)
prev = None
for n in range(rows + 2, len(lines) + 1):          # skip the header and the separator line
    line = lines[n - 1]
    if not line.strip().startswith("|"): break
    c = cells(line)
    where = "%s:%d" % (rel(gloss), n)
    if len(c) != 4:
        bad.append("%s: %d columns, expected 4" % (where, len(c))); continue
    term, _, taught, analogue = c
    if not re.match(r"^(M([0-9]|1[0-3])|concepts)$", taught):
        bad.append('%s: "%s": Taught in "%s" is not M0 to M13 or concepts' % (where, term, taught))
    if not analogue:
        bad.append('%s: "%s": Smalltalk analogue is empty' % (where, term))
    key = term.lower()
    if prev is not None and key < prev:
        bad.append('%s: "%s" is out of alphabetical order' % (where, term))
    prev = key
    if key in seen: bad.append('%s: "%s" is listed twice' % (where, term))
    seen.add(key)
    variants = [v.strip() for v in term.split("/") if v.strip()]
    terms.append((term, variants, taught))
def forms(v):
    base = re.escape(v)
    plural = [base + "s", base + "es"]
    if v.endswith("y"): plural.append(re.escape(v[:-1]) + "ies")
    return r"(?<![\w-])(?:" + "|".join([base] + plural) + r")(?![\w-])"
def prose(path):
    text = open(path, encoding="utf-8").read()
    text = re.sub(r"<!--.*?-->", lambda m: "\n" * m.group(0).count("\n"), text, flags=re.S)
    out, fence = [], False
    for line in text.split("\n"):
        if re.match(r"^\s*(```|~~~)", line): fence = not fence; out.append(""); continue
        out.append("" if fence else re.sub(r"`[^`]*`", "", line))
    return out
chapters = {}
for p in sorted(glob.glob(os.path.join(model, "[0-9][0-9]-*.md"))):
    k = int(os.path.basename(p)[:2])
    if 0 <= k <= 13: chapters[p] = k
readme = os.path.join(model, "README.md")
if os.path.isfile(readme): chapters[readme] = 0
checked = 0
for path, k in chapters.items():
    checked += 1
    body = prose(path)
    for term, variants, taught in terms:
        if not re.match(r"^M(\d+)$", taught): continue
        j = int(taught[1:])
        rx = re.compile("|".join(forms(v) for v in variants), re.I)
        if j > k:
            for n, line in enumerate(body, 1):
                if rx.search(line):
                    bad.append('%s:%d: "%s" is taught in M%d' % (rel(path), n, variants[0], j))
        elif j == k and path != readme and not any(rx.search(l) for l in body):
            bad.append('%s: "%s" is taught in M%d but not used there' % (rel(path), variants[0], k))
for b in bad: print(b)
if bad:
    print("FAIL: %d problems in the model glossary order" % len(bad)); sys.exit(1)
print("model glossary: %d terms, %d chapters checked" % (len(terms), checked))
PY
