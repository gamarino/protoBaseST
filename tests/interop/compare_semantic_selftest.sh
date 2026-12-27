#!/usr/bin/env bash
# The strict comparator's own test (plan phase 3, Task 2b; Review Focus 4, "a silent answer difference"):
# compare_semantic.py --strict must fail on one changed field, a reordered row, 1 against 1.0, a missing key and a
# different refusal text, each with the path of the differing element, and must pass equal data. Beside those five,
# it checks the rest of the comparator's contract: an extra key, true against 1, -0.0 against 0.0, a duplicate key,
# a different number of entries, no entries at all, explain and terms compared for presence only in a query's
# answer and as any key elsewhere (Not-confirmed item 4), the refusal
# class through the error map of src/protobase/errors.st, the refusal text exactly without a mapping file and
# through rc6_refusal_texts.tsv's rows when one is given (Not-confirmed item 5; every malformed or over-broad row
# refused, decision P3-5, among them the three rows the Task 2b review found accepted), --keys (strict on the keys it
# names), the id mapping of --map-ids (plan phase 5, Task 2: a bijection by first appearance; data still compared)
# and the refusal to run without --strict. Needs the rc6 venv's interpreter (env_rc6.sh): exit 77 without it.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=env_rc6.sh
source "$HERE/env_rc6.sh"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
CMP=("$PY_RC6" -I "$HERE/compare_semantic.py")
NONE="$TMP/no_such_refusal_texts.tsv"
failures=0
checks=0

write() { printf '%s\n' "$2" > "$TMP/$1"; }

# expect_pass LABEL EXPECTED_JSON ACTUAL_JSON [ARG...]
expect_pass() {
    local label="$1" out status
    write e.json "$2"; write a.json "$3"; shift 3
    checks=$((checks + 1))
    out="$("${CMP[@]}" "$TMP/e.json" "$TMP/a.json" --strict --refusal-texts "$NONE" "$@" 2>&1)"; status=$?
    if [[ $status -ne 0 ]]; then
        echo "FAIL: $label: expected a pass, got exit $status: $out"; failures=$((failures + 1))
    fi
}

# expect_fail LABEL EXPECTED_JSON ACTUAL_JSON TEXT [ARG...]: exit 1 and TEXT (the path, or the reason) in the output.
expect_fail() {
    local label="$1" text="$4" out status
    write e.json "$2"; write a.json "$3"; shift 4
    checks=$((checks + 1))
    out="$("${CMP[@]}" "$TMP/e.json" "$TMP/a.json" --strict --refusal-texts "$NONE" "$@" 2>&1)"; status=$?
    if [[ $status -ne 1 ]]; then
        echo "FAIL: $label: expected exit 1, got exit $status: $out"; failures=$((failures + 1))
    elif [[ "$out" != *"$text"* ]]; then
        echo "FAIL: $label: the output does not name [$text]: $out"; failures=$((failures + 1))
    fi
}

# expect_error LABEL TEXT TSV: a malformed refusal-text file stops the comparison (exit 2), naming TEXT.
expect_error() {
    local label="$1" text="$2" out status
    write e.json "$REFUSAL"; write a.json "$ST_REFUSAL"
    checks=$((checks + 1))
    out="$("${CMP[@]}" "$TMP/e.json" "$TMP/a.json" --strict --refusal-texts "$3" 2>&1)"; status=$?
    if [[ $status -ne 2 || "$out" != *"$text"* ]]; then
        echo "FAIL: $label: expected exit 2 naming [$text], got exit $status: $out"; failures=$((failures + 1))
    fi
}

ROW1='{"entity": {"cell": "acme.Product#01"}, "type_name": "acme.Product", "values": {"name": "widget", "price": "2.00", "stock": 1}}'
ROW2='{"entity": {"cell": "acme.Product#02"}, "type_name": "acme.Product", "values": {"name": "gadget", "price": "3.50", "stock": 4}}'
ANSWER="{\"answer\": {\"query\": {\"from\": \"acme.Product\"}, \"rows\": [$ROW1, $ROW2], \"version\": {\"number\": 7}, \"explain\": [\"scan\"], \"terms\": {\"a\": 1}, \"ref\": \"AAAA\"}, \"members\": null}"
REFUSAL='{"refusal": {"class": "ProtoValidationError", "text": "Unknown type '"'"'acme.Nope'"'"'"}, "members": null}'
ST_REFUSAL='{"refusal": {"class": "PBValidationError", "text": "Unknown type '"'"'acme.Nope'"'"'"}, "members": null}'

# --- equal data passes ---
expect_pass "equal answers" "$ANSWER" "$ANSWER"
expect_pass "equal refusals, the class through the error map" "$REFUSAL" "$ST_REFUSAL"
expect_pass "several entries, one per line" "$ANSWER
$REFUSAL" "$ANSWER
$ST_REFUSAL"
expect_pass "explain and terms by presence only in a query's answer" "$ANSWER" "${ANSWER/\[\"scan\"\]/{\"plan\": \"other\"\}}" --call query
printf 'query\n' > "$TMP/calls.txt"
expect_pass "explain and terms by presence only, the kind from --calls" "$ANSWER" "${ANSWER/\[\"scan\"\]/{\"plan\": \"other\"\}}" --calls "$TMP/calls.txt"
expect_fail "explain compared as any key outside a query" "$ANSWER" "${ANSWER/\[\"scan\"\]/{\"plan\": \"other\"\}}" '$.answer.explain'
printf 'describe\n' > "$TMP/calls.txt"
expect_fail "explain compared as any key in a describe answer (--calls)" "$ANSWER" "${ANSWER/\[\"scan\"\]/{\"plan\": \"other\"\}}" '$.answer.explain' --calls "$TMP/calls.txt"
expect_fail "terms compared as any key outside a query" '{"terms": 1}' '{"terms": 2}' '$.terms'
checks=$((checks + 1))
write e.json "$ANSWER"; write a.json "$ANSWER"
out="$("${CMP[@]}" "$TMP/e.json" "$TMP/a.json" --strict --refusal-texts "$NONE" --calls /dev/null 2>&1)"; status=$?
if [[ $status -ne 2 || "$out" != *"call kinds for 1 entries"* ]]; then
    echo "FAIL: --calls must name every entry: expected exit 2, got $status: $out"; failures=$((failures + 1))
fi
expect_pass "bare values compare too" '{"a": [1, 2.5, "x", null, true]}' '{"a": [1, 2.5, "x", null, true]}'

# --- the five failures of Review Focus 4 ---
expect_fail "one changed field" "$ANSWER" "${ANSWER/\"2.00\"/\"2.0\"}" 'answer.rows[0].values.price'
expect_fail "a reordered row" "$ANSWER" "${ANSWER/\[$ROW1, $ROW2\]/[$ROW2, $ROW1]}" 'answer.rows[0]'
expect_fail "1 against 1.0" "$ANSWER" "${ANSWER/\"stock\": 1\}/\"stock\": 1.0\}}" 'answer.rows[0].values.stock'
expect_fail "a missing key" "$ANSWER" "${ANSWER/\"name\": \"widget\", /}" 'answer.rows[0].values: missing key "name"'
expect_fail "a different refusal text" "$REFUSAL" "${ST_REFUSAL/acme.Nope/acme.Other}" 'refusal.text'

# --- the rest of the contract ---
expect_fail "an extra key" "$ANSWER" "${ANSWER/\"stock\": 1\}/\"stock\": 1, \"more\": 2\}}" 'answer.rows[0].values: unexpected key "more"'
expect_fail "null is not an absent key" '{"a": 1}' '{"a": 1, "b": null}' 'unexpected key "b"'
expect_fail "true against 1" '{"a": true}' '{"a": 1}' '$.a'
expect_fail "-0.0 against 0.0" '{"a": -0.0}' '{"a": 0.0}' '$.a'
expect_fail "1.5 against 1.25" '[1.5]' '[1.25]' '$[0]'
expect_pass "1.5 against 1.50 (the same float decoded)" '[1.5]' '[1.50]'
expect_fail "a longer array" '[1, 2]' '[1, 2, 3]' '$: 2 items expected, 3'
expect_fail "a duplicate key is refused, never dropped" '{"a": 1}' '{"a": 1, "a": 1}' 'duplicate key "a"'
expect_fail "a missing entry" "$ANSWER
$ANSWER" "$ANSWER" '2 entries expected, 1'
expect_fail "explain absent" "$ANSWER" "${ANSWER/\"explain\": \[\"scan\"\], /}" 'answer: missing key "explain"' --call query
expect_fail "two empty files do not pass vacuously" '' '' 'no entries to compare'
expect_pass "two empty files with --allow-empty" '' '' --allow-empty
expect_fail "terms extra" '{"answer": {"rows": []}, "members": null}' '{"answer": {"rows": [], "terms": {}}, "members": null}' 'unexpected key "terms"'
expect_fail "an answer against a refusal" "$ANSWER" "$ST_REFUSAL" 'missing key "answer"'
expect_fail "another refusal class" "$REFUSAL" "${ST_REFUSAL/PBValidationError/PBCorruptionError}" 'refusal.class'
expect_fail "a Python class the error map lacks" '{"refusal": {"class": "ProtoNotAuthorizedError", "text": "x"}, "members": null}' \
    '{"refusal": {"class": "PBValidationError", "text": "x"}, "members": null}' 'no counterpart'
expect_fail "a refusal with an extra key" "$REFUSAL" "${ST_REFUSAL/\"text\"/\"code\": 1, \"text\"}" 'refusal: unexpected key "code"'
expect_fail "members differ" '{"answer": 1, "members": null}' '{"answer": 1, "members": []}' 'members'
expect_pass "--keys limits the comparison" '{"answer": {"a": 1, "b": 2}, "members": null}' '{"answer": {"a": 1, "b": 3}, "members": null}' --keys a
expect_fail "--keys is strict on its keys" '{"answer": {"a": 1, "b": 2}, "members": null}' '{"answer": {"b": 2}, "members": null}' 'answer: missing key "a"' --keys a,b
expect_fail "--keys on a bare value" '{"a": 1, "b": 2}' '{"a": 2, "b": 2}' '$.a' --keys a

# --- the refusal-text mapping (rc6_refusal_texts.tsv, Task 11) ---
printf 'rc6_text\tprotobasest_text\truling\n' > "$TMP/texts.tsv"
printf 'Unknown type ${1}\tNo such type ${1}\tP3-99\n' >> "$TMP/texts.tsv"
printf 'Database.snapshot_at(<ref>) names no version\tPBDatabase snapshotAt: names no version\tP0-1\n' >> "$TMP/texts.tsv"
MAPPED=(--refusal-texts "$TMP/texts.tsv")
printf 'rc6_text\tprotobasest_text\truling\nUnknown type ${1}.\tNo such type ${1}.\tP3-99\n' > "$TMP/texts2.tsv"
expect_pass "a mapped text, with a placeholder" "$REFUSAL" "${ST_REFUSAL/Unknown type/No such type}" "${MAPPED[@]}"
expect_fail "a mapped text, the placeholder's value differing" "$REFUSAL" "${ST_REFUSAL/Unknown type \'acme.Nope\'/No such type \'acme.X\'}" 'refusal.text' "${MAPPED[@]}"
expect_fail "a mapped text answered unmapped" "$REFUSAL" "$ST_REFUSAL" 'refusal.text' "${MAPPED[@]}"
expect_pass "a fixed mapped text" '{"refusal": {"class": "ProtoReferenceError", "text": "Database.snapshot_at(<ref>) names no version"}, "members": null}' \
    '{"refusal": {"class": "PBReferenceError", "text": "PBDatabase snapshotAt: names no version"}, "members": null}' "${MAPPED[@]}"
expect_fail "an unlisted difference still fails" '{"refusal": {"class": "ProtoValidationError", "text": "Bad value"}, "members": null}' \
    '{"refusal": {"class": "PBValidationError", "text": "Wrong value"}, "members": null}' 'refusal.text' "${MAPPED[@]}"
printf 'rc6_text\tprotobasest_text\truling\nSame\tSame\tP0-1\n' > "$TMP/bad.tsv"
expect_error "a mapping row whose texts are equal is refused" 'texts are equal' "$TMP/bad.tsv"
printf 'rc6_text\tprotobasest_text\truling\nA\tB\t\n' > "$TMP/bad.tsv"
expect_error "a mapping row without a ruling is refused" 'ruling' "$TMP/bad.tsv"
# bad_row LABEL TEXT RC6 ST: a file of that one row is refused, naming TEXT.
bad_row() {
    printf 'rc6_text\tprotobasest_text\truling\n%s\t%s\tP3-99\n' "$3" "$4" > "$TMP/bad.tsv"
    expect_error "$1" "$2" "$TMP/bad.tsv"
}
bad_row "an rc6 placeholder the protoBaseST text drops" 'same placeholders' 'Unknown type ${1} in ${2}' 'No such type ${1}'
bad_row "a protoBaseST placeholder the rc6 text lacks" 'same placeholders' 'Unknown type ${1}' 'No such type ${1} in ${2}'
bad_row "a placeholder twice in one text" 'twice' 'Type ${1} or ${1}' 'Type ${1}'
bad_row "adjacent placeholders" 'side by side' 'Bad ${1}${2} here' 'BAD ${2}/${1}'
bad_row "a row with no literal text" 'no literal text' '${1}' 'Refused: ${1}'
bad_row "a row of placeholders and spaces only" 'no literal text' '${1} ${2}' '${2} ${1}'
# The three rows the Task 2b review found accepted, each now refused.
bad_row "review probe 1: \${1} not found -> No such thing" 'same placeholders' '${1} not found' 'No such thing'
bad_row "review probe 2: \${1} -> anything" 'same placeholders' '${1}' 'anything'
bad_row "review probe 3: bad \${1}\${2} -> BAD \${2}/\${1}" 'side by side' 'bad ${1}${2}' 'BAD ${2}/${1}'
# A row matches the whole rc6 text only, and a placeholder matches within one line.
expect_fail "a row does not match a text that only contains its rc6 text" \
    '{"refusal": {"class": "ProtoValidationError", "text": "Error: Unknown type '"'"'acme.Nope'"'"'"}, "members": null}' \
    '{"refusal": {"class": "PBValidationError", "text": "Error: No such type '"'"'acme.Nope'"'"'"}, "members": null}' 'refusal.text' "${MAPPED[@]}"
expect_fail "a row does not match a longer text" \
    '{"refusal": {"class": "ProtoValidationError", "text": "Unknown type '"'"'acme.Nope'"'"'"}, "members": null}' \
    '{"refusal": {"class": "PBValidationError", "text": "No such type '"'"'acme.Nope'"'"'"}, "members": null}' 'refusal.text' --refusal-texts "$TMP/texts2.tsv"
expect_fail "a placeholder does not match across a line break" \
    '{"refusal": {"class": "ProtoValidationError", "text": "Unknown type a\nb"}, "members": null}' \
    '{"refusal": {"class": "PBValidationError", "text": "No such type a\nb"}, "members": null}' 'refusal.text' "${MAPPED[@]}"

# --- --map-ids (plan phase 5, Task 2; P5-3): ids mapped by first appearance, as a bijection ---
S1=stmt#11111111111111111111111111111111; S2=stmt#22222222222222222222222222222222
T1=stmt#aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa; T2=stmt#bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
C1=erp.User#11111111111111111111111111111111; D1=erp.User#cccccccccccccccccccccccccccccccc
expect_pass "--map-ids: statement ids and cell names mapped" \
    "{\"answer\": {\"id\": \"$S1\", \"supersedes\": \"$S1\", \"other\": \"$S2\", \"owner\": {\"cell\": \"$C1\"}}, \"members\": null}" \
    "{\"answer\": {\"id\": \"$T1\", \"supersedes\": \"$T1\", \"other\": \"$T2\", \"owner\": {\"cell\": \"$D1\"}}, \"members\": null}" --map-ids
expect_fail "--map-ids: two ids of one side are one of the other" \
    "{\"a\": \"$S1\", \"b\": \"$S2\"}" "{\"a\": \"$T1\", \"b\": \"$T1\"}" '$.b' --map-ids
expect_fail "--map-ids: one id of one side is two of the other" \
    "{\"a\": \"$S1\", \"b\": \"$S1\"}" "{\"a\": \"$T1\", \"b\": \"$T2\"}" '$.b' --map-ids
expect_fail "--map-ids: the type name of a cell is compared" \
    "{\"cell\": \"$C1\"}" "{\"cell\": \"erp.Person#cccccccccccccccccccccccccccccccc\"}" '$.cell' --map-ids
expect_pass "--map-ids: an id inside a text and as a key" \
    "{\"text\": \"the verified query $S1 needs\", \"$S1\": 1}" "{\"text\": \"the verified query $T1 needs\", \"$T1\": 1}" --map-ids
expect_pass "--map-ids: refs and origins mapped" \
    '{"ref": "AAAA", "x": {"origin": {"bytes": "00ff"}}, "again": {"ref": "AAAA"}}' \
    '{"ref": "BBBB", "x": {"origin": {"bytes": "ee11"}}, "again": {"ref": "BBBB"}}' --map-ids
expect_fail "--map-ids: two refs of one side are one of the other" \
    '{"a": {"ref": "AAAA"}, "b": {"ref": "CCCC"}}' '{"a": {"ref": "BBBB"}, "b": {"ref": "BBBB"}}' '$.b.ref' --map-ids
expect_fail "--map-ids: data is still compared" \
    "{\"id\": \"$S1\", \"value\": \"2026-01-01T00:00:00+00:00\"}" "{\"id\": \"$T1\", \"value\": \"2026-01-02T00:00:00+00:00\"}" '$.value' --map-ids
# Fix round 1: ranks independent of the ids' order (a dump lists an id-keyed map and a set's elements by id).
# The statements root of a dump (a Dictionary, key-ordered: its items listed by statement id), its mutables
# (databases.<db>.mutables: listed by cell name) and the notes root (a Dictionary keyed by cell name).
stmts() { echo "{\"databases\": {\"erp\": {\"roots\": [[\"__semanticStatements\", {\"collection\": \"proto_db.collections.Dictionary\", \"items\": $1}]]}}}"; }
P0="erp.User#$(printf '0%.0s' {1..32})"
muts() { echo "{\"databases\": {\"erp\": {\"mutables\": $1}}}"; }
expect_pass "--map-ids: the statements root listed in another id order" \
    "$(stmts "[[{\"str\": \"$S1\"}, {\"v\": 1, \"s\": \"$S2\"}], [{\"str\": \"$S2\"}, {\"v\": 2}]]")" \
    "$(stmts "[[{\"str\": \"$T1\"}, {\"v\": 2}], [{\"str\": \"$T2\"}, {\"v\": 1, \"s\": \"$T1\"}]]")" --map-ids
expect_fail "--map-ids: a statement whose reference points at the other statement" \
    "$(stmts "[[{\"str\": \"$S1\"}, {\"v\": 1, \"s\": \"$S2\"}], [{\"str\": \"$S2\"}, {\"v\": 2}]]")" \
    "$(stmts "[[{\"str\": \"$T1\"}, {\"v\": 2}], [{\"str\": \"$T2\"}, {\"v\": 1, \"s\": \"$T2\"}]]")" 'DIFF' --map-ids
expect_pass "--map-ids: the mutables listed in another cell-name order" \
    "$(muts "[[\"$C1\", {\"n\": 1, \"next\": {\"mutable\": \"$D1\"}}], [\"$D1\", {\"n\": 2}]]")" \
    "$(muts "[[\"$C1\", {\"n\": 2}], [\"$D1\", {\"n\": 1, \"next\": {\"mutable\": \"$C1\"}}]]")" --map-ids
expect_pass "--map-ids: a Dictionary keyed by cell names listed in another order" \
    "{\"collection\": \"proto_db.collections.Dictionary\", \"items\": [[{\"str\": \"$C1\"}, {\"str\": \"EMEA\"}], [{\"str\": \"$P0\"}, {\"str\": \"APAC\"}]]}" \
    "{\"collection\": \"proto_db.collections.Dictionary\", \"items\": [[{\"str\": \"$P0\"}, {\"str\": \"APAC\"}], [{\"str\": \"$C1\"}, {\"str\": \"EMEA\"}]]}" --map-ids
# Fix round 2 (a): only those lists and a set's elements are reordered, never a list by its shape: a data-ordered
# list of [id, value] pairs (a proto_db List, rows of an answer) reversed differs.
expect_fail "--map-ids: a List of [id, value] pairs reversed" \
    "{\"collection\": \"proto_db.collections.List\", \"elements\": [[{\"str\": \"$S1\"}, 1], [{\"str\": \"$S2\"}, 2]]}" \
    "{\"collection\": \"proto_db.collections.List\", \"elements\": [[{\"str\": \"$T2\"}, 2], [{\"str\": \"$T1\"}, 1]]}" 'elements[0]' --map-ids
expect_fail "--map-ids: rows of [cell, value] pairs reversed" \
    "{\"rows\": [[\"$C1\", \"a\"], [\"$D1\", \"b\"]]}" "{\"rows\": [[\"$D1\", \"b\"], [\"$C1\", \"a\"]]}" 'rows[0]' --map-ids
expect_fail "--map-ids: items outside a Dictionary are not reordered" \
    "{\"items\": [[{\"str\": \"$S1\"}, 1], [{\"str\": \"$S2\"}, 2]]}" "{\"items\": [[{\"str\": \"$T2\"}, 2], [{\"str\": \"$T1\"}, 1]]}" 'items[0]' --map-ids
# Fix round 2 (b): ids that no colour separates (two sets {a, b} and {x, y}, a map a -> x, b -> y) are told apart by
# individualisation: an isomorphic copy whose second set lists its elements in the other order is equal; a copy
# whose map sends both to one id differs.
P1="erp.P#$(printf '1%.0s' {1..32})"; P2="erp.P#$(printf '2%.0s' {1..32})"
P3="erp.P#$(printf '3%.0s' {1..32})"; P4="erp.P#$(printf '4%.0s' {1..32})"
pset() { echo "{\"collection\": \"proto_db.collections.Set\", \"elements\": [{\"mutable\": \"$1\"}, {\"mutable\": \"$2\"}]}"; }
pmap() { echo "{\"collection\": \"proto_db.collections.Dictionary\", \"items\": [[{\"mutable\": \"$P1\"}, {\"mutable\": \"$1\"}], [{\"mutable\": \"$P2\"}, {\"mutable\": \"$2\"}]]}"; }
expect_pass "--map-ids: symmetric ids, an isomorphic copy" \
    "{\"a_left\": $(pset "$P1" "$P2"), \"b_right\": $(pset "$P3" "$P4"), \"c_map\": $(pmap "$P3" "$P4")}" \
    "{\"a_left\": $(pset "$P1" "$P2"), \"b_right\": $(pset "$P4" "$P3"), \"c_map\": $(pmap "$P3" "$P4")}" --map-ids
expect_fail "--map-ids: symmetric ids, a copy that is not isomorphic" \
    "{\"a_left\": $(pset "$P1" "$P2"), \"b_right\": $(pset "$P3" "$P4"), \"c_map\": $(pmap "$P3" "$P4")}" \
    "{\"a_left\": $(pset "$P1" "$P2"), \"b_right\": $(pset "$P4" "$P3"), \"c_map\": $(pmap "$P3" "$P3")}" 'DIFF' --map-ids
expect_pass "--map-ids: a set's elements in another id order" \
    "{\"collection\": \"proto_db.collections.Set\", \"elements\": [{\"mutable\": \"$C1\"}, {\"mutable\": \"erp.Person#$(printf '2%.0s' {1..32})\"}]}" \
    "{\"collection\": \"proto_db.collections.Set\", \"elements\": [{\"mutable\": \"erp.Person#$(printf 'd%.0s' {1..32})\"}, {\"mutable\": \"$D1\"}]}" --map-ids
expect_fail "--map-ids: a list's elements are still ordered" \
    "{\"collection\": \"proto_db.collections.List\", \"elements\": [{\"mutable\": \"$C1\"}, {\"mutable\": \"erp.Person#$(printf '2%.0s' {1..32})\"}]}" \
    "{\"collection\": \"proto_db.collections.List\", \"elements\": [{\"mutable\": \"erp.Person#$(printf 'd%.0s' {1..32})\"}, {\"mutable\": \"$D1\"}]}" 'elements[0]' --map-ids
expect_fail "without --map-ids, ids are compared as they are" "{\"id\": \"$S1\"}" "{\"id\": \"$T1\"}" '$.id'

# --- no loose mode ---
checks=$((checks + 1))
write e.json '1'; write a.json '1'
"${CMP[@]}" "$TMP/e.json" "$TMP/a.json" > "$TMP/out" 2>&1; status=$?
if [[ $status -ne 2 ]]; then
    echo "FAIL: a run without --strict: expected exit 2, got $status: $(cat "$TMP/out")"; failures=$((failures + 1))
fi

if [[ $failures -ne 0 ]]; then
    echo "FAIL: compare_semantic_selftest: $failures of $checks checks failed"; exit 1
fi
echo "compare_semantic_selftest ok ($checks checks)"
