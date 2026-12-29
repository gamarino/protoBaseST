#!/usr/bin/env bash
# Guards docs/reference.md, the README, the chapters of docs/tutorial/ and examples/tutorial/README.md
# against invented API: every backticked selector in them
# must be defined in src/protobase/*.st, src/protobase/cluster/*.st and src/protobase/modules/*.st (as `Class >> selector` or `Class class >> selector`), or be
# on the short allow-list of names that are not protoBaseST's (Python names, protoST kernel
# selectors, words that are not selectors). Keyword selectors are checked part by part
# (`setAt:value:` needs both `setAt:` and `value:` to exist in one defined selector's parts, and the
# whole selector to exist when it has two or more parts), unary ones as written. It does not check
# behaviour: tests/docs/tutorial_snippets.st does for the tutorial, and the programs of
# examples/tutorial (which the chapters quote, tutorial_chapters_sync.sh) run as tests.
# The two orientation chapters, docs/tutorial/gemstone.md and soil.md, name the selectors of
# GemStone/S and Soil to compare them; those foreign names are listed below, per file, and are
# allowed only there.
# docs/queries.md (the indexed-queries guide) is guarded too. Documentation is written before the
# API it describes (plan call IP5): tests/docs/pending_selectors.tsv lists, one per line, a
# selector the documents cite before it exists and the plan task (1 to 22, a lettered one such as 12b or 14a
# included) whose Interfaces block produces it ("<selector><TAB><task>"; "#" lines and blank lines are comments); a selector the
# vectors phase builds names its task as the addendum does, V1 to V10 (Addendum V, section 7;
# docs/superpowers/specs/2026-11-19-vectors-addendum.md). A pending
# selector, and each keyword part of one, is accepted like a defined selector. A listed selector
# that is now defined in src/protobase, or that no document cites any more, is an error (a stale
# line: the task that builds it removes it), and so is a malformed line, a task outside 1-22 (with an
# optional letter, a or b) and V1-V10, or a duplicate. With PENDING_FINAL=1 (the final task) any line left is an error. The marker
# "[measured in T<n>: ...]" or "[measured in V<n>: ...]" (tests/docs/measured_markers.sh) and a file citation
# (`keyed.py:596-622`) are not selectors and are skipped.
# Granularity limits of the pending list: a selector is listed once, under the first task whose
# Interfaces block produces it (`describe` is Task 2's although Task 5 defines it on terms too;
# `rows` is Task 6's although Task 9's pager answers it too), so the line goes when that first
# definition lands, whatever class later ones are on. Keyword parts are matched separately, as
# above: a span `name: n keySpec: k` is accepted because `name:` and `keySpec:` are each a part of
# some defined or pending selector, without proving that `name:keySpec:` itself is either; only a
# span written as one selector (`name:keySpec:`) is checked whole.
# Citation (what keeps a pending line from being stale): a span cites a pending selector when it
# is that selector, when its keyword parts joined in order are that selector (`orderBy: aKey
# descending: aBoolean` cites orderBy:descending:, even when `descending:` is also a part of a
# defined selector), or when it is a lone keyword part of no defined selector that belongs to that
# pending selector. A lone part that some defined selector has never cites a pending one.
# The model track (docs/tutorial/model/*.md, rc6 parity programme) is guarded too, with one
# difference: its unary spans are mostly names of the stored model (`title`, `owner`, `total`),
# which an entity answers through doesNotUnderstand: and no method defines (spelling S3-A of
# docs/superpowers/plans/2026-12-20-phase3-semantic-read.md), and values (`lead`, `erp_model`). So
# there a unary span is accepted when it is defined, pending or allowed, or when it is a model name: a word
# of the chapter's own code blocks, of the model track's programs and builders (examples/model/*.st,
# examples/model/*.py) or of the Smalltalk versions of the registry modules (src/protobase/modules/*.st),
# which hold every name of the stored model the chapters read. Any other unary span is an error, so an
# invented or misspelt API name (`asDictionry`) in the prose is caught. Its keyword selectors are checked as
# everywhere, and the labels and Python names its prose quotes are listed in `model_words`, allowed only
# there. A selector of that programme's plan names its task, 10 to 22 or a lettered one (12b, 14a; the plan's
# numbering; the queries plan, whose tasks are 1-9, is done).
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
command -v python3 >/dev/null 2>&1 || { echo "FAIL: python3 not found, the selector guard cannot run"; exit 1; }
PENDING_FINAL="${PENDING_FINAL:-}" python3 -I - "$REPO" <<'PY'
import re, sys, glob, os
repo = sys.argv[1]
defined = set()
for f in glob.glob(repo + "/src/protobase/*.st") + glob.glob(repo + "/src/protobase/cluster/*.st") + glob.glob(repo + "/src/protobase/modules/*.st") + [repo + "/src/protobase.st"]:
    for line in open(f, encoding="utf-8"):
        m = re.match(r"^\S+(?: class)? >> (.+)$", line.rstrip())
        if not m:
            continue
        head = m.group(1).strip()
        if re.match(r"^[A-Za-z_]\w*$", head):
            defined.add(head)
        elif re.match(r"^[A-Za-z_]\w*:", head):
            defined.add("".join(re.findall(r"[A-Za-z_]\w*:", head)))
        else:
            defined.add(head.split()[0])
# selectors of protoST's kernel, Python names and plain words that appear in backticks (`many` and `one`: rc6's
# cardinality names; `probe`: a label of the semantic history verifier's prose)
allow = set("""
new name size isEmpty notEmpty at: at:ifAbsent: includesKey: do: keysAndValuesDo: keys values
asArray printOn: = hash printNl value: value ifTrue: ifFalse: close deleteAll pathString
detect:ifNone: signal: messageText on:do: wait copyWith: copyWithout: copyWithoutIndex:
get: set: abort commit isActive displayNl pid temp collect: select: includes:
withAll: with:value: remove: add:
get_root_object set_root_object remove_root_object root_names new_mutable get_mutable
set_mutable remove_mutable mutable_names new_list new_dictionary new_hash_dictionary new_set
new_counted_set new_object new_database open_database list_databases new_transaction
snapshot_at with_ has_defined_attr get_at set_at insert_at remove_at append_first append_last
recover_root bind_root force_rejoin rejoin_blocked
add_index remove_index register_extractor unregister_extractor extractor_version plan_query or:
extend slice head tail has union intersection difference count_of index_names get_index items
register_atom_class is_active committed_at lock_timeout retries backoff keys values
asFrozenDict asOf: tr: asActor wait EXPECT: protost bytes date ensure:
flock fsync nil true false proto_db remove aName atom_pointer context cluster_term current pair n i v repr
avl calendar codec collections decimal errors framing net notation publisher registry roots round store transactions uuid zonekeys
raisedTo: squared asFloat
install_plan with_parents
allSatisfy: anySatisfy: detect: reject: inject: into: at:put: fromString: subclass: instanceVariableNames: isSameFileAs: utf8Decoded
many one probe
""".split())
# selectors of GemStone/S and Soil, cited from their documentation by the chapters of
# docs/tutorial/ (mainly gemstone.md and soil.md) to compare them; they are not protoBaseST's and
# are allowed only in docs/tutorial/
foreign = set("""
commitTransaction abortTransaction continueTransaction migrateTo: migrateInstancesTo:
migrateFrom:instVarMap: cluster clusterDepthFirst markForCollection
createOnPath: openOnPath: root: makeRoot: markDirty: commitAndContinue
newTransactionForVersion: allVersionsOf: garbageCollect renameClassNamed:to: isFsyncEnabled
beAutomaticWriteTracking beManualWriteTracking transactionConflicts
""".split())
# words of the model track (docs/tutorial/model/) that are not selectors: the label of a skipped
# program's line (`SKIP:`), labels of printed figures (`assistant: 6500.0`) and Python spans
# (`lambda each: ...`, `with snapshot:`); allowed only there
# Since the model track's unary spans are checked too: Smalltalk and Python words its prose names
# (`super`, `classmethod`), the hypothetical method of M1's drift story (`retailSales`), and rc6 test names
# (`super_items`, `test_two_databases_...`) cited in the "For maintainers" lines. Python's `all` and `any`, which
# the prose compares with allSatisfy: and anySatisfy:, and the placeholder method name `m` (once allowed only because
# a comment of a program held the words; comments whitelist nothing since the final fix wave, finding L39).
model_words = set("""
SKIP: assistant: model: report: each: e: snapshot:
super classmethod retailSales super_items all any m
test_two_databases_installing_in_opposite_orders_compose_the_same_registry
""".split())
# selectors the programs of examples/tutorial define themselves (Book >> isClassic...), which the
# chapters quote; allowed only in docs/tutorial/ and examples/tutorial/README.md
lessons = set()
for f in glob.glob(repo + "/examples/tutorial/*.st"):
    for line in open(f, encoding="utf-8"):
        m = re.match(r"^\S+(?: class)? >> (.+)$", line.rstrip())
        if m:
            head = m.group(1).strip()
            lessons.add(head if re.match(r"^[A-Za-z_]\w*$", head) else "".join(re.findall(r"[A-Za-z_]\w*:", head)))
parts = {p for d in defined for p in re.findall(r"[A-Za-z_]\w*:", d)}
# the pending selectors (plan call IP5)
pending, bad = {}, []
pending_file = repo + "/tests/docs/pending_selectors.tsv"
for n, line in enumerate(open(pending_file, encoding="utf-8"), 1):
    line = line.rstrip("\n")
    if not line.strip() or line.startswith("#"):
        continue
    m = re.fullmatch(r"((?:[A-Za-z_]\w*:)+|[a-z]\w*)\t((?:[1-9]|1[0-9]|2[0-2])[ab]?|V(?:[1-9]|10))", line)
    if not m:
        bad.append("tests/docs/pending_selectors.tsv:%d: malformed line (want <selector><TAB><task 1-22, optionally lettered a or b, or V1-V10>): %r" % (n, line)); continue
    sel = m.group(1)
    if sel in pending:
        bad.append("tests/docs/pending_selectors.tsv:%d: %s is listed twice" % (n, sel)); continue
    pending[sel] = m.group(2)
    if sel in defined:
        bad.append("tests/docs/pending_selectors.tsv:%d: %s is defined in src/protobase now: remove the stale line (task %s)" % (n, sel, m.group(2)))
    if os.environ.get("PENDING_FINAL") == "1":
        bad.append("tests/docs/pending_selectors.tsv:%d: %s is still pending (task %s), and PENDING_FINAL=1" % (n, sel, m.group(2)))
pending_parts = {}
for sel in pending:
    for p in re.findall(r"[A-Za-z_]\w*:", sel):
        pending_parts.setdefault(p, []).append(sel)
used = set()
docs = ["docs/reference.md", "docs/queries.md", "README.md", "examples/tutorial/README.md"]
# docs/tutorial/erp.md is the ERP walk-through, whose code tutorial_snippets.st runs; its prose
# names variables and roots in backticks, so it stays outside this guard, as before its move
docs += sorted(os.path.relpath(f, repo) for f in glob.glob(repo + "/docs/tutorial/*.md")
               if not f.endswith("/erp.md"))
# the model track: a unary span there may also be a model name (see the header)
docs += sorted(os.path.relpath(f, repo) for f in glob.glob(repo + "/docs/tutorial/model/*.md"))
model_names = set()
for f in (glob.glob(repo + "/examples/model/*.st") + glob.glob(repo + "/examples/model/*.py")
          + glob.glob(repo + "/src/protobase/modules/*.st")):
    source = open(f, encoding="utf-8").read()
    # names of code only: a word of a comment ("..." in Smalltalk; # and docstrings in Python) whitelists nothing
    if f.endswith(".st"):
        # a Smalltalk comment is "..." outside a string literal ('...') and a character literal ($x)
        source = re.sub(r"\$.|'(?:[^']|'')*'|\"[^\"]*\"",
                        lambda m: "" if m.group(0).startswith('"') else m.group(0), source)
    else:
        source = re.sub(r'"""(?:.|\n)*?"""', "", source)
        source = re.sub(r"'''(?:.|\n)*?'''", "", source)
        source = re.sub(r"#[^\n]*", "", source)
    model_names.update(re.findall(r"[A-Za-z_]\w*", source))
# module names (each module's moduleName): allowed in backticks after the word module or modules
module_names = set()
for f in (glob.glob(repo + "/src/protobase/modules/*.st") + glob.glob(repo + "/tests/fixtures/modules/*.st")
          + glob.glob(repo + "/examples/model/*.st")):
    module_names.update(re.findall(r"moduleName\s*\^\s*'([A-Za-z_]\w*)'", open(f, encoding="utf-8").read()))
for doc in docs:
    allow_here = allow | (foreign | lessons | {p for d in lessons for p in re.findall(r"[A-Za-z_]\w*:", d)}
                          if doc.startswith(("docs/tutorial/", "examples/tutorial/")) else set())
    model_doc = doc.startswith("docs/tutorial/model/")
    if model_doc:
        allow_here = allow_here | model_words
    text = open(repo + "/" + doc, encoding="utf-8").read()
    names_here = model_names | set(re.findall(r"[A-Za-z_]\w*", "".join(re.findall(r"```.*?```", text, flags=re.S)))) \
        if model_doc else set()
    text = re.sub(r"```.*?```", "", text, flags=re.S)
    if doc == "docs/reference.md":
        # the module load list ("`Import from: 'protobase'.` loads, in order, ...") names modules,
        # not selectors: that one paragraph is skipped, and no module name is allowed elsewhere
        text = re.sub(r"`Import from: 'protobase'\.` loads, in order,.*?(?:\n\n|\Z)", "", text, flags=re.S)
    module_spans = set()
    for m in re.finditer(r"\bmodules? ((?:`[A-Za-z_]\w*`(?:,| and| or)? ?)+)", text):
        module_spans.update(n for n in re.findall(r"`([A-Za-z_]\w*)`", m.group(1)) if n in module_names)
    for span in re.findall(r"`([^`\n]+)`", text):
        if span in module_spans:
            continue   # a module's name after the word module or modules, not a selector
        # a message pattern: keep the keyword parts (drop arguments), e.g. "setAt: k value: v"
        if re.fullmatch(r"\[measured in [TV]<n>: [^\]]*\]", span):
            continue   # the marker convention, not a selector
        if re.fullmatch(r"[\w./-]+\.(?:py|rst|st|md|sh)(?::\d+(?:-\d+)?)?", span):
            continue   # a file citation (keyed.py:596-622), not a selector
        bare = re.sub(r"'[^']*'|\"[^\"]*\"|<[^>]*>", "", span)   # string literals are not selectors
        # A message pattern cites the pending selector its keyword parts join into
        # (`orderBy: aKey descending: aBoolean` cites orderBy:descending:), whether or not its
        # parts are also parts of defined selectors.
        joined = "".join(re.findall(r"[A-Za-z_]\w*:", bare))
        if joined in pending:
            used.add(joined)
        for tok in re.findall(r"(?:[A-Za-z_]\w*:)+", bare):
            if tok in defined or tok in allow_here:
                continue
            if all(p in parts or p in allow_here for p in re.findall(r"[A-Za-z_]\w*:", tok)) and tok.count(":") == 1:
                continue
            if tok in pending:
                used.add(tok); continue
            if tok.count(":") == 1 and tok in pending_parts:
                used.update(pending_parts[tok]); continue
            bad.append("%s: `%s` has no definition of %s in src/protobase" % (doc, span, tok))
        if re.fullmatch(r"[a-z]\w*", span) and span not in defined and span not in allow_here:
            if span in pending:
                used.add(span); continue
            if model_doc and span in names_here:
                continue   # a name of the stored model or a value, not a selector (see the header)
            bad.append("%s: `%s` is not a unary selector defined in src/protobase" % (doc, span))
for sel in sorted(set(pending) - used - defined):
    bad.append("tests/docs/pending_selectors.tsv: %s (task %s) is cited by no document: remove the line" % (sel, pending[sel]))
if bad:
    print("\n".join(sorted(set(bad)))); sys.exit(1)
def task_order(t):
    # the queries plan's tasks 1-9 and the phase-3 plan's 10-22 (12a before 12b) first, then the vectors
    # phase's V1-V10
    return (1, int(t[1:]), "") if t.startswith("V") else (0, int(t.rstrip("ab")), t[-1] if t[-1] in "ab" else "")
print("every backticked selector of %d documents is defined in src/protobase, or pending (%d selectors: %s)"
      % (len(docs), len(pending), ", ".join("%s %d" % (t if t.startswith("V") else "T" + t, sum(1 for v in pending.values() if v == t))
                                            for t in sorted(set(pending.values()), key=task_order))))
PY
