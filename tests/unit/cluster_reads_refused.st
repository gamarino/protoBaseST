"EXPECT: ok 5"
"A node whose writes are refused still reads (final review of phase 1, M2). Once the coordinator
 recorded a write refusal (PBClusterCoordinator >> _refuseWrites:, which the persister sends when it
 meets a root or segment above version 8; set directly here, with that text, over a readable root of
 version 7), every commit of the node is refused, but a
 read that runs the confirmation (PBObjectSpace >> _confirm) is not: the confirmation's base
 recommit is a write and is refused (PBNotSupportedError, from PBClusterRound >> _build:), which
 is written to stderr like a failed confirmation, and the read goes on from the committed root
 the node knows. The confirmation is the one of cluster_reads_restarts.st (3): a majority loss,
 then forceRejoin on the survivor n1, which forgets the dropped root R and confirms again on its
 next snapshot, a base it must commit first. Three real coordinators over one
 PBInProcessNetwork (_cluster_commit.st, _cluster_reads.st); no duration is asserted. The
 persisters are not started (SeamSpace quietPersisters:): space.root keeps the bytes this test writes."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_cluster_commit'.
Import from: '_cluster_reads'.

| c base kit db first dropped n1 notes rec warned value refusal |
c := Check new.
base := FileSystem temp / ('pbst-cluster-reads-refused-' , Smalltalk pid printString).
base deleteAll.
base ensureCreateDirectory.
SeamRound setUp.
SeamSpace setUp.
SeamSpace quietPersisters: true.

kit := Reads kit: CommitKit dir: base / 'refused' acquire: 8000.
kit openAll.
"The majority loss of cluster_reads_restarts.st (3): R is committed by n0 and n2 only; n1
 learns it from n2's answer to its recovery query, and its accepted root stays the first one."
db := (kit space: 'n0') newDatabase: 'db'.
db run: [:t | t setRootObject: 'counter' value: 0].
db run: Reads incr.
value := Reads counter: db.
first := (kit node: 'n0') committedRoot.
kit waitUntil: [kit ids allSatisfy: [:id | | x | x := (kit node: id) acceptorState accepted. x notNil and: [x key = first key]]].
kit network partition: #(#('n0' 'n2') #('n1' 'n2')).
db run: [:t | t setRootObject: 'counter' value: 1000].
dropped := (kit node: 'n0') committedRoot.
kit waitUntil: [| x | x := (kit node: 'n2') acceptorState committed. x notNil and: [x key = dropped key]].
kit settle: (kit node: 'n1') _recover.
kit waitUntil: [| x | x := (kit node: 'n1') acceptorState. x committed notNil and: [x committed key = dropped key]].
"n0 and n2 lose their logs; healed and forced, they rejoin with n1's roots."
#('n0' 'n2') do: [:id | kit down: id].
kit network heal.
#('n0' 'n2') do: [:id |
  (kit dir / 'cluster' / (id , '.roots')) renameTo: id , '.roots.lost'.
  kit up: id.
  kit open: id].
#('n0' 'n2') do: [:id | (kit node: id) forceRejoin].
kit waitUntil: [#('n0' 'n2') allSatisfy: [:id | ((kit node: id) stats at: 'rejoining') not]].

"Another writer (a proto_db process) makes space.root version 7, over the SpaceRoot of the first
 commit, the root every node accepted; n1's writes are refused, as its persister would have it;
 then forceRejoin on n1, the survivor."
(kit dir / PBFileStorage rootFileName) binaryContents: ([:aRecord |
  | body w |
  body := MessagePack encode: (MessagePackMap withAll: { 'version' -> 7. 'segment' -> aRecord pointer segmentBytes.
    'offset' -> aRecord pointer offset. 'epoch' -> aRecord epoch }).
  w := WriteStream on: ByteArray new.
  w nextPutAll: (_PBFrame u32le: body crc32).
  w nextPutAll: body.
  w contents] value: first record).
n1 := kit node: 'n1'.
refusal := 'PBRootRecord: unsupported root format version 9'.
n1 _refuseWrites: refusal.
n1 forceRejoin.
kit waitUntil: [n1 acceptorState committed isNil and: [n1 committedRoot isNil or: [n1 committedRoot key ~= dropped key]]].
c that: 'n1 must confirm again' is: n1 needsConfirmation equals: true.
notes := SeamSpace notes size.
rec := [(kit space: 'n1') _snapshotRecord] on: Error do: [:e | e return: e class name , ': ' , e messageText].
c that: 'the snapshot that confirms answers the persisted version-7 root, not the refusal'
  is: ((rec isKindOf: PBRootRecord) and: [rec version = 7 and: [rec pointer = first record pointer]]) equals: true.
warned := Reads notesAfter: notes prefix: 'n1 warn Confirming the committed root under the cluster lease failed: PBNotSupportedError: '
  , refusal.
c that: 'the refused confirmation is written to stderr, once' is: warned size equals: 1.
c that: 'the read finds the database and the counter of the first commit' is: (Reads counterIn: (kit space: 'n1')) equals: value.
c that: 'a commit of n1 is still refused' signals: PBNotSupportedError containing: refusal
  during: [((kit space: 'n1') openDatabase: 'db') run: Reads incr].
kit shutdown.
base deleteAll.
c report displayNl.
