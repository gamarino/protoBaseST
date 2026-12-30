#!/usr/bin/env bash
# The both-ways harness of the semantic writes (plan phase 5, Task 2; decision P5-3, pre-flight F15):
#   st_semantic_to_py.sh [--space-from DIR] <program.st> <scenario>
# runs a protoBaseST program that writes the spaces of one write scenario, then checks each space from the Python side
# against proto_db v2.0.0rc6:
#   1. rc6's verifier and the dumps: _rc6_verify_dumps.sh (rc6's verifier accepts the space; protoBaseST's dump of it
#      equals the verifier's, compare_dumps.py --exact; F15: _verify_space.sh would run the verifier alone), and the
#      verifier's dump of the space equals the dump of the space rc6 wrote for the scenario (databases and
#      opaque_types, compare_semantic.py --strict --map-ids: ids mapped by first appearance, P5-22);
#   2. the answers: rc6's sweeps of the space (py_rc6_semantic_writes.py --sweep, with the recording's modules mapping
#      of the space: sweep:head and sweep:history of every database, the phase-3 recorder's) are answered by protoBaseST over the same space (_st_rc6_semantic_replay.st,
#      the replay driver of phase 3) and compared, compare_semantic.py --strict; and they equal the sweeps of the
#      scenario's recording (--strict --map-ids);
#   3. the catalog: rc6 recomposes the catalog of every version from the space's modules and statements and its
#      canonical form equals the stored __semanticCatalog's (py_recompose_catalog.py).
# Every check runs, whatever an earlier one found. Prints 'ok: check N <space>: ...' or 'FAIL: check N <space>: ...'
# per check, then 'st_semantic_to_py: <scenario>: <checks> checks, <failed> failed (files in <dir>)'; exit 0 when none
# failed, 1 otherwise, 2 on a usage error. Needs the rc6 venv (env_rc6.sh): exit 77 without it. Not a test: the runner
# never runs it (TOOLING in tests/run_tests.sh); st_semantic_to_py_selftest.sh is its test, and the write tasks'
# interop tests call it (Tasks 7 and 14 build st_install_to_py.sh and st_data_type_to_py.sh over it).
#
# The program is run from its own directory as
#   protost <program.st> <scenario> <directory> <space>...
# with STPATH holding src, tests/interop, tests/conformance, examples/model, tests/fixtures/modules and, last,
# tests/unit (for _acmefixtures.st, rc6's registry fixture modules, which _st_rc6_semantic_replay.st imports since
# phase 5, Task 17; last, so that no module of the other directories is shadowed); it must
# write each <space> the scenario's recording names into <directory>/<space> and print 'st semantic scenario ok'
# (_st_semantic_scenario.st states the contract and is the program the write tasks fill).
#
# A scenario is a chapter scenario (py_rc6_semantic_writes.py --list) or a task scenario (TASK_SCENARIOS there:
# task9_entity_writes, written by _st_semantic_scenario.st and checked by st_entity_writes_to_py.sh).
# The scenario's recording (py_rc6_semantic_writes.py SCENARIO DIR: answers, dump, refusals and writes, seeded) is
# made in the work directory, or reused from $RC6_WRITES/<scenario>/recording.json when RC6_WRITES is set (a
# recording made once in a session, as the testing rules ask of an rc6 corpus).
#
# --written SPACE LABEL: no program and no scenario: a copy of SPACE (a space a protoBaseST test wrote, such as the
# attributed space of tests/unit/semantic_tx_reads.st, phase 5 Task 6) is checked as a scenario's space is, by checks 1
# (rc6's verifier and the dumps), 2 (rc6's sweeps answered by protoBaseST) and 3 (the recomposition), without the halves
# that compare with a recording (the recorded dump and the recorded sweeps); the modules mapping is {} and LABEL names
# the space in the output. A module the space lists is imported from the caller's PYTHONPATH, and, on the Smalltalk
# side, from the module files $ST_EXTRA_MODULES names (comma-separated, absolute paths or STPATH-relative names:
# _st_rc6_semantic_replay.st imports each), when it is set: a space whose modules exist only inside the program that
# wrote it (tests/interop/model_modules/, phase 5 fix wave F6) is answered so on both sides.
#
# The program's own answers and refusals (phase 5, Task 9): a program that writes a scenario's spaces also writes
# <directory>/<space>.own.json, the outcome of each of the scenario's own calls over that space (the recording's
# answers whose source is not a sweep, in its order: the same database, source, call and args, then answer, refusal
# or members), and <directory>/own-refusals.json, the scenario's writes protoBaseST refused ({write, class, text},
# the recording's refusals' shape); a refusal names protoBaseST's class, which compare_semantic.py maps to rc6's
# through errors.st's counterparts. Check 2 compares both with the recording's (--strict --map-ids). A program that
# wrote the spaces and gave neither fails check 2.
#
# --space-from DIR: DIR/<space> is copied to <directory>/<space> for every space of the scenario before the
# program runs, and so are DIR/<space>.own.json and DIR/own-refusals.json when present. While protoBaseST writes no scenario (semantic writes are refused, P5-2), this is how the harness
# is exercised (its selftest): over the spaces rc6 wrote, which _st_semantic_scenario.st only reads, and over copies
# with a planted difference. The scenario's own calls (the chapter's session calls, among them any call over
# uncommitted writes, P3-31 and P5-10) are compared through the program's own answers (above) once a program writes
# the scenario; over --space-from spaces they are compared only when the own files are given.
#
# The work directory is a new mktemp -d under $WORK/scratch when WORK is set (the phase workspace), else under
# tests/interop/out; it is kept (the end-of-phase cleanup lists it).
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
usage() { echo "usage: st_semantic_to_py.sh [--space-from DIR] <program.st> <scenario> | --written <space> <label>"; exit 2; }
SPACE_FROM=""
WRITTEN=""
if [[ $# -ge 1 && "$1" == "--written" ]]; then
    [[ $# -eq 3 && -f "$2/space.root" && "$3" =~ ^[A-Za-z0-9_.-]+$ ]] || usage
    WRITTEN="$(cd "$2" && pwd)"; SCENARIO="$3"
else
    if [[ $# -ge 1 && "$1" == "--space-from" ]]; then
        [[ $# -ge 2 && -d "$2" ]] || usage
        SPACE_FROM="$(cd "$2" && pwd)"; shift 2
    fi
    [[ $# -eq 2 && -f "$1" ]] || usage
    PROGRAM="$(cd "$(dirname "$1")" && pwd)/$(basename "$1")"
    SCENARIO="$2"
fi
# shellcheck source=env_rc6.sh
source "$HERE/env_rc6.sh"
export PYTHONDONTWRITEBYTECODE=1
fail() { echo "FAIL: $*"; exit 1; }
ROOT="${WORK:+$WORK/scratch}"
ROOT="${ROOT:-$HERE/out}"
mkdir -p "$ROOT" || fail "cannot create $ROOT"
TMP="$(mktemp -d "$ROOT/st-semantic-$SCENARIO.XXXXXX")" || fail "cannot create a work directory under $ROOT"
PYRC6() { PYTHONPATH="$PYTHONPATH_RC6" "$PY_RC6" "$@"; }
STPATH_ALL="$REPO/src:$HERE:$REPO/tests/conformance:$REPO/examples/model:$REPO/tests/fixtures/modules:$REPO/tests/unit${STPATH:+:$STPATH}"

# The scenario's recording (none with --written: the space is checked against no recorded scenario).
if [[ -n "$WRITTEN" ]]; then
    RECORDING=""
    SPACES=("$SCENARIO")
    mkdir -p "$TMP/st" && cp -a "$WRITTEN" "$TMP/st/$SCENARIO" || fail "cannot copy $WRITTEN"
elif [[ -n "${RC6_WRITES:-}" && -f "$RC6_WRITES/$SCENARIO/recording.json" ]]; then
    RECORDED="$RC6_WRITES/$SCENARIO"
else
    RECORDED="$TMP/rc6/$SCENARIO"
    PYRC6 "$HERE/py_rc6_semantic_writes.py" "$SCENARIO" "$RECORDED" > "$TMP/record.log" 2>&1 \
        || fail "the rc6 recording of $SCENARIO failed: $(tail -n 5 "$TMP/record.log" | cut -c1-300)"
fi
if [[ -z "$WRITTEN" ]]; then
RECORDING="$RECORDED/recording.json"
# The recording is the pinned one (ledger line 28): a chapter scenario's recording.json has the SHA-256
# tests/conformance/vectors-semantic-writes/counts.json pins (the seeding makes the bytes the same at every run), so a
# recording reused from $RC6_WRITES, or made again, that differs fails here; a task scenario has no pin.
# ST_SEMANTIC_PINS, when set, names the pin file in place of counts.json, and set empty it leaves the pin out: only
# st_semantic_to_py_selftest.sh sets it, so that a recording it changed on purpose reaches check 2 (its case
# "answer"; its case "answer-pinned" runs the same recording against the pin, which refuses it).
PINS="${ST_SEMANTIC_PINS-$REPO/tests/conformance/vectors-semantic-writes/counts.json}"
if [[ -n "$PINS" && -f "$PINS" ]]; then
    pinned_sha="$("$PY_RC6" -I -c 'import json, sys; print(json.load(open(sys.argv[1])).get(sys.argv[2], {}).get("sha256", ""))' \
        "$PINS" "$SCENARIO")" || fail "cannot read $PINS"
    if [[ -n "$pinned_sha" ]]; then
        got_sha="$(sha256sum "$RECORDING" | cut -d' ' -f1)"
        [[ "$got_sha" == "$pinned_sha" ]] \
            || fail "$RECORDING has SHA-256 $got_sha, not the $pinned_sha $PINS pins for $SCENARIO"
    fi
fi
mapfile -t SPACES < <("$PY_RC6" -I -c 'import json, sys; print("\n".join(json.load(open(sys.argv[1]))["spaces"]))' \
    "$RECORDING") || fail "cannot read $RECORDING"
[[ ${#SPACES[@]} -ge 1 ]] || fail "$RECORDING names no space"

# The program writes the spaces (or reads those --space-from gave).
mkdir -p "$TMP/st" || fail "cannot create $TMP/st"
if [[ -n "$SPACE_FROM" ]]; then
    for name in "${SPACES[@]}"; do
        [[ -f "$SPACE_FROM/$name/space.root" ]] || fail "--space-from $SPACE_FROM has no space $name"
        cp -a "$SPACE_FROM/$name" "$TMP/st/$name" || fail "cannot copy $SPACE_FROM/$name"
        if [[ -f "$SPACE_FROM/$name.own.json" ]]; then
            cp -a "$SPACE_FROM/$name.own.json" "$TMP/st/$name.own.json" || fail "cannot copy $SPACE_FROM/$name.own.json"
        fi
    done
    if [[ -f "$SPACE_FROM/own-refusals.json" ]]; then
        cp -a "$SPACE_FROM/own-refusals.json" "$TMP/st/own-refusals.json" || fail "cannot copy $SPACE_FROM/own-refusals.json"
    fi
fi
(cd "$(dirname "$PROGRAM")" && STPATH="$STPATH_ALL" "$PROTOST" "$PROGRAM" "$SCENARIO" "$TMP/st" "${SPACES[@]}") \
    > "$TMP/program.log" 2>&1
status=$?
if [[ $status -ne 0 || "$(tail -n 1 "$TMP/program.log")" != "st semantic scenario ok" ]]; then
    fail "the program $(basename "$PROGRAM") exited $status: $(tail -n 3 "$TMP/program.log" | cut -c1-300)"
fi
fi

checks=0
failed=0
ok() { checks=$((checks + 1)); echo "ok: check $*"; }
bad() { checks=$((checks + 1)); failed=$((failed + 1)); echo "FAIL: check $*"; }
first_diff() { grep -m 1 '^DIFF' "$1" | cut -c1-300; }

# extract MODE ARGS...: the comparison files (helpers of checks 1 and 2), written by rc6's interpreter.
extract() {
    "$PY_RC6" -I - "$@" <<'PY'
import json, os, sys
mode = sys.argv[1]

def write_lines(path, items):
    with open(path, "w", encoding="utf-8") as f:
        for item in items:
            f.write(json.dumps(item, ensure_ascii=False, sort_keys=True) + "\n")

def outcome(record):
    return {key: record[key] for key in ("answer", "refusal", "members") if key in record}

def label(space, record):
    return f"{space} {record['database']} {record['source']} {record['call']} {json.dumps(record['args'], sort_keys=True)}"

if mode == "dumps":                 # recording.json space verify.json out-dir
    recording, space, verified, out = sys.argv[2:6]
    expected = json.load(open(recording, encoding="utf-8"))["dump"][space]
    actual = json.load(open(verified, encoding="utf-8"))
    keys = ("databases", "opaque_types")
    write_lines(os.path.join(out, "dump-expected.json"), [{k: expected[k] for k in keys}])
    write_lines(os.path.join(out, "dump-actual.json"), [{k: actual[k] for k in keys}])
elif mode == "sweep":               # sweep.jsonl space out-dir: rc6's sweep of the written space, as the replay takes it
    sweep, space, out = sys.argv[2:5]
    records = [json.loads(line) for line in open(sweep, encoding="utf-8") if line.strip()]
    write_lines(os.path.join(out, "requests.jsonl"),
                [{k: r[k] for k in ("database", "ref", "call", "args")} for r in records])
    write_lines(os.path.join(out, "rc6.jsonl"), [outcome(r) for r in records])
    with open(os.path.join(out, "labels.txt"), "w", encoding="utf-8") as f:
        f.write("".join(label(space, r) + "\n" for r in records))
    with open(os.path.join(out, "calls.txt"), "w", encoding="utf-8") as f:
        f.write("".join(r["call"] + "\n" for r in records))
elif mode == "recorded":            # recording.json space out-dir: the recording's own sweeps of its space
    recording, space, out = sys.argv[2:5]
    records = [r for r in json.load(open(recording, encoding="utf-8"))["answers"][space]
               if r["source"].startswith("sweep:")]
    write_lines(os.path.join(out, "recorded.jsonl"), [outcome(r) for r in records])
    with open(os.path.join(out, "recorded-labels.txt"), "w", encoding="utf-8") as f:
        f.write("".join(label(space, r) + "\n" for r in records))
    with open(os.path.join(out, "recorded-calls.txt"), "w", encoding="utf-8") as f:
        f.write("".join(r["call"] + "\n" for r in records))
elif mode == "own":                 # recording.json space own.json out-dir: the scenario's own calls, both sides
    recording, space, own, out = sys.argv[2:6]
    records = [r for r in json.load(open(recording, encoding="utf-8"))["answers"][space]
               if not r["source"].startswith("sweep:")]
    mine = json.load(open(own, encoding="utf-8"))
    write_lines(os.path.join(out, "own-recorded.jsonl"), [outcome(r) for r in records])
    write_lines(os.path.join(out, "own-st.jsonl"), [outcome(r) for r in mine])
    with open(os.path.join(out, "own-labels.txt"), "w", encoding="utf-8") as f:
        f.write("".join(label(space, r) + "\n" for r in records))
    with open(os.path.join(out, "own-calls.txt"), "w", encoding="utf-8") as f:
        f.write("".join(r["call"] + "\n" for r in records))
    sys.exit(0 if [label(space, r) for r in records] == [label(space, r) for r in mine] else
             f"the program's own calls are not the recording's: {len(mine)} given, {len(records)} recorded")
elif mode == "refusals":            # recording.json own-refusals.json out-dir: the scenario's write refusals
    recording, own, out = sys.argv[2:5]
    records = json.load(open(recording, encoding="utf-8"))["refusals"]
    mine = json.load(open(own, encoding="utf-8"))
    as_outcome = lambda r: {"refusal": {"class": r["class"], "text": r["text"]}}
    write_lines(os.path.join(out, "refusals-recorded.jsonl"), [as_outcome(r) for r in records])
    write_lines(os.path.join(out, "refusals-st.jsonl"), [as_outcome(r) for r in mine])
    with open(os.path.join(out, "refusals-labels.txt"), "w", encoding="utf-8") as f:
        f.write("".join(f"write {r['write']}\n" for r in records))
    with open(os.path.join(out, "refusals-calls.txt"), "w", encoding="utf-8") as f:
        f.write("".join(f"{r['write']}\n" for r in records))
    sys.exit(0 if [r["write"] for r in records] == [r["write"] for r in mine] else
             f"the program's refused writes are not the recording's: {[r['write'] for r in mine]} given, "
             f"{[r['write'] for r in records]} recorded")
else:
    sys.exit(f"extract: unknown mode {mode}")
PY
}

for name in "${SPACES[@]}"; do
    space="$TMP/st/$name"
    out="$TMP/check/$name"
    mkdir -p "$out" || fail "cannot create $out"

    # Check 1: the verifier, protoBaseST's dump, and the scenario's recorded dump.
    "$HERE/_rc6_verify_dumps.sh" "$space" "$out/verify" "$SCENARIO/$name" > "$out/verify.log" 2>&1
    status=$?
    if [[ $status -eq 0 ]]; then
        ok "1 $name: rc6's verifier accepts the space and protoBaseST's dump of it equals the verifier's"
    elif grep -q "verifier exited" "$out/verify.log"; then
        bad "1 $name: rc6's verifier refuses the space: $(head -n 1 "$out/verify.log" | cut -c1-300)"
    else
        ok "1 $name: rc6's verifier accepts the space"
        bad "1 $name: protoBaseST's dump differs from rc6's verifier's: $(head -n 1 "$out/verify.log" | cut -c1-300)"
    fi
    if [[ -n "$WRITTEN" ]]; then
        :   # --written: no recorded scenario to compare the dump with
    elif [[ -f "$out/verify/verify.json" ]]; then
        if extract dumps "$RECORDING" "$name" "$out/verify/verify.json" "$out" \
                && "$PY_RC6" -I "$HERE/compare_semantic.py" "$out/dump-expected.json" "$out/dump-actual.json" --strict \
                    --map-ids > "$out/dump-compare.log" 2>&1; then
            ok "1 $name: the space's dump equals the dump of the space rc6 wrote for the scenario (ids mapped)"
        else
            bad "1 $name: the space's dump differs from the dump of the space rc6 wrote for the scenario (ids" \
                "mapped): $(first_diff "$out/dump-compare.log")"
        fi
    else
        bad "1 $name: no verifier dump of the space to compare with the scenario's recorded dump"
    fi

    # Check 2: rc6's answers over the space, against protoBaseST's and against the scenario's recording.
    if [[ -n "$WRITTEN" ]]; then
        mapping="{}"
    else
        mapping="$("$PY_RC6" -I -c 'import json, sys; print(json.dumps(json.load(open(sys.argv[1]))["spaces"][sys.argv[2]]["modules_mapping"]))' \
            "$RECORDING" "$name")" || fail "cannot read the modules mapping of $name in $RECORDING"
    fi
    if PYRC6 "$HERE/py_rc6_semantic_writes.py" --sweep "$space" "$out/sweep.jsonl" "$mapping" > "$out/sweep.log" 2>&1 \
            && extract sweep "$out/sweep.jsonl" "$name" "$out"; then
        if (cd "$HERE" && STPATH="$STPATH_ALL" "$PROTOST" "$HERE/_st_rc6_semantic_replay.st" "$space" \
                "$out/requests.jsonl" "$out/st.jsonl" ${ST_EXTRA_MODULES:+"$ST_EXTRA_MODULES"}) > "$out/st.log" 2>&1 \
                && [[ "$(tail -n 1 "$out/st.log")" == "st rc6 semantic replay ok" ]]; then
            if "$PY_RC6" -I "$HERE/compare_semantic.py" "$out/rc6.jsonl" "$out/st.jsonl" --strict \
                    --labels "$out/labels.txt" --calls "$out/calls.txt" > "$out/answers-compare.log" 2>&1; then
                ok "2 $name: protoBaseST answers rc6's $(wc -l < "$out/requests.jsonl") sweep calls over the space as rc6 does"
            else
                bad "2 $name: protoBaseST's answers over the space differ from rc6's: $(first_diff "$out/answers-compare.log")"
            fi
        else
            bad "2 $name: _st_rc6_semantic_replay.st could not answer the sweep calls: $(tail -n 2 "$out/st.log" | cut -c1-300)"
        fi
        if [[ -n "$WRITTEN" ]]; then
            :   # --written: no recorded scenario to compare rc6's answers with
        elif extract recorded "$RECORDING" "$name" "$out" \
                && "$PY_RC6" -I "$HERE/compare_semantic.py" "$out/recorded.jsonl" "$out/rc6.jsonl" --strict --map-ids \
                    --labels "$out/recorded-labels.txt" --calls "$out/recorded-calls.txt" > "$out/recorded-compare.log" 2>&1; then
            ok "2 $name: rc6's answers over the space equal the scenario's recorded answers (ids mapped)"
        else
            bad "2 $name: rc6's answers over the space differ from the scenario's recorded answers (ids mapped):" \
                "$(first_diff "$out/recorded-compare.log") $(grep -m 1 'entries expected' "$out/recorded-compare.log")"
        fi
    else
        bad "2 $name: rc6 could not sweep the space: $(tail -n 3 "$out/sweep.log" | cut -c1-300)"
    fi
    # Check 2, the program's own answers: what protoBaseST answered to the scenario's own calls (the chapter's session
    # calls, not the sweeps) against the recording's (ids mapped). Required of a program that wrote the space;
    # compared when --space-from gave them.
    own="$TMP/st/$name.own.json"
    if [[ -n "$WRITTEN" ]]; then
        :   # --written: no scenario, so no calls of its own
    elif [[ -f "$own" ]]; then
        if extract own "$RECORDING" "$name" "$own" "$out" > "$out/own-extract.log" 2>&1 \
                && "$PY_RC6" -I "$HERE/compare_semantic.py" "$out/own-recorded.jsonl" "$out/own-st.jsonl" --strict --map-ids \
                    --labels "$out/own-labels.txt" --calls "$out/own-calls.txt" > "$out/own-compare.log" 2>&1; then
            ok "2 $name: protoBaseST's own answers to the scenario's $(wc -l < "$out/own-recorded.jsonl") calls equal the recording's (ids mapped)"
        else
            bad "2 $name: protoBaseST's own answers to the scenario's calls differ from the recording's (ids mapped):" \
                "$(tail -n 1 "$out/own-extract.log" | cut -c1-200) $(first_diff "$out/own-compare.log")"
        fi
    elif [[ -z "$SPACE_FROM" ]]; then
        bad "2 $name: the program gave no answers of its own ($name.own.json)"
    fi

    # Check 3: rc6's recomposition of the catalog.
    if PYRC6 "$HERE/py_recompose_catalog.py" "$space" > "$out/recompose.log" 2>&1; then
        ok "3 $name: rc6 recomposes the catalog of every version from its modules and statements ($(tail -n 1 "$out/recompose.log" | sed 's/^py_recompose_catalog: //'))"
    else
        bad "3 $name: rc6's recomposition of the catalog differs from the stored one: $(grep -m 1 '^FAIL' "$out/recompose.log" | cut -c1-300)"
    fi
done

# Check 2, the program's own refusals: the writes of the scenario that protoBaseST refused, with their class and
# text, against the writes the recording refused (ids mapped). Required of a program that wrote the spaces.
if [[ -z "$WRITTEN" ]]; then
    if [[ -f "$TMP/st/own-refusals.json" ]]; then
        mkdir -p "$TMP/check" || fail "cannot create $TMP/check"
        if extract refusals "$RECORDING" "$TMP/st/own-refusals.json" "$TMP/check" > "$TMP/check/refusals-extract.log" 2>&1 \
                && "$PY_RC6" -I "$HERE/compare_semantic.py" "$TMP/check/refusals-recorded.jsonl" "$TMP/check/refusals-st.jsonl" \
                    --strict --map-ids --labels "$TMP/check/refusals-labels.txt" --calls "$TMP/check/refusals-calls.txt" \
                    > "$TMP/check/refusals-compare.log" 2>&1; then
            ok "2 refusals: protoBaseST refuses the scenario's $(wc -l < "$TMP/check/refusals-recorded.jsonl") refused writes with rc6's classes and texts (ids mapped)"
        else
            bad "2 refusals: protoBaseST's refusals of the scenario's writes differ from the recording's (ids mapped):" \
                "$(tail -n 1 "$TMP/check/refusals-extract.log" | cut -c1-200) $(first_diff "$TMP/check/refusals-compare.log")"
        fi
    elif [[ -z "$SPACE_FROM" ]]; then
        bad "2 refusals: the program gave no refusals of its own (own-refusals.json)"
    fi
fi

echo "st_semantic_to_py: $SCENARIO: $checks checks, $failed failed (files in $TMP)"
[[ $failed -eq 0 ]]
