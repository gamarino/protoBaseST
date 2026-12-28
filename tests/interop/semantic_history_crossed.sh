#!/usr/bin/env bash
# The crossed half of the history verifier (plan phase 5, Task 18; tests/unit/semantic_history_verifier.st):
# protoBaseST writes the five fixture histories of the verifier's rows (a planted violation, an aggregate mismatch, a
# clean history, an order dropped from the customer's orders, a line dropped from the order's lines) and runs the
# credit experiment once in each commit path (standalone, group, cluster), _st_history_spaces.st; then, from the Python
# side, proto_db v2.0.0rc6:
#   1. accepts every space with identical dumps (_rc6_verify_dumps.sh: rc6's verifier, protoBaseST's dump, compared
#      exactly; F15; an experiment's space with the dump protoBaseST wrote before closing it, --dump);
#   2. runs its own history verifier (benchmarks/semantic/history_verifier.py, from the tag) over every space, and its
#      report equals the one protoBaseST's port answered; over the experiments' spaces it finds nothing, and rc6's
#      reconcile (benchmarks/semantic/credit_experiment.py) over the outcomes protoBaseST recorded and the final state
#      rc6 reads finds no problem (py_rc6_history_verifier.py).
# rc6's benchmarks/ is read from the tag (git archive of ../ProtoBase, read only) into the work directory. Ordered by
# completed processes only. The work directory is a new mktemp -d under $WORK/scratch (else tests/interop/out),
# kept. Exit 77 without the rc6 venv (env_rc6.sh) or the reference checkout.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
# shellcheck source=env_rc6.sh
source "$HERE/env_rc6.sh"
export PYTHONDONTWRITEBYTECODE=1
RC6_REPO="${PROTOBASE_REPO:-$REPO/../ProtoBase}"
RC6_TAG_COMMIT="$(sed -n 's/^TAG_COMMIT="\(.*\)"$/\1/p' "$HERE/setup_venv_rc6.sh")"
if ! git -C "$RC6_REPO" cat-file -e "$RC6_TAG_COMMIT^{commit}" 2>/dev/null; then
    echo "SKIP: no proto_db checkout holding $RC6_TAG_COMMIT at $RC6_REPO"; exit 77
fi
if [[ -n "${WORK:-}" ]]; then base="$WORK/scratch"; else base="$HERE/out"; fi
mkdir -p "$base"
W="$(mktemp -d "$base/semantic-history-crossed.XXXXXX")"
fail() { echo "FAIL: $* (files in $W)"; exit 1; }
mkdir -p "$W/rc6" "$W/spaces"
git -C "$RC6_REPO" archive "$RC6_TAG_COMMIT" benchmarks | tar -x -C "$W/rc6" || fail "cannot extract rc6's benchmarks"
(cd "$REPO/tests/unit" && STPATH="$REPO/src:$REPO/tests/unit" "$PROTOST" "$HERE/_st_history_spaces.st" "$W/spaces") \
    > "$W/st.txt" 2>&1 || fail "_st_history_spaces.st exited $?: $(tail -n 5 "$W/st.txt")"
grep -q '^st history spaces ok$' "$W/st.txt" || fail "_st_history_spaces.st did not finish: $(tail -n 5 "$W/st.txt")"
for kind in standalone group cluster; do
    grep -q "^$kind 0$" "$W/st.txt" || fail "protoBaseST's $kind run was not verified: $(grep "^$kind " "$W/st.txt")"
done
failed=0
for space in "$W"/spaces/*/space.root; do
    dir="$(dirname "$space")"
    label="${dir#"$W/spaces/"}"
    if out="$("$HERE/_rc6_verify_dumps.sh" "$dir" "$W/dumps/$label" "$label")"; then
        echo "ok: $label: rc6's verifier accepts the space and its dump equals protoBaseST's"
    else
        echo "$out"; failed=$((failed + 1))
    fi
done
# An experiment's space: protoBaseST dumped it before closing it (--dump: a cluster node's space opens only through
# its node, so _st_rc6_dump.st cannot reopen it); rc6's verifier accepts it and dumps the same.
for kind in standalone group cluster; do
    dir="$W/spaces/exp-$kind/space"
    mkdir -p "$W/dumps/exp-$kind"
    if ! PYTHONPATH="$PYTHONPATH_RC6" "$PY_RC6" "$HERE/py_verify.py" "$dir" --out "$W/dumps/exp-$kind/verify.json" \
            > "$W/dumps/exp-$kind/verify.txt" 2>&1; then
        echo "FAIL: exp-$kind: proto_db rc6's verifier refused the space: $(tail -n 3 "$W/dumps/exp-$kind/verify.txt")"
        failed=$((failed + 1))
    elif ! PYTHONPATH="$PYTHONPATH_RC6" "$PY_RC6" "$HERE/compare_dumps.py" "$W/dumps/exp-$kind/verify.json" \
            "$W/spaces/exp-$kind.st-dump.json" --exact > "$W/dumps/exp-$kind/compare.txt" 2>&1; then
        echo "FAIL: exp-$kind: the dumps differ: $(head -n 3 "$W/dumps/exp-$kind/compare.txt")"
        failed=$((failed + 1))
    else
        echo "ok: exp-$kind: rc6's verifier accepts the experiment's space and its dump equals protoBaseST's"
    fi
done
PYTHONPATH="$PYTHONPATH_RC6" "$PY_RC6" "$HERE/py_rc6_history_verifier.py" "$W/spaces" "$W/rc6" || failed=$((failed + 1))
[[ $failed -eq 0 ]] || fail "$failed check groups failed"
echo "semantic history crossed ok"
