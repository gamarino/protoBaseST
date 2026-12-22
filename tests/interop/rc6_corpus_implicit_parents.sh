#!/usr/bin/env bash
# The implicit parents of the corpus's entity records (plan phase 3, Task 12a; decision P3-19), and the P2-2 guard of
# a database that lists a module with no Smalltalk version.
#
# Every entity record of the rc6 read corpus (the record of a mutable cell that rc6 decodes as an instance of a
# semantic class: a code type's class, or the record class rc6 builds from the catalog for a data type, D110) is
# resolved by both implementations, through snapshots of the newest version of each database: proto_db's
# resolution.linearize and resolve, whose _parents_of adds the implicit parents (the type name after the persisted
# parents; a data type's type name and then its supertypes), and protoBaseST's PBResolution resolve:in:registry:implicit:
# with the implicit parents of the version's semantic session (PBEntityReader implicitParentsOf:). The two helpers of
# rc6_corpus_resolution.sh write them (py_rc6_resolution.py and _st_rc6_resolution.st, key "entities"), and
# compare_resolution.py compares them as it compares the objects with persisted parents: the linearization, and the
# answer for every own name, every definition name of the registry and zz_missing (rule COMPUTED for a computed
# value, which neither helper evaluates), and whether the version's semantic session reads its catalog (both sides'
# refusal, if any, the same; rule MISSING_MODULE). Where the catalog cannot be read (a module with no Smalltalk
# version), rc6 still decodes the records of the code classes its process imports, and protoBaseST lists the records
# of the types its image's modules declare, with their type name as implicit parent: their lookups past their own
# attributes are refused as the registry is. The corpus must hold entity records, and all are compared.
#
# The guard (decision P2-2, plan Task 12a Step 1): in every corpus space whose database lists library_model, a
# protoBaseST process that has not loaded the module's Smalltalk version (the guard program imports no fixture; the
# fixture tests/fixtures/modules/library_model.st is not shipped) makes the database's semantic session and its entity
# reader without refusal, and describes every mutable record (PBNotation describe:, a phase-1 dump) without refusal;
# only the first read of an entity version refuses, with P2-2's text naming the module. Phase-1 dumps of those spaces are
# compared with rc6's by rc6_corpus_dumps.sh. Since plan phase 3 Task 22 the resolution itself loads both chapter
# fixtures on protoBaseST's side and their rc6 texts on proto_db's (py_rc6_chapter_modules.py), so no name is refused
# under MISSING_MODULE.
#
# RC6_CORPUS names a corpus py_rc6_corpus.py already wrote (reused as it is, never changed); without it the corpus is
# written into a temporary directory. The spaces are resolved PBST_RC6_JOBS at a time (default 4). Prints
# 'NOTE: entity records: E compared in S spaces (M names equal, D computed names, K names refused under
# MISSING_MODULE)' and 'guard ok: G databases list
# library_model'. Needs the rc6 venv (env_rc6.sh): exit 77 without it.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
# shellcheck source=env_rc6.sh
source "$HERE/env_rc6.sh"
PY="$PY_RC6"
export PYTHONPATH="$PYTHONPATH_RC6:$HERE/.venv-rc6/protobase/examples/tutorial:$REPO/examples/model"
export STPATH="$REPO/src:$REPO/tests/conformance:$REPO/examples/model:$REPO/tests/fixtures/modules${STPATH:+:$STPATH}"
TSV="$HERE/rc6_corpus_modules.tsv"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
fail() { echo "FAIL: $*"; exit 1; }
# library_model and erp_priced, the two modules rc6's chapter scripts declare inside the script, written from their
# rc6 texts (py_rc6_chapter_modules.py) into a directory on proto_db's PYTHONPATH: both sides hold them (plan phase 3,
# Task 22; protoBaseST loads their test fixtures, tests/fixtures/modules, gate answer Q4, decision P3-30).
mkdir "$TMP/chapter-modules" && "$PY" -I "$HERE/py_rc6_chapter_modules.py" "$HERE/.venv-rc6/protobase" "$TMP/chapter-modules" \
    > "$TMP/chapter-modules.log" 2>&1 || { cat "$TMP/chapter-modules.log"; fail "could not write the chapter modules"; }
export PYTHONPATH="$PYTHONPATH:$TMP/chapter-modules"

if [[ -n "${RC6_CORPUS:-}" ]]; then
    [[ -f "$RC6_CORPUS/corpus.json" ]] || fail "RC6_CORPUS=$RC6_CORPUS holds no corpus.json"
    CORPUS="$RC6_CORPUS"
else
    CORPUS="$TMP/corpus"
    "$PY" "$HERE/py_rc6_corpus.py" "$CORPUS" > "$TMP/corpus.log" 2>&1 \
        || { cat "$TMP/corpus.log"; fail "py_rc6_corpus.py could not write the corpus"; }
fi

"$PY" -c '
import json, sys
for e in json.load(open(sys.argv[1])):
    if not e.get("empty"):
        print(e["group"] + "\t" + e["space"] + "\t" + json.dumps(e["mapping"], sort_keys=True))
' "$CORPUS/corpus.json" > "$TMP/spaces.tsv" || fail "corpus.json is not readable"
[[ -s "$TMP/spaces.tsv" ]] || fail "the corpus holds no space"

resolve_one() {
    local group space mapping out
    IFS=$'\t' read -r group space mapping <<< "$1"
    out="$TMP/out/$space"
    mkdir -p "$out"
    if ! "$PY" "$HERE/py_rc6_resolution.py" "$CORPUS/$space" "$mapping" "$TSV" "$out/py.json" > "$out/py.log" 2>&1; then
        echo "proto_db's resolution failed" > "$out/status"; return 1
    fi
    if ! "$PROTOST" "$HERE/_st_rc6_resolution.st" "$out/py.json" "$CORPUS/$space" "$out/st.json" > "$out/st.log" 2>&1; then
        echo "protoBaseST's resolution failed" > "$out/status"; return 1
    fi
    if ! python3 -I "$HERE/compare_resolution.py" "$out/py.json" "$out/st.json" --space "$space" --modules "$TSV" \
            > "$out/compare.log" 2>&1; then
        echo "proto_db's and protoBaseST's resolutions differ" > "$out/status"; return 1
    fi
    echo ok > "$out/status"
}
export -f resolve_one
export TMP HERE PY TSV CORPUS

xargs -d '\n' -P "${PBST_RC6_JOBS:-4}" -I{} bash -c 'resolve_one "$1"' _ {} < "$TMP/spaces.tsv"

: > "$TMP/entities.tsv"
: > "$TMP/guard.tsv"
while IFS=$'\t' read -r _ space _; do
    out="$TMP/out/$space"
    status="$(cat "$out/status" 2>/dev/null || echo "not resolved")"
    if [[ "$status" != ok ]]; then
        for log in py.log st.log compare.log; do
            [[ -s "$out/$log" ]] && { echo "--- $log"; cat "$out/$log"; }
        done
        fail "$space: $status"
    fi
    printf '%s\t%s\n' "$space" "$(sed -n 's/^entities: //p' "$out/compare.log")" >> "$TMP/entities.tsv"
    if python3 -I -c 'import json, sys; d = json.load(open(sys.argv[1]))["databases"]
sys.exit(0 if any("library_model" in e["list"] for e in d.values()) else 1)' "$out/py.json"; then
        printf '%s\n' "$space" >> "$TMP/guard.tsv"
    fi
done < "$TMP/spaces.tsv"

python3 -I - "$TMP/entities.tsv" <<'PY' || exit 1
import sys
rows = [line.rstrip("\n").split("\t") for line in open(sys.argv[1], encoding="utf-8")]
counts = [[int(n) for n in rest.split()] for _, rest in rows if rest]
records = sum(c[0] for c in counts)
# The corpus is pinned (counts.json), so the number of its entity records is too (finding 12a M10): a change here
# means the corpus or the record walk changed; update the pin only after reading why.
PINNED_RECORDS = 328
if records != PINNED_RECORDS:
    sys.exit(f"FAIL: {records} entity records of the corpus were compared, pinned {PINNED_RECORDS}")
print(f"NOTE: entity records: {records} compared in {len(counts)} spaces ({sum(c[1] for c in counts)} names equal, "
      f"{sum(c[2] for c in counts)} computed names, {sum(c[3] for c in counts)} names refused under MISSING_MODULE)")
PY

# The guard: session, entity reader and dumps of a database listing library_model, refused only at the first read.
[[ -s "$TMP/guard.tsv" ]] || fail "no corpus space lists library_model"
cat > "$TMP/guard.st" <<'ST'
Import from: 'protobase'.
| space tab |
tab := String with: Character tab.
space := PBObjectSpace storage: (PBFileStorage path: (Smalltalk arguments at: 1)).
[space listDatabases do: [:name |
  | snap listed reader described line |
  snap := (space openDatabase: name) snapshotAt: (space openDatabase: name) history first.
  listed := snap getRootObject: PBRegistryRoots modulesRoot.
  (listed notNil and: [listed names includes: 'library_model']) ifTrue: [
    line := [reader := PBEntityReader on: snap semanticSession. 'made'] on: PBDBError do: [:e | 'refused ' , e messageText].
    described := [snap mutableNames do: [:cell | PBNotation describe: (snap getMutable: cell)].
        snap mutableNames size printString]
      on: PBDBError do: [:e | 'refused ' , e messageText].
    (name , tab , line , tab , described , tab ,
      ([snap mutableNames isEmpty
          ifTrue: ['no cell']
          ifFalse: [reader versionAt: snap mutableNames first. 'read']]
        on: PBDBError do: [:e | e class name asString , ': ' , e messageText])) displayNl]]]
  ensure: [space close].
ST
guarded=0
while IFS= read -r space; do
    "$PROTOST" "$TMP/guard.st" "$CORPUS/$space" > "$TMP/guard.out" 2> "$TMP/guard.err" \
        || { cat "$TMP/guard.err"; fail "$space: the guard program failed"; }
    while IFS=$'\t' read -r db made described first; do
        [[ "$made" == made ]] || fail "$space database $db: the semantic session or the entity reader is refused: $made"
        [[ "$described" =~ ^[0-9]+$ ]] || fail "$space database $db: a dump of a record is refused: $described"
        [[ "$first" == "PBNotSupportedError: Database '$db' lists modules this process cannot load: Module 'library_model' has no Smalltalk version in this image: no PBModule subclass declares it (load its file with Import from:)" ]] \
            || fail "$space database $db: the first read answers $first, not P2-2's refusal naming library_model"
        guarded=$((guarded + 1))
    done < "$TMP/guard.out"
done < "$TMP/guard.tsv"
(( guarded > 0 )) || fail "no database of the guard spaces lists library_model"
echo "guard ok: $guarded databases list library_model"
