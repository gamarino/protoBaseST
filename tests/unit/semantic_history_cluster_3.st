"EXPECT: ok 4"
"The semantic history experiment over every enabled write, cluster mode, part 3 of 3 (phase 5, Task 18; decision
 P5-45): the seeded concurrent histories of tests/fixtures/semantic_history_cases.json at the positions p (counted from 1) with
 p modulo 3 = 0, each run over node n0 of a three-node in-process cluster (CommitKit heldClockOptions: no outcome depends on the machine's load). Three judgments (tests/unit/_task18modes.st): every step answers or refuses as
 proto_db v2.0.0rc6's does; the semantic serial model, the transactions that committed run one after the other in
 commit order over a new standalone space, gives the same outcome at every step it keeps (a lost update or a stale
 read that commits is a difference); and rc6 runs the same serial histories with the same outcomes. Prints, per case,
 the transactions committed in commit order and those refused. The plants that turn the first two red are
 semantic_history_plants.st's."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_task18modes'.

| c scratch tree result |
c := Check new.
(OSProcess run: 'bash' arguments: #('../interop/env_rc6.sh')) exitCode = 77 ifTrue: [
  'SKIP: the rc6 interop venv is missing (run tests/interop/setup_venv_rc6.sh); 4 checks not run' displayNl.
  Smalltalk exit: 0].
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/semantic-history-cluster-3.XXXXXX' }) output trimSeparators.
result := SemanticSerialModel check: MigrationClusterCases in: tree part: 3 of: 3.
(SemanticSerialModel summaryOf: result) do: [:line | line displayNl].
c that: 'every step of the cluster-mode histories (part 3) answers or refuses as rc6''s does [cluster]'
  is: ((result at: #cases) isEmpty ifTrue: [#('no case ran')] ifFalse: [result at: #rc6]) equals: #().
c that: 'each cluster-mode history (part 3) gives the outcomes of its serial history, the committed transactions in commit order [cluster]'
  is: (result at: #serial) equals: #().
c that: 'rc6 answers the serial histories (part 3) as protoBaseST does [cluster]'
  is: (result at: #serialRc6) equals: #().
c that: 'part 3 runs the 11 cases the fixture places in it, and at least one commits two or more transactions [cluster]'
  is: { (result at: #cases) size. ((result at: #committed) values anySatisfy: [:x | x size >= 2]) } equals: #(11 true).
c report displayNl.
