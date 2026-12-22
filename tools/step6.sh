#!/usr/bin/env bash
# protoBaseST's step 6 of the proto_db semantic demo (plan phase 3, Task 18; the rc6 handoff :110, :134).
#
#   tools/step6.sh --path SPACE --database NAME --out FILE [--canonical FILE]
#
# Reads the database NAME of the FileStorage space at SPACE (it only reads) and writes to FILE, as JSON, what
# proto_db/agent/step6.py writes for the same database: {"describe": {type name: the agent's description},
# "queries": {name: {"query", "rows", "version": {"number"}}}}, the describe of every entity the catalog lists
# and the answers of the kit's step-6 queries (widget, sold_in_june, customer_limits), their starting cells
# found through list_entities. With --canonical it also writes the catalog's canonical form (msgpack bytes).
# The paths may be relative to the caller's directory; the command runs from anywhere (the demo runs it with
# the kit's repository as its working directory).
#
# Environment: PROTOST, the protost binary (default: protost).
set -euo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
repo="$(dirname "$here")"
args=()
while [[ $# -gt 0 ]]; do
    case "$1" in
        --path|--out|--canonical)
            [[ $# -ge 2 ]] || { echo "step6.sh: $1 needs a value" >&2; exit 2; }
            value="$2"
            [[ "$value" = /* ]] || value="$PWD/$value"
            args+=("$1" "$value"); shift 2 ;;
        --database)
            [[ $# -ge 2 ]] || { echo "step6.sh: --database needs a value" >&2; exit 2; }
            args+=("$1" "$2"); shift 2 ;;
        *) echo "usage: tools/step6.sh --path SPACE --database NAME --out FILE [--canonical FILE]" >&2; exit 2 ;;
    esac
done
cd "$here"
STPATH="$repo/src" exec "${PROTOST:-protost}" step6.st "${args[@]}"
