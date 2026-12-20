#!/usr/bin/env bash
# The replay driver of the semantic layer (plan phase 3, Task 2b; extended per call kind by Tasks 11-16):
#   rc6_semantic_replay.sh [--kind k,...] [--space glob] [--no-aggregate]
# rc6_semantic_corpus.sh generates the rc6 corpus into a mktemp -d directory and records what proto_db v2.0.0rc6's
# semantic session answers over it (py_rc6_semantic_record.py states the record format). Each selected record is
# then answered by protoBaseST: _st_rc6_semantic_replay.st, one process per space, answers each call on
# (space openDatabase: database) snapshotAt: ref and writes its outcome through PBSemanticJson; and
# compare_semantic.py --strict compares the recorded outcomes ({answer or refusal, members}) with protoBaseST's,
# in record order, naming each record by space, line, call and source.
#
# Selection:
# - --kind k,...: only these call kinds (describe, describe_qualified, list_entities, catalog, version,
#   verified_queries, lineage, query); 'none' selects no kind. Default: every kind.
# - --space glob: only the spaces whose corpus path matches the glob (Python fnmatch); a glob that matches no
#   space with records fails. Default: every space.
# - --no-aggregate: a query record whose tree has an 'aggregate' or 'group_by' key is left out, counted as
#   filtered (Task 14a replays the rest; Task 14b drops the flag).
# Of the selected records, two kinds are held out, each counted and printed, never failed and never silent:
# held_out "q4" (gate Q4: databases listing library_model or erp_priced; Task 17 Step 5) as 'held out (q4): N', and
# pending_writes (a session that read writes no ref names) as 'held out (pending_writes): N'.
#
# The driver extension rule: a selected kind that _st_rc6_semantic_replay.st does not answer yet (its --kinds list)
# is printed as 'not yet: <kind> (N calls)' and fails the run, unless --kind filters it out. Each later task adds
# the kinds it makes possible and runs this driver filtered to them.
#
# Prints one 'replayed N of M: <space> <kind>' line per selected space and kind that has records (M the selected
# records, N those replayed; the others are held out, filtered or not yet), then 'replayed N of M' in total.
# Exits 0 when every replayed record compares equal and no selected kind is 'not yet', 1 otherwise, 2 on a usage
# error. Needs the rc6 venv (env_rc6.sh): exit 77 without it. The corpus takes about two minutes.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
usage() { echo "usage: rc6_semantic_replay.sh [--kind k,...] [--space glob] [--no-aggregate]"; exit 2; }
KINDS=""
SPACE_GLOB="*"
SPACE_GIVEN=0
NO_AGGREGATE=0
while [[ $# -gt 0 ]]; do
    case "$1" in
        --kind) [[ $# -ge 2 ]] || usage; KINDS="$2"; [[ -n "$KINDS" ]] || usage; shift 2 ;;
        --space) [[ $# -ge 2 ]] || usage; SPACE_GLOB="$2"; SPACE_GIVEN=1; shift 2 ;;
        --no-aggregate) NO_AGGREGATE=1; shift ;;
        *) usage ;;
    esac
done
# The kinds are checked before the corpus is recorded: a misspelt kind would otherwise select nothing.
if [[ -n "$KINDS" ]]; then
    declare -A _seen=()
    IFS=',' read -r -a _given <<< "$KINDS"
    for _k in "${_given[@]}"; do
        case "$_k" in
            describe|describe_qualified|list_entities|catalog|version|verified_queries|lineage|query|none) ;;
            *) echo "rc6_semantic_replay.sh: unknown kind '$_k'"; usage ;;
        esac
        [[ -z "${_seen[$_k]:-}" ]] || { echo "rc6_semantic_replay.sh: kind '$_k' given twice"; usage; }
        _seen[$_k]=1
    done
    [[ "$KINDS" != *,  && "$KINDS" != ,* && "$KINDS" != *,,* ]] || usage
    unset _seen _given _k
fi
# shellcheck source=env_rc6.sh
source "$HERE/env_rc6.sh"
export STPATH="$REPO/src${STPATH:+:$STPATH}"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
fail() { echo "FAIL: $*"; exit 1; }

# The kinds the Smalltalk side answers.
"$PROTOST" "$HERE/_st_rc6_semantic_replay.st" --kinds > "$TMP/kinds.log" 2>&1 \
    || { cat "$TMP/kinds.log"; fail "_st_rc6_semantic_replay.st --kinds failed"; }
SUPPORTED="$(sed -n 's/^kinds: //p' "$TMP/kinds.log")"
[[ "$(wc -l < "$TMP/kinds.log")" -eq 1 && "$(head -1 "$TMP/kinds.log")" == "kinds: $SUPPORTED" ]] \
    || { cat "$TMP/kinds.log"; fail "_st_rc6_semantic_replay.st --kinds printed more than its kinds"; }

"$HERE/rc6_semantic_corpus.sh" "$TMP/corpus" || fail "rc6_semantic_corpus.sh could not record the corpus"

# The selection: per space with selected records to replay, replay/<n>/{requests.jsonl,expected.jsonl,labels.txt}
# and a line 'n<TAB>space' of replay/spaces.tsv; replay/counts.json holds the counts the report prints.
mkdir -p "$TMP/replay"
PYTHONDONTWRITEBYTECODE=1 "$PY_RC6" -I - "$TMP/corpus" "$TMP/replay" "$KINDS" "$SPACE_GLOB" "$SPACE_GIVEN" \
        "$NO_AGGREGATE" "$SUPPORTED" <<'PY' || fail "the records could not be selected"
import collections, fnmatch, json, os, sys

corpus, replay, kinds_arg, glob, glob_given, no_aggregate, supported = sys.argv[1:]
CALLS = ("describe", "describe_qualified", "list_entities", "catalog", "version", "verified_queries", "lineage", "query")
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

counts = collections.OrderedDict()     # (space, kind) -> {selected, replay, q4, pending, filtered, not_yet}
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
                continue
            if record.get("held_out") is not None:
                sys.exit(f"{space}/answers.jsonl:{line_no}: unknown held_out {record['held_out']!r}")
            if record["pending_writes"]:
                c["pending"] += 1
                continue
            tree = record["args"].get("tree") if call == "query" else None
            if no_aggregate == "1" and isinstance(tree, dict) and ("aggregate" in tree or "group_by" in tree):
                c["filtered"] += 1
                continue
            if call not in supported:
                c["not_yet"] += 1
                continue
            if ("answer" in record) == ("refusal" in record):
                sys.exit(f"{space}/answers.jsonl:{line_no}: a record holds neither or both of answer and refusal")
            outcome = "answer" if "answer" in record else "refusal"
            c["replay"] += 1
            requests.append({"database": record["database"], "ref": record["ref"], "call": call, "args": record["args"]})
            expected.append({outcome: record[outcome], "members": record["members"]})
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
        spaces_out.append(f"{n}\t{space}\n")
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
            --labels "$dir/labels.txt" > "$dir/compare.log" 2>&1; then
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
if total["filtered"]:
    print(f"filtered (--no-aggregate): {total['filtered']}")
for kind in sorted(not_yet):
    print(f"not yet: {kind} ({not_yet[kind]} calls)")
sys.exit(1 if not_yet else 0)
PY
[[ $differ -eq 0 ]] || fail "$differ space(s) answered differently from proto_db v2.0.0rc6"
echo "rc6 semantic replay ok"
