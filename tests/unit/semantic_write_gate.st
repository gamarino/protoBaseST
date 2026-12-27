"EXPECT: ok 45"
"The P4-19 gate (phase 4, Task 17, Step 1; Not-confirmed item 2; pre-flight F28). proto_db v2.0.0rc6 checks a write
 semantically only when its semantic layer makes it (semantic/constraints.py:46-47: 'Raw writes (set_mutable and
 its peers) keep today's rules: the semantic layer checks what it writes'); the checks run at commit when the
 transaction holds semantic writes or statement changes (transactions.py:4303-4304, _check_semantic_commit at :3580,
 constraints.py:211 check_commit) and at each semantic operation (transactions.py semantic_operation). protoBaseST
 reaches two of those writes, and refuses each with PBNotSupportedError and the gate text, PBNotSupportedError
 semanticGateText: (P4-92): a semantic session over a transaction (rc6's semantic(tr), whose create, update, relate
 and intents are the semantic operations) and the invocation of an intent (rc6 constraints.py:621 requires_error
 and the operation's checks). The others have no protoBaseST API (the task report lists them; P4-92).

 Over a space proto_db v2.0.0rc6 wrote (../interop/_rc6_gate_space.sh write: database erp, erp_model installed, a
 user, a person and an opportunity created through rc6's semantic session; its root is version 8): both writes are
 refused with the gate text, and plain writes to the same database commit (a root, a new cell, and a root holding the
 stored opportunity record, kept by pointer); the root stays version 8; then rc6 reads every one back
 (../interop/_rc6_gate_space.sh read), the opportunity still reads through rc6's semantic session, and rc6's
 verifier accepts the space. A plain write of a record of format 5 or 8 commits since phase 5 (Task 5; it was
 refused until then, pre-flight F28): a record with parents (format 5) and a record holding UNKNOWN or NO_VALUE in
 an attribute (format 8), each read back by protoBaseST and by rc6 (its parents, its value). UNKNOWN and NO_VALUE
 anywhere else (a root, a cell, a list element, inside a record attribute's list or map) are refused with rc6's
 texts (../interop/_rc6_record_writers.sh texts; Rc6Refusal), and nothing of them is written: no segment byte
 changes and no segment is added. The opt-in of an attribute to UNKNOWN (the catalog's unknown_allowed) is the
 semantic layer's check (Task 9); rc6's plain DBObject accepts either value in any attribute, as protoBaseST does.
 The semantic session and the invocation stay refused by the gate until Task 6. Without the rc6 interop venv only
 the gate text is checked and the run ends with a SKIP line (counted as skipped)."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_rc6refusal'.
Import from: 'protobase/modules/erp_model'.

| c json gate made written cell tree space db tr snap deal outcome refusal readBack read rootBytes scratch segmentBytes before texts refused |
c := Check new.
json := (Import from: 'json') JSON.
"The class and text of what aBlock signals, or 'no error'."
refusal := [:aBlock | [aBlock value. 'no error'] on: Error do: [:e | e return: { e class name. e messageText }]].
gate := [:aCheck | PBNotSupportedError semanticGateText: aCheck].
c that: 'the gate text is the brief''s, verbatim'
  is: (gate value: 'a check') equals: 'This write is checked by the semantic layer in proto_db (a check); protoBaseST writes the semantic layer from phase 5 (0.7.0)'.

"Without the rc6 venv the rest is skipped, honestly: the runner counts a last line 'SKIP: ...' as a skip."
(OSProcess run: 'bash' arguments: #('../interop/env_rc6.sh')) exitCode = 77 ifTrue: [
  "A failing check before the skip fails the file: only what was not run is a skip."
  c report = 'ok 1' ifFalse: [c report displayNl. Smalltalk exit: 1].
  c report displayNl.
  'SKIP: the rc6 interop venv is missing (run tests/interop/setup_venv_rc6.sh); 44 checks not run' displayNl.
  Smalltalk exit: 0].
"The work directory: a new mktemp -d under $WORK/scratch when WORK is set (the phase workspace), else under
 tests/interop/out (ignored by git); it is kept."
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/semantic-write-gate.XXXXXX' }) output trimSeparators.
texts := json parse: (OSProcess run: 'bash' arguments: #('../interop/_rc6_record_writers.sh' 'texts')) output trimSeparators.
made := OSProcess run: 'bash' arguments: { '../interop/_rc6_gate_space.sh'. 'write'. tree , '/space' }.
c that: 'rc6 wrote the gate space' is: made exitCode equals: 0.
made exitCode = 0 ifFalse: [made errorOutput displayNl. c report displayNl. Smalltalk exit: 1].
written := json parse: made output trimSeparators.
cell := written at: 'opportunity'.
rootBytes := [(PBRootRecord decode: (FileReference path: tree , '/space/space.root') binaryContents) version].
"The bytes of every segment of the space, by name (a refused commit must add none)."
segmentBytes := [((((FileReference path: tree , '/space') files select: [:f | f basename endsWith: '.seg'])
  collect: [:f | f basename -> f binaryContents]) asSortedCollection: [:a :b | a key <= b key]) asArray].
c that: 'the rc6 space is version 8 (its catalog uses semantic_evolution)' is: rootBytes value equals: 8.

space := PBObjectSpace storage: (PBFileStorage path: tree , '/space').
[db := space openDatabase: 'erp'.
 "=== the writes rc6 checks semantically: refused with the gate text ==="
 tr := db newTransaction.
 c that: 'a semantic session over a transaction (rc6 semantic(tr): its operations and check_commit) is refused by the gate'
   is: (refusal value: [PBSemanticSession on: tr])
   equals: { #PBNotSupportedError. gate value: PBSemanticSession gatedSessionCheck }.
 tr abort.
 snap := db snapshotAt: db history first.
 deal := snap model entityAt: cell.
 c that: 'the opportunity reads through a session over a snapshot' is: { deal stage. deal title } equals: #('lead' 'ERP licences').
 c that: 'invoking an intent (rc6 requires_error and the operation''s checks) is refused by the gate'
   is: (refusal value: [deal move_to invoke: (PBCall selector: #value: arguments: #('won'))])
   equals: { #PBNotSupportedError. gate value: PBBoundIntent gatedInvokeCheck }.
 c that: 'the gated checks name rc6''s paths'
   isTrue: ((PBSemanticSession gatedSessionCheck includesSubstring: 'transactions.py:3580')
     and: [PBBoundIntent gatedInvokeCheck includesSubstring: 'constraints.py:621']).

 "=== a plain write of a record of format 5 or 8 (phase 5, Task 5; it was refused until then, pre-flight F28) ==="
 tr := db newTransaction.
 tr setRootObject: 'parented' value: (PBObject withAll: { 'n' -> 1 } parents: { 'erp.Person' }).
 c that: 'a record with parents (format 5) is written' is: (refusal value: [tr commit]) equals: 'no error'.
 tr := db newTransaction.
 tr setRootObject: 'unknown' value: (PBObject withAll: { 'n' -> PBUnknown default }).
 c that: 'a record holding UNKNOWN in an attribute (format 8) is written' is: (refusal value: [tr commit]) equals: 'no error'.
 tr := db newTransaction.
 tr setRootObject: 'novalue' value: (PBObject withAll: { 'n' -> PBNoValue default }).
 c that: 'a record holding NO_VALUE in an attribute (format 8) is written' is: (refusal value: [tr commit]) equals: 'no error'.
 "UNKNOWN and NO_VALUE anywhere but the direct value of a record attribute: refused with rc6's texts, nothing
  written (rc6's texts from ../interop/_rc6_record_writers.sh texts)."
 before := segmentBytes value.
 refused := Dictionary new.
 { 'UNKNOWN' -> PBUnknown default. 'NO_VALUE' -> PBNoValue default } do: [:kind |
   { kind key , ' as a root' -> [:t | t setRootObject: 'x' value: kind value].
     kind key , ' as a cell' -> [:t | t newMutable: 'c' value: kind value].
     kind key , ' as a list element' -> [:t | t newList appendLast: kind value].
     kind key , ' in a record attribute''s list' -> [:t | t setRootObject: 'y' value: (PBObject withAll: { 'n' -> { kind value } })].
     kind key , ' in a record attribute''s map' -> [:t | t setRootObject: 'y' value: (PBObject withAll: { 'n' -> (PBFrozenDict withAssociations: { 'k' -> kind value }) })].
     "rc6 test_neither_value_is_accepted_nested's four containers, canonical([v]), canonical((1, v)),
      canonical({'k': v}) and canonical({v: 1}): refused by the canonical form, before any write."
     kind key , ' in a list' -> [:t | PBCodec canonical: { kind value }].
     kind key , ' in a tuple' -> [:t | PBCodec canonical: (PBTuple withAll: { 1. kind value })].
     kind key , ' as a map value' -> [:t | PBCodec canonical: (PBFrozenDict withAssociations: { 'k' -> kind value })].
     kind key , ' as a map key' -> [:t | PBCodec canonical: (PBFrozenDict withAssociations: { kind value -> 1 })] } do: [:case |
     | expected difference |
     tr := db newTransaction.
     expected := texts at: case key.
     difference := Rc6Refusal differenceDuring: [case value value: tr. tr commit]
       from: (Dictionary new at: 'class' put: expected first; at: 'text' put: expected last; yourself).
     c that: case key , ': refused with rc6''s text' is: difference equals: nil.
     refused at: case key put: difference isNil.
     tr abort]].
 "The rc6 test functions these refusals port (tests/unit/semantic_checklist.tsv)."
 c that: 'rc6 test_unknown_inside_a_container_is_refused'
   is: { refused at: 'UNKNOWN in a record attribute''s list'. refused at: 'UNKNOWN in a record attribute''s map' } equals: #(true true).
 c that: 'rc6 test_neither_value_is_accepted_nested'
   is: (#('UNKNOWN' 'NO_VALUE') collect: [:k |
     #(' in a list' ' in a tuple' ' as a map value' ' as a map key' ' in a record attribute''s list'
       ' in a record attribute''s map') allSatisfy: [:w | refused at: k , w]])
   equals: #(true true).
 c that: 'rc6 test_a_root_a_cell_and_a_collection_refuse_them'
   is: (#('UNKNOWN' 'NO_VALUE') collect: [:k | (#(' as a root' ' as a cell' ' as a list element') allSatisfy: [:w | refused at: k , w])])
   equals: #(true true).
 c that: 'nothing of the refused writes was saved: every segment is byte-identical, none was added'
   is: segmentBytes value = before equals: true.
 tr := db newTransaction.
 c that: 'the records of formats 5 and 8 read back in protoBaseST'
   is: { ((tr getRootObject: 'parented') _persistedParents) asArray. ((tr getRootObject: 'unknown') at: 'n') == PBUnknown default.
     ((tr getRootObject: 'novalue') at: 'n') == PBNoValue default. tr rootNames includes: 'x' }
   equals: { #('erp.Person'). true. true. false }.
 tr abort.

 "=== plain writes to the same database commit ==="
 tr := db newTransaction.
 tr setRootObject: 'plain' value: 2.
 tr newMutable: 'plain_cell' value: 'written by protoBaseST'.
 tr setRootObject: 'copied' value: (tr getMutable: cell).
 c that: 'plain writes to a database rc6 checks semantically commit' is: (refusal value: [tr commit]) equals: 'no error'.
 c that: 'the root stays version 8 (never lowered)' is: rootBytes value equals: 8.
 tr := db newTransaction.
 c that: 'they read back in protoBaseST' is: { tr getRootObject: 'plain'. tr getMutable: 'plain_cell'.
   (tr getRootObject: 'copied') pointer = (tr getMutable: cell) pointer } equals: #(2 'written by protoBaseST' true).
 tr abort]
  ensure: [space close].

"=== rc6 reads everything back ==="
readBack := OSProcess run: 'bash' arguments: { '../interop/_rc6_gate_space.sh'. 'read'. tree , '/space'. cell }.
c that: 'rc6 reads the space back' is: readBack exitCode equals: 0.
readBack exitCode = 0 ifFalse: [readBack errorOutput displayNl. c report displayNl. Smalltalk exit: 1].
read := json parse: (readBack output lines detect: [:l | l beginsWith: '{']).
c that: 'rc6 reads the root version 8' is: (read at: 'root_version') equals: 8.
c that: 'rc6 reads the plain root and the plain cell' is: { read at: 'plain'. read at: 'plain_cell' } equals: #('2' '''written by protoBaseST''').
c that: 'rc6 reads the copied root as the stored record, by pointer' is: (read at: 'copied_is_the_stored_record') equals: true.
c that: 'the opportunity still reads through rc6''s semantic session' is: { read at: 'stage'. read at: 'title' } equals: #('lead' 'ERP licences').
c that: 'rc6''s verifier accepts the space' is: (read at: 'verify') equals: 0.
c that: 'the space keeps rc6''s semantic data unchanged' is: (read at: 'copied') isNil equals: false.
c that: 'rc6 reads the record with parents, the registry name its parent'
  is: (read at: 'parented') equals: (Dictionary new at: 'n' put: '1'; at: 'parents' put: #('''erp.Person'''); yourself).
c that: 'rc6 reads UNKNOWN and NO_VALUE as themselves'
  is: { (read at: 'unknown') at: 'n'. (read at: 'novalue') at: 'n' } equals: #('UNKNOWN' 'NO_VALUE').
c report displayNl.
