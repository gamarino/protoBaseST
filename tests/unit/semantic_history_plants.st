"EXPECT: ok 12"
"The semantic history experiment fails when the engine is wrong (phase 5, Task 18; decision P5-45; the phase-4 plants
 of serializability_plants.st, P4-89). The cases of tests/fixtures/semantic_history_cases.json are pinned here by count
 and SHA-256 (generator semantic_history_cases.py, record_semantic_history_cases.sh). A defect is planted in the run's
 own space (PBObjectSpace >> _plant:, an Atom of that space, never process-wide) of the group mode
 (_task18modes.st's PlantedHistoryGroupCases), and the cases that reach it must be judged wrong both ways: rc6 answers
 another step, and the serial model finds a committed transaction, or the observation, that its serial history does
 not give (a plant that does not fail proves nothing):
   { #unrecorded. #cell }  the read log never records a cell: two updates of one customer (entities), and two unlinks
                           that together break the 2..5 bound of acme.uml.Team (the D84 bound), both commit;
   { #unrecorded. #root }  the read log never records a root: a violating price commits over a concurrent promotion
                           of positive_price (rules), and one data type is accepted twice (data types);
   { #deltaBlind. #cell }  the delta validation under the space root drops a conflict on a cell, run in the group
                           mode with the stale pre-pass (StaleHistoryGroupCases): the pre-pass validates nothing an
                           overtaking commit wrote, so the conflict reaches the round's own delta check, which the
                           plant blinds; the same two updates and the same two unlinks commit. Deterministic: the
                           history's own steps order the commits, one thread, no timing.
 The same cases pass unplanted in semantic_history_group_1.st, _2.st and _3.st and in the stale group mode of
 semantic_history_stale_1.st, _2.st and _3.st (the controls: the parts hold the planted cases at positions p with
 p \\ 3, and data types and the D84 bounds fall in part 3). The rejections' first lines are
 printed. Notes, whose writes are blind, are serializable even when the plant lets two of them commit; only rc6's
 judgment catches that one (a blind write reads nothing, so the serial order explains the history)."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_task18modes'.

| c scratch cases planted audit at writeAt theirs mine tree |
c := Check new.
cases := SemanticSerialModel cases.
c that: 'the semantic history cases hold the pinned count and SHA-256'
  is: { ((EntityCases json parse: cases asFileReference contents) at: 'cases') size.
    cases asFileReference binaryContents sha256 hex asLowercase }
  equals: #(34 '286c6c136d1cc3e37395c6e8079cee34f587d4c426d38ff1fd5fc777e4e46b14').
(OSProcess run: 'bash' arguments: #('../interop/env_rc6.sh')) exitCode = 77 ifTrue: [
  'SKIP: the rc6 interop venv is missing (run tests/interop/setup_venv_rc6.sh); 11 checks not run' displayNl.
  Smalltalk exit: 0].
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
planted := [:runnerClass :plant :names | | tree result |
  tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/semantic-history-plants.XXXXXX' }) output trimSeparators.
  result := SemanticSerialModel check: runnerClass
    cases: ((EntityCases casesOf: cases group: SemanticSerialModel group) select: [:case | names includes: (case at: 'name')]) asArray
    in: tree prepare: [:runner | runner plant: plant].
  ('plant ' , plant printString , ':') displayNl.
  (SemanticSerialModel summaryOf: result) do: [:line | ('  ' , line) displayNl].
  #(#rc6 #serial) do: [:k | (result at: k) do: [:x | ('  ' , k printString , ': ' , x lines first) displayNl]].
  result].
{ { #(#deltaBlind #cell). #('entities_seed_1801' 'd84_bounds_enumerations_seed_1801').
    #('entities_seed_1801 step 10 (a read)' 'd84_bounds_enumerations_seed_1801 step 12 (a commit)'). StaleHistoryGroupCases }.
  { #(#unrecorded #cell). #('entities_seed_1801' 'd84_bounds_enumerations_seed_1801').
    #('entities_seed_1801 step 10 (a read)' 'd84_bounds_enumerations_seed_1801 step 12 (a commit)'). PlantedHistoryGroupCases }.
  { #(#unrecorded #root). #('rules_promotion_seed_1803' 'data_types_seed_1801').
    #('rules_promotion_seed_1803 step 18 (b update)' 'data_types_seed_1801 step 6 (a accept)'). PlantedHistoryGroupCases } } do: [:row | | result |
  result := planted value: (row at: 4) value: row first value: (row at: 2).
  c that: 'plant ' , row first printString , ': rc6 answers another step in every case it reaches'
    is: ((row at: 2) reject: [:name | (result at: #rc6) anySatisfy: [:x | x beginsWith: name , ' step ']]) asArray
    equals: #().
  c that: 'plant ' , row first printString , ': the serial model finds the committed transaction its serial history refuses or reads otherwise'
    is: ((row at: 3) reject: [:at | (result at: #serial) anySatisfy: [:x | x beginsWith: at]]) asArray equals: #().
  c that: 'plant ' , row first printString , ': rc6 still answers the serial histories as protoBaseST does'
    is: (result at: #serialRc6) equals: #()].
"=== the audit's read protection (fix round 3): in audit_write_seed_1804 the price write of gadget commits before the
 audit of positive_price that read gadget, so rc6 refuses the audit on the cell <gadget>, and protoBaseST must too
 (the order audit-then-write, seed 1801, is a legal serialization and both commit) ==="
audit := (EntityCases casesOf: cases group: SemanticSerialModel group) detect: [:x | (x at: 'name') = 'audit_write_seed_1804'].
at := (1 to: (audit at: 'steps') size) detect: [:i | ((((audit at: 'steps') at: i) at: 'op') = 'commit')
  and: [(((audit at: 'steps') at: i) at: 'tx' ifAbsent: [nil]) = 'a']].
writeAt := (1 to: (audit at: 'steps') size) detect: [:i | ((((audit at: 'steps') at: i) at: 'op') = 'commit')
  and: [(((audit at: 'steps') at: i) at: 'tx' ifAbsent: [nil]) = 'b']].
theirs := (EntityCases rc6: cases group: SemanticSerialModel group only: #('audit_write_seed_1804')) first last at: at.
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/semantic-history-audit.XXXXXX' }) output trimSeparators.
mine := (SemanticSerialModel run: MigrationGroupCases cases: { audit } in: tree prepare: nil) first last at: at.
('audit_write_seed_1804, the audit''s commit: rc6 ' , theirs) displayNl.
c that: 'audit_write_seed_1804: the price write commits first, and rc6 refuses the audit with a conflict on the cell <gadget>'
  is: { writeAt < at. theirs includesSubstring: 'ProtoConflictError'. theirs includesSubstring: '"kind": "cell"'.
    theirs includesSubstring: '"key": "<gadget>"' } equals: #(true true true true).
c that: 'audit_write_seed_1804: protoBaseST refuses the audit as rc6 does [group]' is: mine equals: theirs.
c report displayNl.
