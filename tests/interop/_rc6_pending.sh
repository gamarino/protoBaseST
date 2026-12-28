# _rc6_pending.sh: the replay of rc6's probe records over protoBaseST transactions (plan phase 5, Task 17; decisions
# P3-31, P5-10 and P5-44), shared by rc6_semantic_replay.sh (the corpus's pending group, standalone mode) and
# rc6_pending_replay.sh (the write recording of task17_pending_calls, in the three modes). A helper sourced by them;
# the runner never runs files whose name starts with _. The caller has sourced env_rc6.sh and exported PROTOST.
#
# rc6_pending_replay <records.jsonl> <mode> <workdir>: <records.jsonl> holds rc6's probe records, one per line, in
# the recorder's format (py_rc6_semantic_record.py: each with "probe" '<case>#<step>' of
# tests/fixtures/pending_cases.json); <mode> is standalone, group or cluster. tests/unit/_pendingreplay.st runs each
# case the records name in that mode and answers each probe over the transaction protoBaseST staged, and
# compare_semantic.py --strict --map-ids compares the outcomes with rc6's, in record order (a query's explain and terms
# by presence; ids mapped, as the two sides draw them independently: P5-3, P5-22); the same run of the cases is
# crossed step by step with rc6's case interpreter (_pendingreplay.st prints 'DIFF ...' and fails). Prints
# 'replayed over transactions (<mode>): N of N (pending_writes M)' and returns 0 when every outcome is equal, 1
# otherwise (the differences printed, each named '<space>:<line> <call> <probe>').
rc6_pending_replay() {
    local records="$1" mode="$2" work="$3" repo here
    here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
    repo="$(cd "$here/../.." && pwd)"
    mkdir -p "$work/spaces" || { echo "FAIL: cannot create $work"; return 1; }
    "$PY_RC6" -I - "$records" "$work" <<'PY' || { echo "FAIL: the probe records could not be read"; return 1; }
import json, os, sys
records, work = sys.argv[1:]
rows = [json.loads(line) for line in open(records, encoding="utf-8") if line.strip()]
if not rows:
    sys.exit("no probe record")
with open(os.path.join(work, "requests.jsonl"), "w", encoding="utf-8") as req, \
        open(os.path.join(work, "expected.jsonl"), "w", encoding="utf-8") as exp, \
        open(os.path.join(work, "labels.txt"), "w", encoding="utf-8") as lab, \
        open(os.path.join(work, "calls.txt"), "w", encoding="utf-8") as calls:
    for row in rows:
        if "probe" not in row or ("answer" in row) == ("refusal" in row):
            sys.exit(f"not a probe record with one outcome: {row.get('space')} {row.get('call')}")
        outcome = "answer" if "answer" in row else "refusal"
        req.write(json.dumps({"probe": row["probe"]}, ensure_ascii=False) + "\n")
        exp.write(json.dumps({outcome: row[outcome], "members": row["members"]}, ensure_ascii=False) + "\n")
        lab.write(f"{row['space']} {row['call']} {row['probe']}\n")
        calls.write(row["call"] + "\n")
with open(os.path.join(work, "counts.txt"), "w", encoding="utf-8") as f:
    f.write(f"{len(rows)} {sum(1 for row in rows if row['pending_writes'])}\n")
PY
    if ! (cd "$repo/tests/unit" && STPATH="$repo/src:$repo/tests/unit" "$PROTOST" _pendingreplay.st "$mode" \
            "$repo/tests/fixtures/pending_cases.json" "$work/requests.jsonl" "$work/actual.jsonl" "$work/spaces" \
            > "$work/st.log" 2>&1) || [[ "$(tail -n 1 "$work/st.log")" != "st pending replay ok" ]]; then
        tail -n 40 "$work/st.log"; echo "FAIL: _pendingreplay.st ($mode) could not answer the probe records"; return 1
    fi
    local n pending
    read -r n pending < "$work/counts.txt"
    if ! "$PY_RC6" -I "$here/compare_semantic.py" "$work/expected.jsonl" "$work/actual.jsonl" --strict --map-ids \
            --labels "$work/labels.txt" --calls "$work/calls.txt" > "$work/compare.log" 2>&1; then
        grep -v '^NOTE: ' "$work/compare.log"
        echo "replayed over transactions ($mode): $n records, answered differently (pending_writes $pending)"
        return 1
    fi
    echo "replayed over transactions ($mode): $n of $n (pending_writes $pending)"
    return 0
}
