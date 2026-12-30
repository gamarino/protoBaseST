#!/usr/bin/env bash
# The replay driver of the semantic layer (plan phase 3, Task 2b; extended per call kind by Tasks 11-15; the full
# corpus replay of Task 16, decision P3-26):
#   rc6_semantic_replay.sh [--full] [--part i/n]
#   rc6_semantic_replay.sh [--kind k,...] [--space glob] [--part i/n] [--keys k1,k2] [--driver FILE]
# The full replay (--full, the default when no --kind, --space or --keys is given) replays every call kind over every
# space and is far over the runner's per-test cap in one process; the runner runs it as five parts instead
# (rc6_semantic_replay_part<i>.sh, each --part i/5 of the full replay; TOOLING lists this file).
# rc6_semantic_corpus.sh generates the rc6 corpus into a mktemp -d directory and records what proto_db v2.0.0rc6's
# semantic session answers over it (py_rc6_semantic_record.py states the record format). Each selected record is
# then answered by protoBaseST: _st_rc6_semantic_replay.st, one process per space, answers each call on
# (space openDatabase: database) snapshotAt: ref and writes its outcome through PBSemanticJson; and
# compare_semantic.py --strict compares the recorded outcomes ({answer or refusal, members}) with protoBaseST's,
# in record order, naming each record by space, line, call and source, and giving it each record's call kind
# (--calls: explain and terms are checked for presence only in a query's answer).
#
# Selection:
# - --full: every kind over every space, and the counts are checked (below). It is the default when no filter is
#   given; it takes --part, never --kind, --space or --keys.
# - --kind k,...: only these call kinds, among the recorder's (CALLS of py_rc6_semantic_record.py, the one list:
#   describe, describe_qualified, list_entities, catalog, version, verified_queries, lineage, query, notes); 'none' selects
#   no kind. Default: every kind.
# - --space glob: only the spaces whose corpus path matches the glob (Python fnmatch); a glob that matches no
#   space with records fails. Default: every space.
# - --part i/n: only part i of n of the (glob-selected) spaces, so that the whole replay runs as n tests that each
#   fit the runner's 600 s per test (rc6_semantic_replay_part<i>.sh, decision P3-18). The parts are a partition by
#   construction: the spaces are taken by descending weight (ties by path) and each goes to the part with the least
#   weight so far (ties to the lowest part). A space weighs its estimated replay cost (every kind, so a part does
#   not move with the kinds selected): RECORD_COST for each record replayed at a ref, and for a space of probe
#   records the rebuild of its case, STEP_COST a step and CATALOG_STEP_COST an accept, install or promote step, read
#   from tests/fixtures/pending_cases.json (Task 17 fix rounds 1 and 2: by records alone the pending spaces could
#   stack in one part; the constants and their calibration are at the top of the selection). The corpus and the
#   cases are pinned (counts.json, record_pending_cases.sh), so the parts are the same at every run. A part that is
#   given no space fails.
# - --keys k1,k2: handed to compare_semantic.py: only these keys of each answer are compared, strictly (a layer task
#   that owns only part of an answer, such as Task 10's 'migrations' key of describe). Printed as a NOTE line.
# - --driver FILE: the Smalltalk half that answers the records, in place of _st_rc6_semantic_replay.st, with the same
#   arguments, output and --kinds list; it needs --kind. Task 19's rc6_query_spelling.sh gives
#   _st_rc6_query_spelling.st, which asks each query through the model view's spelling.
# Every selected kind must be one the driver (_st_rc6_semantic_replay.st, or --driver's) answers (its --kinds
# list); since Task 16 it answers every kind of the recorder, and a kind it does not answer fails the run before the
# corpus is recorded.
# The probe records (phase 5, Task 17; decisions P5-10 and P5-44): a record with "probe" ('<case>#<step>') is a call
# that rc6's session made over a transaction of the corpus's pending group (tests/fixtures/pending_cases.json, run by
# rc6_entity_modules/task17_scenario.py), after writes the transaction staged and never committed. No version holds
# those writes, so such a record is not answered at its ref: it is replayed over a protoBaseST transaction
# (_rc6_pending.sh, standalone mode: tests/unit/_pendingreplay.st runs the case and asks the same call at the same
# step) and compared whole, ids mapped (compare_semantic.py --map-ids: the two sides draw their ids independently).
# 'replayed over transactions: N (pending_writes M)' counts them; rc6_pending_replay.sh replays the same records in
# the group and cluster modes.
# Of the other selected records, two lists are held out, each counted, printed and pinned, never failed and never
# silent:
# - "q4" (gate Q4: none since its answer, decision P3-30, whose test fixtures let the databases listing
#   library_model or erp_priced be replayed; the list and its count stay, pinned at 0), 'held out (q4): N';
# - pending_writes that no probe names (a session that read writes no ref names and no case rebuilds; deferred to
#   phase 5 by gate answer Q5, P3-31, which Task 17 answers: the list stays, pinned at 0), 'held out
#   (pending_writes): N'.
# Every other record is replayed at its ref and compared whole: there is no other bucket. Each list is pinned in
# docs/not-done.md, per space, database and call kind with a total, between the lines '<!-- <list> begin -->' and
# '<!-- <list> end -->': "q4-holdouts" (section "Held out for gate Q4", Task 11) and "pending-writes-holdouts"
# (section "Calls over uncommitted writes held out", Task 16; decisions P3-31 and P5-44). The run fails when a list's
# total differs from counts.json's
# (tests/conformance/vectors-semantic-answers/counts.json: held_out_q4, pending_writes_held_out), or when the selected records
# a list holds out differ, per space, database and kind, from the rows the selection covers. counts.json's
# pending_writes counts every record marked pending_writes, of a probe or not; the full replay checks that the probe
# records replayed over transactions that are pending_writes, plus the held-out list, equal it (0 held out since Task
# 17).
#
# The counts of the full replay (Task 16): the corpus's spaces are exactly those of counts.json's 'calls', the
# records of each space and kind number counts.json's, and their total is its 'total' (checked over every space,
# whichever part runs); for each selected space and kind, the records replayed (at their ref or over a transaction)
# plus those of the two lists equal counts.json's count. A difference fails the run. The first line after the selection says so:
# 'full replay: <spaces> spaces, <calls> calls per space and kind as counts.json' (and the part's share).
#
# Prints one 'replayed N of M: <space> <kind>' line per selected space and kind that has records (M the selected
# records, N those replayed at their ref or over a transaction; the others are held out), then 'replayed N of M' in
# total, the records replayed over transactions, and the two held-out counts.
# Exits 0 when every replayed record compares equal and the counts hold, 1 otherwise, 2 on a usage error. Needs the
# rc6 venv (env_rc6.sh): exit 77 without it. The corpus takes about two minutes.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
usage() {
    echo "usage: rc6_semantic_replay.sh [--full] [--part i/n] | [--kind k,...] [--space glob] [--part i/n]" \
        "[--keys k1,k2] [--driver FILE]"
    exit 2
}
FULL=0
FILTERED=0
KINDS=""
KEYS=""
SPACE_GLOB="*"
SPACE_GIVEN=0
PART=""
DRIVER="$HERE/_st_rc6_semantic_replay.st"
DRIVER_GIVEN=0
while [[ $# -gt 0 ]]; do
    case "$1" in
        --full) [[ $FULL -eq 0 ]] || usage; FULL=1; shift ;;
        --kind) [[ $# -ge 2 ]] || usage; KINDS="$2"; [[ -n "$KINDS" ]] || usage; FILTERED=1; shift 2 ;;
        --space) [[ $# -ge 2 ]] || usage; SPACE_GLOB="$2"; SPACE_GIVEN=1; FILTERED=1; shift 2 ;;
        --part) [[ $# -ge 2 ]] || usage; PART="$2"; [[ "$PART" =~ ^[1-9][0-9]*/[1-9][0-9]*$ ]] || usage
            (( ${PART%/*} <= ${PART#*/} )) || usage; shift 2 ;;
        --keys) [[ $# -ge 2 ]] || usage; KEYS="$2"; [[ -n "$KEYS" ]] || usage; FILTERED=1; shift 2 ;;
        --driver) [[ $# -ge 2 && -f "$2" ]] || usage; DRIVER="$(cd "$(dirname "$2")" && pwd)/$(basename "$2")"
            DRIVER_GIVEN=1; shift 2 ;;
        *) usage ;;
    esac
done
# The full replay is the default selection; a filter makes a partial one, and --full takes none.
if [[ $FILTERED -eq 0 ]]; then
    FULL=1
elif [[ $FULL -eq 1 ]]; then
    echo "rc6_semantic_replay.sh: --full replays every kind over every space and takes no --kind, --space or" \
        "--keys"
    usage
fi
# A part of the full replay: the runner's part scripts must be exactly rc6_semantic_replay_part1.sh to
# rc6_semantic_replay_part<n>.sh, each passing --part <i>/<n>, so that the parts run cover every space (finding
# L96); that the parts partition the spaces is checked where they are computed.
if [[ $FULL -eq 1 && -n "$PART" ]]; then
    parts_n="${PART#*/}"
    shopt -s nullglob
    part_files=("$HERE"/rc6_semantic_replay_part*.sh)
    shopt -u nullglob
    [[ ${#part_files[@]} -eq $parts_n ]] || {
        echo "FAIL: --part $PART: tests/interop holds ${#part_files[@]} part scripts, not $parts_n"; exit 1; }
    for ((i = 1; i <= parts_n; i++)); do
        grep -q -- "--part $i/$parts_n " "$HERE/rc6_semantic_replay_part$i.sh" 2>/dev/null || {
            echo "FAIL: --part $PART: rc6_semantic_replay_part$i.sh is missing or does not pass --part $i/$parts_n"
            exit 1; }
    done
fi
# Another driver answers only the kinds it lists, so it is given with --kind.
if [[ $DRIVER_GIVEN -eq 1 && -z "$KINDS" ]]; then
    echo "rc6_semantic_replay.sh: --driver needs --kind (the kinds that driver answers)"; usage
fi
# shellcheck source=env_rc6.sh
source "$HERE/env_rc6.sh"
# The call kinds: the recorder's own list (one list; it imports only the standard library at module level).
CALLS="$(PYTHONDONTWRITEBYTECODE=1 "$PY_RC6" -I -c 'import sys; sys.path.insert(0, sys.argv[1])
import py_rc6_semantic_record as r; print(",".join(r.CALLS))' "$HERE")" \
    || { echo "FAIL: the recorder's CALLS cannot be read"; exit 1; }
# A comma-separated list of distinct non-empty items, each in ALLOWED (a comma-separated list) when one is given.
check_list() {
    local option="$1" value="$2" allowed="$3" item
    local -A seen=()
    [[ "$value" != *, && "$value" != ,* && "$value" != *,,* ]] \
        || { echo "rc6_semantic_replay.sh: $option '$value' has an empty item"; usage; }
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
# tests/fixtures/modules holds the Smalltalk test fixtures of library_model and erp_priced (gate answer Q4, decision
# P3-30), which _st_rc6_semantic_replay.st imports; no file of src/ imports them.
# tests/unit holds _acmefixtures.st, rc6's registry fixture modules acme_qty and acme_rules, which the spaces of the
# corpus's pending group list (Task 17); the driver imports it by name, nothing else of that directory.
export STPATH="$REPO/src:$REPO/tests/conformance:$REPO/examples/model:$REPO/tests/fixtures/modules:$REPO/tests/unit${STPATH:+:$STPATH}"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
fail() { echo "FAIL: $*"; exit 1; }

# The kinds the Smalltalk side answers.
"$PROTOST" "$DRIVER" --kinds > "$TMP/kinds.log" 2>&1 \
    || { cat "$TMP/kinds.log"; fail "$(basename "$DRIVER") --kinds failed"; }
SUPPORTED="$(sed -n 's/^kinds: //p' "$TMP/kinds.log")"
[[ "$(wc -l < "$TMP/kinds.log")" -eq 1 && "$(head -1 "$TMP/kinds.log")" == "kinds: $SUPPORTED" ]] \
    || { cat "$TMP/kinds.log"; fail "$(basename "$DRIVER") --kinds printed more than its kinds"; }
# Every selected kind is answered (Task 16 retired the 'not yet' bucket): checked before the corpus is recorded.
KIND_LIST=()
[[ -z "$KINDS" ]] || IFS=',' read -r -a KIND_LIST <<< "$KINDS"
for kind in "${KIND_LIST[@]}"; do
    [[ "$kind" == none || ",$SUPPORTED," == *",$kind,"* ]] \
        || fail "$(basename "$DRIVER") does not answer the kind '$kind'"
done
if [[ -z "$KINDS" ]]; then
    [[ "$(tr ',' '\n' <<< "$SUPPORTED" | sort | paste -sd,)" == "$(tr ',' '\n' <<< "$CALLS" | sort | paste -sd,)" ]] \
        || fail "$(basename "$DRIVER") answers the kinds $SUPPORTED, the recorder records $CALLS"
fi

if [[ -n "${RC6_CORPUS:-}" ]]; then
    # A developer shortcut, never set by the runner (tests/run_tests.sh records a corpus in every part): a corpus that
    # rc6_semantic_corpus.sh recorded earlier, replayed again while a fix is worked on. It is refused unless it is a
    # recording of today's recorder: its semantic_counts.json equals the pinned counts.json byte for byte (every
    # space, call kind and count), and no recorder file nor builder is newer than it.
    echo "NOTE: RC6_CORPUS=$RC6_CORPUS: replaying an earlier recording (a developer shortcut; the runner never sets it)"
    source "$REPO/tests/lib/_rc6_corpus.sh"
    why="$(rc6_corpus_stale "$RC6_CORPUS" "$REPO")" || fail "$why"
    ln -s "$RC6_CORPUS" "$TMP/corpus" || fail "cannot link the corpus $RC6_CORPUS"
else
    "$HERE/rc6_semantic_corpus.sh" "$TMP/corpus" || fail "rc6_semantic_corpus.sh could not record the corpus"
    # A fresh recording is held to the pinned counts too, byte for byte, as RC6_CORPUS is (finding L178).
    cmp -s "$TMP/corpus/semantic_counts.json" "$REPO/tests/conformance/vectors-semantic-answers/counts.json" \
        || fail "the fresh corpus's semantic_counts.json is not the pinned counts.json"
fi

# The selection: per space with selected records to replay, replay/<n>/{requests.jsonl,expected.jsonl,labels.txt,
# calls.txt}
# and a line 'n<TAB>space' of replay/spaces.tsv; replay/counts.json holds the counts the report prints.
mkdir -p "$TMP/replay"
PYTHONDONTWRITEBYTECODE=1 "$PY_RC6" -I - "$TMP/corpus" "$TMP/replay" "$KINDS" "$SPACE_GLOB" "$SPACE_GIVEN" \
        "$SUPPORTED" "$CALLS" "$REPO/docs/not-done.md" "$PART" \
        "$REPO/tests/conformance/vectors-semantic-answers/counts.json" "$FULL" "$REPO/tests/fixtures/pending_cases.json" <<'PY' \
        || fail "the records could not be selected"
import collections, fnmatch, json, os, sys

#: The parts' cost model (see --part below), in units of 10 ms on DEV12, calibrated in Task 17's fix round 2
#: (scratch/task-17/fr2/fit.txt): a record replayed at a ref costs about 0.24 s (round 0's cached parts: about 500
#: records in 124 to 174 s, and the pending spaces' 162 records in about 38 s); rebuilding a case of
#: tests/fixtures/pending_cases.json costs about 0.10 s a step, and 3.6 s more for each accept, install and promote
#: step, which recomposes the catalog (a least-squares fit of the ten cases' rebuild times measured by
#: tests/unit/_pendingreplay.st, the faster of two runs at load 6 to 8: largest error 3.4 s of 2 to 21 s).
RECORD_COST = 24
STEP_COST = 10
CATALOG_STEP_COST = 360
#: An approximation (ledger line 284): propose, declare-type, extend, declare-migration, replace and retract also
#: touch the catalog's statements, but recompose nothing until an accept; the fit counts them at STEP_COST, and the
#: weights only balance the parts, so a part's run time may stray from its weight by that much.
CATALOG_STEPS = ("accept", "install", "promote")

corpus, replay, kinds_arg, glob, glob_given, supported, calls, not_done, part, pinned_counts, full, pending_cases = sys.argv[1:]
full = full == "1"
with open(pinned_counts, encoding="utf-8") as f:
    pinned_json = json.load(f)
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
recorded = {}                           # space -> Counter(kind): every record of the corpus, whatever is selected
rebuilt = {}                            # space -> the case its probe records name (one case of pending_cases.json)
plain = {}                              # space -> its records that are not probes (replayed at a ref)
for space, path in spaces.items():
    with open(path, encoding="utf-8") as f:
        rows = [json.loads(line) for line in f if line.strip()]
    recorded[space] = collections.Counter(row["call"] for row in rows)
    plain[space] = sum(1 for row in rows if "probe" not in row)
    named = {row["probe"].rsplit("#", 1)[0] for row in rows if "probe" in row}
    if len(named) > 1:
        sys.exit(f"{space}: probe records of {len(named)} cases ({sorted(named)}); a space holds one case")
    if named:
        rebuilt[space] = named.pop()
if full:
    # The full replay's counts: the corpus's spaces, kinds and records are counts.json's, over every space.
    pinned_calls = pinned_json["calls"]
    missing, extra = sorted(set(pinned_calls) - set(spaces)), sorted(set(spaces) - set(pinned_calls))
    if missing or extra:
        sys.exit(f"full replay: the corpus's spaces are not counts.json's: missing {missing}, not pinned {extra}")
    for space in sorted(spaces):
        if dict(recorded[space]) != pinned_calls[space]:
            sys.exit(f"full replay: {space}: the corpus records {dict(sorted(recorded[space].items()))},"
                     f" counts.json pins {dict(sorted(pinned_calls[space].items()))}")
    total_recorded = sum(sum(c.values()) for c in recorded.values())
    if total_recorded != pinned_json["total"]:
        sys.exit(f"full replay: the corpus records {total_recorded} calls, counts.json pins {pinned_json['total']}")
    # The records over uncommitted writes, over every space whichever part runs (P5-44): as many as counts.json pins,
    # each a probe (replayed over a transaction) or on the pinned held-out list (checked per selection below).
    marked = probed = 0
    for path in spaces.values():
        with open(path, encoding="utf-8") as f:
            for line in f:
                record = json.loads(line)
                if record["pending_writes"]:
                    marked += 1
                    probed += "probe" in record
    if marked != pinned_json["pending_writes"]:
        sys.exit(f"full replay: the corpus records {marked} calls over uncommitted writes, counts.json pins"
                 f" {pinned_json['pending_writes']}")
    print(f"full replay: {len(spaces)} spaces, {total_recorded} calls per space and kind as counts.json")
    print(f"full replay: {marked} calls over uncommitted writes as counts.json, {probed} of them probes"
          f" (replayed over transactions), {marked - probed} on the held-out list")
chosen = [s for s in sorted(spaces) if fnmatch.fnmatchcase(s, glob)]
if glob_given == "1" and not chosen:
    sys.exit(f"--space {glob!r} matches no space with records")
if part:
    index, parts = (int(x) for x in part.split("/"))
    # A space weighs what replaying it costs (the constants above): RECORD_COST for each record replayed at a ref,
    # and, for a space of probe records, the rebuild of its case over a protoBaseST transaction (P5-44): STEP_COST
    # a step of the case, CATALOG_STEP_COST for each accept, install and promote, read from pending_cases.json. A
    # probe record is no record replayed at a ref: its cost is its probe step's (Task 17 fix round 2).
    steps_of = {}
    if any(space in rebuilt for space in chosen):
        with open(pending_cases, encoding="utf-8") as f:
            steps_of = {case["name"]: [step["op"] for step in case["steps"]] for case in json.load(f)["cases"]}
    def rebuild(space):
        if space not in rebuilt:
            return 0
        if rebuilt[space] not in steps_of:
            sys.exit(f"{space}: its probes name the case {rebuilt[space]!r}, which pending_cases.json does not hold")
        ops = steps_of[rebuilt[space]]
        return sum(CATALOG_STEP_COST if op in CATALOG_STEPS else STEP_COST for op in ops)
    weight = {space: RECORD_COST * plain[space] + rebuild(space) for space in chosen}
    loads, owner = [0] * parts, {}
    for space in sorted(chosen, key=lambda s: (-weight[s], s)):
        target = min(range(parts), key=lambda p: (loads[p], p))
        loads[target] += weight[space]
        owner[space] = target + 1
    # Every space falls in exactly one part, and the parts' loads add up to every space's weight (finding L96).
    if sorted(owner) != sorted(chosen) or sum(loads) != sum(weight.values()):
        sys.exit(f"--part {part}: the parts do not partition the {len(chosen)} spaces")
    chosen = [s for s in chosen if owner[s] == index]
    if not chosen:
        sys.exit(f"--part {part}: no space falls in this part")
    print(f"part {part}: {len(chosen)} space(s), weight {loads[index - 1]} of {sum(loads)} (10 ms units;"
          f" {sum(plain[s] for s in chosen)} records at a ref, cases rebuilt:"
          f" {', '.join(sorted(rebuilt[s] for s in chosen if s in rebuilt)) or 'none'})")

counts = collections.OrderedDict()     # (space, kind) -> {selected, replay, transactions, q4, pending}
probes_out = open(os.path.join(replay, "probes.jsonl"), "w", encoding="utf-8")   # the records of probe steps

held_q4 = collections.Counter()        # (space, database, kind) -> the records held out for gate Q4
held_pending = collections.Counter()   # (space, database, kind) -> the records held out as pending_writes (gate Q5)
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
            if "probe" in record:           # replayed over a protoBaseST transaction (_rc6_pending.sh)
                c["transactions"] += 1
                if record["pending_writes"]:
                    c["transactions_pending"] += 1
                probes_out.write(json.dumps(record, ensure_ascii=False) + "\n")
                continue
            if record["pending_writes"]:
                c["pending"] += 1
                held_pending[(space, record["database"], call)] += 1
                continue
            if call not in supported:
                sys.exit(f"{space}/answers.jsonl:{line_no}: the driver does not answer {call!r}")
            if ("answer" in record) == ("refusal" in record):
                sys.exit(f"{space}/answers.jsonl:{line_no}: a record holds neither or both of answer and refusal")
            outcome = "answer" if "answer" in record else "refusal"
            c["replay"] += 1
            requests.append({"database": record["database"], "ref": record["ref"], "call": call,
                             "args": record["args"]})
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
        with open(os.path.join(out, "calls.txt"), "w", encoding="utf-8") as f:
            f.write("".join(request["call"] + "\n" for request in requests))
        spaces_out.append(f"{n}\t{space}\n")
# The pinned hold-out lists (docs/not-done.md): between '<!-- <list> begin -->' and '<!-- <list> end -->', rows
# '| `space` | `database` | `kind` | n |' and a total row '| Total | | | n |', which counts.json pins.
def pinned_list(name, counts_key):
    rows, total_row, inside, seen = collections.Counter(), None, False, False
    with open(not_done, encoding="utf-8") as f:
        for line in f:
            line = line.strip()
            if line == f"<!-- {name} begin -->":
                inside, seen = True, True
            elif line == f"<!-- {name} end -->":
                inside = False
            elif inside and line.startswith("| `"):
                cells = [cell.strip().strip("`") for cell in line.strip("|").split("|")]
                rows[(cells[0], cells[1], cells[2])] += int(cells[3])
            elif inside and line.startswith("| Total |"):
                total_row = int(line.strip("|").split("|")[-1])
    if not seen or total_row is None or total_row != sum(rows.values()):
        sys.exit(f"docs/not-done.md: the list {name} is missing, has no total row, or its rows do not add up to it"
                 f" ({total_row})")
    if full:
        # An orphan row (a space the corpus lacks, a kind the recorder does not record) would overstate the
        # hold-outs (finding L177).
        orphans = [key for key in rows if key[0] not in spaces or key[2] not in CALLS]
        if orphans:
            sys.exit(f"docs/not-done.md: the list {name} names spaces or kinds the corpus does not hold: {orphans}")
    if total_row != pinned_json[counts_key]:
        sys.exit(f"docs/not-done.md lists {total_row} records in {name};"
                 f" counts.json pins {counts_key} {pinned_json[counts_key]}")
    return rows

for name, counts_key, held in (("q4-holdouts", "held_out_q4", held_q4),
                               ("pending-writes-holdouts", "pending_writes_held_out", held_pending)):
    rows = pinned_list(name, counts_key)
    covered = {key: n for key, n in rows.items() if key[2] in kinds and key[0] in chosen}
    if held != covered:
        sys.exit(f"the records held out ({name}) differ from docs/not-done.md's list: held out"
                 f" {dict(sorted(held.items()))}, listed {dict(sorted(covered.items()))}")
if full:
    # Each selected space and kind: every record replayed or on a pinned list, as many as counts.json pins.
    for space in chosen:
        for kind, pinned in sorted(pinned_json["calls"][space].items()):
            c = counts.get((space, kind), collections.Counter())
            # Each selected record goes to exactly one of replay, q4 and pending (or the selection exits), so the
            # second test restates the first; it is kept as a guard against a fourth bucket (P3-26).
            if c["selected"] != pinned or c["replay"] + c["transactions"] + c["q4"] + c["pending"] != pinned:
                sys.exit(f"full replay: {space} {kind}: {c['replay']} replayed, {c['transactions']} over"
                         f" transactions, {c['q4']} q4, {c['pending']} pending_writes of {c['selected']} selected;"
                         f" counts.json pins {pinned}")
    if part:
        print(f"full replay, part {part}: {len(chosen)} of {len(spaces)} spaces, every kind;"
              f" replayed plus held out equal counts.json per space and kind")
probes_out.close()
with open(os.path.join(replay, "spaces.tsv"), "w", encoding="utf-8") as f:
    f.write("".join(spaces_out))
with open(os.path.join(replay, "counts.json"), "w", encoding="utf-8") as f:
    json.dump([[space, kind, dict(c)] for (space, kind), c in counts.items()], f)
PY

# Each space with records to replay: protoBaseST's answers, then the strict comparison.
differ=0
while IFS=$'\t' read -r n space; do
    dir="$TMP/replay/$n"
    if ! "$PROTOST" "$DRIVER" "$TMP/corpus/$space" "$dir/requests.jsonl" "$dir/actual.jsonl" \
            > "$dir/st.log" 2>&1 || [[ "$(cat "$dir/st.log")" != "st rc6 semantic replay ok" ]]; then
        cat "$dir/st.log"; fail "$space: $(basename "$DRIVER") could not answer the space's calls"
    fi
    if ! "$PY_RC6" -I "$HERE/compare_semantic.py" "$dir/expected.jsonl" "$dir/actual.jsonl" --strict \
            --labels "$dir/labels.txt" --calls "$dir/calls.txt" "${KEYS_ARGS[@]}" > "$dir/compare.log" 2>&1; then
        grep -v '^NOTE: ' "$dir/compare.log"; differ=$((differ + 1))
    fi
done < "$TMP/replay/spaces.tsv"

# The probe records: replayed over protoBaseST transactions (_rc6_pending.sh, standalone mode).
if [[ -s "$TMP/replay/probes.jsonl" ]]; then
    # shellcheck source=_rc6_pending.sh
    source "$HERE/_rc6_pending.sh"
    rc6_pending_replay "$TMP/replay/probes.jsonl" standalone "$TMP/replay/transactions" || differ=$((differ + 1))
fi

# The report.
"$PY_RC6" -I - "$TMP/replay/counts.json" <<'PY' || fail "the report could not be printed"
import collections, json, sys
rows = json.load(open(sys.argv[1]))
total = collections.Counter()
for space, kind, c in rows:
    print(f"replayed {c.get('replay', 0) + c.get('transactions', 0)} of {c['selected']}: {space} {kind}")
    total.update(c)
print(f"replayed {total['replay'] + total['transactions']} of {total['selected']}")
print(f"replayed over transactions: {total['transactions']} (pending_writes {total['transactions_pending']})")
print(f"held out (q4): {total['q4']}")
print(f"held out (pending_writes): {total['pending']}")
PY
[[ $differ -eq 0 ]] || fail "$differ space(s) answered differently from proto_db v2.0.0rc6"
echo "rc6 semantic replay ok"
