"EXPECT: ok 5"
"The semantic history experiment over every enabled write, group mode with the stale pre-pass, part 3 of 3 (phase 5, Task 18; decision
 P5-45): the seeded concurrent histories of tests/fixtures/semantic_history_cases.json at the positions p (counted from 1) with
 p modulo 3 = 0, each run over a space in the group mode with the stale pre-pass (_task18modes.st's StaleHistoryGroupCases: every
 pre-pass reads its transaction's snapshot as R0, so a commit another transaction overtook meets that commit in its
 round's delta validation under the space root, the group mode's own conflict check, never in the pre-pass). Three judgments (tests/unit/_task18modes.st): every step answers or refuses as
 proto_db v2.0.0rc6's does; the semantic serial model, the transactions that committed run one after the other in
 commit order over a new standalone space, gives the same outcome at every step it keeps (a lost update or a stale
 read that commits is a difference); and rc6 runs the same serial histories with the same outcomes. Prints, per case,
 the transactions committed in commit order and those refused. The plants that turn the first two red are
 semantic_history_plants.st's."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_task18modes'.

| c scratch tree result runners |
c := Check new.
(OSProcess run: 'bash' arguments: #('../interop/env_rc6.sh')) exitCode = 77 ifTrue: [
  'SKIP: the rc6 interop venv is missing (run tests/interop/setup_venv_rc6.sh); 5 checks not run' displayNl.
  Smalltalk exit: 0].
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/semantic-history-stale-3.XXXXXX' }) output trimSeparators.
runners := OrderedCollection new.
result := SemanticSerialModel check: StaleHistoryGroupCases cases: (SemanticSerialModel casesPart: 3 of: 3) in: tree
  prepare: [:runner | runners add: runner].
(SemanticSerialModel summaryOf: result) do: [:line | line displayNl].
c that: 'every step of the group-mode histories (part 3) answers or refuses as rc6''s does [stale group]'
  is: ((result at: #cases) isEmpty ifTrue: [#('no case ran')] ifFalse: [result at: #rc6]) equals: #().
c that: 'each group-mode history (part 3) gives the outcomes of its serial history, the committed transactions in commit order [stale group]'
  is: (result at: #serial) equals: #().
c that: 'rc6 answers the serial histories (part 3) as protoBaseST does [stale group]'
  is: (result at: #serialRc6) equals: #().
c that: 'part 3 runs the 11 cases the fixture places in it, and at least one commits two or more transactions [stale group]'
  is: { (result at: #cases) size. ((result at: #committed) values anySatisfy: [:x | x size >= 2]) } equals: #(11 true).
c that: 'in every case of part 3, at least one overtaken commit was validated by its round''s delta check under the space root [stale group]'
  is: ((runners collect: [:r | r overtakenDeltas]) asArray select: [:n | n = 0]) equals: #().
c report displayNl.
