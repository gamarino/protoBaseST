"EXPECT: ok 15"
"The statements a commit stores, stamped under the space root (phase 5, Task 13; Review Focus 5; proto_db v2.0.0rc6
 transactions.py _merged_semantic_catalog :4136-4185): each pending statement of a transaction becomes a Statement
 record of __semanticStatements with transaction the version the commit makes, sequence its position in the
 transaction and attribution a copy of the transaction's (an empty map when it declares none), and when the
 in-force set changes the catalog is recomposed with the statements in commit order (PBSemanticCommit
 mergeCatalogUnderRoot:with:names:).

 Two statement-writing transactions, on two databases, decided in one round: in the group mode (the round's publisher
 answers #locked until both are queued, so both are built in one round, the second on the root the first built) and
 in the cluster mode (n0 of a three-node in-process cluster; both committed from two actors at once). The space is
 then read by rc6 (tests/interop/py_rc6_statement_stamps.py): each stored statement's (transaction, sequence,
 attribution) is the one the commit that wrote it gives, and rc6 recomposes every version's __semanticCatalog from
 its modules and statements to the same canonical bytes (tests/interop/py_recompose_catalog.py).

 Then the conflict cases of tests/fixtures/statement_write_cases.json (groups task13_concurrency and task13_notes)
 run in the standalone, group and cluster modes, every step compared with rc6's outcomes (decision P5-32: rc6's
 lock waits become refusals; none of these cases waits)."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_entitycases'.
Import from: '_group_mode'.
Import from: '_cluster_commit'.

"The round of the group case: #locked until n commits are queued together (group_commit_standalone.st's gate)."
PBPublisher subclass: #StampPublisher instanceVariableNames: 'gate'.
StampPublisher >> gate: n
  gate := n.
StampPublisher >> publishGroup: entries
  (gate notNil and: [(entries count: [:e | e transaction notNil]) < gate]) ifTrue: [
    ^ Array new: entries size withAll: #locked].
  gate := nil.
  ^ super publishGroup: entries.
PBObjectSpace subclass: #StampSpace instanceVariableNames: 'stampPublisher'.
StampSpace >> _newRunner
  stampPublisher := StampPublisher space: self.
  ^ PBRoundRunner space: self publisher: stampPublisher.
StampSpace >> publisher
  ^ stampPublisher.

Object subclass: #StampCommitter.
StampCommitter >> commit: aTransaction
  ^ [aTransaction commit. 'ok'] on: Error do: [:e | { e class name. e messageText }].

"The cases in the group and cluster modes (entity_writes_concurrency.st's, with the case's acceptance policy)."
GroupModeSpace subclass: #StampGroupSpace.
EntityCases subclass: #StampGroupCases.
StampGroupCases >> _setDirectory: aPath database: aDatabaseName module: aModuleName
  space := StampGroupSpace storage: (PBFileStorage path: aPath).
  self _applyPolicy.
  space newDatabase: 'filler'.
  db := space newDatabase: aDatabaseName.
  db run: [:t | t installModule: aModuleName].
  ^ self _setSteps.
EntityCases subclass: #StampClusterCases instanceVariableNames: 'kit'.
StampClusterCases >> _setDirectory: aPath database: aDatabaseName module: aModuleName
  aPath asFileReference ensureCreateDirectory.
  kit := CommitKit ids: #('n0' 'n1' 'n2') dir: aPath asFileReference
    options: (Dictionary new at: #leaseDuration put: 3000; at: #driftMargin put: 2000; at: #requestTimeout put: 300; yourself).
  kit openAll.
  space := kit space: 'n0'.
  self _applyPolicy.
  db := space newDatabase: aDatabaseName.
  db run: [:t | t installModule: aModuleName].
  ^ self _setSteps.
StampClusterCases >> close
  kit shutdown.

| c scratch tree cases json rc6Lines stampsOf recomposed write ann bea expected group kit space outcomes theirs mine
  modes crossed |
c := Check new.
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/statement-stamping.XXXXXX' }) output trimSeparators.
json := (Import from: 'json') JSON.
ann := { 'agent' -> 'ann' }.
bea := { 'agent' -> 'bea'. 'activity' -> 'review' }.
"rc6's reading of a space: its stamps per database, and whether it recomposes every catalog to the stored bytes."
stampsOf := [:aDir | | done |
  done := OSProcess run: 'bash' arguments: { '-c'.
    'source ../interop/env_rc6.sh && PYTHONPATH="$PYTHONPATH_RC6" PYTHONDONTWRITEBYTECODE=1 "$PY_RC6" ../interop/py_rc6_statement_stamps.py ' , aDir }.
  done exitCode = 0
    ifTrue: [(done output lines select: [:line | line beginsWith: '{']) collect: [:line | json parse: line]]
    ifFalse: [{ done errorOutput }]].
recomposed := [:aDir | | done |
  done := OSProcess run: 'bash' arguments: { '-c'.
    'source ../interop/env_rc6.sh && PYTHONPATH="$PYTHONPATH_RC6" PYTHONDONTWRITEBYTECODE=1 "$PY_RC6" ../interop/py_recompose_catalog.py ' , aDir }.
  { done exitCode. done output lines last }].
"Each database: acme_sales installed (v1), a proposal committed (v2, by ann), then the round's transaction: the
 acceptance of the proposal and an example, both pending in it (sequence 0 and 1)."
write := [:aSpace | | dbs proposals |
  dbs := #('d1' 'd2') collect: [:name | aSpace newDatabase: name].
  dbs do: [:db | db run: [:t | t installModule: 'acme_sales']].
  proposals := dbs collect: [:db | db run: [:t |
    t semanticSession propose: 'definition' about: 'acme.sales.Customer' value: (PBItemMap new at: 'en' put: 'A buyer'; yourself)]
    attributedTo: ann].
  { dbs. proposals. (1 to: 2) collect: [:i | | t s |
    t := (dbs at: i) newTransactionAttributedTo: (i = 1 ifTrue: [ann] ifFalse: [bea]).
    s := t semanticSession.
    s accept: (proposals at: i).
    s propose: 'example' about: 'acme.sales.Order' value: (PBItemMap new at: 'en' put: 'Order 7'; yourself).
    t] }].
"rc6's stamps of a database the write made: [transaction, sequence, attribution, status] of its three statements."
expected := [:aDatabase :anAttribution | {
  { 2. 0. Dictionary new at: 'agent' put: 'ann'; yourself. 'proposed' }.
  { 3. 0. anAttribution. 'accepted' }.
  { 3. 1. anAttribution. 'proposed' } }].

"=== the group mode: both transactions decided in one round ==="
group := tree , '/group'.
space := StampSpace storage: (PBFileStorage path: group).
[| made futures |
 made := write value: space.
 space publisher gate: 2.
 futures := (made at: 3) collect: [:t | StampCommitter new asActor commit: t].
 c that: 'group mode: both statement-writing transactions commit in one round'
   is: (futures collect: [:f | f waitWithin: 120000]) equals: #('ok' 'ok').
 c that: 'group mode: the round built both, each at version 3 of its database'
   is: ((made at: 3) collect: [:t | t committedVersion]) equals: #(3 3).
 c that: 'group mode: protoBaseST reads the stamps it wrote (transaction, sequence, status)'
   is: ((made at: 1) collect: [:db | ((db newTransaction semanticSession statementsAbout: nil kind: nil status: nil)
     collect: [:v | { v at: 'transaction'. v at: 'sequence'. v at: 'status' }]) asArray])
   equals: #(#(#(2 0 'proposed') #(3 0 'accepted') #(3 1 'proposed')) #(#(2 0 'proposed') #(3 0 'accepted') #(3 1 'proposed')))]
  ensure: [space close].
(OSProcess run: 'bash' arguments: #('../interop/env_rc6.sh')) exitCode = 77
  ifTrue: [4 timesRepeat: [c that: 'rc6 venv present (skipped: exit 77)' is: true equals: true]]
  ifFalse: [| read |
    read := stampsOf value: group.
    c that: 'group mode: rc6 reads both databases' is: (read collect: [:d | d at: 'database' ifAbsent: [d]]) asArray
      equals: #('d1' 'd2').
    c that: 'group mode: rc6 reads each statement stamped with the version, the position and the attribution of its commit'
      is: (read collect: [:d | (d at: 'statements') collect: [:st | { st at: 2. st at: 3. st at: 4. st at: 5 }]]) asArray
      equals: { expected value: 'd1' value: (Dictionary new at: 'agent' put: 'ann'; yourself).
        expected value: 'd2' value: (Dictionary new at: 'activity' put: 'review'; at: 'agent' put: 'bea'; yourself) }.
    c that: 'group mode: the acceptance supersedes the proposal, and the version 3 commit carries its attribution'
      is: (read collect: [:d | { (((d at: 'statements') at: 2) at: 6) = (((d at: 'statements') at: 1) at: 1).
        ((d at: 'history') at: 4) at: 2 }]) asArray
      equals: { { true. Dictionary new at: 'agent' put: 'ann'; yourself }.
        { true. Dictionary new at: 'activity' put: 'review'; at: 'agent' put: 'bea'; yourself } }.
    c that: 'group mode: rc6 recomposes every version''s catalog from its modules and statements to the stored bytes'
      is: (recomposed value: group) first equals: 0].

"=== the cluster mode: n0 of a three-node in-process cluster ==="
(tree , '/cluster') asFileReference ensureCreateDirectory.
kit := CommitKit ids: #('n0' 'n1' 'n2') dir: (tree , '/cluster') asFileReference
  options: (Dictionary new at: #leaseDuration put: 3000; at: #driftMargin put: 2000; at: #requestTimeout put: 300; yourself).
kit openAll.
[| made futures |
 space := kit space: 'n0'.
 made := write value: space.
 futures := (made at: 3) collect: [:t | StampCommitter new asActor commit: t].
 c that: 'cluster mode: both statement-writing transactions commit'
   is: (futures collect: [:f | f waitWithin: 120000]) equals: #('ok' 'ok').
 c that: 'cluster mode: each at version 3 of its database'
   is: ((made at: 3) collect: [:t | t committedVersion]) equals: #(3 3).
 c that: 'cluster mode: protoBaseST reads the stamps it wrote'
   is: ((made at: 1) collect: [:db | ((db newTransaction semanticSession statementsAbout: nil kind: nil status: nil)
     collect: [:v | { v at: 'transaction'. v at: 'sequence'. v at: 'status' }]) asArray])
   equals: #(#(#(2 0 'proposed') #(3 0 'accepted') #(3 1 'proposed')) #(#(2 0 'proposed') #(3 0 'accepted') #(3 1 'proposed'))).
 "The persister writes space.root behind the commits: sync: so rc6 reads the last root (_st_cluster_space.st)."
 space sync: 60000]
  ensure: [kit shutdown].
(OSProcess run: 'bash' arguments: #('../interop/env_rc6.sh')) exitCode = 77
  ifTrue: [3 timesRepeat: [c that: 'rc6 venv present (skipped: exit 77)' is: true equals: true]]
  ifFalse: [| read |
    read := stampsOf value: tree , '/cluster'.
    c that: 'cluster mode: rc6 reads both databases' is: (read collect: [:d | d at: 'database' ifAbsent: [d]]) asArray
      equals: #('d1' 'd2').
    c that: 'cluster mode: rc6 reads each statement stamped with the version, the position and the attribution of its commit'
      is: (read collect: [:d | (d at: 'statements') collect: [:st | { st at: 2. st at: 3. st at: 4. st at: 5 }]]) asArray
      equals: { expected value: 'd1' value: (Dictionary new at: 'agent' put: 'ann'; yourself).
        expected value: 'd2' value: (Dictionary new at: 'activity' put: 'review'; at: 'agent' put: 'bea'; yourself) }.
    c that: 'cluster mode: rc6 recomposes every version''s catalog from its modules and statements to the stored bytes'
      is: (recomposed value: tree , '/cluster') first equals: 0].

"=== the conflict and note cases in the three modes, compared with rc6's ==="
cases := '../fixtures/statement_write_cases.json'.
modes := { 'standalone' -> EntityCases. 'group' -> StampGroupCases. 'cluster' -> StampClusterCases }.
"A group's cases in the three modes: the differences from rc6's outcomes, each prefixed with its mode."
crossed := [:aGroup | | all |
  theirs := EntityCases rc6: cases group: aGroup.
  all := OrderedCollection new.
  modes do: [:m |
    mine := m value run: cases group: aGroup in: tree , '/' , m key , '-' , aGroup.
    (EntityCases differences: mine from: theirs) do: [:d | all add: m key , ': ' , d]].
  all asArray].
c that: 'rc6 test_semantic_statements_concurrency.py (the seven tests of group task13_concurrency), in the standalone, group and cluster modes: every step answers or refuses as rc6''s does'
  is: (crossed value: 'task13_concurrency') equals: #().
c that: 'rc6 test_semantic_notes.py (the cases of group task13_notes), in the standalone, group and cluster modes: every step answers or refuses as rc6''s does'
  is: (crossed value: 'task13_notes') equals: #().
c report displayNl.
