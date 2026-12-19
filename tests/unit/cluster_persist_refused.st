"EXPECT: ok 13"
"A refused persist stops the node's commits (phase 1, Task 8 fix round 1). A one-node cluster space
 commits on a version-4 base and persists it; another writer (a proto_db process) then makes space.root
 version 7. A commit made before the next persist pass is acknowledged (it is durable in the acceptor
 log; the node read no storage for it, tests/unit/cluster_reads.st), and that pass refuses it under the
 root lock (PBSharedTier >> persist:). The refusal is not retried: the coordinator records it once in
 memory (_writeRefusal), the persister stops as after an internal failure, so sync: is PBUnexpectedError
 at once and persisterStats last_error names the refusal, the node reports persisting false, and every
 later commit is refused with the text of PBFormat writeRefusalFor: 7, before anything is built or
 logged: when it is queued (PBClusterRound >> enqueue:, before the atoms it wrote are saved: no
 segment grows; final review of phase 1, M1), and again by PBClusterRound >> _build:. space.root
 keeps the version-7 bytes throughout. The reads of such a node: cluster_reads_refused.st."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_cluster_shell'.

| c base dir kit node space writeRoot before logSize outcome stats segBytes |
c := Check new.
base := FileSystem temp / ('pbst-cluster-persist-refused-' , Smalltalk pid printString).
base deleteAll.
writeRoot := [:aDir :aPointer :version |
  (aDir / PBFileStorage rootFileName) binaryContents: ([:v |
    | body w |
    body := MessagePack encode: (MessagePackMap withAll: { 'version' -> v. 'segment' -> aPointer segmentBytes. 'offset' -> aPointer offset. 'epoch' -> 3 }).
    w := WriteStream on: ByteArray new.
    _PBFrame u32: body crc32 on: w.
    w nextPutAll: body.
    w contents] value: version)].
kit := ShellKit ids: #('n0').
node := kit node: 'n0'.
node start.
dir := base / 'space'.
space := PBObjectSpace storage: (PBFileStorage clusterPath: dir pathString) coordinator: node.
[space newDatabase: 'db'.
 space sync: 60000.
 c that: 'the persisted root is version 4' is: space storage readRoot version equals: 4.
 writeRoot value: dir value: space storage readRoot pointer value: 7.
 before := (dir / PBFileStorage rootFileName) binaryContents.
 space newDatabase: 'early'.
 c that: 'a commit before the next persist pass is acknowledged' is: (space listDatabases includes: 'early') equals: true.
 outcome := [space sync: 60000. 'synced'] on: Error do: [:e | e return: e class name , ': ' , e messageText].
 c that: 'sync: fails with the persister failure naming the refusal' is: outcome
   equals: 'PBUnexpectedError: The persister failed: PBNotSupportedError: ' , (PBFormat writeRefusalFor: 7).
 outcome := [space sync: 60000. 'synced'] on: Error do: [:e | e return: e class name].
 c that: 'a second sync: fails at once too' is: outcome equals: 'PBUnexpectedError'.
 stats := space persisterStats.
 c that: 'persisterStats last_error names the refusal' is: (stats at: 'last_error')
   equals: 'PBNotSupportedError: ' , (PBFormat writeRefusalFor: 7).
 c that: 'the node reports it is not persisting' is: ((node stats at: 'persisting') or: [node isHealthy]) equals: false.
 c that: 'the coordinator records the refusal' is: node _writeRefusal equals: (PBFormat writeRefusalFor: 7).
 logSize := (dir / 'cluster' / 'n0.roots') size.
 c that: 'the next commit is refused by the round with the Task-8 text' signals: PBNotSupportedError
   containing: (PBFormat writeRefusalFor: 7) during: [space newDatabase: 'late'].
 c that: 'nothing was logged by it' is: (dir / 'cluster' / 'n0.roots') size equals: logSize.
 c that: 'it is not visible' is: (space listDatabases includes: 'late') equals: false.
 segBytes := [(dir files select: [:f | f basename endsWith: PBFileStorage segmentSuffix])
   inject: 0 into: [:sum :f | sum + f size]].
 before := before -> segBytes value.
 c that: 'a commit that writes an atom is refused with the Task-8 text' signals: PBNotSupportedError
   containing: (PBFormat writeRefusalFor: 7) during: [(space openDatabase: 'db') run: [:t | t setRootObject: 'late' value: PBObject new]].
 c that: 'no atom of it was saved: no segment grew' is: segBytes value equals: before value.
 before := before key.
 c that: 'space.root keeps the version-7 bytes' is: (dir / PBFileStorage rootFileName) binaryContents equals: before]
  ensure: [space close. node stop waitWithin: 60000].
base deleteAll.
c report displayNl.
