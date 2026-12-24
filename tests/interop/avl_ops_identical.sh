#!/usr/bin/env bash
# Plan Task 14: protoBaseST's persistent AVL writes build the same trees as ProtoBase's
# proto_db/collections/avl.py for the same operation sequence. _st_avl_ops.st runs the seeded
# sequences of the unit tests (Random seed: 20261110; positional, keyed and weighted) and
# prints each operation and, every 10 operations, its tree node by node; py_avl_replay.py
# applies the same operations in ProtoBase, runs check_invariants after each one, and
# requires every node line identical: shape, heights, counts, weights, keys, values, value
# boxes and the encoded bytes of each state. The 'list' sequence (plan Task 15) applies
# PBList's messages (insertAt:, setAt:, removeAt:, appendFirst:, appendLast:, extend:,
# sliceFrom:to:, head:, tail:, negative positions and nil bounds included) and ProtoBase's
# List replays them: the lists' trees must be identical too. The 'bulk' sequence (indexed
# queries, plan Task 1) builds keyed trees of 0 to 64 and 2000 sorted pairs with keyFromSorted:
# (KeyNode) and keyFromSortedOrderKeys: (CountedKeyNode), which ProtoBase rebuilds with
# key_from_sorted and key_from_sorted_okeys: every node line identical. avl_ops_identical_large.sh does the same at
# about 2000 nodes. Exit 77 without the interop venv.
# It runs against proto_db v2.0.0rc6 (env_rc6.sh) since phase 4's Task 12 (decision P4-63): rc6's List
# appends one value with pos_insert where rc4 concatenated it (rc6 lists.py _appended_with), and these
# are pure tree operations, which read no space, so rc6 is the reference before Task 17 moves the rest.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
# shellcheck source=env_rc6.sh
source "$HERE/env_rc6.sh"
export STPATH="$REPO/src:$REPO/tests/unit${STPATH:+:$STPATH}"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
fail() { echo "FAIL: $*"; exit 1; }

for kind in pos key counted list bulk; do
    (cd "$HERE" && "$PROTOST" _st_avl_ops.st "$kind" > "$TMP/$kind.txt") || fail "_st_avl_ops.st $kind exited $?"
    PYTHONPATH="$PYTHONPATH_RC6" "$PY_RC6" "$HERE/py_avl_replay.py" "$kind" "$TMP/$kind.txt" || fail "py_avl_replay.py $kind"
done
echo "AVL trees identical to ProtoBase"
