"EXPECT: ok 7"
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
                           of positive_price (rules), and one data type is accepted twice (data types).
 The same cases pass unplanted in semantic_history_group_1.st and _2.st (the control). The rejections' first lines are
 printed. Notes, whose writes are blind, are serializable even when the plant lets two of them commit; only rc6's
 judgment catches that one (a blind write reads nothing, so the serial order explains the history)."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_task18modes'.

| c scratch cases planted |
c := Check new.
cases := SemanticSerialModel cases.
c that: 'the semantic history cases hold the pinned count and SHA-256'
  is: { ((EntityCases json parse: cases asFileReference contents) at: 'cases') size.
    cases asFileReference binaryContents sha256 hex asLowercase }
  equals: #(20 '572012b6f9ac3de5d139c0dbc67b81abf11824c8227ae81bf7881e685feb205e').
(OSProcess run: 'bash' arguments: #('../interop/env_rc6.sh')) exitCode = 77 ifTrue: [
  'SKIP: the rc6 interop venv is missing (run tests/interop/setup_venv_rc6.sh); 6 checks not run' displayNl.
  Smalltalk exit: 0].
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
planted := [:plant :names | | tree result |
  tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/semantic-history-plants.XXXXXX' }) output trimSeparators.
  result := SemanticSerialModel check: PlantedHistoryGroupCases
    cases: ((EntityCases casesOf: cases group: SemanticSerialModel group) select: [:case | names includes: (case at: 'name')]) asArray
    in: tree prepare: [:runner | runner plant: plant].
  ('plant ' , plant printString , ':') displayNl.
  (SemanticSerialModel summaryOf: result) do: [:line | ('  ' , line) displayNl].
  #(#rc6 #serial) do: [:k | (result at: k) do: [:x | ('  ' , k printString , ': ' , x lines first) displayNl]].
  result].
{ { #(#unrecorded #cell). #('entities_seed_1801' 'd84_bounds_enumerations_seed_1801').
    #('entities_seed_1801 step 10 (a read)' 'd84_bounds_enumerations_seed_1801 step 12 (a commit)') }.
  { #(#unrecorded #root). #('rules_promotion_seed_1803' 'data_types_seed_1801').
    #('rules_promotion_seed_1803 step 18 (b update)' 'data_types_seed_1801 step 6 (a accept)') } } do: [:row | | result |
  result := planted value: row first value: (row at: 2).
  c that: 'plant ' , row first printString , ': rc6 answers another step in every case it reaches'
    is: ((row at: 2) reject: [:name | (result at: #rc6) anySatisfy: [:x | x beginsWith: name , ' step ']]) asArray
    equals: #().
  c that: 'plant ' , row first printString , ': the serial model finds the committed transaction its serial history refuses or reads otherwise'
    is: ((row at: 3) reject: [:at | (result at: #serial) anySatisfy: [:x | x beginsWith: at]]) asArray equals: #().
  c that: 'plant ' , row first printString , ': rc6 still answers the serial histories as protoBaseST does'
    is: (result at: #serialRc6) equals: #()].
c report displayNl.
