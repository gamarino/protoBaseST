#!/usr/bin/env bash
# Runs one part of semantic_loading.st for semantic_loading_part<n>.sh (a helper, not a test):
#   _semantic_loading_part.sh calls i/n REPLAYED CHECKS   the calls of part i of n: REPLAYED calls, CHECKS checks
#   _semantic_loading_part.sh corpus CHECKS               the corpus checks (the only part that records a corpus)
# The unsplit test is far over half of the runner's 600 s per test on a loaded machine (phase 4, Task 4), so the
# runner runs it as these parts, as it runs the semantic replay (decision P3-26). The calls parts partition the
# recorded calls by construction (call k, from 0, is in part (k mod n) + 1: every call is one record, so the greedy
# rule by record count is an alternation). This helper holds the parts to that: the wrappers are exactly the calls
# parts 1/n to n/n and one corpus part, and the replayed counts they pin add up to the pinned number of calls.
# RC6_CORPUS names a corpus rc6_semantic_corpus.sh recorded earlier (a developer shortcut, never set by the runner),
# which the corpus part reads instead of recording one, under rc6_semantic_replay.sh's staleness rules.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
fail() { echo "FAIL: $*"; exit 1; }
MODE="${1:-}"
case "$MODE" in
    calls) [[ $# -eq 4 ]] || fail "usage: _semantic_loading_part.sh calls i/n REPLAYED CHECKS"
        PART="$2"; REPLAYED="$3"; CHECKS="$4" ;;
    corpus) [[ $# -eq 2 ]] || fail "usage: _semantic_loading_part.sh corpus CHECKS"; CHECKS="$2" ;;
    *) fail "usage: _semantic_loading_part.sh calls|corpus ..." ;;
esac

# The wrappers cover every call: parts 1/n .. n/n once each, one corpus part, their pinned counts the whole.
shopt -s nullglob
wrappers=("$HERE"/semantic_loading_part*.sh)
shopt -u nullglob
parts_n=$((${#wrappers[@]} - 1))
[[ $parts_n -ge 1 ]] || fail "no calls part beside the corpus part"
[[ "$(cat "${wrappers[@]}" | grep -c '_semantic_loading_part\.sh" corpus ')" -eq 1 ]] \
    || fail "the part wrappers do not hold exactly one corpus part"
total=0
for ((i = 1; i <= parts_n; i++)); do
    line="$(cat "${wrappers[@]}" | grep "_semantic_loading_part\.sh\" calls $i/$parts_n ")"
    [[ -n "$line" && "$line" != *$'\n'* ]] || fail "not exactly one wrapper runs calls $i/$parts_n"
    read -r count _ <<< "${line#*calls $i/$parts_n }"
    total=$((total + count))
done
pinned="$(sed -n 's/^pinnedCalls := \([0-9]*\)\.$/\1/p' "$HERE/semantic_loading.st")"
[[ -n "$pinned" && $total -eq $pinned ]] \
    || fail "the calls parts pin $total replayed calls, semantic_loading.st pins ${pinned:-none}"

PROTOST="${PROTOST:-protost}"
export STPATH="${STPATH:-$REPO/src}:$HERE"
ARGS=("$MODE")
if [[ "$MODE" == calls ]]; then
    ARGS+=("$PART")
elif [[ -n "${RC6_CORPUS:-}" ]]; then
    echo "NOTE: RC6_CORPUS=$RC6_CORPUS: reading an earlier recording (a developer shortcut; the runner never sets it)"
    [[ -f "$RC6_CORPUS/semantic_counts.json" ]] || fail "RC6_CORPUS $RC6_CORPUS holds no semantic_counts.json"
    cmp -s "$RC6_CORPUS/semantic_counts.json" "$REPO/tests/conformance/vectors-semantic-answers/counts.json" \
        || fail "RC6_CORPUS $RC6_CORPUS: its semantic_counts.json is not the pinned counts.json"
    newer="$(find "$REPO/tests/interop" "$REPO/examples" -maxdepth 3 \( -name 'py_rc6_corpus.py' \
        -o -name 'py_rc6_semantic_record.py' -o -name 'rc6_semantic_corpus.sh' -o -name 'build_*.py' \
        -o -name 'rc6_corpus_scripts.tsv' \) -newer "$RC6_CORPUS/semantic_counts.json" -print)"
    [[ -z "$newer" ]] || fail "RC6_CORPUS $RC6_CORPUS is older than the recorder files $newer; record it again"
    ARGS+=("$(cd "$RC6_CORPUS" && pwd)")
fi

cd "$HERE" || fail "cannot enter $HERE"
out="$("$PROTOST" semantic_loading.st "${ARGS[@]}" 2>&1)"
rc=$?
printf '%s\n' "$out"
[[ $rc -eq 0 ]] || fail "semantic_loading.st ${ARGS[*]} exited $rc"
last="$(printf '%s\n' "$out" | grep -v '^[[:space:]]*$' | tail -n 1)"
[[ "$last" != "SKIP: "* ]] || exit 77
[[ "$last" == "ok $CHECKS" ]] || fail "expected 'ok $CHECKS', got '$last'"
if [[ "$MODE" == calls ]]; then
    grep -qFx "replayed $REPLAYED of $pinned calls (part $PART)" <<< "$out" \
        || fail "the part did not replay its pinned $REPLAYED of $pinned calls"
fi
