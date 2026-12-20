#!/usr/bin/env bash
# Guards the order in which the model track (docs/tutorial/model/) teaches its vocabulary. The
# glossary, docs/tutorial/model/glossary.md, holds one table with the header
# "| Term | Plain definition | Taught in | Smalltalk analogue |". Rules:
#   1. The table parses: four columns, "Taught in" is M0 to M13 or "concepts", "Smalltalk analogue"
#      is not empty, rows are sorted case-insensitively by term, no term is listed twice.
#   2. A chapter docs/tutorial/model/NN-*.md (NN = 00 to 13, taken as Mk) must not use, in its prose,
#      a term taught in a later chapter Mj (j > k). Prose is the text outside fenced blocks, inline
#      code spans and HTML comments, without blockquote ("> ") and list item ("- ", "1. ") markers. A
#      fence opens after those markers too (inside a quote, under an item) and closes on a line of the
#      same character at least as long; an inline code span (a run of backticks closed by a run of the
#      same length) may wrap within its paragraph; an escape or comment written inside code is code. A
#      match is case-insensitive, whole words, the term or a variant listed after a slash, with the
#      plural forms (-s, -es, -ies). README.md of the track counts as M0.
#   3. A term taught in Mk, whose chapter file exists, must occur in the prose of that chapter.
# Inflection: only the plain forms of a term and its -s, -es and -ies plurals are recognised; irregular
# forms and verb endings are not, so list them as variants. A term wrapped across a line break matches,
# inside a blockquote or a list item too; a blank line, a blank quoted line and the start of a list item
# are barriers. tests/docs/guard_selftests.sh holds the guard's own cases.
# Escape, for the ordinary English word that happens to be a term:
#   <!-- glossary-ok: term[, term...] -->
# exempts those terms (and plurals) in the paragraph that holds the comment or, when the comment
# stands alone, in the paragraph that follows it (a paragraph ends at a blank line). A name that is
# not a glossary term, or an escape that exempts nothing, is an error. Never use it to use a concept
# before its chapter.
# Table of contents: in a Markdown table whose header row has both a "Chapter" and a "Runs from" column,
# the cells of the "Chapter" column are chapter titles, not prose, and are exempt (a title may carry a
# term, as "Relations and roles" does); every other cell of that table stays checked.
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
ESC = re.compile(r"<!--\s*glossary-ok:(.*?)-->", re.S)
QUOTE = re.compile(r"^(?:[ \t]{0,3}>[ \t]?)+")     # one or more blockquote markers
ITEM = re.compile(r"^[ \t]*(?:[-*+]|\d{1,9}[.)])(?:[ \t]+|$)")
FENCE = re.compile(r"^[ \t]*(`{3,}|~{3,})")
def unquote(line):
    """The line without its blockquote markers, and whether it had any."""
    m = QUOTE.match(line)
    return (line[m.end():], True) if m else (line, False)
def blank(line):
    return not unquote(line)[0].strip()
def mask_code(raw):
    """raw with every fenced block and inline code span blanked out (newlines kept, so line numbers hold).
    A fence opens after any blockquote markers and list marker, closes on a line of the same character at
    least as long; an inline code span is a run of backticks closed by the next run of the same length in
    the same paragraph (it may wrap across lines)."""
    out, fence = [], None                           # fence: (character, length) of the open fence
    for line in raw.split("\n"):
        body, _ = unquote(line)
        m = ITEM.match(body)
        if m and fence is None: body = body[m.end():]
        f = FENCE.match(body)
        if fence is None and f:
            fence = (f.group(1)[0], len(f.group(1))); out.append(""); continue
        if fence is not None:
            if f and f.group(1)[0] == fence[0] and len(f.group(1)) >= fence[1] and not body[f.end():].strip():
                fence = None
            out.append(""); continue
        out.append(line)
    text, i, lines = [], 0, out
    while i < len(lines):                           # paragraphs: inline spans never cross a blank line
        if blank(lines[i]): text.append(lines[i]); i += 1; continue
        j = i
        while j + 1 < len(lines) and not blank(lines[j + 1]): j += 1
        para = "\n".join(lines[i:j + 1])
        res, k = [], 0
        while k < len(para):
            if para[k] != "`": res.append(para[k]); k += 1; continue
            run = len(re.match(r"`+", para[k:]).group(0))
            close = re.compile(r"(?<!`)`{%d}(?!`)" % run).search(para, k + run)
            if close is None: res.append(para[k:k + run]); k += run; continue
            res.append(re.sub(r"[^\n]", " ", para[k:close.end()])); k = close.end()
        text.extend("".join(res).split("\n")); i = j + 1
    return "\n".join(text)
def load(path):
    """Returns (joined prose, offset->line map, escapes). Prose has no code, fences or comments, and no
    blockquote or list markers; its line breaks are single spaces (a blank line, a blank quoted line and the
    start of a list item are barriers), so a wrapped term still matches, inside a quote or an item too."""
    raw = open(path, encoding="utf-8").read()
    masked = mask_code(raw)                         # an escape or a comment inside code is code, not markup
    escapes = []                                    # (first line, last line, [term names])
    for m in ESC.finditer(masked):
        first = masked.count("\n", 0, m.start()) + 1
        escapes.append((first, first + m.group(0).count("\n"),
                        [t.strip().lower() for t in m.group(1).split(",") if t.strip()]))
    text = re.sub(r"<!--.*?-->", lambda m: "\n" * m.group(0).count("\n"), masked, flags=re.S)
    lines, starts, toc = [], [], None               # toc: index of the Chapter column of a table of contents
    def split(line): return re.split(r"(?<!\\)\|", line.strip())[1:-1]
    for line in text.split("\n"):
        line, _ = unquote(line)
        m = ITEM.match(line)
        starts.append(bool(m))
        if m: line = line[m.end():]
        if line.strip().startswith("|"):
            c = [x.strip() for x in split(line)]
            if toc is None and "Chapter" in c and "Runs from" in c: toc = c.index("Chapter")
            elif toc is not None and toc < len(c) and not re.match(r"^:?-+:?$", c[toc]):
                c2 = split(line); c2[toc] = ""; line = "|" + "|".join(c2) + "|"
        else: toc = None
        lines.append(line)
    # paragraphs of the raw text: runs of non-blank lines (a quoted line with nothing after its markers is
    # blank); an escape covers its own paragraph and, when it stands alone in one, the next
    rawlines = raw.split("\n")
    paras, i = [], 0
    while i < len(rawlines):
        if not blank(rawlines[i]):
            j = i
            while j + 1 < len(rawlines) and not blank(rawlines[j + 1]): j += 1
            paras.append((i + 1, j + 1)); i = j + 1
        else: i += 1
    regions = []
    for first, last, names in escapes:
        reg = []
        for idx, (f, l) in enumerate(paras):
            if f <= last and first <= l:
                reg.append((f, l))
                rest = re.sub(r"<!--.*?-->", "", "\n".join(unquote(x)[0] for x in rawlines[f - 1:l]), flags=re.S)
                if not rest.strip() and idx + 1 < len(paras): reg.append(paras[idx + 1])
        regions.append((first, names, reg))
    buf, where = [], []
    for n, line in enumerate(lines, 1):
        if starts[n - 1]: buf.append("\x00"); where.append(n)
        if line.strip():
            for ch in re.sub(r"\s+", " ", line.strip()) + " ": buf.append(ch); where.append(n)
        else: buf.append("\x00"); where.append(n)
    return "".join(buf), where, regions
chapters = {}
for p in sorted(glob.glob(os.path.join(model, "[0-9][0-9]-*.md"))):
    k = int(os.path.basename(p)[:2])
    if 0 <= k <= 13: chapters[p] = k
readme = os.path.join(model, "README.md")
if os.path.isfile(readme): chapters[readme] = 0
byname = {}
for term, variants, taught in terms:
    for v in variants: byname[v.lower()] = (term, taught)
checked = honoured = 0
for path, k in chapters.items():
    checked += 1
    body, where, regions = load(path)
    used = {}                                       # (escape index, name) -> times exempted
    for ei, (first, names, reg) in enumerate(regions):
        for nm in names:
            if nm not in byname:
                bad.append('%s:%d: glossary-ok names "%s", which is not a glossary term' % (rel(path), first, nm))
            else: used[(ei, nm)] = 0
    for term, variants, taught in terms:
        if not re.match(r"^M(\d+)$", taught): continue
        j = int(taught[1:])
        rx = re.compile("|".join(forms(v) for v in variants), re.I)
        hits = [where[m.start()] for m in rx.finditer(body)]
        if j > k:
            vs = {v.lower() for v in variants}
            reported = set()
            for n in hits:
                ok = False
                for ei, (first, names, reg) in enumerate(regions):
                    hit = [nm for nm in names if nm in vs]
                    if hit and any(f <= n <= l for f, l in reg):
                        ok = True
                        for nm in hit: used[(ei, nm)] += 1
                if not ok and n not in reported:
                    reported.add(n)
                    bad.append('%s:%d: "%s" is taught in M%d' % (rel(path), n, variants[0], j))
        elif j == k and path != readme and not hits:
            bad.append('%s: "%s" is taught in M%d but not used there' % (rel(path), variants[0], k))
    for ei, (first, names, reg) in enumerate(regions):
        spent = [used.get((ei, nm), 0) for nm in names if (ei, nm) in used]
        for nm in names:
            if (ei, nm) in used and used[(ei, nm)] == 0:
                bad.append('%s:%d: glossary-ok "%s" exempts nothing' % (rel(path), first, nm))
        if spent and all(spent): honoured += 1
for b in bad: print(b)
if bad:
    print("FAIL: %d problems in the model glossary order" % len(bad)); sys.exit(1)
print("model glossary: %d terms, %d chapters checked, %d escapes honoured" % (len(terms), checked, honoured))
PY
