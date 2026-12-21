#!/usr/bin/env bash
# The front half of every semantic harness (plan phase 3, Task 2): rc6_semantic_corpus.sh OUTDIR generates the rc6
# corpus into OUTDIR (py_rc6_corpus.py, as rc6_corpus_dumps.sh has it) and, in the same run, records what proto_db
# v2.0.0rc6's semantic session answers over it (py_rc6_corpus.py --record-semantic; py_rc6_semantic_record.py's
# docstring gives the record format and the rules):
# - OUTDIR/<space>/answers.jsonl: one JSON object per call, for every space that has one;
# - OUTDIR/step6/expected.json and OUTDIR/step6/canonical.msgpack: python -m proto_db.agent.step6 on the demo space;
# - OUTDIR/semantic_counts.json: the calls per space and kind, the refusals, the pending_writes and the Q4 hold-out
#   counts, which tests/conformance/vectors-semantic-answers/counts.json pins (fetch_semantic_counts.sh).
# The databases that list library_model or erp_priced, the two modules chapter scripts declare inside the script,
# are recorded in the chapter's own process, where the module is importable, and are no longer held out (Q4 count
# 0): gate answer Q4 (decision P3-30) gave them Smalltalk test fixtures, tests/fixtures/modules/library_model.st and
# erp_priced.st, which the Smalltalk half of every replay loads (rc6_semantic_replay.sh puts that directory on
# STPATH). This script runs only proto_db, so it loads no Smalltalk module itself.
# Records are never vendored: two runs give different cells and refs (uuid4 cells, a new origin per database;
# pre-flight F2), so a harness records and replays in one run, over the OUTDIR this script fills. Every recorded ref
# is opened with Database.snapshot_at before the script succeeds.
# OUTDIR must not exist or be empty. Run it, or source it with OUTDIR as its first argument: it returns 1 (sourced)
# or exits 1 (run) on any failure, printing the generator's log. Needs the rc6 venv (env_rc6.sh): exit 77 without it.
# It takes about two minutes (measured 2 min 10 s), within the runner's 600 s per test, so it has no FULL mode (the
# choice Task 2 records).
# Not a test: the runner never runs it (TOOLING in tests/run_tests.sh).
_sem_main() {
    local here outdir
    here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
    outdir="${1:-}"
    if [[ -z "$outdir" ]]; then
        echo "usage: rc6_semantic_corpus.sh OUTDIR"; return 2
    fi
    if [[ -e "$outdir" && -n "$(ls -A "$outdir" 2>/dev/null)" ]]; then
        echo "FAIL: rc6_semantic_corpus.sh: $outdir is not empty"; return 1
    fi
    # shellcheck source=env_rc6.sh
    source "$here/env_rc6.sh"
    mkdir -p "$outdir" || { echo "FAIL: rc6_semantic_corpus.sh: cannot create $outdir"; return 1; }
    if ! PYTHONPATH="$PYTHONPATH_RC6" PYTHONDONTWRITEBYTECODE=1 "$PY_RC6" "$here/py_rc6_corpus.py" \
            --record-semantic "$outdir" > "$outdir/semantic.log" 2>&1; then
        cat "$outdir/semantic.log"
        echo "FAIL: rc6_semantic_corpus.sh: the corpus or its semantic records could not be written"; return 1
    fi
    sed -n 's/^py_rc6_corpus: NOTE/NOTE:/p; s/^py_rc6_semantic_record: /NOTE: semantic records: /p' "$outdir/semantic.log"
    return 0
}
if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
    _sem_main "$@"; exit $?
fi
_sem_main "$@" || return $?
