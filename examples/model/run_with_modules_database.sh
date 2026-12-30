#!/usr/bin/env bash
# Runs the programs of model chapter M8 (docs/tutorial/model/08-modules-and-extension.md) against their database,
# and checks the chapter's section "When another program installs a module" against a real second writer.
#
# The M8 programs read the database examples/model/build_modules.py writes with proto_db 2.0.0rc6, from the
# directory named by PROTOBASEST_MODEL_MODULES, and skip when it is not set. tests/run_tests.sh does not run them
# itself (they are on its exclusion list, as the ERP demo's step scripts are): this script is their test.
#   1. It builds that database in a fresh directory with the pinned rc6 venv (tests/interop/setup_venv_rc6.sh;
#      PROTOBASE_REPO is the venv's export of proto_db at the tag) and runs every examples/model/08_*.st program
#      that reads it (names PROTOBASEST_MODEL_MODULES) and carries no pending guard (a '"PENDING: ...' comment on
#      line 2): since phase 3 (plan Task 20), 1_simple, 2_realistic, 3_edge and exercises.
#      Each must end with its EXPECT line; each result is a NOTE line.
#      Each of them must be on the runner's exclusion list, and every M8 program on that list must run here.
#      An M8 program that writes its own database (08_modules_and_extension_4_install.st, since phase 5, Task 8,
#      removed its guard) reads nothing this script builds: it is a plain test of tests/run_tests.sh, so it must
#      not be on the exclusion list, and it is not run here (decision P5-36).
#   2. It stages the section's two writers: proto_db writes the database up to erp_labels (stage 1) and a copy
#      that also installs erp_crm (stage 2). A protoBaseST space opened on stage 1 starts a transaction (the
#      binding), stage 2's files are copied over it (another program's install), and the next transaction's
#      first registry lookup must be the PBValidationError whose text is the chapter's ```text block, exactly;
#      after reloadRegistry: 'erp' a transaction must read currency 'USD', as the chapter says.
# Needs the rc6 venv (tests/interop/env_rc6.sh): exit 77 without it.
# Run it: PROTOST=<the protost binary> examples/model/run_with_modules_database.sh
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
# shellcheck source=../../tests/interop/env_rc6.sh
source "$REPO/tests/interop/env_rc6.sh"
export STPATH="$REPO/src${STPATH:+:$STPATH}"
CHAPTER="$REPO/docs/tutorial/model/08-modules-and-extension.md"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
fail() { echo "FAIL: $*"; exit 1; }
export PROTOBASE_REPO="$REPO/tests/interop/.venv-rc6/protobase"

# 1. The programs.
"$PY_RC6" "$HERE/build_modules.py" "$WORK/space" > "$WORK/build.log" 2>&1 \
    || { cat "$WORK/build.log"; fail "build_modules.py could not write the database"; }
excluded="$(sed -n 's/^TOOLING="\(.*\)"$/\1/p' "$REPO/tests/run_tests.sh")"
ran=0
for f in "$HERE"/08_*.st; do
    rel="examples/model/$(basename "$f")"
    if [[ "$(sed -n 2p "$f")" == '"PENDING:'* ]]; then
        [[ " $excluded " == *" $rel "* ]] && fail "$rel carries a pending guard but is on tests/run_tests.sh's exclusion list"
        continue
    fi
    # A reader is a program that reads the variable in code (a getenv: of it), never one that only names it in a
    # comment (ledger line 151).
    if ! grep -q "^[^\"]*getenv: 'PROTOBASEST_MODEL_MODULES'" "$f"; then
        [[ " $excluded " == *" $rel "* ]] \
            && fail "$rel reads no database of this script but is on tests/run_tests.sh's exclusion list (nothing would run it)"
        echo "NOTE: $rel writes its own database: tests/run_tests.sh runs it as a plain test"
        continue
    fi
    [[ " $excluded " == *" $rel "* ]] \
        || fail "$rel runs here but is not on tests/run_tests.sh's exclusion list (a plain run would show it as SKIP)"
    expected="$(head -n 1 "$f" | sed 's/^"EXPECT: \(.*\)"$/\1/')"
    out="$(cd "$HERE" && PROTOBASEST_MODEL_MODULES="$WORK/space" timeout 600 "$PROTOST" --print-last "$(basename "$f")" \
        </dev/null 2>"$WORK/err")"
    rc=$?
    last="$(printf '%s\n' "$out" | grep -v '^[[:space:]]*$' | tail -n 1)"
    [[ $rc -eq 0 && "$last" == "$expected" ]] \
        || { printf '%s\n' "$out"; cat "$WORK/err"; fail "$rel: expected [$expected], got exit=$rc last=[$last]"; }
    echo "NOTE: PASS: $rel ($last)"
    ran=$((ran + 1))
done
[[ $ran -gt 0 ]] || fail "no M8 program runs: every one carries a pending guard"

# 2. The section "When another program installs a module".
"$PY_RC6" - "$HERE" "$WORK" > "$WORK/stage.log" 2>&1 <<'PY' || { cat "$WORK/stage.log"; fail "the two stages could not be written"; }
import os, shutil, sys
here, work = sys.argv[1], sys.argv[2]
pb = os.environ["PROTOBASE_REPO"]
sys.path[:0] = [pb, os.path.join(pb, "examples", "tutorial"), here]
import build_modules as bm
from proto_db import FileStorage, ObjectSpace
stage1, stage2 = os.path.join(work, "stage1"), os.path.join(work, "stage2")
space = ObjectSpace(FileStorage(stage1), modules_mapping=bm.MAPPING)
try:
    db = space.new_database(bm.DATABASE)
    db.run(lambda tr: tr.install_module("erp_model"))
    db.run(bm._populate)
    db.run(lambda tr: tr.install_module("erp_labels"))
finally:
    space.close()
shutil.copytree(stage1, stage2)
space = ObjectSpace(FileStorage(stage2), modules_mapping=bm.MAPPING)
try:
    space.open_database(bm.DATABASE).run(lambda tr: tr.install_module("erp_crm"))
finally:
    space.close()
PY
cat > "$WORK/second_writer.st" <<'ST'
Import from: 'protobase'.
Import from: 'protobase/modules/erp_crm'.
| path stage2 space db tr currency |
path := (Smalltalk arguments at: 1) asFileReference.
stage2 := (Smalltalk arguments at: 2) asFileReference.
currency := [:aTr | (aTr view: ((aTr getRootObject: '__catalog') at: 'erp.Opportunity')) currency].
space := PBObjectSpace storage: (PBFileStorage path: path pathString).
db := space openDatabase: 'erp'.
tr := db newTransaction.
('before ' , (currency value: tr)) displayNl.
"Another program installs erp_crm: its new segments, then space.root, copied over the open space."
stage2 files do: [:f |
  (f basename endsWith: '.seg') ifTrue: [
    (path / f basename) exists ifFalse: [(path / f basename) binaryContents: f binaryContents]]].
(path / 'space.root') binaryContents: (stage2 / 'space.root') binaryContents.
tr := db newTransaction.
[currency value: tr. 'mismatch none' displayNl]
  on: PBValidationError do: [:e | ('mismatch ' , e messageText) displayNl].
space reloadRegistry: 'erp'.
('after ' , (currency value: db newTransaction)) displayNl.
space close.
ST
cp -r "$WORK/stage1" "$WORK/open"
"$PROTOST" "$WORK/second_writer.st" "$WORK/open" "$WORK/stage2" > "$WORK/st.txt" 2> "$WORK/st.err" \
    || { cat "$WORK/st.err" "$WORK/st.txt"; fail "the second-writer program failed"; }
text="$(python3 -I - "$CHAPTER" <<'PY'
import re, sys
body = open(sys.argv[1], encoding="utf-8").read()
section = body.split("### When another program installs a module", 1)
m = re.search(r"```text\n(.*?)\n```", section[1], re.S) if len(section) == 2 else None
print(m.group(1) if m else "")
PY
)"
[[ -n "$text" ]] || fail "the chapter has no text block in its section 'When another program installs a module'"
[[ "$(sed -n 1p "$WORK/st.txt")" == "before ARS" ]] || fail "before the install, currency is not ARS: $(cat "$WORK/st.txt")"
[[ "$(sed -n 2p "$WORK/st.txt")" == "mismatch $text" ]] \
    || fail "the mismatch is not the chapter's text: [$(sed -n 2p "$WORK/st.txt")]"
[[ "$(sed -n 3p "$WORK/st.txt")" == "after USD" ]] || fail "after reloadRegistry:, currency is not USD: $(cat "$WORK/st.txt")"
echo "NOTE: the chapter's second-writer section: the mismatch text and 'USD' after reloadRegistry: are what protoBaseST answers"
echo "the $ran M8 programs that read build_modules.py's database and are not pending pass against it"
