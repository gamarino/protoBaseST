#!/usr/bin/env bash
# The chapters of docs/tutorial/ quote the programs of examples/tutorial/ (and the cluster chapters,
# 13-16, those of examples/cluster/), and must keep quoting them exactly. A chapter names its programs in
# comments, "<!-- example: examples/tutorial/X -->" or "examples/cluster/X"; a cluster program that needs
# an API not built yet lives in examples/cluster/pending/ as X.st.pending, which the test runner does not
# run (its README lists them and the plan task each one waits for); every non-blank line of every
# ```smalltalk and ```python block of the chapter must appear, in order within the block, in one of the
# programs it names. A program edited without its chapter, or the reverse, fails here. The programs
# themselves run as tests (tests/run_tests.sh), so the quoted code runs. Every numbered chapter must name
# at least one program that exists, and every lesson of examples/tutorial and examples/cluster (pending
# ones included) must be named by a chapter. Scope: code blocks only, not prose.
# Indexed queries (plan Task 0): the query chapters (17-19, and chapter 11's indexed section) and the
# guide docs/queries.md, under the same rule, name programs of examples/queries/ too; a program written
# before its API lives in examples/queries/pending/ as X.st.pending, X.sh.pending or X.py.pending (its
# README lists them and the task that moves each one). Every program of examples/queries/ and
# examples/queries/pending/ but a .sh one must be named by a chapter or by the guide. A section whose
# program a later task writes declares it with "<!-- pending example: examples/queries/X (plan task N)
# -->": such a program must not exist yet (once it does, the line becomes an "example:" line, and its
# blocks are checked).
# Model track (rc6 parity programme): the chapters docs/tutorial/model/[0-9][0-9]-*.md are checked under
# the same rules, counted apart, with these differences. Their "example:" lines name examples/model/
# programs, and every examples/model/[0-9][0-9]_* .st, .sh or .py program must be named by one of them
# (build_erp.py and build_modules.py, the builders, are not chapter programs). A ```python block follows
# a "<!-- python: <path> -->" line and is checked, in order, against that file at the tag v2.0.0rc6 of
# the ProtoBase checkout ($PROTOBASE_REPO, default ../ProtoBase, read with git show); with no checkout at
# the default path the check is skipped, visibly; a checkout named through PROTOBASE_REPO (or
# PROTOBASE_REPO_EXPLICIT=1) that is missing, or lacks the tag, fails. A ```smalltalk block that follows
# a "<!-- module: src/protobase/modules/<name>.st -->" line quotes a shipped registry module (phase 2,
# decision P2-22: the chapter quotes the shipped code exactly) and is checked against that file instead
# of the chapter's programs: the file must exist, and the block's lines, blank ones included, must be a
# run of consecutive lines of the file, each equal up to trailing spaces. The step a chapter waits for is
# a Pending marker, an HTML comment the reader of the rendered page does not see (the page's visible
# status note says the same thing without plan steps, decision P2-23). A chapter carrying the phase-3
# Pending marker starts every .st program it names with the four phase-3 guard lines (EXPECT text aside);
# the guard rules apply to .st programs only, so a .sh or .py program a model chapter names carries no
# Smalltalk guard lines (tests/docs/guard_selftests.sh checks both). A chapter whose programs wait for
# different steps (chapter M8: some run, example 2 waits for phase 3) carries another marker starting
# "<!-- pending: phase"; each program it names then carries a well-formed guard (line 2 '"PENDING: phase
# N[ Task M] ...', line 3 "'SKIP: pending phase N[ Task M]' displayNl." with the same step, line 4
# "Smalltalk exit: 0.") or none, and at least one carries one. A chapter without a Pending marker has no
# guarded program.
# An optional argument names another repository root to check (used by tests/docs/guard_selftests.sh);
# the default path of the ProtoBase checkout stays relative to this repository.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
ROOT="$(cd "${1:-$REPO}" && pwd)" || exit 1
command -v python3 >/dev/null 2>&1 || { echo "FAIL: python3 not found, the documentation guard cannot run"; exit 1; }
EXPLICIT="${PROTOBASE_REPO_EXPLICIT-${PROTOBASE_REPO:+1}}"
python3 -I - "$ROOT" "${PROTOBASE_REPO:-$REPO/../ProtoBase}" "$EXPLICIT" <<'PY'
import glob, os, re, subprocess, sys
repo, pbrepo, explicit = sys.argv[1], sys.argv[2], sys.argv[3]
TAG = "v2.0.0rc6"
PENDING_LINE = "<!-- pending: phase 3 (protoBaseST 0.5.0); the programs of this chapter skip until then -->"
GUARD = ['"PENDING: phase 3 (protoBaseST 0.5.0). Remove these two lines when the API of docs/superpowers/specs/2026-12-18-read-api-sketch.md exists."',
         "'SKIP: pending phase 3' displayNl.", "Smalltalk exit: 0."]
PENDING_ANY = "<!-- pending: phase"
GUARD_STEP = re.compile(r'^"PENDING: (phase \d+(?: Task \d+)?)[ .].*"$')
def guard_of(head):
    """None when lines 2-4 carry no guard; the step ('phase 3', 'phase 2 Task 14') of a well-formed
    one; '' for a malformed one (line 2 starts a PENDING comment, the rest does not follow)."""
    if not head or not head[0].startswith('"PENDING:'):
        return None
    m = GUARD_STEP.match(head[0])
    if m and head[1:] == ["'SKIP: pending %s' displayNl." % m.group(1), "Smalltalk exit: 0."]:
        return m.group(1)
    return ""
def tag_file(path):
    r = subprocess.run(["git", "-C", pbrepo, "show", "%s:%s" % (TAG, path)], capture_output=True, text=True)
    return [l.rstrip() for l in r.stdout.split("\n")] if r.returncode == 0 else None
have_checkout = os.path.isdir(pbrepo)
skip_python = (not have_checkout) and not explicit
model_blocks = model_chapters = model_pending = model_modules = 0
bad, named, blocks_checked = [], set(), 0
chapters = sorted(glob.glob(os.path.join(repo, "docs/tutorial/[0-9][0-9]-*.md")))
if not chapters:
    bad.append("no chapter found in docs/tutorial")
chapters.append(os.path.join(repo, "docs/queries.md"))
model = sorted(glob.glob(os.path.join(repo, "docs/tutorial/model/[0-9][0-9]-*.md")))
if not model:
    bad.append("no chapter found in docs/tutorial/model")
n_main = len(chapters)
chapters += model
if not have_checkout and explicit:
    bad.append("PROTOBASE_REPO %s was named but is not a directory: the Python samples cannot be checked" % pbrepo)
for chapter in chapters:
    rel = os.path.relpath(chapter, repo)
    is_model = chapter in model
    text = open(chapter, encoding="utf-8").read()
    kinds = "model" if is_model else "tutorial|cluster|queries"
    programs = re.findall(r"<!-- example: (examples/(?:%s)/[^ ]+) -->" % kinds, text)
    if not programs:
        bad.append("%s names no program (<!-- example: examples/tutorial/..., examples/cluster/... or examples/queries/... -->)" % rel)
    for p, task in re.findall(r"<!-- pending example: (examples/queries/[^ ]+) \(plan task (\d+)\) -->", text):
        if os.path.exists(os.path.join(repo, p)):
            bad.append("%s declares %s pending (plan task %s), but it exists: make it an example: line" % (rel, p, task))
    for line in re.findall(r"<!-- pending example:[^\n]*", text):
        if not re.fullmatch(r"<!-- pending example: examples/queries/[^ ]+ \(plan task \d+\) -->", line):
            bad.append("%s: malformed pending example line: %s" % (rel, line))
    sources = {}
    for p in programs:
        path = os.path.join(repo, p)
        if not os.path.isfile(path):
            bad.append("%s names %s, which does not exist" % (rel, p)); continue
        named.add(p)
        sources[p] = [l.rstrip() for l in open(path, encoding="utf-8").read().split("\n")]
    if is_model:
        lines_ = text.split("\n")
        pending = PENDING_LINE in lines_
        mixed = not pending and any(l.startswith(PENDING_ANY) for l in lines_)
        model_chapters += 1
        guarded = 0
        for p in sources:
            if not p.endswith(".st"):
                continue                            # guard lines are Smalltalk: .sh and .py programs carry none
            head = sources[p][1:4]
            step = guard_of(head)
            if step == "":
                bad.append("%s: lines 2-4 are a malformed guard (PENDING, SKIP with the same step, exit)" % p)
            if pending and head != GUARD:
                bad.append("%s is named by the pending chapter %s but lacks the guard lines 2-4" % (p, rel))
            if not pending and not mixed and step is not None:
                bad.append("%s carries the guard lines, but %s has no Pending marker" % (p, rel))
            if step is not None:
                guarded += 1
                if not sources[p][0].startswith('"EXPECT: '):
                    bad.append("%s: line 1 is not an EXPECT comment" % p)
        if mixed and sources and not guarded:
            bad.append("%s carries a Pending marker, but none of its programs carries a guard" % rel)
        model_pending += guarded
    blocks, cur, raw, prev, pyfile, start = [], None, [], "", None, 0
    for n, line in enumerate(text.split("\n"), 1):
        if cur is None and (line.startswith("```smalltalk") or line.startswith("```python")):
            cur, raw, start = [], [], n
            m = re.fullmatch(r"<!-- python: (\S+) -->", prev.strip())
            pyfile = (m.group(1) if m else "") if line.startswith("```python") else None
            mm = re.fullmatch(r"<!-- module: (src/protobase/modules/[A-Za-z0-9_]+\.st) -->", prev.strip())
            modfile = mm.group(1) if (mm and is_model and line.startswith("```smalltalk")) else None
            if is_model and prev.strip().startswith("<!-- module:") and not modfile:
                bad.append("%s:%d: malformed module line before a smalltalk block: %s" % (rel, n, prev.strip()))
        elif cur is not None and line.startswith("```"):
            if is_model:
                model_blocks += 1
            if modfile is not None:
                mpath = os.path.join(repo, modfile)
                if not os.path.isfile(mpath):
                    bad.append("%s:%d: %s does not exist" % (rel, start, modfile))
                else:
                    mlines = [l.rstrip() for l in open(mpath, encoding="utf-8").read().split("\n")]
                    k = len(raw)
                    if not raw or not any(mlines[i:i + k] == raw for i in range(len(mlines) - k + 1)):
                        # name the first line that breaks the longest run starting at a match of the block's first line
                        best = 0
                        for i in range(len(mlines)):
                            j = 0
                            while j < k and i + j < len(mlines) and mlines[i + j] == raw[j]:
                                j += 1
                            best = max(best, j)
                        where = start + 1 + min(best, max(k - 1, 0))
                        bad.append("%s:%d: the block is not a run of consecutive lines of %s (first line that differs: %s)"
                                   % (rel, where, modfile, raw[best].strip() if best < k else ""))
                model_modules += 1
            elif is_model and pyfile is not None:
                if not pyfile:
                    bad.append("%s:%d: a python block without a <!-- python: <path> --> line before it" % (rel, start))
                elif not skip_python:
                    lines = tag_file(pyfile) if have_checkout else None
                    if lines is None:
                        bad.append("%s:%d: %s is not in %s at %s" % (rel, start, pyfile, pbrepo, TAG))
                    else:
                        pos = 0
                        for ln, l in cur:
                            try:
                                pos = lines.index(l, pos) + 1
                            except ValueError:
                                bad.append("%s:%d: not in %s at %s, in order: %s" % (rel, ln, pyfile, TAG, l.strip()))
                                break
            else:
                blocks.append(cur)
            cur = None
        elif cur is not None:
            raw.append(line.rstrip())
            if line.strip():
                cur.append((n, line.rstrip()))
        prev = line
    for block in blocks:
        def found_in(lines):
            pos = 0
            for _, line in block:
                try:
                    pos = lines.index(line, pos) + 1
                except ValueError:
                    return False
            return True
        if not any(found_in(lines) for lines in sources.values()):
            first = block[0]
            bad.append("%s:%d: the block is not in %s, in order (first line: %s)"
                       % (rel, first[0], " or ".join(dict.fromkeys(programs)) or "any program", first[1].strip()))
        if not is_model:
            blocks_checked += 1
lessons = sorted(os.path.relpath(f, repo) for f in glob.glob(os.path.join(repo, "examples/tutorial/[0-9][0-9]_*"))
                 + glob.glob(os.path.join(repo, "examples/cluster/[0-9][0-9]_*"))
                 + glob.glob(os.path.join(repo, "examples/cluster/pending/[0-9][0-9]_*"))
                 if f.endswith(".st") or f.endswith(".sh") or f.endswith(".st.pending"))
lessons += sorted(os.path.relpath(f, repo) for f in glob.glob(os.path.join(repo, "examples/queries/*"))
                  + glob.glob(os.path.join(repo, "examples/queries/pending/*"))
                  if f.endswith((".st", ".py", ".st.pending", ".py.pending")))
for f in sorted(glob.glob(os.path.join(repo, "examples/model/[0-9][0-9]_*"))):
    if f.endswith((".st", ".sh", ".py")) and os.path.relpath(f, repo) not in named:
        bad.append("%s is not named by any model chapter" % os.path.relpath(f, repo))
for lesson in lessons:
    if lesson not in named and not lesson.endswith(".sh"):
        bad.append("%s is not named by any chapter or by docs/queries.md" % lesson)
if bad:
    print("\n".join(bad)); sys.exit(1)
print("docs/tutorial and docs/queries.md: %d blocks in %d documents are in their programs; model track: %d blocks in %d chapters (%d quoting shipped modules), %d programs pending"
      % (blocks_checked, n_main, model_blocks, model_chapters, model_modules, model_pending))
if skip_python:
    print("SKIP: Python samples not checked (no ProtoBase checkout)")
PY
