#!/usr/bin/env bash
# R59 (proto_db v2.0.0rc6 spec: "a protoBaseST version without this model must not be able to write to a marked
# space"; phase 4, Task 17; Review Focus 5; pre-flight F33). protoBaseST v0.5.0, extracted with
# `git archive v0.5.0 src` into a new work directory, refuses to commit to a space this protoBaseST wrote: the
# current tree (STPATH=<repo>/src) writes a space (a database and a commit: its root is version 7); then the v0.5.0
# tree (STPATH=<work>/v050/src) opens it, reads the committed value, and every write is refused with
# PBNotSupportedError whose text is exactly the v0.5.0 tree's own PBFormat writeRefusalFor: 7 (printed by that tree,
# never copied here): a transaction's commit and newDatabase:. Every file of the space is byte-identical afterwards
# (SHA-256), and the root is still version 7. The work directory is made with mktemp -d under $WORK/scratch
# when WORK is set (the phase workspace), else under tests/interop/out (the one scratch convention of
# tests/interop, final review M6), and left in place (nothing is deleted). Every step is a process run to completion; nothing depends on timing.
# Exit 77 without the tag v0.5.0 or git.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
PROTOST="${PROTOST:-protost}"
fail() { echo "FAIL: $*"; exit 1; }
command -v git > /dev/null 2>&1 || { echo "SKIP: git not found"; exit 77; }
git -C "$REPO" rev-parse -q --verify refs/tags/v0.5.0 > /dev/null 2>&1 || { echo "SKIP: no tag v0.5.0"; exit 77; }
ROOT="${WORK:+$WORK/scratch}"
ROOT="${ROOT:-$HERE/out}"
mkdir -p "$ROOT" || fail "cannot create $ROOT"
WORKDIR="$(mktemp -d "$ROOT/v050-refuses-v7.XXXXXX")" || fail "mktemp -d under $ROOT"
mkdir -p "$WORKDIR/v050" "$WORKDIR/run" || fail "cannot make $WORKDIR"
git -C "$REPO" archive v0.5.0 src | tar -x -C "$WORKDIR/v050" || fail "cannot extract v0.5.0 src"
SPACE="$WORKDIR/space"

cat > "$WORKDIR/run/write.st" <<'ST'
Import from: 'protobase'.
| space db |
space := PBObjectSpace storage: (PBFileStorage path: Smalltalk arguments first).
[db := space newDatabase: 'db'.
 db run: [:t | t setRootObject: 'n' value: 1].
 ('written version ' , space storage readRoot version printString) displayNl] ensure: [space close].
ST
cat > "$WORKDIR/run/v050.st" <<'ST'
Import from: 'protobase'.
| space db tr text outcome |
text := PBFormat writeRefusalFor: 7.
('refusal ' , text) displayNl.
space := PBObjectSpace storage: (PBFileStorage path: Smalltalk arguments first).
[db := space openDatabase: 'db'.
 ('read ' , (db newTransaction getRootObject: 'n') printString) displayNl.
 tr := db newTransaction.
 tr setRootObject: 'n' value: 2.
 outcome := [tr commit. 'commit no error'] on: Error do: [:e |
   e return: (((e isKindOf: PBNotSupportedError) and: [e messageText = text])
     ifTrue: ['commit refused with the text'] ifFalse: ['commit ' , e class name , ': ' , e messageText])].
 outcome displayNl.
 outcome := [space newDatabase: 'other'. 'newDatabase no error'] on: Error do: [:e |
   e return: (((e isKindOf: PBNotSupportedError) and: [e messageText = text])
     ifTrue: ['newDatabase refused with the text'] ifFalse: ['newDatabase ' , e class name , ': ' , e messageText])].
 outcome displayNl.
 ('version ' , space storage readRoot version printString) displayNl] ensure: [space close].
ST

out="$(cd "$WORKDIR/run" && STPATH="$REPO/src" "$PROTOST" write.st "$SPACE" 2>&1)" || fail "the current tree's write: $out"
[[ "$out" == "written version 7" ]] || fail "the current tree wrote: $out"
before="$(cd "$SPACE" && sha256sum -- * | sort)"
out="$(cd "$WORKDIR/run" && STPATH="$WORKDIR/v050/src" "$PROTOST" v050.st "$SPACE" 2>&1)" || fail "the v0.5.0 tree: $out"
text="$(printf '%s\n' "$out" | sed -n 's/^refusal //p')"
[[ "$text" == *"protoBaseST 0.5.0 reads it but writes only format-4 spaces"* ]] \
    || fail "the v0.5.0 tree's writeRefusalFor: 7 is not its phase-1 refusal: $text"
expected="$(printf '%s\n' "refusal $text" "read 1" "commit refused with the text" "newDatabase refused with the text" "version 7")"
[[ "$out" == "$expected" ]] || fail "protoBaseST v0.5.0 over a version-7 space:"$'\n'"$out"$'\n'"expected:"$'\n'"$expected"
after="$(cd "$SPACE" && sha256sum -- * | sort)"
[[ "$after" == "$before" ]] || fail "protoBaseST v0.5.0 changed the space:"$'\n'"$before"$'\n'"->"$'\n'"$after"
echo "v0.5.0 refuses to write a version-7 space ok"
