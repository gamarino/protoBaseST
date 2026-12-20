#!/usr/bin/env bash
# A database that lists a module with no Smalltalk version is refused as proto_db refuses a module it cannot
# import (plan phase 2, Task 6; design spec R-P4; decisions P2-2, P2-3). Two chapter scripts of the rc6 corpus
# declare a module inside the script, not in a module file, so no process that reads their spaces can import
# it: examples/tutorial/semantic/01a_your_first_model.py (library_model) and 08_one_question_one_tree.py, whose
# second space lists erp_priced. py_rc6_corpus.py --run-script writes their spaces; in every space that lists
# one of the two modules, read through snapshots only:
#   - proto_db's Snapshot.registry (py_rc6_missing_module.py, the archive and examples/tutorial importable, as
#     the corpus runs them) raises ProtoNotSupportedError "Database '<db>' lists modules this process cannot
#     load: Module '<m>' cannot be imported from ...", m the chapter's module;
#   - protoBaseST's PBSnapshot >> registry, over the image's directory (PBModuleDirectory image: the space is
#     opened with PBObjectSpace storage:, and the program loads the module classes of
#     tests/conformance/_rc6_registry_fixture.st, base and the conformance modules, plan Task 9, and every
#     module file of src/protobase/modules/, among them erp_model.st since Task 11) raises PBNotSupportedError
#     whose text starts "Database '<db>' lists modules this process cannot load: Module '<m>' ", m the first
#     module of the list the directory lacks, which must be the chapter's module, as in proto_db: library_model,
#     and erp_priced in the space that lists ('base', 'erp_model', 'erp_priced'). (Until Task 11 the directory
#     lacked erp_model, which this test tolerated with a NOTE line; the tolerance is gone.)
# Needs the rc6 venv (env_rc6.sh): exit 77 without it.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
# shellcheck source=env_rc6.sh
source "$HERE/env_rc6.sh"
PY="$PY_RC6"
ARCHIVE="$HERE/.venv-rc6/protobase"
export STPATH="$REPO/src:$REPO/tests/conformance${STPATH:+:$STPATH}"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
fail() { echo "FAIL: $*"; exit 1; }

for script in 01a_your_first_model 08_one_question_one_tree; do
    mkdir -p "$TMP/cwd-$script"
    (cd "$TMP/cwd-$script" && PYTHONPATH="$ARCHIVE:$ARCHIVE/examples/tutorial" "$PY" "$HERE/py_rc6_corpus.py" \
        --run-script "$ARCHIVE/examples/tutorial/semantic/$script.py" "$TMP/corpus/$script") > "$TMP/$script.log" 2>&1 \
        || { cat "$TMP/$script.log"; fail "py_rc6_corpus.py --run-script $script.py failed"; }
done

# protoBaseST's side: one line per database, "<db>\t<error class or ok>\t<text or key>", and the directory's
# module names first.
# The program imports every module file the library ships (src/protobase/modules/*.st, base aside: protobase
# imports it), so the image's directory declares each shipped module without an edit here.
module_imports=""
for module_file in "$REPO"/src/protobase/modules/*.st; do
    [[ -e "$module_file" ]] || continue
    module_name="$(basename "$module_file" .st)"
    [[ "$module_name" == base ]] && continue
    module_imports+="Import from: 'protobase/modules/$module_name'."$'\n'
done
{ printf "Import from: 'protobase'.\nImport from: '_rc6_registry_fixture'.\n%s" "$module_imports"
cat <<'ST'
| path space |
path := (Smalltalk arguments at: 1).
"The image's directory: the module classes this program loaded (the fixture's and every shipped module file)."
space := PBObjectSpace storage: (PBFileStorage path: path).
('names' , (String with: Character tab) , (' ' join: space moduleDirectory names)) displayNl.
space listDatabases do: [:name |
  | db snap line |
  db := space openDatabase: name.
  snap := db snapshotAt: db history first.
  line := [| r | r := snap registry. 'ok' , (String with: Character tab) , (r isNil ifTrue: [''] ifFalse: [' ' join: r key])]
    on: PBDBError do: [:e | e class name asString , (String with: Character tab) , e messageText].
  (name , (String with: Character tab) , line) displayNl].
space close.
ST
} > "$TMP/st_missing.st"

checked=0
for space in "$TMP"/corpus/*/mem-* "$TMP"/corpus/*/file-*; do
    [[ "$space" == *.replaced-* ]] && continue
    [[ -f "$space/space.root" ]] || continue
    rel="${space#"$TMP"/corpus/}"
    PYTHONPATH="$ARCHIVE:$ARCHIVE/examples/tutorial" "$PY" "$HERE/py_rc6_missing_module.py" "$space" "$TMP/py.json" \
        > "$TMP/py.log" 2>&1 || { cat "$TMP/py.log"; fail "$rel: py_rc6_missing_module.py failed"; }
    "$PROTOST" "$TMP/st_missing.st" "$space" > "$TMP/st.tsv" 2> "$TMP/st.log" \
        || { cat "$TMP/st.log" "$TMP/st.tsv"; fail "$rel: protoBaseST could not read the space"; }
    out="$(python3 -I - "$rel" "$TMP/py.json" "$TMP/st.tsv" <<'PY'
import json, sys
rel, py_path, st_path = sys.argv[1:4]
CHAPTER = {"library_model", "erp_priced"}
py = json.load(open(py_path, encoding="utf-8"))["databases"]
lines = [line.rstrip("\n").split("\t", 2) for line in open(st_path, encoding="utf-8") if line.strip()]
if not lines or lines[0][0] != "names":
    print(f"FAIL {rel}: protoBaseST printed no directory names"); sys.exit(0)
directory = set(lines[0][1].split())
st = {line[0]: line[1:] for line in lines[1:]}
if sorted(st) != sorted(py):
    print(f"FAIL {rel}: the databases are {sorted(st)} in protoBaseST, {sorted(py)} in proto_db"); sys.exit(0)
for db, entry in sorted(py.items()):
    listed = entry["list"]
    module = next((m for m in listed if m in CHAPTER), None)
    if module is None:
        continue
    prefix = f"Database {db!r} lists modules this process cannot load: "
    got = entry["registry"] or {}
    if got.get("error") != "ProtoNotSupportedError" or not got.get("text", "").startswith(
            f"{prefix}Module {module!r} cannot be imported from"):
        print(f"FAIL {rel} {db}: proto_db answered {got!r}, not the refusal of {module!r}"); continue
    first = next(m for m in listed if m not in directory)
    kind, text = (st[db] + [""])[:2]
    if kind != "PBNotSupportedError" or not text.startswith(f"{prefix}Module {first!r} "):
        print(f"FAIL {rel} {db}: protoBaseST answered {kind} {text!r}, not the refusal of {first!r}"); continue
    if first != module:
        print(f"FAIL {rel} {db}: protoBaseST names {first!r}, proto_db {module!r}"); continue
    print(f"CHECKED {rel} {db} {module}")
PY
)"
    while IFS= read -r line; do
        [[ -z "$line" ]] && continue
        case "$line" in
            FAIL*) fail "${line#FAIL }" ;;
            CHECKED*) checked=$((checked + 1)); seen+=" ${line##* }" ;;
        esac
    done <<< "$out"
done
[[ " ${seen:-} " == *" library_model "* ]] || fail "no space of 01a_your_first_model lists library_model"
[[ " ${seen:-} " == *" erp_priced "* ]] || fail "no space of 08_one_question_one_tree lists erp_priced"
echo "rc6 missing module ok ($checked databases)"
