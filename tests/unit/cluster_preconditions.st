"EXPECT: ok 54"
"The precondition model in a cluster (phase 4, Task 19; proto_db v2.0.0rc6 spec R38, R51, R63, R65; ported from
 tests/concurrency/test_cluster_preconditions.py and test_format_v7.py's wire test).

 A commit's validation and reapplication run on the node that builds it, under its write permission, with the
 rules of a standalone commit: the pre-pass, in the caller, validates against the newest committed root the node
 knows (R0, outside the permission) and, when the permission's base R1 is another root, the build validates by
 the diff R0 -> R1 (R65) and reapplies on R1, under the permission. rc6 runs these over its tiered cluster;
 protoBaseST runs no tiered storage (A12), so they run over three in-process coordinators sharing one space
 directory (CommitKit, _cluster_commit.st), each node over its own storage instance.

 Every interleaving is forced, never timed: the concurrent commit runs, to its acknowledgement, from inside the
 transaction's lock step (PBTransaction >> _commitThrough:, between the pre-pass and the queueing of the commit,
 rc6's one-shot hook on _commit_root); the re-committed base is forced by the node's round (PrecRound
 _askBase:, rc6 _base_needs_commit); an unavailable R0 is an injected PBUnexpectedError of the node's storage
 while the space root is not held (PrecStorage, rc6's injected tier read error). Waits are conditions with a
 deadline (CommitKit waitUntil:); no duration is asserted. The validations are read from the space's commit
 trace: #full and #delta carry whether the space root was held, and the trace is the node's own (one space per
 node).

 Then the version mark of the cluster (R63, pre-flight F7): a root's version on the wire (rc6's 5-element form),
 the protocol version (17, rc6's; 16, 15 and 14 refused both ways), and the acceptor log raised to log format 3, synced, before its
 first versioned entry (rc6 rootlog.py _write).
 Each check labelled 'rc6 <function>' is the assertion of that rc6 test function."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_cluster_commit'.

"=== the seams of this file ==="

"A storage that refuses every record read with PBUnexpectedError while armed and the space root is not held
 (rc6: the tier's read error for a segment not uploaded while some peer is silent, injected outside the
 critical section)."
TraceStorage subclass: #PrecStorage instanceVariableNames: 'unavailable raised'.
PrecStorage >> setUnavailable
  unavailable := Atom on: false.
  raised := Atom on: 0.
PrecStorage >> unavailable ^ unavailable.
PrecStorage >> raised ^ raised value.
PrecStorage >> recordAt: aPointer
  (unavailable notNil and: [unavailable value and: [PBRootHeld isHeld not]]) ifTrue: [
    raised swap: [:n | n + 1].
    ^ PBUnexpectedError signal: 'The record at ' , aPointer printString
      , ' is unavailable: the object store does not hold its segment (not uploaded yet), and some peer was not heard (injected)'].
  ^ super recordAt: aPointer.

"A space whose pre-pass of the armed transaction runs with its storage unavailable, and whose round is a PrecRound."
SeamSpace subclass: #PrecSpace instanceVariableNames: 'armed'.
PrecSpace >> arm: aTransaction
  armed := Atom on: aTransaction.
PrecSpace >> _publishedRecordFor: aTransaction
  | record |
  record := super _publishedRecordFor: aTransaction.
  (armed notNil and: [armed value == aTransaction]) ifTrue: [
    armed swap: [:t | nil].
    storage unavailable swap: [:old | true]].
  ^ record.
PrecSpace >> disarm
  storage unavailable swap: [:old | false].
"The information lines (the pre-pass that found R0 unavailable says so) are noted, not written to stderr."
PrecSpace >> _inform: aString
  SeamSpace note: self coordinator nodeId , ' info ' , aString.
PrecSpace >> _newClusterRound: aPublisher proxy: aCell
  ^ PrecRound space: self publisher: aPublisher proxy: aCell.

"A round whose next base decision may be forced to need a commit first, and which records the base commits it
 builds ({ base record. the record built on it })."
SeamRound subclass: #PrecRound instanceVariableNames: '' classVariableNames: 'Forced Recommitted'.
PrecRound class >> reset
  Forced := Atom on: #().
  Recommitted := Atom on: #().
PrecRound class >> force: anId
  Forced swap: [:old | old copyWith: anId].
PrecRound class >> forced ^ Forced value.
PrecRound class >> recommitted ^ Recommitted value.
PrecRound >> _askBase: aPermission
  | id f out |
  id := self coordinator nodeId.
  f := super _askBase: aPermission.
  (Forced value includes: id) ifFalse: [^ f].
  Forced swap: [:old | old copyWithout: id].
  out := Future new.
  f thenDo: [:d |
      out resolve: ((d isKindOf: PBBaseDecision)
        ifTrue: [PBBaseDecision base: d base needsCommit: d base record notNil outcome: d outcome]
        ifFalse: [d])];
    catch: [:e | out rejectWith: e].
  ^ out.
PrecRound >> _build: aBuild
  | root |
  root := super _build: aBuild.
  aBuild entry isNil ifTrue: [Recommitted swap: [:old | old copyWith: { aBuild base record. root record }]].
  ^ root.
PrecRound reset.

CommitKit subclass: #PrecKit.
PrecKit >> open: anId
  | st space |
  st := PrecStorage clusterPath: dir pathString segmentMaxBytes: PBFileStorage defaultSegmentMaxBytes.
  st setUnavailable.
  storages at: anId put: st.
  space := PrecSpace storage: st coordinator: (self node: anId).
  spaces at: (ids indexOf: anId) put: space.
  ^ space.

PBFramedLog subclass: #PrecFramedLog classVariableNames: 'Events'.
PrecFramedLog class >> reset Events := Atom on: #().
PrecFramedLog class >> events ^ Events value.
PrecFramedLog class >> note: aString Events swap: [:old | old copyWith: aString].
PrecFramedLog >> _raiseHeaderTo: aVersion
  PrecFramedLog note: 'header ' , aVersion printString.
  ^ super _raiseHeaderTo: aVersion.
PrecFramedLog >> _syncHeader
  PrecFramedLog note: 'header synced'.
  ^ super _syncHeader.
PrecFramedLog >> append: aPayload sync: aBoolean
  PrecFramedLog note: 'append kind ' , (aPayload at: 1) printString.
  ^ super append: aPayload sync: aBoolean.
PrecFramedLog >> _appendFrame: aPayload
  PrecFramedLog note: 'frame kind ' , (aPayload at: 1) printString.
  ^ super _appendFrame: aPayload.
PBAcceptorLog subclass: #PrecAcceptorLog.
PrecAcceptorLog class >> framedLogClass ^ PrecFramedLog.
PrecFramedLog subclass: #FailingHeaderLog.
FailingHeaderLog >> _raiseHeaderTo: aVersion
  ^ FileSystemError new messageText: 'injected header write failure'; signal.
PBAcceptorLog subclass: #FailingHeaderAcceptorLog.
FailingHeaderAcceptorLog class >> framedLogClass ^ FailingHeaderLog.
"An actor client of the CountedSet sections: adds: runs one run: per token, each adding the token to the
 root 'ids' (its linked CountedSet, or a new one when the root is absent: rc6 tests/support/roots.py
 counted_set_root) and, with counting true, incrementing the root 'n' (rc6's workload); it answers
 { acknowledged tokens. { token. error class. text } of every other outcome }."
Object subclass: #AddWorker.
AddWorker >> adds: aDatabase tokens: anArray counting: aBoolean retries: r
  | acked other |
  acked := OrderedCollection new.
  other := OrderedCollection new.
  anArray do: [:token |
    [aDatabase run: [:t |
        aBoolean ifTrue: [t setRootObject: 'n' value: ((t getRootObject: 'n') ifNil: [0]) + 1].
        t setRootObject: 'ids' value: (((t getRootObject: 'ids') ifNil: [t newCountedSet]) add: token)] retries: r.
     acked add: token]
      on: Error do: [:e | other add: { token. e class name. e messageText }. e return: nil]].
  ^ { acked asArray. other asArray }.
"The transport of the read-before-the-release case: while armed, the messages that carry a committed root to
 n0 ('done', 'release', 'grant', 'answer') are held, in order, and sent on when released. This holds more than
 rc6's _delay_releases, which delays only n0's handling of the winner's release and done: in protoBaseST a grant
 and an answer carry the sender's committed root too (acceptor.st), so n0 would learn the add from them and the
 read would not be stale. The broader hold cannot make the case pass falsely: a read on n0 that needed a round
 trip through a held message would block or fail, never answer the stale set."
PBInProcessTransport subclass: #HoldEndpoint instanceVariableNames: '' classVariableNames: 'Armed Held'.
HoldEndpoint class >> setUp
  Armed := Atom on: false.
  Held := Atom on: #().
HoldEndpoint class >> arm
  Armed swap: [:x | true].
HoldEndpoint class >> held ^ Held value.
HoldEndpoint class >> release
  | out |
  Armed swap: [:x | false].
  out := nil.
  Held swap: [:old | out := old. #()].
  out do: [:h | (h at: 1) _sendHeld: (h at: 2) to: (h at: 3)].
HoldEndpoint >> send: aMessage to: aNodeId
  | hold |
  hold := false.
  (Armed value and: [aNodeId = 'n0' and: [#('done' 'release' 'grant' 'answer') includes: aMessage type]]) ifTrue: [
    Held swap: [:old | hold := true. old copyWith: { self. aMessage. aNodeId }]].
  hold ifTrue: [^ self].
  ^ super send: aMessage to: aNodeId.
HoldEndpoint >> _sendHeld: aMessage to: aNodeId
  ^ super send: aMessage to: aNodeId.
HoldEndpoint setUp.
CommitKit subclass: #HoldKit.
HoldKit >> endpointFor: anId
  ^ HoldEndpoint network: self network.

"An application atom that notes each message of the printing and comparing protocols sent to it while the space
 root is held (P-C: no application code runs under the root or the write permission, not even to build an error
 text)."
PBObject subclass: #PrecProbed classVariableNames: 'Sends'.
PrecProbed class >> typeName ^ 'tests.cluster_preconditions.Probed'.
PrecProbed class >> reset Sends := Atom on: #().
PrecProbed class >> sends ^ Sends isNil ifTrue: [#()] ifFalse: [Sends value].
PrecProbed class >> sent: aSelector
  (Sends notNil and: [PBRootHeld isHeld]) ifTrue: [Sends swap: [:old | old copyWith: aSelector]].
PrecProbed >> printOn: aStream
  PrecProbed sent: #printOn:.
  ^ super printOn: aStream.
PrecProbed >> printString
  PrecProbed sent: #printString.
  ^ super printString.
PrecProbed >> displayString
  PrecProbed sent: #displayString.
  ^ super displayString.
PrecProbed >> = anObject
  PrecProbed sent: #=.
  ^ super = anObject.
PrecProbed >> hash
  PrecProbed sent: #hash.
  ^ super hash.
PBTypeRegistry register: PrecProbed.

| try c base n kit newKit seed content setKey validations conflict a t steps outcome lock root logs carrying
  record wire back msg refusal events logDir alog tlog bytes reopened seg unavailable
  countedSet workers results tokensOf idsOn units acked foreign probed |
c := Check new.
base := FileSystem temp / ('pbst-cluster-preconditions-' , Smalltalk pid printString , '-' , Time microsecondClockValue printString).
"The rest of the test runs in a block whose ensure: removes the test's own directory (the tests/unit convention)."
[
base ensureCreateDirectory.
n := Atom on: 0.
newKit := [| i k | n swap: [:old | i := old + 1. i].
  PrecRound reset.
  k := PrecKit ids: #('n0' 'n1' 'n2') dir: base / ('c' , i printString)
    options: (Dictionary new at: #leaseDuration put: 3000; at: #driftMargin put: 2000; at: #requestTimeout put: 300; yourself).
  k openAll.
  k].
"rc6 _seed: database 'db' on n0, the Dictionary 'd' holding the given pairs."
seed := [:k :pairs | | db |
  db := (k space: 'n0') newDatabase: 'db'.
  db run: [:x | | d | d := x newDictionary. pairs do: [:p | d := d setAt: p key value: p value]. x setRootObject: 'd' value: d].
  db].
"The pairs of 'd' as anId's node reads them, sorted by key."
content := [:k :anId | ((k db: 'db' on: anId) run: [:x | | out |
  out := (x getRootObject: 'd') items asArray collect: [:p | p key -> p value].
  out sort: [:p :q | p key <= q key]] retries: 50)].
setKey := [:x :key :value | x setRootObject: 'd' value: ((x getRootObject: 'd') setAt: key value: value)].
"The validations traced for aTransaction on aSpace: { kind. whether the space root was held }."
validations := [:aSpace :aTransaction | ((aSpace _commitTrace ifNil: [#()])
  select: [:e | (#(#full #delta) includes: e first) and: [(e at: 2) == aTransaction]])
  collect: [:e | { e first. e last }]].
conflict := [:aBlock | [aBlock value. nil] on: PBConflictError do: [:e | e return: e]].
"aBlock's value, or the text of the error it signals (a check fails with a message, never crashes)."
try := [:aBlock | [aBlock value] on: Error do: [:e | e return: e class name , ': ' , (e messageText ifNil: [''])]].

"=== rc6 test_cluster_dictionary_keys_no_conflict ==="
kit := newKit value.
seed value: kit value: { 'a' -> 0 }.
(kit space: 'n0') _traceCommits: true.
a := (kit db: 'db' on: 'n0') newTransaction.
setKey value: a value: 'k' value: 1.
steps := Atom on: 0.
a _commitThrough: [:entry |
  steps swap: [:s | s + 1].
  (kit db: 'db' on: 'n1') run: [:x | setKey value: x value: 'j' value: 2] retries: 50.
  (kit space: 'n0') _commitEntry: entry].
c that: 'rc6 test_cluster_dictionary_keys_no_conflict: n1 committed inside the lock step, n0 validated by delta under its permission'
  is: { steps value. validations value: (kit space: 'n0') value: a } equals: { 1. { { #delta. true } } }.
c that: 'rc6 test_cluster_dictionary_keys_no_conflict: both keys are published'
  is: (content value: kit value: 'n0') equals: { 'a' -> 0. 'j' -> 2. 'k' -> 1 }.
c that: 'rc6 test_cluster_dictionary_keys_no_conflict: n2 learns both keys'
  is: (kit waitUntil: [(content value: kit value: 'n2') = { 'a' -> 0. 'j' -> 2. 'k' -> 1 }]) equals: true.
kit shutdown.

"=== rc6 test_cluster_same_key_conflicts ==="
kit := newKit value.
seed value: kit value: { 'a' -> 0 }.
(kit space: 'n0') _traceCommits: true.
a := (kit db: 'db' on: 'n0') newTransaction.
setKey value: a value: 'k' value: 1.
outcome := conflict value: [a _commitThrough: [:entry |
  (kit db: 'db' on: 'n1') run: [:x | setKey value: x value: 'k' value: 2] retries: 50.
  (kit space: 'n0') _commitEntry: entry]].
c that: 'rc6 test_cluster_same_key_conflicts: PBConflictError naming the key and the database'
  is: { outcome isNil ifTrue: [nil] ifFalse: [outcome unit]. outcome isNil ifTrue: [nil] ifFalse: [outcome database] }
  equals: { PBUnit kind: #key root: 'd' key: 'k' index: nil. 'db' }.
c that: 'rc6 test_cluster_same_key_conflicts: decided by delta under the permission on n0'
  is: (validations value: (kit space: 'n0') value: a) equals: { { #delta. true } }.
c that: 'rc6 test_cluster_same_key_conflicts: only n1''s value is published'
  is: (content value: kit value: 'n0') equals: { 'a' -> 0. 'k' -> 2 }.
kit shutdown.

"=== rc6 test_cluster_recommitted_base_is_not_a_conflict ==="
kit := newKit value.
seed value: kit value: { 'a' -> 0 }.
(kit db: 'db' on: 'n0') run: [:x | setKey value: x value: 'b' value: 0] retries: 50.
(kit space: 'n0') _traceCommits: true.
PrecRound force: 'n0'.
a := (kit db: 'db' on: 'n0') newTransaction.
c that: 'rc6 test_cluster_recommitted_base_is_not_a_conflict: a recorded read of key a'
  is: ((a getRootObject: 'd') getAt: 'a') equals: 0.
setKey value: a value: 'k' value: 1.
outcome := [a commit. nil] on: Error do: [:e | e return: e class name , ': ' , (e messageText ifNil: [''])].
c that: 'rc6 test_cluster_recommitted_base_is_not_a_conflict: the commit lands on a base re-committed once'
  is: { outcome. PrecRound forced. PrecRound recommitted size.
    PrecRound recommitted size = 1 and: [(PrecRound recommitted first first pointer = PrecRound recommitted first last pointer) not] }
  equals: { nil. #(). 1. true }.
c that: 'rc6 test_cluster_recommitted_base_is_not_a_conflict: validated by an empty delta under the permission'
  is: (validations value: (kit space: 'n0') value: a) equals: { { #delta. true } }.
c that: 'rc6 test_cluster_recommitted_base_is_not_a_conflict: content'
  is: (content value: kit value: 'n0') equals: { 'a' -> 0. 'b' -> 0. 'k' -> 1 }.
kit shutdown.

"=== rc6 test_cluster_prepass_base_unavailable_validates_under_the_permission (other_key, same_key) ==="
unavailable := OrderedCollection new.
#(false true) do: [:same |
  | label nodes |
  label := 'rc6 test_cluster_prepass_base_unavailable_validates_under_the_permission[' , (same ifTrue: ['same_key'] ifFalse: ['other_key']) , ']'.
  kit := newKit value.
  seed value: kit value: { 'a' -> 0 }.
  a := (kit db: 'db' on: 'n0') newTransaction.
  setKey value: a value: 'k' value: 1.
  (kit db: 'db' on: 'n1') run: [:x | setKey value: x value: (same ifTrue: ['k'] ifFalse: ['j']) value: 2] retries: 50.
  nodes := { kit node: 'n0'. kit node: 'n1' }.
  c that: label , ': n0 learns n1''s root'
    is: (kit waitUntil: [nodes first committedRoot notNil and: [nodes first committedRoot key = nodes last committedRoot key]])
    equals: true.
  (kit space: 'n0') _traceCommits: true.
  (kit space: 'n0') arm: a.
  outcome := conflict value: [a _commitThrough: [:entry | (kit space: 'n0') disarm. (kit space: 'n0') _commitEntry: entry]].
  c that: label , ': one read of R0 was unavailable, then the full check under the permission on n0'
    is: { (kit storage: 'n0') raised. validations value: (kit space: 'n0') value: a.
      outcome isNil ifTrue: [nil] ifFalse: [outcome unit] }
    equals: { 1. { { #full. true } }. same ifTrue: [PBUnit kind: #key root: 'd' key: 'k' index: nil] ifFalse: [nil] }.
  c that: label , ': content'
    is: (content value: kit value: 'n0')
    equals: (same ifTrue: [{ 'a' -> 0. 'k' -> 2 }] ifFalse: [{ 'a' -> 0. 'j' -> 2. 'k' -> 1 }]).
  unavailable add: { (kit storage: 'n0') raised. validations value: (kit space: 'n0') value: a.
    outcome isNil ifTrue: [nil] ifFalse: [outcome unit key] }.
  kit shutdown].
c that: 'rc6 test_cluster_prepass_base_unavailable_validates_under_the_permission: for another key and the same key, the full check under the permission'
  is: unavailable asArray
  equals: { { 1. { { #full. true } }. nil }. { 1. { { #full. true } }. 'k' } }.

"=== P-C on a refusal path: an atom of another space, nested in a written value, refused under the permission ===
 A writes a key of 'd' and a tuple holding an atom of another space; n1 changes 'd' first, so the pre-pass must
 read R0's 'd', and that read is unavailable. With no candidate, so nothing saves the written tuple before the root lock: the build's
 save under the write permission meets the foreign atom and refuses it (rc6 _save_atom). The refusal's text is
 built under the permission, so it must name the atom by the engine's reads only (type name and oid), never by
 its printString (the application's printOn:)."
PrecProbed reset.
foreign := PBObjectSpace storage: (PBFileStorage path: (base / 'foreign') pathString).
probed := (foreign newDatabase: 'other') run: [:x | | p | p := PrecProbed withAll: { 'n' -> 1 }. x setRootObject: 'p' value: p. p].
foreign close.
kit := newKit value.
seed value: kit value: { 'a' -> 0 }.
a := (kit db: 'db' on: 'n0') newTransaction.
setKey value: a value: 'k' value: 1.
a setRootObject: 'x' value: (PBTuple withAll: { probed }).
(kit db: 'db' on: 'n1') run: [:x | setKey value: x value: 'j' value: 2] retries: 50.
c that: 'P-C: n0 learns n1''s root'
  is: (kit waitUntil: [(kit node: 'n0') committedRoot notNil
    and: [(kit node: 'n0') committedRoot key = (kit node: 'n1') committedRoot key]]) equals: true.
(kit space: 'n0') _traceCommits: true.
(kit space: 'n0') arm: a.
outcome := [a _commitThrough: [:entry | (kit space: 'n0') disarm. (kit space: 'n0') _commitEntry: entry]. nil]
  on: Error do: [:e | e return: e].
c that: 'P-C: an atom of another space under the permission is PBUserError naming it by type and oid, after the full check under the permission'
  is: { (kit storage: 'n0') raised. validations value: (kit space: 'n0') value: a.
    outcome isNil ifTrue: [nil] ifFalse: [outcome class name].
    outcome isNil ifTrue: [nil] ifFalse: [(outcome messageText ifNil: ['']) beginsWith: '<tests.cluster_preconditions.Probed oid='].
    outcome isNil ifTrue: [nil] ifFalse: [(outcome messageText ifNil: ['']) includesSubstring: 'belongs to another storage'] }
  equals: { 1. { { #full. true } }. 'PBUserError'. true. true }.
c that: 'P-C: no printing or comparing message was sent to the application atom with the space root held'
  is: PrecProbed sends equals: #().
kit shutdown.

"=== rc6 test_cluster_prepass_conflict_takes_the_normal_backoff ==="
kit := newKit value.
seed value: kit value: { 'a' -> 0 }.
a := (kit db: 'db' on: 'n0') newTransaction.
c that: 'rc6 test_cluster_prepass_conflict_takes_the_normal_backoff: a read of key a' is: ((a getRootObject: 'd') getAt: 'a') equals: 0.
setKey value: a value: 'k' value: 1.
(kit db: 'db' on: 'n1') run: [:x | setKey value: x value: 'a' value: 2] retries: 50.
c that: 'rc6 test_cluster_prepass_conflict_takes_the_normal_backoff: n0 learns n1''s root'
  is: (kit waitUntil: [(kit node: 'n0') committedRoot notNil and: [(kit node: 'n0') committedRoot key = (kit node: 'n1') committedRoot key]])
  equals: true.
steps := Atom on: 0.
outcome := conflict value: [a _commitThrough: [:entry | steps swap: [:s | s + 1]. (kit space: 'n0') _commitEntry: entry]].
c that: 'rc6 test_cluster_prepass_conflict_takes_the_normal_backoff: the pre-pass conflict names key a, holds no permission, never reaches the lock step'
  is: { outcome isNil ifTrue: [nil] ifFalse: [outcome unit]. outcome notNil and: [outcome permitHeld]. steps value }
  equals: { PBUnit kind: #key root: 'd' key: 'a' index: nil. false. 0 }.
c that: 'rc6 test_cluster_prepass_conflict_takes_the_normal_backoff: content'
  is: (content value: kit value: 'n0') equals: { 'a' -> 2 }.
kit shutdown.

"=== rc6 test_cluster_persisted_root_and_acceptor_log_carry_version_7 ==="
kit := newKit value.
seed value: kit value: { 'a' -> 0 }.
(kit db: 'db' on: 'n1') run: [:x | setKey value: x value: 'b' value: 1] retries: 50.
root := (kit node: 'n1') committedRoot.
c that: 'rc6 test_cluster_persisted_root_and_acceptor_log_carry_version_7: the committed root is version 7'
  is: ((root notNil and: [root record notNil]) ifTrue: [root record version] ifFalse: [nil]) equals: 7.
(kit space: 'n1') sync: 60000.
c that: 'rc6 test_cluster_persisted_root_and_acceptor_log_carry_version_7: the persisted root is version 7'
  is: (kit storage: 'n1') readRoot version equals: 7.
logs := kit ids collect: [:id | | path |
  path := kit dir / PBFileStorage clusterDirectoryName / ((PBSharedTier logName: id) , '.roots').
  "An entry carrying a root: an accepted or committed root other than the empty space (epoch 0)."
  carrying := ((PBAcceptorLog decode: (PBFramedLog read: path kind: 'ROOT') payloads path: path pathString) entries
    select: [:e | (#(1 2) includes: e kind) and: [e root notNil]]).
  { carrying notEmpty. (carrying collect: [:e | e version]) asSet asArray. (PBFramedLog read: path kind: 'ROOT') version }].
c that: 'rc6 test_cluster_persisted_root_and_acceptor_log_carry_version_7: every log entry carrying a root is version 7, on every node, in a log of format 3'
  is: logs equals: { { true. #(7). 3 }. { true. #(7). 3 }. { true. #(7). 3 } }.
kit shutdown.

"=== the wire root version (rc6 test_format_v7.py test_v7_root_round_trips_on_the_wire; protocol.py encode_root) ==="
seg := (ByteArray new: 15) , #[5].
record := PBRootRecord version: 7 segment: seg offset: 26 epoch: 9.
wire := PBClusterMessage rootValue: (PBLabeledRoot label: 3 record: record).
back := PBClusterMessage rootFrom: wire.
c that: 'rc6 test_v7_root_round_trips_on_the_wire: a version-7 root travels with its version, the fifth element'
  is: { wire size. wire last. back label. back record version. back record segment = seg. back record offset. back record epoch }
  equals: #(5 7 3 7 true 26 9).
c that: 'a root of the base version keeps the four-element form'
  is: (PBClusterMessage rootValue: (PBLabeledRoot label: 3 record: (PBRootRecord segment: seg offset: 26 epoch: 9))) size
  equals: 4.
c that: 'a five-element root of version 8 is read at 8'
  is: (try value: [(PBClusterMessage rootFrom: { 9. seg. 26. 3. 8 }) record version]) equals: 8.
c that: 'a five-element root of version 9 is refused'
  signals: PBClusterProtocolError containing: 'A root of format version 9, which this version does not read'
  during: [PBClusterMessage rootFrom: { 9. seg. 26. 3. 9 }].
c that: 'a five-element root of version 4 is malformed'
  signals: PBClusterProtocolError containing: 'Malformed root format version' during: [PBClusterMessage rootFrom: { 9. seg. 26. 3. 4 }].

"=== rc6 test_cluster_contention.py and test_cluster_safety.py: concurrent adds to one existing CountedSet ===
 What rc6 changed in these files (v2.0.0rc4 -> v2.0.0rc6): every commit adds its token to the one CountedSet
 'ids' (tests/support/roots.py counted_set_root: the root's linked version, or a new set when it is absent),
 where rc4 replaced the root by a new set each time. Adds to a linked CountedSet carry no precondition (spec
 section 5, D26), so concurrent adds from several nodes compose; only the first creation of the root
 compares against its absence. (1) forced: n0's add is decided after n1 and n2 each committed an add, from
 n0's lock step: validated by the diff under its permission, no conflict. (2) contending: six actors, two per
 node, adding their own tokens to the existing set; the per-attempt record of every space (#attempt, run:)
 shows no conflict naming a unit, every token is acknowledged, and every node's committed root holds each
 token once. (3) rc6's own workload (test_contending_peers_never_reach_the_storage[file], and the token root
 of test_random_fault_schedules_keep_the_lease_and_the_data_safe): each commit also increments 'n', a read
 that does conflict, which run: retries; the set is created by the first commit. Every commit is
 acknowledged, 'n' equals the number of tokens and the set holds each once on every node, every node
 acknowledged some commit, and no committing caller published space.root (only the persister did). The
 actors run concurrently; nothing asserted depends on their order or on time."
countedSet := [:x | (x getRootObject: 'ids') ifNil: [x newCountedSet]].
tokensOf := [:prefixes :k | prefixes collect: [:p | (1 to: k) asArray collect: [:i | p , '-' , i printString]]].
"The CountedSet 'ids' of database 'db' in the committed root anId's node knows (nil when none)."
idsOn := [:k :anId | | r | r := k committedSpaceRoot: anId. r isNil ifTrue: [nil] ifFalse: [k root: 'ids' of: 'db' in: r]].
"The units named by the conflicted attempts of run: recorded on every space of k."
units := [:k | k spaces inject: #() into: [:all :sp | all , (((sp _commitTrace ifNil: [#()])
  select: [:e | e first == #attempt and: [(e at: 5) notNil]]) collect: [:e | e at: 5])]].

"(1)"
kit := newKit value.
(kit space: 'n0') newDatabase: 'db'.
((kit space: 'n0') openDatabase: 'db') run: [:x | x setRootObject: 'ids' value: (x newCountedSet add: '0')].
(kit space: 'n0') _traceCommits: true.
a := (kit db: 'db' on: 'n0') newTransaction.
a setRootObject: 'ids' value: ((countedSet value: a) add: 'n0').
outcome := conflict value: [a _commitThrough: [:entry |
  (kit db: 'db' on: 'n1') run: [:x | x setRootObject: 'ids' value: ((countedSet value: x) add: 'n1')] retries: 50.
  (kit db: 'db' on: 'n2') run: [:x | x setRootObject: 'ids' value: ((countedSet value: x) add: 'n2')] retries: 50.
  (kit space: 'n0') _commitEntry: entry]].
c that: 'rc6 counted_set_root across nodes: an add decided after two other nodes'' adds composes, by the diff under the permission'
  is: { outcome. validations value: (kit space: 'n0') value: a } equals: { nil. { { #delta. true } } }.
c that: 'rc6 counted_set_root across nodes: every node''s committed root holds the four adds, each once'
  is: (kit waitUntil: [kit ids allSatisfy: [:id | (idsOn value: kit value: id) ifNil: [false] ifNotNil: [:ids |
      ids totalCount = 4 and: [#('0' 'n0' 'n1' 'n2') allSatisfy: [:tk | (ids countOf: tk) = 1]]]]])
  equals: true.
kit shutdown.

"(2)"
kit := newKit value.
(kit space: 'n0') newDatabase: 'db'.
((kit space: 'n0') openDatabase: 'db') run: [:x | x setRootObject: 'ids' value: (x newCountedSet add: '0')].
kit ids do: [:id | (kit db: 'db' on: id) isNil ifTrue: [c that: id , ' knows the database' is: false equals: true]].
(kit waitUntil: [kit ids allSatisfy: [:id | (idsOn value: kit value: id) notNil]])
  ifFalse: [Error signal: 'not every node read the counted set within the kit''s deadline'].
kit spaces do: [:sp | sp _traceCommits: true].
t := tokensOf value: #('a0' 'b0' 'a1' 'b1' 'a2' 'b2') value: 8.
workers := (1 to: 6) collect: [:i | AddWorker new asActor].
results := (1 to: 6) collect: [:i |
  (workers at: i) adds: (kit db: 'db' on: (kit ids at: i + 1 // 2)) tokens: (t at: i) counting: false retries: 60].
results := results collect: [:f | | x | x := kit settle: f.
  (x size = 2 and: [x first isArray]) ifTrue: [x] ifFalse: [{ #(). { { 'a worker answered'. x printString } } }]].
acked := results inject: #() into: [:all :x | all , x first].
c that: 'concurrent adds to one existing CountedSet from three nodes: every add acknowledged, no other outcome'
  is: { acked size. results inject: #() into: [:all :x | all , x last] } equals: { 48. #() }.
c that: 'concurrent adds to one existing CountedSet from three nodes: no attempt conflicted on a unit (they compose)'
  is: (units value: kit) equals: #().
c that: 'concurrent adds to one existing CountedSet from three nodes: every node''s committed root holds each add once'
  is: (kit waitUntil: [kit ids allSatisfy: [:id | (idsOn value: kit value: id) ifNil: [false] ifNotNil: [:ids |
      ids totalCount = 49 and: [(ids countOf: '0') = 1 and: [acked allSatisfy: [:tk | (ids countOf: tk) = 1]]]]]])
  equals: true.
kit shutdown.

"(3)"
kit := newKit value.
(kit space: 'n0') newDatabase: 'db'.
kit ids do: [:id | (kit db: 'db' on: id) isNil ifTrue: [c that: id , ' knows the database' is: false equals: true]].
t := tokensOf value: #('a0' 'b0' 'a1' 'b1' 'a2' 'b2') value: 8.
workers := (1 to: 6) collect: [:i | AddWorker new asActor].
results := (1 to: 6) collect: [:i |
  (workers at: i) adds: (kit db: 'db' on: (kit ids at: i + 1 // 2)) tokens: (t at: i) counting: true retries: 60].
results := results collect: [:f | | x | x := kit settle: f.
  (x size = 2 and: [x first isArray]) ifTrue: [x] ifFalse: [{ #(). { { 'a worker answered'. x printString } } }]].
acked := results inject: #() into: [:all :x | all , x first].
c that: 'rc6 test_contending_peers_never_reach_the_storage[file]: every commit acknowledged, none lost or unknown'
  is: { acked size. results inject: #() into: [:all :x | all , x last] } equals: { 48. #() }.
c that: 'rc6 test_contending_peers_never_reach_the_storage[file]: every node acknowledged a commit (progress)'
  is: ((1 to: 3) collect: [:j | ((results at: 2 * j - 1) first size + (results at: 2 * j) first size) > 0]) equals: #(true true true).
c that: 'rc6 test_contending_peers_never_reach_the_storage[file]: on every node the count moved with the tokens, each token once'
  is: (kit waitUntil: [kit ids allSatisfy: [:id | | r |
      r := kit committedSpaceRoot: id.
      r notNil and: [(kit root: 'n' of: 'db' in: r) = 48 and: [(kit root: 'ids' of: 'db' in: r) ifNil: [false] ifNotNil: [:ids |
        ids totalCount = 48 and: [acked allSatisfy: [:tk | (ids countOf: tk) = 1]]]]]]])
  equals: true.
c that: 'rc6 test_contending_peers_never_reach_the_storage[file]: no committing caller published space.root, only the persister'
  is: (kit waitUntil: [kit ids allSatisfy: [:id | (kit storage: id) publishes = ((kit space: id) _persister stats at: 'roots_written')]])
  equals: true.
kit shutdown.

"(4) rc6 test_a_read_before_the_release_is_handled_is_stale_never_lost: two nodes; n1 commits an add to the
 existing CountedSet while every message to n0 that carries a committed root is held (HoldEndpoint: rc6's
 release and done, and the grants and answers that carry one here): n0 acknowledged the root
 (its accepted root is n1's committed one) but has not learnt it committed, so a read on n0 is stale, never
 the lost add; once the held messages are handled, n0 reads both elements."
HoldEndpoint setUp.
kit := HoldKit ids: #('n0' 'n1') dir: base / 'hold'
  options: (Dictionary new at: #leaseDuration put: 3000; at: #driftMargin put: 2000; at: #requestTimeout put: 300; yourself).
kit openAll.
(kit space: 'n0') newDatabase: 'db'.
(kit db: 'db' on: 'n1') run: [:x | x setRootObject: 'ids' value: (x newCountedSet add: 0)] retries: 50.
(kit waitUntil: [| r0 r1 | r0 := (kit node: 'n0') committedRoot. r1 := (kit node: 'n1') committedRoot.
  r0 notNil and: [r1 notNil and: [r0 key = r1 key]]])
  ifFalse: [Error signal: 'n0 and n1 did not learn the same committed root within the kit''s deadline'].
"n0's space confirms its committed root at its first snapshot (a permission round trip): done before the hold."
((kit db: 'db' on: 'n0') run: [:x | (x getRootObject: 'ids') elements asArray sort]).
HoldEndpoint arm.
(kit db: 'db' on: 'n1') run: [:x | x setRootObject: 'ids' value: ((countedSet value: x) add: 1)] retries: 50.
outcome := { (kit node: 'n0') acceptorState accepted notNil
    and: [(kit node: 'n0') acceptorState accepted key = (kit node: 'n1') committedRoot key].
  ((kit db: 'db' on: 'n0') run: [:x | (x getRootObject: 'ids') elements asArray sort]) }.
HoldEndpoint release.
c that: 'rc6 test_a_read_before_the_release_is_handled_is_stale_never_lost: n0 acknowledged the add, its read before the release is stale'
  is: outcome equals: { true. #(0) }.
c that: 'rc6 test_a_read_before_the_release_is_handled_is_stale_never_lost: once handled, n0 reads both, never lost'
  is: (kit waitUntil: [((kit db: 'db' on: 'n0') run: [:x | (x getRootObject: 'ids') elements asArray sort]) = #(0 1)]) equals: true.
kit shutdown.

"(5) rc6 test_throughput_with_1_2_4_peers[file] without its clock: clusters of one, two and four nodes, two
 actors per node, each adding its own tokens to the CountedSet (rc6 add_blind_token: the first add creates
 it); rc6 asserts a rate above zero and no lost update on every member. Here every add is acknowledged and
 every node's committed root holds each token once; no rate is measured (nothing here depends on time)."
outcome := #(1 2 4) collect: [:size | | ids ok row |
  ids := (0 to: size - 1) asArray collect: [:i | 'n' , i printString].
  kit := PrecKit ids: ids dir: base / ('peers' , size printString)
    options: (Dictionary new at: #leaseDuration put: 3000; at: #driftMargin put: 2000; at: #requestTimeout put: 300; yourself).
  kit openAll.
  (kit space: 'n0') newDatabase: 'db'.
  ok := kit ids allSatisfy: [:id | (kit db: 'db' on: id) notNil].
  t := tokensOf value: ((1 to: 2 * size) asArray collect: [:i | 'p' , size printString , '-' , i printString]) value: 4.
  workers := (1 to: 2 * size) collect: [:i | AddWorker new asActor].
  results := (1 to: 2 * size) collect: [:i |
    (workers at: i) adds: (kit db: 'db' on: (ids at: i + 1 // 2)) tokens: (t at: i) counting: false retries: 60].
  results := results collect: [:f | | x | x := kit settle: f.
    (x size = 2 and: [x first isArray]) ifTrue: [x] ifFalse: [{ #(). { { 'a worker answered'. x printString } } }]].
  acked := results inject: #() into: [:all :x | all , x first].
  row := { ok. acked size. results inject: #() into: [:all :x | all , x last].
    kit waitUntil: [ids allSatisfy: [:id | (idsOn value: kit value: id) ifNil: [false] ifNotNil: [:cs |
      cs totalCount = (8 * size) and: [acked allSatisfy: [:tk | (cs countOf: tk) = 1]]]]] }.
  kit shutdown.
  row].
c that: 'rc6 test_throughput_with_1_2_4_peers[file]: with one, two and four nodes every blind add is acknowledged and none is lost, on every node'
  is: outcome equals: #(#(true 8 #() true) #(true 16 #() true) #(true 32 #() true)).

"=== the protocol version (R51: every node validates alike; 17 and 16 must not exchange messages, D75) ==="
msg := PBClusterMessage type: 'want' from: 'n0' fields: #().
c that: 'the protocol is 17 and a message carries it'
  is: { PBClusterMessage protocolVersion. (PBClusterMessage decode: msg encode) type }
  equals: #(17 'want').
refusal := [:v | [PBClusterMessage decode: (MessagePack encode: (MessagePackMap withAll: { 'v' -> v. 'type' -> 'want'. 'from' -> 'n9' })). nil]
  on: PBClusterProtocolError do: [:e | e return: e messageText]].
c that: 'a message of protocol 16, 15 or 14 is refused by its version'
  is: { refusal value: 16. refusal value: 15. refusal value: 14 }
  equals: { 'Unsupported protocol version 16 (this node speaks version 17)'. 'Unsupported protocol version 15 (this node speaks version 17)'.
    'Unsupported protocol version 14 (this node speaks version 17)' }.
refusal := [:v | [PBClusterMessage decodeRecorded: msg encode protocol: v. nil]
  on: PBClusterProtocolError do: [:e | e return: e messageText]].
c that: 'the other way: a reader of protocol 16, 15 or 14 refuses a message of protocol 17 by its version (the real readers: tests/interop/protocol_refusal_both_ways.sh)'
  is: { refusal value: 16. refusal value: 15. refusal value: 14 }
  equals: { 'Unsupported protocol version 17 (this node speaks version 16)'. 'Unsupported protocol version 17 (this node speaks version 15)'.
    'Unsupported protocol version 17 (this node speaks version 14)' }.

"=== the acceptor log: versioned entries and log format 3 (rc6 rootlog.py _versioned, _write) ==="
PrecFramedLog reset.
logDir := base / 'log'.
logDir ensureCreateDirectory.
alog := PrecAcceptorLog path: logDir / 'n0.roots'.
alog promise: 3.
alog append: #committed label: 3 root: (PBRootRecord segment: seg offset: 26 epoch: 9).
c that: 'a log holding only plain entries stays log format 2, byte for byte'
  is: { alog headerVersion. ((logDir / 'n0.roots') binaryContents copyFrom: 1 to: 14) = (PBFramedLog header: 'ROOT').
    PrecFramedLog events } equals: { 2. true. #('append kind 3' 'frame kind 3' 'append kind 2' 'frame kind 2') }.
PrecFramedLog reset.
try value: [alog append: #accepted label: 3 root: (PBRootRecord version: 7 segment: seg offset: 40 epoch: 10)].
c that: 'the first versioned entry raises the header to log format 3, synced before the entry is written'
  is: { alog headerVersion. PrecFramedLog events }
  equals: { 3. #('header 3' 'header synced' 'append kind 7' 'frame kind 7') }.
bytes := (logDir / 'n0.roots') binaryContents.
c that: 'the header bytes are log format 3, the rest unchanged'
  is: { bytes copyFrom: 1 to: 14 }
  equals: { ((PBFramedLog header: 'ROOT') copyFrom: 1 to: 8) , #[3 0] , ((PBFramedLog header: 'ROOT') copyFrom: 11 to: 14) }.
PrecFramedLog reset.
try value: [alog append: #committed label: 3 root: (PBRootRecord version: 7 segment: seg offset: 40 epoch: 10)].
alog append: #committed label: 4 root: (PBRootRecord segment: seg offset: 50 epoch: 11).
c that: 'a later versioned entry raises nothing; a version-4 root keeps the plain entry'
  is: PrecFramedLog events equals: #('append kind 7' 'frame kind 7' 'append kind 2' 'frame kind 2').
alog close.
reopened := PBAcceptorLog path: logDir / 'n0.roots'.
c that: 'reopened: log format 3, each root read at the version it was logged at'
  is: { reopened headerVersion. try value: [reopened load entries collect: [:e | { e kind. e root isNil ifTrue: [nil] ifFalse: [e root version]. e version }]].
    try value: [reopened load accepted record version] }
  equals: { 3. { { 3. nil. 4 }. { 2. 4. 4 }. { 1. 7. 7 }. { 2. 7. 7 }. { 2. 4. 4 } }. 7 }.
c that: 'a log of format 3 is appended to'
  is: (try value: [reopened append: #committed label: 5 root: (PBRootRecord version: 8 segment: seg offset: 60 epoch: 12). reopened load committed record version])
  equals: 8.
reopened close.
"A header that cannot be raised poisons the log: nothing of the entry is written."
tlog := FailingHeaderAcceptorLog path: logDir / 'n1.roots'.
bytes := (logDir / 'n1.roots') binaryContents.
c that: 'a failed raise of the header is PBUnexpectedError and poisons the log'
  is: { [tlog append: #accepted label: 3 root: (PBRootRecord version: 7 segment: seg offset: 40 epoch: 10). 'written']
      on: Error do: [:e | e return: ((e isKindOf: PBUnexpectedError) ifTrue: ['refused'] ifFalse: [e class name])]. tlog isFailed. (logDir / 'n1.roots') binaryContents = bytes }
  equals: { 'refused'. true. true }.
tlog close.

c report
] ensure: [base deleteAll].
