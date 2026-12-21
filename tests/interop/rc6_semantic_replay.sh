#!/usr/bin/env bash
# The replay driver of the semantic layer (plan phase 3, Task 2b; extended per call kind by Tasks 11-16):
#   rc6_semantic_replay.sh [--kind k,...] [--space glob] [--part i/n] [--keys k1,k2]
# The default (no option) replays every kind over every space and is far over the runner's per-test cap; the runner
# runs the parts instead (TOOLING lists this file).
# rc6_semantic_corpus.sh generates the rc6 corpus into a mktemp -d directory and records what proto_db v2.0.0rc6's
# semantic session answers over it (py_rc6_semantic_record.py states the record format). Each selected record is
# then answered by protoBaseST: _st_rc6_semantic_replay.st, one process per space, answers each call on
# (space openDatabase: database) snapshotAt: ref and writes its outcome through PBSemanticJson; and
# compare_semantic.py --strict compares the recorded outcomes ({answer or refusal, members}) with protoBaseST's,
# in record order, naming each record by space, line, call and source, and giving it each record's call kind
# (--calls: explain and terms are checked for presence only in a query's answer).
#
# Selection:
# - --kind k,...: only these call kinds, among the recorder's (CALLS of py_rc6_semantic_record.py, the one list:
#   describe, describe_qualified, list_entities, catalog, version, verified_queries, lineage, query); 'none' selects
#   no kind. Default: every kind.
# - --space glob: only the spaces whose corpus path matches the glob (Python fnmatch); a glob that matches no
#   space with records fails. Default: every space.
# - --part i/n: only part i of n of the (glob-selected) spaces, so that the whole replay runs as n tests that each
#   fit the runner's 600 s per test (rc6_semantic_replay_part<i>.sh, decision P3-18). The parts are a partition by
#   construction: the spaces are taken by descending number of records in the corpus (every kind, so a part does
#   not move as later tasks make kinds replayable; ties by path) and each goes to the part with the fewest records so
#   far (ties to the lowest part). The corpus is pinned (counts.json), so the parts are the same at every run. A part
#   that is given no space fails.
# - --keys k1,k2: handed to compare_semantic.py: only these keys of each answer are compared, strictly (a layer task
#   that owns only part of an answer, such as Task 10's 'migrations' key of describe). Printed as a NOTE line.
# Of the selected records, three kinds are held out, each counted and printed, never failed and never silent:
# held_out "q4" (gate Q4: databases listing library_model or erp_priced; Task 17 Step 5) as 'held out (q4): N',
# pending_writes (a session that read writes no ref names) as 'held out (pending_writes): N', and the query records
# whose outcome Task 15 makes (a refusal of refuse_before_reading, whose text names the tree's slash path; an answer
# with diagnostics or with a caveat other than valid_time_unrestricted and skipped_unknown; a tree with since) as
# 'held out (task 15): N' (Task 15 drops this hold-out). Every query, aggregates and groups included (Task 14b), is
# replayed otherwise, skipped_unknown caveats compared whole. An answer whose only Task 15 part is a 'diagnostics'
# key whose every finding has a pinned code (today mixed_units, the unit findings) is not held out: it is compared
# with the key dropped, printed as 'compared without diagnostics (task 15): N' (Task 14b fix round 1). Both counts
# are pinned per space by tests/interop/rc6_semantic_query_pins.tsv (its 'codes' line the stripped codes): the run
# fails when a selected space's query records give other counts, so neither hold-out can grow silently.
# The Q4 hold-outs are pinned (Task 11): docs/not-done.md, section "Held out for gate Q4", lists them per space,
# database and call kind with a total, between the lines '<!-- q4-holdouts begin -->' and '<!-- q4-holdouts end -->'.
# The run fails when that total differs from the held_out_q4 of tests/conformance/vectors-semantic-answers/
# counts.json, or when the selected records held out for Q4 differ, per space, database and kind, from the rows the
# selection covers.
#
# The driver extension rule: a selected kind that _st_rc6_semantic_replay.st does not answer yet (its --kinds list)
# is printed as 'not yet: <kind> (N calls)' and fails the run, unless --kind filters it out. Each later task adds
# the kinds it makes possible and runs this driver filtered to them.
#
# Prints one 'replayed N of M: <space> <kind>' line per selected space and kind that has records (M the selected
# records, N those replayed; the others are held out or not yet), then 'replayed N of M' in total.
# Exits 0 when every replayed record compares equal and no selected kind is 'not yet', 1 otherwise, 2 on a usage
# error. Needs the rc6 venv (env_rc6.sh): exit 77 without it. The corpus takes about two minutes.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
usage() { echo "usage: rc6_semantic_replay.sh [--kind k,...] [--space glob] [--part i/n] [--keys k1,k2]"; exit 2; }
KINDS=""
KEYS=""
SPACE_GLOB="*"
SPACE_GIVEN=0
PART=""
while [[ $# -gt 0 ]]; do
    case "$1" in
        --kind) [[ $# -ge 2 ]] || usage; KINDS="$2"; [[ -n "$KINDS" ]] || usage; shift 2 ;;
        --space) [[ $# -ge 2 ]] || usage; SPACE_GLOB="$2"; SPACE_GIVEN=1; shift 2 ;;
        --part) [[ $# -ge 2 ]] || usage; PART="$2"; [[ "$PART" =~ ^[1-9][0-9]*/[1-9][0-9]*$ ]] || usage
            (( ${PART%/*} <= ${PART#*/} )) || usage; shift 2 ;;
        --keys) [[ $# -ge 2 ]] || usage; KEYS="$2"; [[ -n "$KEYS" ]] || usage; shift 2 ;;
        *) usage ;;
    esac
done
# shellcheck source=env_rc6.sh
source "$HERE/env_rc6.sh"
# The call kinds: the recorder's own list (one list; it imports only the standard library at module level).
CALLS="$(PYTHONDONTWRITEBYTECODE=1 "$PY_RC6" -I -c 'import sys; sys.path.insert(0, sys.argv[1])
import py_rc6_semantic_record as r; print(",".join(r.CALLS))' "$HERE")" || { echo "FAIL: the recorder's CALLS cannot be read"; exit 1; }
# A comma-separated list of distinct non-empty items, each in ALLOWED (a comma-separated list) when one is given.
check_list() {
    local option="$1" value="$2" allowed="$3" item
    local -A seen=()
    [[ "$value" != *, && "$value" != ,* && "$value" != *,,* ]] || { echo "rc6_semantic_replay.sh: $option '$value' has an empty item"; usage; }
    IFS=',' read -r -a items <<< "$value"
    for item in "${items[@]}"; do
        if [[ -n "$allowed" && ",$allowed," != *",$item,"* ]]; then
            echo "rc6_semantic_replay.sh: $option: unknown '$item' (one of $allowed)"; usage
        fi
        [[ -z "${seen[$item]:-}" ]] || { echo "rc6_semantic_replay.sh: $option: '$item' given twice"; usage; }
        seen[$item]=1
    done
}
# Checked before the corpus is recorded: a misspelt kind would otherwise select nothing.
[[ -z "$KINDS" ]] || check_list --kind "$KINDS" "$CALLS,none"
[[ -z "$KEYS" ]] || check_list --keys "$KEYS" ""
KEYS_ARGS=()
if [[ -n "$KEYS" ]]; then
    KEYS_ARGS=(--keys "$KEYS")
    echo "NOTE: answers compared on the keys $KEYS only (compare_semantic.py --keys)"
fi
export STPATH="$REPO/src:$REPO/tests/conformance:$REPO/examples/model${STPATH:+:$STPATH}"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
fail() { echo "FAIL: $*"; exit 1; }

# The kinds the Smalltalk side answers.
"$PROTOST" "$HERE/_st_rc6_semantic_replay.st" --kinds > "$TMP/kinds.log" 2>&1 \
    || { cat "$TMP/kinds.log"; fail "_st_rc6_semantic_replay.st --kinds failed"; }
SUPPORTED="$(sed -n 's/^kinds: //p' "$TMP/kinds.log")"
[[ "$(wc -l < "$TMP/kinds.log")" -eq 1 && "$(head -1 "$TMP/kinds.log")" == "kinds: $SUPPORTED" ]] \
    || { cat "$TMP/kinds.log"; fail "_st_rc6_semantic_replay.st --kinds printed more than its kinds"; }

if [[ -n "${RC6_CORPUS:-}" ]]; then
    # A developer shortcut, never set by the runner (tests/run_tests.sh records a corpus in every part): a corpus that
    # rc6_semantic_corpus.sh recorded earlier, replayed again while a fix is worked on. It is refused unless it is a
    # recording of today's recorder: its semantic_counts.json equals the pinned counts.json byte for byte (every
    # space, call kind and count), and no recorder file nor builder is newer than it.
    echo "NOTE: RC6_CORPUS=$RC6_CORPUS: replaying an earlier recording (a developer shortcut; the runner never sets it)"
    [[ -f "$RC6_CORPUS/semantic_counts.json" ]] || fail "RC6_CORPUS $RC6_CORPUS holds no semantic_counts.json"
    cmp -s "$RC6_CORPUS/semantic_counts.json" "$REPO/tests/conformance/vectors-semantic-answers/counts.json" \
        || fail "RC6_CORPUS $RC6_CORPUS: its semantic_counts.json is not the pinned counts.json (a stale or foreign recording)"
    newer="$(find "$HERE" "$REPO/examples" -maxdepth 3 \( -name 'py_rc6_corpus.py' -o -name 'py_rc6_semantic_record.py' -o -name 'rc6_semantic_corpus.sh' \
        -o -name 'build_*.py' -o -name 'rc6_corpus_scripts.tsv' \) -newer "$RC6_CORPUS/semantic_counts.json" -print)"
    [[ -z "$newer" ]] || fail "RC6_CORPUS $RC6_CORPUS is older than the recorder files $newer; record it again"
    ln -s "$RC6_CORPUS" "$TMP/corpus" || fail "cannot link the corpus $RC6_CORPUS"
else
    "$HERE/rc6_semantic_corpus.sh" "$TMP/corpus" || fail "rc6_semantic_corpus.sh could not record the corpus"
fi

# The selection: per space with selected records to replay, replay/<n>/{requests.jsonl,expected.jsonl,labels.txt,
# calls.txt}
# and a line 'n<TAB>space' of replay/spaces.tsv; replay/counts.json holds the counts the report prints.
mkdir -p "$TMP/replay"
PYTHONDONTWRITEBYTECODE=1 "$PY_RC6" -I - "$TMP/corpus" "$TMP/replay" "$KINDS" "$SPACE_GLOB" "$SPACE_GIVEN" \
        "$SUPPORTED" "$CALLS" "$REPO/docs/not-done.md" "$PART" \
        "$REPO/tests/conformance/vectors-semantic-answers/counts.json" "$HERE/rc6_semantic_query_pins.tsv" <<'PY' \
        || fail "the records could not be selected"
import collections, fnmatch, json, os, sys

corpus, replay, kinds_arg, glob, glob_given, supported, calls, not_done, part, pinned_counts, query_pins \
    = sys.argv[1:]
CALLS = tuple(calls.split(","))
if kinds_arg:
    kinds = kinds_arg.split(",")
    unknown = [k for k in kinds if k not in CALLS and k != "none"]
    if unknown or len(set(kinds)) != len(kinds):
        sys.exit(f"--kind {kinds_arg!r}: each kind once, among {', '.join(CALLS)} or none")
    kinds = set(kinds) - {"none"}
else:
    kinds = set(CALLS)
supported = set(filter(None, supported.split(",")))

files = []
for root, _, names in os.walk(corpus):
    if "answers.jsonl" in names:
        files.append(os.path.join(root, "answers.jsonl"))
files.sort()
if not files:
    sys.exit("the corpus holds no answers.jsonl")
spaces = {os.path.relpath(os.path.dirname(f), corpus): f for f in files}
chosen = [s for s in sorted(spaces) if fnmatch.fnmatchcase(s, glob)]
if glob_given == "1" and not chosen:
    sys.exit(f"--space {glob!r} matches no space with records")
if part:
    index, parts = (int(x) for x in part.split("/"))
    weight = {}
    for space in chosen:
        with open(spaces[space], encoding="utf-8") as f:
            weight[space] = sum(1 for line in f if line.strip())
    loads, owner = [0] * parts, {}
    for space in sorted(chosen, key=lambda s: (-weight[s], s)):
        target = min(range(parts), key=lambda p: (loads[p], p))
        loads[target] += weight[space]
        owner[space] = target + 1
    chosen = [s for s in chosen if owner[s] == index]
    if not chosen:
        sys.exit(f"--part {part}: no space falls in this part")
    print(f"part {part}: {len(chosen)} space(s), {loads[index - 1]} records of {sum(loads)}")

counts = collections.OrderedDict()     # (space, kind) -> {selected, replay, q4, pending, task15, stripped, not_yet}

# The pinned query hold-outs (rc6_semantic_query_pins.tsv): the stripped codes and, per space, task15 and stripped.
STRIPPED_CODES, query_pinned, pin_total = None, {}, None
with open(query_pins, encoding="utf-8") as f:
    for line in f:
        if not line.strip() or line.startswith("#"):
            continue
        cells = line.rstrip("\n").split("\t")
        if cells[0] == "codes":
            STRIPPED_CODES = frozenset(cells[1:])
        elif cells[0] == "Total":
            pin_total = (int(cells[1]), int(cells[2]))
        else:
            query_pinned[cells[0]] = (int(cells[1]), int(cells[2]))
if STRIPPED_CODES is None or pin_total is None or pin_total != tuple(map(sum, zip(*query_pinned.values()))):
    sys.exit(f"{query_pins}: no codes line, no Total row, or rows that do not add up to it")


def task15(record, tree):
    """Whether a query record's outcome needs Task 15 (the kind check before reading, the diagnostics, the rule and
    definition caveats): a refusal of refuse_before_reading (its text names the tree's slash path, "... at /"), an
    answer that carries diagnostics or a caveat other than valid_time_unrestricted and skipped_unknown, or a tree
    with since."""
    if isinstance(tree, dict) and "since" in tree:
        return True
    refusal = record.get("refusal")
    if refusal is not None:
        text = refusal.get("text", "")
        return text.startswith("the query's '") and "' at /" in text
    answer = record.get("answer")
    if not isinstance(answer, dict):
        return False
    if any(c.get("kind") not in ("valid_time_unrestricted", "skipped_unknown") for c in answer.get("caveats", ())):
        return True
    return "diagnostics" in answer and not strippable(answer)


def strippable(answer):
    """Whether an answer's diagnostics are all findings of a pinned stripped code (rc6_semantic_query_pins.tsv):
    such an answer is compared with its 'diagnostics' key dropped (Task 14b fix round 1; Task 15 compares it)."""
    findings = answer.get("diagnostics")
    return (isinstance(findings, list) and bool(findings)
            and all(isinstance(d, dict) and d.get("code") in STRIPPED_CODES for d in findings))

held_q4 = collections.Counter()        # (space, database, kind) -> the records held out for gate Q4
spaces_out = []
for n, space in enumerate(chosen, 1):
    requests, expected, labels = [], [], []
    with open(spaces[space], encoding="utf-8") as f:
        for line_no, line in enumerate(f, 1):
            record = json.loads(line)
            if record["space"] != space:
                sys.exit(f"{space}/answers.jsonl:{line_no}: a record of the space {record['space']!r}")
            call = record["call"]
            if call not in CALLS:
                sys.exit(f"{space}/answers.jsonl:{line_no}: unknown call {call!r}")
            if call not in kinds:
                continue
            c = counts.setdefault((space, call), collections.Counter())
            c["selected"] += 1
            if record.get("held_out") == "q4":
                c["q4"] += 1
                held_q4[(space, record["database"], call)] += 1
                continue
            if record.get("held_out") is not None:
                sys.exit(f"{space}/answers.jsonl:{line_no}: unknown held_out {record['held_out']!r}")
            if record["pending_writes"]:
                c["pending"] += 1
                continue
            tree = record["args"].get("tree") if call == "query" else None
            if call == "query" and task15(record, tree):
                c["task15"] += 1
                continue
            if call not in supported:
                c["not_yet"] += 1
                continue
            if ("answer" in record) == ("refusal" in record):
                sys.exit(f"{space}/answers.jsonl:{line_no}: a record holds neither or both of answer and refusal")
            outcome = "answer" if "answer" in record else "refusal"
            c["replay"] += 1
            requests.append({"database": record["database"], "ref": record["ref"], "call": call, "args": record["args"]})
            expected_outcome = record[outcome]
            if call == "query" and outcome == "answer" and isinstance(expected_outcome, dict) \
                    and "diagnostics" in expected_outcome:
                c["stripped"] += 1
                expected_outcome = {k: v for k, v in expected_outcome.items() if k != "diagnostics"}
            expected.append({outcome: expected_outcome, "members": record["members"]})
            labels.append(f"{space}:{line_no} {call} {record['source']}")
    if requests:
        out = os.path.join(replay, str(n))
        os.makedirs(out)
        for name, rows in (("requests.jsonl", requests), ("expected.jsonl", expected)):
            with open(os.path.join(out, name), "w", encoding="utf-8") as f:
                for row in rows:
                    f.write(json.dumps(row, ensure_ascii=False) + "\n")
        with open(os.path.join(out, "labels.txt"), "w", encoding="utf-8") as f:
            f.write("".join(label.replace("\n", " ") + "\n" for label in labels))
        with open(os.path.join(out, "calls.txt"), "w", encoding="utf-8") as f:
            f.write("".join(request["call"] + "\n" for request in requests))
        spaces_out.append(f"{n}\t{space}\n")
# The pinned Q4 list (docs/not-done.md): rows '| `space` | `database` | `kind` | n |' and a total row '| Total | | | n |'.
pinned, total_row, inside = collections.Counter(), None, False
with open(not_done, encoding="utf-8") as f:
    for line in f:
        line = line.strip()
        if line == "<!-- q4-holdouts begin -->":
            inside = True
        elif line == "<!-- q4-holdouts end -->":
            inside = False
        elif inside and line.startswith("| `"):
            cells = [cell.strip().strip("`") for cell in line.strip("|").split("|")]
            pinned[(cells[0], cells[1], cells[2])] += int(cells[3])
        elif inside and line.startswith("| Total |"):
            total_row = int(line.strip("|").split("|")[-1])
if total_row is None or total_row != sum(pinned.values()):
    sys.exit(f"docs/not-done.md: the Q4 hold-out list has no total row, or its rows do not add up to it ({total_row})")
with open(pinned_counts, encoding="utf-8") as f:
    expected_q4 = json.load(f)["held_out_q4"]
if total_row != expected_q4:
    sys.exit(f"docs/not-done.md lists {total_row} Q4 hold-outs; counts.json pins {expected_q4}")
covered = {key: n for key, n in pinned.items() if key[2] in kinds and key[0] in chosen}
if held_q4 != covered:
    sys.exit(f"the records held out for Q4 differ from docs/not-done.md's list: held out {dict(sorted(held_q4.items()))},"
             f" listed {dict(sorted(covered.items()))}")
if "query" in kinds:
    for space in chosen:
        c = counts.get((space, "query"), {})
        got = (c.get("task15", 0), c.get("stripped", 0))
        if got != query_pinned.get(space, (0, 0)):
            sys.exit(f"{space}: the query records held out for Task 15 and compared without diagnostics are {got};"
                     f" rc6_semantic_query_pins.tsv pins {query_pinned.get(space, (0, 0))}")
with open(os.path.join(replay, "spaces.tsv"), "w", encoding="utf-8") as f:
    f.write("".join(spaces_out))
with open(os.path.join(replay, "counts.json"), "w", encoding="utf-8") as f:
    json.dump([[space, kind, dict(c)] for (space, kind), c in counts.items()], f)
PY

# Each space with records to replay: protoBaseST's answers, then the strict comparison.
differ=0
while IFS=$'\t' read -r n space; do
    dir="$TMP/replay/$n"
    if ! "$PROTOST" "$HERE/_st_rc6_semantic_replay.st" "$TMP/corpus/$space" "$dir/requests.jsonl" "$dir/actual.jsonl" \
            > "$dir/st.log" 2>&1 || [[ "$(cat "$dir/st.log")" != "st rc6 semantic replay ok" ]]; then
        cat "$dir/st.log"; fail "$space: _st_rc6_semantic_replay.st could not answer the space's calls"
    fi
    if ! "$PY_RC6" -I "$HERE/compare_semantic.py" "$dir/expected.jsonl" "$dir/actual.jsonl" --strict \
            --labels "$dir/labels.txt" --calls "$dir/calls.txt" "${KEYS_ARGS[@]}" > "$dir/compare.log" 2>&1; then
        grep -v '^NOTE: ' "$dir/compare.log"; differ=$((differ + 1))
    fi
done < "$TMP/replay/spaces.tsv"

# The report.
"$PY_RC6" -I - "$TMP/replay/counts.json" <<'PY' || fail "the selection holds kinds this driver does not answer yet"
import collections, json, sys
rows = json.load(open(sys.argv[1]))
total = collections.Counter()
not_yet = collections.Counter()
for space, kind, c in rows:
    print(f"replayed {c.get('replay', 0)} of {c['selected']}: {space} {kind}")
    total.update(c)
    if c.get("not_yet"):
        not_yet[kind] += c["not_yet"]
print(f"replayed {total['replay']} of {total['selected']}")
print(f"held out (q4): {total['q4']}")
print(f"held out (pending_writes): {total['pending']}")
if total["task15"]:
    print(f"held out (task 15): {total['task15']}")
if total["stripped"]:
    print(f"compared without diagnostics (task 15): {total['stripped']}")
for kind in sorted(not_yet):
    print(f"not yet: {kind} ({not_yet[kind]} calls)")
sys.exit(1 if not_yet else 0)
PY
[[ $differ -eq 0 ]] || fail "$differ space(s) answered differently from proto_db v2.0.0rc6"
echo "rc6 semantic replay ok"
