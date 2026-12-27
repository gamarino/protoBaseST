"EXPECT: 12 refusals ok (16 checks)"
"Lesson 12: what protoBaseST refuses, and what each refusal protects.
 Tutorial chapter: docs/tutorial/12-refusals.md

 What it teaches: if a value, a type, a version or an operation cannot be stored or done
 exactly, protoBaseST signals an error naming it, at the call that receives it. It never
 stores something else in its place. Each refusal below protects a property of the file that
 Python and protoST share. The full list is docs/deviations.md.

 Run it: STPATH=<repository>/src protost 12_refusals.st"
Import from: 'protobase'.
Import from: '_lesson'.

| lesson d dir space db tr text v7 |
lesson := Lesson named: '12 refusals'.
d := PBDictionary new.

"Values with no kind in the format, or whose bytes would not be fixed."
text := lesson check: 'a Fraction: storing it as a float would be another number'
    signals: PBValidationError containing: 'a Fraction cannot be stored' during: [d setAt: 'k' value: 1/3].
lesson say: text.
lesson check: 'a protoST Dictionary: its order is unspecified, and a map''s order is in its bytes'
    signals: PBValidationError containing: 'its order is unspecified' during: [d setAt: 'k' value: Dictionary new].
lesson check: 'a Symbol longer than six bytes: the format has no symbol kind yet'
    signals: PBValidationError containing: 'a Symbol cannot be stored' during: [d setAt: 'k' value: #customer].
lesson check: 'a Set (protoST''s): use a PBSet'
    signals: PBValidationError containing: 'Set' during: [d setAt: 'k' value: (Set with: 1)].
lesson check: 'a block: code is not stored'
    signals: PBValidationError containing: 'cannot be stored' during: [d setAt: 'k' value: [:x | x]].
lesson check: 'a list as a key: keys must be orderable, use a PBTuple'
    signals: PBValidationError containing: 'not an orderable key' during: [d setAt: (PBFrozenList withAll: #(1)) value: 0].
lesson check: 'what is accepted instead: a PBFrozenDict keeps its order'
    is: ((d setAt: 'k' value: (PBFrozenDict withAssociations: { 'b' -> 1. 'a' -> 2 })) getAt: 'k') keys asArray
    equals: #('b' 'a').

"Names that belong to the format."
dir := FileSystem temp / ('pbst-tutorial-12-' , Smalltalk pid printString).
dir deleteAll.
space := PBObjectSpace storage: (PBFileStorage path: dir pathString).
db := space newDatabase: 'refusals'.
tr := db newTransaction.
lesson check: 'a root name starting with __'
    signals: PBValidationError containing: 'reserved for the format' during: [tr setRootObject: '__meta' value: 1].
lesson check: 'an attribute named oid'
    signals: PBValidationError containing: 'oid' during: [tr newObject: { 'oid' -> 1 }].
tr abort.

"Misuse: a finished transaction, a closed space, a database that does not exist."
lesson check: 'a transaction after its end'
    signals: PBUserError containing: 'aborted' during: [tr setRootObject: 'x' value: 1].
lesson check: 'a database that does not exist'
    signals: PBValidationError containing: 'nope' during: [space openDatabase: 'nope'].
space close.
lesson check: 'a closed space'
    signals: PBClosedError containing: '' during: [space openDatabase: 'refusals'].

"Directories this prototype cannot handle exactly are refused when opened."
(dir / 'cluster') ensureCreateDirectory.
lesson check: 'a cluster directory (no cluster mode here)'
    signals: PBNotSupportedError containing: 'cluster' during: [PBFileStorage path: dir pathString].

"A space proto_db 2.0.0rc6 wrote at format 7 (a copy of a conformance vector) is read and written,
 but a write that proto_db checks in its semantic layer is refused by the write gate until the task of phase 5
 of the rc6 parity programme that ports its check, and the refusal names that check and that task. Entity writes
 are ported (phase 5, Tasks 9 and 10); declaring a migration is not yet (Task 15)."
v7 := FileSystem temp / ('pbst-tutorial-12-v7-' , Smalltalk pid printString).
v7 deleteAll.
v7 ensureCreateDirectory.
'../../tests/conformance/rc6/vectors/registry' asFileReference files do: [:f | f copyTo: v7 / f basename].
space := PBObjectSpace storage: (PBFileStorage path: v7 pathString).
lesson check: 'a space of format 7 is read' isTrue: space listDatabases notEmpty.
lesson check: 'a write proto_db''s semantic layer checks (a migration declared through a transaction)'
    signals: PBNotSupportedError containing: 'This write is checked by the semantic layer in proto_db (semantic/session.py:324 declare_migration and semantic/migrations.py:1389 check_declarable); protoBaseST refuses it until phase 5, Task 15, ports that check' during: [
      (space openDatabase: space listDatabases first) newTransaction semanticSession
        proposeMigration: 'rename' about: 'erp.Person.name' to: 'full_name' conversion: nil reason: 'a clearer name'].
space close.
v7 deleteAll.

"Short symbols: in protoST a literal of six bytes or fewer IS a String, so it is accepted."
lesson check: '#paid is the String ''paid''' is: ((d setAt: 'k' value: #paid) getAt: 'k') equals: 'paid'.
dir deleteAll.
lesson finish.
