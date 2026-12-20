#!/usr/bin/env bash
# The space binding's mismatch against proto_db v2.0.0rc6 (plan phase 2, Task 9a; decisions P2-10, P2-12).
# py_rc6_binding_fixture.py writes stage1/ (database db, conformance.base installed, the record thing with the
# registry-name parent acme.sales.Order), stage2/ (stage1 after another space installed conformance.sales) and
# expected.json: proto_db's answers in a space that bound db on stage1's list before the other space's install
# (the mismatch, its class, text and listed_modules; thing's reads before, and after reload_registry('db')).
# protoBaseST opens a copy of stage1 (the image's directory: the program loads the module classes of
# tests/conformance/_rc6_registry_fixture.st), starts a transaction, copies stage2's new segment and space.root
# over the copy while the space is open (another writer's install), starts another, and must answer:
#   - the mismatch: PBValidationError whose text is proto_db's with ObjectSpace.reload_registry('db') replaced by
#     PBObjectSpace >> reloadRegistry: 'db', and listedModules equal to proto_db's listed_modules;
#   - thing's plain field in the mismatching transaction, and its reads (label, kind, status, the registry key)
#     before and after reloadRegistry: 'db', equal to proto_db's; the reloaded registry is the next
#     transaction's.
# Needs the rc6 venv (env_rc6.sh): exit 77 without it.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
# shellcheck source=env_rc6.sh
source "$HERE/env_rc6.sh"
export STPATH="$REPO/src:$REPO/tests/conformance${STPATH:+:$STPATH}"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
fail() { echo "FAIL: $*"; exit 1; }

PYTHONPATH="$PYTHONPATH_RC6" "$PY_RC6" "$HERE/py_rc6_binding_fixture.py" "$TMP/py" > "$TMP/py.log" 2>&1 \
    || { cat "$TMP/py.log"; fail "py_rc6_binding_fixture.py failed"; }
[[ -f "$TMP/py/expected.json" && -f "$TMP/py/stage2/space.root" ]] || fail "the fixture wrote no expected.json or stage2"
cp -r "$TMP/py/stage1" "$TMP/space"

cat > "$TMP/st_binding.st" <<'ST'
Import from: 'protobase'.
Import from: '_rc6_registry_fixture'.
| path stage2 space db tr show reads line text |
path := (Smalltalk arguments at: 1) asFileReference.
stage2 := (Smalltalk arguments at: 2) asFileReference.
show := [:v | v isNil ifTrue: ['null'] ifFalse: [v isString ifTrue: [v] ifFalse: [' ' join: v]]].
"label, kind, status and the registry key of thing through aTransaction."
reads := [:aTr | | view |
  view := aTr view: (aTr getRootObject: 'thing').
  (String with: Character tab) join: { show value: view label. show value: view kind. show value: view status.
    show value: (aTr registry ifNotNil: [:r | r key]) }].
"The image's directory: the program loaded the fixture's module classes."
space := PBObjectSpace storage: (PBFileStorage path: path pathString).
db := space openDatabase: 'db'.
tr := db newTransaction.
('before' , (String with: Character tab) , (reads value: tr)) displayNl.
"Another writer installs conformance.sales: its new segment, then space.root, copied over the open space."
stage2 files do: [:f |
  (f basename endsWith: '.seg') ifTrue: [
    (path / f basename) exists ifFalse: [(path / f basename) binaryContents: f binaryContents]]].
(path / 'space.root') binaryContents: (stage2 / 'space.root') binaryContents.
tr := db newTransaction.
line := [tr registry. 'none' , (String with: Character tab) , 'no error' , (String with: Character tab)]
  on: PBDBError do: [:e | e class name asString , (String with: Character tab) , e messageText
    , (String with: Character tab) , (show value: e listedModules)].
('mismatch' , (String with: Character tab) , line) displayNl.
('plain' , (String with: Character tab) , (tr view: (tr getRootObject: 'thing')) label) displayNl.
text := space reloadRegistry: 'db'.
('reloaded' , (String with: Character tab) , (show value: text key)) displayNl.
tr := db newTransaction.
('after' , (String with: Character tab) , (reads value: tr)) displayNl.
('after_is_reloaded' , (String with: Character tab) , (tr registry == text) printString) displayNl.
space close.
ST
"$PROTOST" "$TMP/st_binding.st" "$TMP/space" "$TMP/py/stage2" > "$TMP/st.tsv" 2> "$TMP/st.log" \
    || { cat "$TMP/st.log" "$TMP/st.tsv"; fail "the protoBaseST program failed"; }

python3 -I - "$TMP/py/expected.json" "$TMP/st.tsv" <<'PY' || exit 1
import json, sys
expected = json.load(open(sys.argv[1], encoding="utf-8"))
rows = {}
for line in open(sys.argv[2], encoding="utf-8"):
    line = line.rstrip("\n")
    if line:
        name, _, rest = line.partition("\t")
        rows[name] = rest.split("\t")
problems = []

def words(value):
    return None if value == "null" else value.split(" ")

def scalar(value):
    return None if value == "null" else value

def reads(name):
    label, kind, status, key = rows[name]
    return {"label": scalar(label), "kind": scalar(kind), "status": scalar(status), "key": words(key)}

for name in ("before", "after"):
    if reads(name) != expected[name]:
        problems.append(f"{name}: protoBaseST read {reads(name)}, proto_db {expected[name]}")
kind, text, listed = rows["mismatch"]
py = expected["mismatch"]
want = py["text"].replace("ObjectSpace.reload_registry('db')", "PBObjectSpace >> reloadRegistry: 'db'")
if py["error"] != "ProtoValidationError" or kind != "PBValidationError":
    problems.append(f"mismatch class: protoBaseST {kind}, proto_db {py['error']}")
if text != want:
    problems.append(f"mismatch text:\n  protoBaseST {text!r}\n  expected    {want!r}")
if words(listed) != py["listed_modules"]:
    problems.append(f"listedModules {words(listed)}, proto_db listed_modules {py['listed_modules']}")
if rows["plain"] != [expected["plain"]]:
    problems.append(f"plain: {rows['plain']} vs {expected['plain']}")
if words(rows["reloaded"][0]) != expected["reloaded"]:
    problems.append(f"reloaded: {rows['reloaded']} vs {expected['reloaded']}")
if rows["after_is_reloaded"] != ["true"] or expected["after_is_reloaded"] is not True:
    problems.append(f"after_is_reloaded: {rows['after_is_reloaded']} vs {expected['after_is_reloaded']}")
if problems:
    print("FAIL: " + "\n".join(problems))
    sys.exit(1)
print("CHECKED mismatch text, listedModules, plain read, reads before and after reloadRegistry:")
PY
echo "rc6 binding mismatch ok"
