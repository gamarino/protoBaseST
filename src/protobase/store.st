"-- store.st: PBFileStorage, PBSegmentReader and PBSegmentWriter, the file storage --

The space directory of ProtoBase's FileStorage (proto_db/storage/file.py at
v2.0.0rc1; format spec v2.0.0rc1, 'Segments and records' and 'Root records'):

  space.root        the published root (PBRootRecord), replaced atomically
  space.root.tmp    the scratch file of a publish in progress; never read
  space.lock        the file whose OS lock (flock) excludes root publishers
  <uuid-hex>.seg    append-only segments: a 26-byte header, then records

  PBFileStorage path: aString           opens (creating the directory if needed)
  aStorage readRoot                     the PBRootRecord on disk, or nil
  aStorage loadAt: aPointer expecting: aTag
                                        the PBAtomEnvelope of the ATOM record at
                                        aPointer; its references resolve lazily
                                        (map keys at once: loadAt:expecting:within:)
  aStorage refTo: bytes offset: n tag: t
                                        the resolver of PBCodec: an unloaded atom
  aStorage recordsOfSegment: aUUID      the diagnostic walk of a complete segment
  aStorage close                        later reads and writes signal
                                        PBClosedError; releases the root lock

Opening checks what ProtoBase checks: a path that exists and is not a
directory is PBValidationError; a directory holding cluster/ (a cluster
node's space) is PBNotSupportedError for path:, since such a space is written
only by cluster nodes, which open it with clusterPath: (cluster mode, below);
a corrupt space.root, a missing segment or a
damaged record at the root pointer is PBCorruptionError. A missing space.root
is an empty space.

Each segment is read through one PBSegmentReader, which holds a BinaryFile
(positioned reads only: nothing here moves a file position) and checks the
segment header once, when it opens: the header's UUID must be the one the
file is named by (format spec, 'Segment header'). The readers are cached in an
Atom over a PBFrozenDict (segment hex -> reader), replaced by compare-and-swap,
never changed in place, so concurrent loads never lock. Two loads that open
the same segment at once both open a reader; the first installed wins and the
other closes its own. close sets the closed flag before it empties the cache,
and a load re-reads the flag after it installs a reader, so a reader installed
while close runs is closed by the load that installed it (PBClosedError). A
read under a reader that close closes meanwhile is PBClosedError too: protoST's
BinaryFile keeps its descriptor until the read in progress returns. Every
record is checked against its CRCs when read. The seams PBFileStorage >>
_openReader: and PBSegmentReader class >> _openFile: open a reader and its
file; tests override them to force each interleaving.

The space is read by pointer only (the root, then each reference), as ProtoBase
reads it: a segment is never scanned. A file storage never truncates a segment,
so the tail of one may be torn by a crash, or growing under a live writer;
nothing published points there. recordsOfSegment: is not a read path: it is
the walk of a complete segment for the conformance runner and diagnostics, and
it reports a torn tail or an append in progress as PBCorruptionError by design.

Write side (format spec v2.0.0rc1, 'A minimal external writer (file
storage)'; ProtoBase FileStorage push_atom, flush and publish_root):

  aStorage save: anAtom                 saves anAtom and every unsaved atom it
                                        refers to, dependents first (PBAtom >>
                                        _saveInto:), and answers its pointer
  aStorage pushAtom: aPBAtomEnvelope    appends one ATOM record to the owned
                                        segment and answers its PBAtomPointer;
                                        a save pushes through
                                        _pushAtom:saving:state:, which also
                                        publishes the atom's place and caches
                                        the record (a subclass that observes
                                        or gates writes overrides that one)
  aStorage flushSegment                 makes the owned segments durable (sync)
  aStorage currentSegment               the 16 bytes of the segment receiving
                                        records, or nil
  aStorage tryLockRoot                  true when it took the root lock (flock
                                        on space.lock), false when another
                                        holder has it
  aStorage unlockRoot                   releases it, best effort: a failure is
                                        logged to stderr, never signalled
  aStorage replaceRoot: aPBRootRecord   publishes aPBRootRecord as space.root
  aStorage isCluster                    whether the space belongs to a cluster
  aStorage newSegmentId                 the UUID a new owned segment is named by
  PBFileStorage path: p segmentMaxBytes: n
                                        a storage whose segments roll over
                                        before n bytes (default 256 MiB)
  PBFileStorage clusterPath: p          the storage of a cluster node (CC20):
                                        cluster mode, isClusterMode

The owned segments. A storage writes only into segments it created: the first
record pushed creates <uuid hex>.seg, named by a fresh UUID4 (newSegmentId),
with #create #exclusive (a file of that name already there is a loud failure,
never an append to another writer's segment), writes the format-4 header,
syncs the file, and syncs the directory once, so the new name is durable
before any root can reference it. Later records are appended to it until it
would exceed segmentMaxBytes (ProtoBase's segment_max_bytes, 256 MiB by
default): a segment holding a record is then sealed, never written again, and
a new segment is started the same way (a single larger record goes alone in
its segment), as ProtoBase's FileStorage rolls over. A sealed segment is kept
open until the next sync, which every publish makes first. Nothing appended is ever truncated or rewritten: a pointer
pushAtom: answers stays valid for the life of the storage (the atom keeps it
in its saved field), and a record no published root reaches is an orphan,
harmless, as in ProtoBase. An orphan may repeat the oid of a reachable record
(the loser of a lost race on an atom's saved field writes one), so any tool
that scans segments by oid (checker, compaction, replication) considers only
the records reachable from a root.

Publishing (replaceRoot:), in the order the format spec makes normative: the
caller holds the root lock (tryLockRoot; PBUserError otherwise); every
segment written since its last sync is synced first (data reaches the disk strictly before the root that
references it); the record at the new root's pointer must be a SpaceRoot
that passes its checks; the current space.root is read and checked (a version
the reader does not know is an error, never a reason to overwrite); the new
epoch, the epoch of the root the commit was validated against and built on
plus one (1 for a space that had none; replaceRoot: says which root that is),
must be the current one plus one, PBConflictError otherwise (a commit built on
a root that moved since is stale); a plain storage refuses a space that
belongs to a cluster (a cluster/ directory, or a current SpaceRoot with a
cluster_term) with PBNotSupportedError, since such a space is written only
through the cluster. A storage in cluster mode (clusterPath:, the one a
cluster node writes through its coordinator and its tier, cluster/tier.st)
accepts cluster/ and cluster roots, and publishes only a SpaceRoot that
carries a cluster_term (PBValidationError otherwise); every other check is
the same. The mode is fixed when the storage opens. Then space.root.tmp is written and
synced, renamed over space.root (FileSystem replace:with:), and the directory
is synced. The publish is durable once replaceRoot: returns.

Failure policy (ProtoBase's): a failure of the file system while creating,
appending to or syncing the segment, or while writing, renaming or syncing
the root, is PBUnexpectedError and leaves the storage failed: every later
pushAtom:, flushSegment and replaceRoot: is PBUnexpectedError, so no later
root can reference a record whose write was lost (reads keep working; open a
new storage to write again). After a failure in the rename or in the
directory sync that follows it, the outcome of that publish is unknown until
space.root is read again (the publisher's step 8, publisher.st).

One writer at a time. The write operations (pushAtom:, flushSegment,
replaceRoot:) are made by one actor, the space's round runner (round.st),
through its publisher (publisher.st), one round at a time; the storage takes no lock to serialise them. A write operation
that starts while another is in progress on the same storage is refused at
once with PBUserError and writes nothing (the storage state, an Atom changed
by compare-and-swap: a refusal, never a wait). close never waits either, and
never releases the root lock under a write: during one it only requests the
close, which the write completes when it ends ('The storage state', at the
write side below). unlockRoot never releases under a publish either: during
one the release is owed to it; during another write (one made beside the
one writer) it releases at once (see unlockRoot).

The root lock is the format's inter-process protocol, the OS advisory lock
ProtoBase's root_lock takes on space.lock, so protoST and Python publishers
exclude each other. It belongs to the open file: tryLockRoot opens space.lock
per acquisition and unlockRoot closes it, as ProtoBase does; it is not
re-entrant (a second tryLockRoot while this storage holds it is
PBLockingError, ProtoBase's refusal).

The seams a test overrides to fail at a chosen step (crash-consistency tests
never kill a process): newSegmentId, _newSegmentWriter:version:, _syncDirectory,
_writeRootTemp:, _replaceRootFile, _log:, and PBSegmentWriter's append:, sync
and class-side _appendHeader:to:. The overlap tests of unlockRoot also
override _releaseBeside: and _releaseRootLock to run a step first
(tests/unit/store_unlock_beside.st).

Durability is ProtoBase's default mode, fsync."

Import from: 'protobase/errors'.
Import from: 'protobase/values'.
Import from: 'protobase/registry'.
Import from: 'protobase/codec'.
Import from: 'protobase/framing'.
Import from: 'protobase/format'.
Import from: 'uuid'.

"=== PBSegmentReader ========================================================"

"The read side of one segment file: its UUID (16 bytes), its open BinaryFile and
 its decoded header."
Object subclass: #PBSegmentReader instanceVariableNames: 'segment file header'.

"A reader of the segment aUUID (16 bytes) in the file aFileReference. A missing
 file is PBCorruptionError (a pointer names a segment that is not there), and so
 is a header that does not decode or whose UUID is not aUUID; a header version
 outside PBFormat readableVersions (2 to 8) is PBNotSupportedError. The file is closed on any refusal."
PBSegmentReader class >> segment: aUUID file: aFileReference
  | bytes file header ok |
  bytes := _PBFrame uuidBytes: aUUID.
  bytes isNil ifTrue: [
    ^ PBValidationError signal: 'PBSegmentReader: a segment UUID or 16 bytes was expected, not ' , aUUID printString].
  file := [self _openFile: aFileReference]
    on: FileSystemError do: [:e |
      (e isKindOf: FileDoesNotExist) ifTrue: [
        ^ PBCorruptionError signal: 'PBSegmentReader: the segment ' , bytes hex asLowercase , ' is missing'].
      ^ PBUnexpectedError signal: 'PBSegmentReader: cannot open the segment ' , bytes hex asLowercase , ': ' , e messageText].
  ok := false.
  [header := self _headerIn: file of: bytes.
   header segment = bytes ifFalse: [
     ^ PBCorruptionError signal: 'PBSegmentReader: the segment file ' , bytes hex asLowercase
       , '.seg has the header of the segment ' , header segmentHex].
   ok := true] ensure: [ok ifFalse: [file close]].
  ^ self basicNew _setSegment: bytes file: file header: header.

"The seam that opens a segment file for reading (tests override it)."
PBSegmentReader class >> _openFile: aFileReference
  ^ BinaryFile open: aFileReference options: #(#read).

"The PBSegmentHeader at the start of aBinaryFile, the segment aByteArray. Its
 refusals name the segment; a failure of the file system is PBUnexpectedError."
PBSegmentReader class >> _headerIn: aBinaryFile of: aByteArray
  | hex bytes |
  hex := aByteArray hex asLowercase.
  bytes := [aBinaryFile readAt: 0 size: PBSegmentHeader byteSize] on: FileSystemError do: [:e |
    ^ PBUnexpectedError signal: 'PBSegmentReader: cannot read the header of the segment ' , hex , ': ' , e messageText].
  ^ [PBSegmentHeader decode: bytes] on: PBDBError do: [:e |
    e class signal: e messageText , ' in the segment ' , hex].

PBSegmentReader >> _setSegment: aByteArray file: aBinaryFile header: aHeader
  "Runs once, on a fresh instance."
  segment isNil ifFalse: [^ PBUserError signal: 'PBSegmentReader is initialised once'].
  segment := aByteArray.
  file := aBinaryFile.
  header := aHeader.
  ^ self.

"The segment's UUID, 16 bytes."
PBSegmentReader >> segment
  ^ segment.

PBSegmentReader >> segmentHex
  ^ segment hex asLowercase.

"The PBSegmentHeader read when the reader opened."
PBSegmentReader >> header
  ^ header.

"The size of the segment file now (it may grow while a writer appends)."
PBSegmentReader >> size
  ^ file size.

"{ PBRecordHeader. payload } of the verified record at anOffset (from the start
 of the file). An offset inside the segment header, a truncated record, a bad
 magic, kind or CRC is PBCorruptionError."
PBSegmentReader >> recordAt: anOffset
  | where headerBytes recordHeader payload |
  ((_PBFrame isInt: anOffset) and: [anOffset >= 0]) ifFalse: [
    ^ PBValidationError signal: 'PBSegmentReader recordAt: an offset >= 0 was expected, not ' , anOffset printString].
  where := ' at ' , self segmentHex , ':' , anOffset printString.
  anOffset < PBSegmentHeader byteSize ifTrue: [^ PBCorruptionError signal: 'PBSegmentReader: no record' , where].
  headerBytes := file readAt: anOffset size: PBRecordHeader byteSize.
  headerBytes size < PBRecordHeader byteSize ifTrue: [
    ^ PBCorruptionError signal: 'PBSegmentReader: truncated record header' , where].
  recordHeader := [PBRecordHeader decode: headerBytes] on: PBCorruptionError do: [:e |
    ^ PBCorruptionError signal: e messageText , where].
  anOffset + PBRecordHeader byteSize + recordHeader length > file size ifTrue: [
    ^ PBCorruptionError signal: 'PBSegmentReader: truncated record payload' , where].
  payload := file readAt: anOffset + PBRecordHeader byteSize size: recordHeader length.
  payload := [recordHeader payloadIn: payload at: 1] on: PBCorruptionError do: [:e |
    ^ PBCorruptionError signal: e messageText , where].
  ^ { recordHeader. payload }.

"Every record from offset 26 to the end of the file, in order: an Array of
 { offset. PBRecordHeader. payload }. The walk of a complete segment, for the
 conformance runner and diagnostics, not a read path (see the module comment):
 a record that fails its checks, a torn tail or an append in progress included,
 is PBCorruptionError, since the walk never skips bytes. A tolerant walk for
 recovery tooling would be another selector."
PBSegmentReader >> records
  | out offset end |
  out := OrderedCollection new.
  offset := PBSegmentHeader byteSize.
  end := file size.
  [offset < end] whileTrue: [
    | record |
    record := self recordAt: offset.
    out add: { offset. record at: 1. record at: 2 }.
    offset := offset + PBRecordHeader byteSize + (record at: 1) length].
  ^ out asArray.

"Closes the file (idempotent)."
PBSegmentReader >> close
  file close.

PBSegmentReader >> isClosed
  ^ file isClosed.

PBSegmentReader >> printOn: aStream
  aStream nextPutAll: 'PBSegmentReader('; nextPutAll: self segmentHex; nextPut: $).

"=== PBSegmentWriter ========================================================"

"The write side of a segment a storage owns: its UUID (16 bytes), its
 BinaryFile (opened for writing only: reads go through a PBSegmentReader, as
 for any segment), dirty, an Atom over a Boolean, true while records were
 appended since the last sync, and end, an Atom over the size of the segment
 (the offset the next record starts at). Made only by PBFileStorage, whose
 write operations run one at a time."
Object subclass: #PBSegmentWriter instanceVariableNames: 'segment version file dirty end'.

"Creates the segment file aFileReference for the segment aByteArray (16
 bytes) of format 4: create:version:file:."
PBSegmentWriter class >> create: aByteArray file: aFileReference
  ^ self create: aByteArray version: PBFormat writeVersion file: aFileReference.

"Creates the segment file aFileReference for the segment aByteArray (16
 bytes) of the format version anInteger: #create #exclusive, so an existing
 file of that name is FileAlreadyExists and is left untouched; writes the
 header and syncs the file. A failure of the file system passes to the caller
 (PBFileStorage turns it into PBUnexpectedError); the file is closed on any
 failure."
PBSegmentWriter class >> create: aByteArray version: anInteger file: aFileReference
  | header file ok |
  header := PBSegmentHeader encodeSegment: aByteArray version: anInteger.
  file := self _openFile: aFileReference.
  ok := false.
  [self _appendHeader: header to: file.
   file sync.
   ok := true] ensure: [ok ifFalse: [file close]].
  ^ self basicNew _setSegment: aByteArray version: anInteger file: file.

"The seam that writes the segment header (tests override it to tear it)."
PBSegmentWriter class >> _appendHeader: aByteArray to: aBinaryFile
  aBinaryFile append: aByteArray.

"The seam that creates a segment file (tests override it)."
PBSegmentWriter class >> _openFile: aFileReference
  ^ BinaryFile open: aFileReference options: #(#write #create #exclusive).

PBSegmentWriter >> _setSegment: aByteArray version: anInteger file: aBinaryFile
  "Runs once, on a fresh instance."
  segment isNil ifFalse: [^ PBUserError signal: 'PBSegmentWriter is initialised once'].
  segment := aByteArray.
  version := anInteger.
  file := aBinaryFile.
  dirty := Atom on: false.
  end := Atom on: PBSegmentHeader byteSize.
  ^ self.

"The segment's UUID, 16 bytes."
PBSegmentWriter >> segment
  ^ segment.

PBSegmentWriter >> segmentHex
  ^ segment hex asLowercase.

"The format version of its header: the version of its first record (R151)."
PBSegmentWriter >> version
  ^ version.

"Appends aByteArray (one framed record) and answers the offset where it
 starts. A seam: tests override it to fail at a chosen record."
PBSegmentWriter >> append: aByteArray
  | offset |
  dirty value: true ifCurrent: false.
  offset := file append: aByteArray.
  end value: offset + aByteArray size ifCurrent: end value.
  ^ offset.

"The size of the segment: its header and the records appended."
PBSegmentWriter >> end
  ^ end value.

"Whether no record was appended yet (only the header is there)."
PBSegmentWriter >> holdsNoRecord
  ^ end value <= PBSegmentHeader byteSize.

"Makes every record appended so far durable (sync: data and metadata); does
 nothing when none was appended since the last sync. The flag is cleared
 before the sync, so a record appended meanwhile marks the segment dirty
 again. A seam: tests override it to fail."
PBSegmentWriter >> sync
  (dirty value: false ifCurrent: true) ifTrue: [file sync].

"Closes the file (idempotent)."
PBSegmentWriter >> close
  file close.

PBSegmentWriter >> isClosed
  ^ file isClosed.

PBSegmentWriter >> printOn: aStream
  aStream nextPutAll: 'PBSegmentWriter('; nextPutAll: self segmentHex; nextPut: $).

"=== PBFileStorage =========================================================="

"A space directory. directory is its FileReference and segmentMax the size cap
 of a segment; the others are Atom cells: readers over a PBFrozenDict (segment
 hex -> PBSegmentReader); state over the storage's state (see 'The storage
 state' at the write side): #idle, #closed, or an Array whose first element
 is #writing or #closeRequested and whose second is the token identifying the
 write operation in progress: { #writing. token } (pushAtom:, flushSegment),
 { #writing. token. #publish } (replaceRoot:), { #writing. token. #unlock }
 (unlockRoot's own release), a publish's state with #unlockOwed appended once
 unlockRoot owes it the release of the root lock, and, once a close is
 requested during a write, that write's state with #writing replaced by
 #closeRequested (the token and the rest of the state kept); writer over nil or the PBSegmentWriter of the segment receiving
 records; sealed over an Array of the segments rolled away from that are not
 synced yet; failed over nil or the text of the write failure that ended
 writing; rootLock over nil or the open BinaryFile of space.lock whose OS lock
 this storage holds; lastRootPush over nil or { pointer. payload } of the
 SpaceRoot record this storage pushed last (_checkRootRecordAt:)."
Object subclass: #PBFileStorage instanceVariableNames: 'directory segmentMax readers state writer sealed failed rootLock lastRootPush atomCache clusterMode writtenVersion'.

PBFileStorage class >> rootFileName
  ^ 'space.root'.

PBFileStorage class >> segmentSuffix
  ^ '.seg'.

PBFileStorage class >> rootTempFileName
  ^ 'space.root.tmp'.

PBFileStorage class >> lockFileName
  ^ 'space.lock'.

"The subdirectory that marks the space of a cluster node."
PBFileStorage class >> clusterDirectoryName
  ^ 'cluster'.

"ProtoBase's segment_max_bytes default: 256 MiB."
PBFileStorage class >> defaultSegmentMaxBytes
  ^ 256 * 1024 * 1024.

"The storage of the space directory aPath (a String or a FileReference), created
 when missing, with ProtoBase's default segment cap. The published root is
 validated (its record is read and checked) before the storage is answered."
PBFileStorage class >> path: aPath
  ^ self path: aPath segmentMaxBytes: self defaultSegmentMaxBytes.

"The number of records and the payload bytes the atom cache of a storage holds
 at most, by default (see _PBAtomCache): 20,000 records, and 64 MiB, the
 default byte bound of ProtoBase's storage cache (FileStorage cache_bytes)."
PBFileStorage class >> defaultAtomCacheEntries
  ^ 20000.

PBFileStorage class >> defaultAtomCacheBytes
  ^ 64 * 1024 * 1024.

"As path:, with an atom cache of at most anInteger records (0: none)."
PBFileStorage class >> path: aPath atomCacheEntries: anInteger
  ^ self path: aPath atomCacheEntries: anInteger atomCacheBytes: self defaultAtomCacheBytes.

"As path:, with an atom cache of at most anInteger records (0: none) and
 bytes of record payload."
PBFileStorage class >> path: aPath atomCacheEntries: anInteger atomCacheBytes: bytes
  ^ self path: aPath segmentMaxBytes: self defaultSegmentMaxBytes atomCacheEntries: anInteger atomCacheBytes: bytes.

"As path:, with segments rolled over before they exceed anInteger bytes (a
 single larger record gets a segment of its own). anInteger must exceed the
 size of a segment header and a record header (ProtoBase's check)."
PBFileStorage class >> path: aPath segmentMaxBytes: anInteger
  ^ self path: aPath segmentMaxBytes: anInteger atomCacheEntries: self defaultAtomCacheEntries.

"As path:segmentMaxBytes:, with an atom cache of at most cacheEntries records
 (an Integer >= 0; 0: no cache)."
PBFileStorage class >> path: aPath segmentMaxBytes: anInteger atomCacheEntries: cacheEntries
  ^ self path: aPath segmentMaxBytes: anInteger atomCacheEntries: cacheEntries atomCacheBytes: self defaultAtomCacheBytes.

"As path:segmentMaxBytes:, with an atom cache of at most cacheEntries records
 and cacheBytes bytes of record payload (Integers >= 0; either 0: no cache)."
PBFileStorage class >> path: aPath segmentMaxBytes: anInteger atomCacheEntries: cacheEntries atomCacheBytes: cacheBytes
  ^ self _path: aPath segmentMaxBytes: anInteger atomCacheEntries: cacheEntries atomCacheBytes: cacheBytes clusterMode: false.

"The storage of the space directory aPath in cluster mode (CC20): the storage a cluster node
 writes through its coordinator (PBObjectSpace storage:coordinator:). The directory may hold
 cluster/ (the nodes' acceptor logs, cluster/tier.st) and a SpaceRoot with a cluster_term;
 replaceRoot: publishes only a SpaceRoot that carries a cluster_term (isClusterMode). Every
 other check of path: stays. The mode is fixed when the storage opens."
PBFileStorage class >> clusterPath: aPath
  ^ self clusterPath: aPath segmentMaxBytes: self defaultSegmentMaxBytes.

"As clusterPath:, with segments rolled over before they exceed anInteger bytes."
PBFileStorage class >> clusterPath: aPath segmentMaxBytes: anInteger
  ^ self _path: aPath segmentMaxBytes: anInteger atomCacheEntries: self defaultAtomCacheEntries
    atomCacheBytes: self defaultAtomCacheBytes clusterMode: true.

"The storage of aPath, in cluster mode when aBoolean (clusterPath:), else a plain storage
 (path:), which refuses a directory holding cluster/."
PBFileStorage class >> _path: aPath segmentMaxBytes: anInteger atomCacheEntries: cacheEntries atomCacheBytes: cacheBytes clusterMode: aBoolean
  | dir storage ok |
  ((_PBFrame isInt: cacheEntries) and: [cacheEntries >= 0]) ifFalse: [
    ^ PBValidationError signal: 'PBFileStorage: atomCacheEntries must be an Integer >= 0, not ' , cacheEntries printString].
  ((_PBFrame isInt: cacheBytes) and: [cacheBytes >= 0]) ifFalse: [
    ^ PBValidationError signal: 'PBFileStorage: atomCacheBytes must be an Integer >= 0, not ' , cacheBytes printString].
  ((_PBFrame isInt: anInteger) and: [anInteger > (PBSegmentHeader byteSize + PBRecordHeader byteSize)]) ifFalse: [
    ^ PBValidationError signal: 'PBFileStorage: segmentMaxBytes must be an Integer greater than '
      , (PBSegmentHeader byteSize + PBRecordHeader byteSize) printString , ', not ' , anInteger printString].
  ((aPath isString and: [aPath isSymbol not and: [aPath notEmpty]]) or: [aPath isKindOf: FileReference]) ifFalse: [
    ^ PBValidationError signal: 'PBFileStorage path: a path was expected, not ' , aPath printString].
  dir := aPath isString ifTrue: [aPath asFileReference] ifFalse: [aPath].
  (dir exists and: [dir isDirectory not]) ifTrue: [
    ^ PBValidationError signal: 'PBFileStorage: ' , dir pathString , ' exists and is not a directory'].
  (aBoolean not and: [(dir / self clusterDirectoryName) exists]) ifTrue: [
    ^ PBNotSupportedError signal: 'PBFileStorage: ' , dir pathString
      , ' holds cluster/, the space of a cluster node: it is opened only with clusterPath:, by a cluster node'].
  [dir ensureCreateDirectory] on: FileSystemError do: [:e |
    ^ PBUnexpectedError signal: 'PBFileStorage: cannot create the space directory ' , dir pathString , ': ' , e messageText].
  storage := self basicNew _setDirectory: dir segmentMaxBytes: anInteger atomCacheEntries: cacheEntries
    atomCacheBytes: cacheBytes clusterMode: aBoolean.
  ok := false.
  [storage _validateRoot. ok := true] ensure: [ok ifFalse: [storage close]].
  ^ storage.

PBFileStorage >> _setDirectory: aFileReference segmentMaxBytes: anInteger atomCacheEntries: cacheEntries atomCacheBytes: cacheBytes clusterMode: aBoolean
  "Runs once, on a fresh instance."
  directory isNil ifFalse: [^ PBUserError signal: 'PBFileStorage is initialised once'].
  directory := aFileReference.
  clusterMode := aBoolean.
  segmentMax := anInteger.
  readers := Atom on: (PBFrozenDict withAssociations: #()).
  state := Atom on: #idle.
  writer := Atom on: nil.
  sealed := Atom on: #().
  failed := Atom on: nil.
  rootLock := Atom on: nil.
  lastRootPush := Atom on: nil.
  writtenVersion := Atom on: PBFormat writeVersion.
  atomCache := _PBAtomCache entries: cacheEntries bytes: cacheBytes.
  ^ self.

"The size cap of a segment (segmentMaxBytes)."
PBFileStorage >> segmentMaxBytes
  ^ segmentMax.

"The atom cache's bounds (atomCacheEntries, atomCacheBytes; 0: no cache), and
 the number of records and payload bytes it holds now."
PBFileStorage >> atomCacheEntries
  ^ atomCache capacity.

PBFileStorage >> atomCacheBytes
  ^ atomCache byteCapacity.

PBFileStorage >> atomCacheSize
  ^ atomCache size.

PBFileStorage >> atomCacheWeight
  ^ atomCache weight.

"The lookups the atom cache missed since this storage opened, nil when it has no cache (proto_db
 ObjectSpace.atom_cache_stats()['misses'], None without a cache)."
PBFileStorage >> atomCacheMisses
  ^ atomCache isEnabled ifTrue: [atomCache misses] ifFalse: [nil].

"Loads the record at aPointer into anAtom (PBAtom >> _loadedWithin:): the
 record as the atom cache holds it, or else decoded (loadAt:expecting:within:,
 expecting the tag the engine reads, PBAtom _tagOf:: a load can run under the
 space root, P-C), then checked against anAtom's class, which fills anAtom (PBAtom class >>
 _load:at:into:), on every load, cached or not; answers anAtom's memo. A cached
 record is rebuilt with new stubs for its references (_pbOwnValues:), so every
 load answers references of its own, unloaded, as a decode does. A decoded
 record is cached unless its state holds a reference inside a container; a record
 with parents is cached with them (_pbCacheState:...parents:). A
 closed storage answers PBClosedError, cached or not."
PBFileStorage >> _pbLoad: aPointer into: anAtom within: aChain
  | cls entry decoded installed |
  self _checkOpen.
  cls := anAtom class.
  entry := atomCache entryAt: aPointer class: cls.
  entry isNil ifFalse: [
    installed := cls _load: ((entry at: 4) _pbCachedEnvelopeOf: cls oid: (entry at: 3) weight: (entry at: 5) in: self)
      at: aPointer into: anAtom.
    self _checkOpen.
    ^ installed].
  decoded := self loadAt: aPointer expecting: (PBAtom _tagOf: anAtom) within: aChain.
  installed := cls _load: decoded at: aPointer into: anAtom.
  ((cls == PBOpaqueAtom or: [cls inheritsFrom: PBOpaqueAtom]) not and: [decoded state _pbHoldsNestedReference not]) ifTrue: [
    self _pbCacheState: decoded state oid: decoded oid tag: decoded tag weight: decoded payloadSize
      parents: decoded parents at: aPointer class: cls].
  ^ installed.

"A save wrote anAtom's record, of the state aState, at aPointer, with the writer
 tag aTag and a payload of anInteger bytes, and its place won the atom's saved
 publication (_pushAtom:saving:state:, just before): the atom cache keeps the
 record as a decode of it would give it, built from aState (PBAtom >>
 _pbCacheableState:) with each atom replaced by a new stub (_pbCacheState:, one
 stub per reference), never anAtom itself, so nothing a transaction loaded
 stays reachable from the cache. Weighed by the payload size. Nothing is
 cached when the state holds a reference inside a container."
PBFileStorage >> _cacheSaved: anAtom state: aState at: aPointer tag: aTag size: anInteger
  | stored |
  atomCache isEnabled ifFalse: [^ self].
  stored := anAtom _pbCacheableState: aState.
  stored isNil ifTrue: [^ self].
  self _pbCacheState: stored oid: anAtom oid tag: aTag weight: anInteger parents: anAtom _persistedParents
    at: aPointer class: anAtom class.

"Caches the record at aPointer for aClass, whose decoded state is aState (no
 reference inside a container), oid anOid and tag aTag, weighing anInteger
 payload bytes, as an atom of aClass keeps it (_PBAtomCache): its oid and its
 values when the atom keeps them as its slots (_PBRecordShape keepsState:),
 else its envelope. The references are new stubs of this storage
 (_pbOwnValues:), so the cache shares no stub with a reader. Nothing is cached
 when the storage is closed or failed. A close or a failure that empties the
 cache while the insertion runs is seen after it, and the cache emptied again,
 so no entry outlives a close or a failure."
PBFileStorage >> _pbCacheState: aState oid: anOid tag: aTag weight: anInteger parents: aTupleOrNil at: aPointer class: aClass
  | values record ownParents |
  (atomCache isEnabled and: [self isClosed not and: [self isFailed not]]) ifFalse: [^ self].
  values := self _pbOwnValues: aState _values.
  ownParents := self _pbOwnParents: aTupleOrNil.
  record := (aTupleOrNil isNil and: [aClass _recordShape keepsState: aState])
    ifTrue: [values]
    ifFalse: [PBAtomEnvelope basicNew _setTag: aTag oid: anOid state: (aState _withValues: values) slots: nil
      size: anInteger parents: ownParents].
  atomCache at: aPointer class: aClass put: record oid: anOid weight: (anInteger ifNil: [0]).
  (self isClosed or: [self isFailed]) ifTrue: [atomCache clear].

"A record the atom cache holds (_PBAtomCache) as the envelope a load of it
 checks for aClass, with new stubs of aStorage for its references
 (PBFileStorage >> _pbOwnValues:): a cached envelope (a record an atom keeps
 as its envelope) is copied; cached values (a record an atom of aClass keeps
 as its slots, of the oid anOid, weighing anInteger bytes) make a state on
 aClass's shape over them. The tag of such a rebuilt envelope is nil: the
 load of a record kept as slots reads the oid and the state only."
PBAtomEnvelope >> _pbCachedEnvelopeOf: aClass oid: anOid weight: anInteger in: aStorage
  | own ownParents |
  own := aStorage _pbOwnValues: state _values.
  ownParents := aStorage _pbOwnParents: parents.
  (own == state _values and: [ownParents == parents]) ifTrue: [^ self].
  ^ PBAtomEnvelope basicNew _setTag: tag oid: oid state: (state _withValues: own) slots: nil size: size
    parents: ownParents.

Array >> _pbCachedEnvelopeOf: aClass oid: anOid weight: anInteger in: aStorage
  ^ PBAtomEnvelope basicNew _setTag: nil oid: anOid
    state: (aClass _recordShape _pbStateOver: (aStorage _pbOwnValues: self)) slots: nil size: anInteger.

"The values of a record kept as slots are a state's values, a ValueSequence (Task 13c fix round 2), as an Array's."
ValueSequence >> _pbCachedEnvelopeOf: aClass oid: anOid weight: anInteger in: aStorage
  ^ PBAtomEnvelope basicNew _setTag: nil oid: anOid
    state: (aClass _recordShape _pbStateOver: (aStorage _pbOwnValues: self)) slots: nil size: anInteger.

"anArray, values of a record whose state holds no reference inside a
 container, with a new stub of this storage for each reference: a copy that
 shares every value but the stubs, which belong to the one load that answers
 it (a stub loaded by one reader never shows loaded to another, and a cached
 record never keeps a reader's graph loaded). Values with no reference are
 answered as they are."
PBFileStorage >> _pbOwnValues: anArray
  | values |
  values := nil.
  1 to: anArray size do: [:i |
    | v |
    v := anArray at: i.
    v _pbReferenceKind = 1 ifTrue: [
      "A state's values are a ValueSequence (Task 13c fix round 2): the new stubs go into an Array of this load's
       own, which the state it makes takes as a ValueSequence."
      values isNil ifTrue: [values := anArray asArray copy].
      values at: i put: (v _pbStubIn: self)]].
  values isNil ifTrue: [^ anArray].
  ^ values.

"aTupleOrNil, the parents of a record (a PBTuple of registry names and atoms), with a new stub of this
 storage for each atom, as _pbOwnValues: does for a state: the parents are references, so a load answers
 parents of its own, unloaded (a parent loaded by one reader never shows loaded to another). nil, and a
 tuple of names only, are answered as they are."
PBFileStorage >> _pbOwnParents: aTupleOrNil
  | items own |
  aTupleOrNil isNil ifTrue: [^ nil].
  items := aTupleOrNil asArray.
  own := self _pbOwnValues: items.
  ^ own == items ifTrue: [aTupleOrNil] ifFalse: [PBTuple withAll: own].

"The kind of the storage state: #idle, #writing, #closeRequested or #closed."
PBFileStorage >> _stateKind
  | s |
  s := state value.
  ^ s isArray ifTrue: [s first] ifFalse: [s].

"The space directory, a FileReference."
PBFileStorage >> directory
  ^ directory.

"Whether the storage is closed, or closing: a close requested during a write
 is completed by that write when it ends, and no new operation starts
 meanwhile."
PBFileStorage >> isClosed
  | kind |
  kind := self _stateKind.
  ^ kind == #closed or: [kind == #closeRequested].

PBFileStorage >> _checkOpen
  self isClosed ifTrue: [^ PBClosedError signal: 'PBFileStorage: the storage is closed'].

"The root record the root file holds now (written by any process), or nil when
 the space has none. A corrupt root is PBCorruptionError."
PBFileStorage >> readRoot
  | file bytes |
  self _checkOpen.
  file := directory / self class rootFileName.
  bytes := [file binaryContents] on: FileSystemError do: [:e |
    (e isKindOf: FileDoesNotExist) ifTrue: [^ nil].
    ^ PBUnexpectedError signal: 'PBFileStorage: cannot read ' , file pathString , ': ' , e messageText].
  ^ PBRootRecord decode: bytes.

PBFileStorage >> _validateRoot
  | root |
  root := self readRoot.
  root isNil ifFalse: [self recordAt: root pointer].

"{ PBRecordHeader. payload } of the verified record at aPointer, of any kind."
PBFileStorage >> recordAt: aPointer
  | reader |
  (aPointer isKindOf: PBAtomPointer) ifFalse: [
    ^ PBValidationError signal: 'PBFileStorage: a PBAtomPointer was expected, not ' , aPointer printString].
  self _checkOpen.
  reader := self _readerFor: aPointer segmentBytes.
  ^ self _whileOpen: [reader recordAt: aPointer offset].

"The PBAtomEnvelope of the ATOM record at aPointer, read through a reference
 tagged aTag: the record must be an ATOM (a BLOB is PBCorruptionError) and its
 envelope must pass PBAtomEnvelope decode:expecting:resolver:, with this
 storage resolving its references (refTo:offset:tag:)."
PBFileStorage >> loadAt: aPointer expecting: aTag
  ^ self loadAt: aPointer expecting: aTag within: { aPointer }.

"As loadAt:expecting:, as part of decoding the records whose pointers aChain
 lists (aPointer last; PBAtom >> _loadedWithin:): the references are
 resolved by a _PBLoadResolver that loads map keys within that chain."
PBFileStorage >> loadAt: aPointer expecting: aTag within: aChain
  | record |
  record := self recordAt: aPointer.
  (record at: 1) isAtom ifFalse: [
    ^ PBCorruptionError signal: 'PBFileStorage: the record at ' , aPointer printString , ' is a BLOB, not an ATOM'].
  ^ PBAtomEnvelope decode: (record at: 2) at: aPointer expecting: aTag
    resolver: (_PBLoadResolver storage: self chain: aChain).

"The resolver of PBCodec fromWire:resolver: (Task 7): the reference to the
 record at offset anOffset of the segment aSegmentBytes, of the type aTag, is an
 unloaded atom of that type's class (PBTypeRegistry unloadedAtomFor:at:storage:),
 which loads its record through this storage on first use."
PBFileStorage >> refTo: aSegmentBytes offset: anOffset tag: aTag
  ^ PBTypeRegistry unloadedAtomFor: aTag
    at: (PBAtomPointer segment: aSegmentBytes offset: anOffset)
    storage: self.

"=== PBFileStorage, write side ==============================================

 The storage state (an Atom, changed only by compare-and-swap; no lock, no
 wait). A write operation (pushAtom:, flushSegment, replaceRoot:, and the
 release of unlockRoot) moves it from #idle to { #writing. token }, its own
 token, and back when it ends; one that finds another state is refused at once
 (PBUserError while a write is in progress, PBClosedError once closed). close
 moves #idle to #closed and releases everything itself (readers, segments, the
 root lock); during a write it only replaces #writing with #closeRequested,
 keeping the token and the rest of the write's state, and returns (a
 publish's state is { #writing. token. #publish }, unlockRoot's release
 { #writing. token. #unlock }, and { ... #unlockOwed } once unlockRoot owes a
 publish the release of the root lock): the release is owed by the write,
 which performs it when it ends (the last one out closes). So the root lock
 is never released under a write, and no other writer can take it and write space.root.tmp while this
 storage still renames it. A write stops with PBClosedError at the checks
 before its append and before its rename (a publish then renames nothing);
 past the rename a publish completes and is reported. The token identifies the
 write operation, not an actor: protoST has no actor identity, so the root
 lock, like the writes, belongs to the storage; one actor (the space's
 round runner, through its publisher) makes its writes."

"Saves anAtom into this storage, with every atom it refers to that is not
 saved yet, dependents first (PBAtom >> _saveInto:), and answers its
 PBAtomPointer. An atom saved here already answers its pointer and writes
 nothing; one that belongs to another storage is PBUserError (PBAtom >> _pointerIn:)."
PBFileStorage >> save: anAtom
  (anAtom isClassObject not and: [anAtom isKindOf: PBAtom]) ifFalse: [
    ^ PBValidationError signal: 'PBFileStorage save: a PBAtom was expected, not ' , anAtom printString].
  ^ anAtom _saveInto: self.

"Appends the ATOM record of anEnvelope to the segment receiving records
 (created by the first push, and again on each rollover) and answers its
 PBAtomPointer, valid for the life of the storage. The record is not durable
 until flushSegment (or replaceRoot:) syncs it."
PBFileStorage >> pushAtom: anEnvelope
  ^ self _pushAtom: anEnvelope saving: nil state: nil.

"The push of every record (pushAtom:, and the save of an atom, PBAtom >>
 _push:into:): appends the ATOM record of anEnvelope as pushAtom: says and
 answers its PBAtomPointer. When anAtomOrNil is an atom, the record is its
 save, of the state aStateOrNil: once the record is appended, the atom's place
 is published (PBAtom >> _publishPlaceAt:in:), and only the save whose place
 won that publication inserts the record into the atom cache
 (_cacheSaved:state:at:tag:size:), with the pointer, the writer tag and the
 payload size this push holds. The order is push, place, publication, cache;
 a lost publication caches nothing. Every write through this storage runs
 here: a subclass that observes or gates the records written overrides this
 method."
PBFileStorage >> _pushAtom: anEnvelope saving: anAtomOrNil state: aStateOrNil
  | record payload version tag ptr |
  (anEnvelope isKindOf: PBAtomEnvelope) ifFalse: [
    ^ PBValidationError signal: 'PBFileStorage pushAtom: a PBAtomEnvelope was expected, not ' , anEnvelope printString].
  payload := anEnvelope encode.
  version := anEnvelope formatVersion.
  tag := anEnvelope tag.
  record := PBRecordHeader encodeKind: PBRecordHeader atomKind payload: payload.
  ptr := self _writeOperation: [
    | w offset appended |
    self _stopIfCloseRequested: 'before choosing the segment'.
    w := self _segmentFor: record size version: version.
    self _stopIfCloseRequested: 'before appending a record'.
    offset := self _write: [w append: record] what: 'appending a record to the segment ' , w segmentHex.
    appended := PBAtomPointer segment: w segment offset: offset.
    "What replaceRoot: needs of a SpaceRoot's push (_checkRootRecordAt:): its
     pointer and payload. No other push keeps anything past this method."
    tag = self class _spaceRootWriterTag ifTrue: [
      lastRootPush swap: [:previous | { appended. payload }]].
    appended].
  anAtomOrNil isNil ifFalse: [
    (anAtomOrNil _publishPlaceAt: ptr in: self) ifTrue: [
      self _cacheSaved: anAtomOrNil state: aStateOrNil at: ptr tag: tag size: payload size]].
  ^ ptr.

"Makes every record pushed so far durable: syncs every segment written since
 its last sync (nothing to do before the first push)."
PBFileStorage >> flushSegment
  self _writeOperation: [self _syncSegments].

"The UUID (16 bytes) of the segment receiving records, or nil before the first
 push (ProtoBase current_segment)."
PBFileStorage >> currentSegment
  | w |
  w := writer value.
  ^ w isNil ifTrue: [nil] ifFalse: [w segment].

"The UUID a new owned segment is named by: a fresh version-4 UUID. A seam,
 overridden only by tests that inject a name."
PBFileStorage >> newSegmentId
  ^ UUID new.

"Takes the root lock without waiting: true when this storage now holds it,
 false when another holder (a process, or another storage of this process)
 has it. The lock is the OS lock on space.lock, opened #(#read #write
 #create) for this acquisition and closed when it is released. Not
 re-entrant: PBLockingError when this storage holds it already."
PBFileStorage >> tryLockRoot
  | lockFile file took |
  self _checkOpen.
  rootLock value isNil ifFalse: [
    "A lock whose release is owed to the publish in progress (unlockRoot) is
     that publish's until it ends: another holder, not a re-entry."
    (self _unlockOwed and: [rootLock value notNil]) ifTrue: [^ false].
    ^ PBLockingError signal: 'PBFileStorage tryLockRoot: this storage holds the root lock already (it is not re-entrant)'].
  lockFile := directory / self class lockFileName.
  file := [BinaryFile open: lockFile options: #(#read #write #create)] on: FileSystemError do: [:e |
    ^ PBUnexpectedError signal: 'PBFileStorage: cannot open ' , lockFile pathString , ': ' , e messageText].
  took := [file tryLock] on: Error do: [:e |
    file close.
    ^ PBUnexpectedError signal: 'PBFileStorage: cannot lock ' , lockFile pathString , ': ' , e messageText].
  took ifFalse: [file close. ^ false].
  (rootLock value: file ifCurrent: nil) ifFalse: [
    "Another actor of this storage installed a lock file meanwhile: the OS lock
     excludes a second holder, so that one is not held; release ours."
    file close.
    ^ PBLockingError signal: 'PBFileStorage tryLockRoot: another tryLockRoot of this storage ran at the same time'].
  self isClosed ifTrue: [
    "A close that released before this install missed the lock: release it
     here once the close is complete (a requested close releases it when its
     write ends)."
    self _stateKind == #closed ifTrue: [self _releaseRootLock].
    ^ PBClosedError signal: 'PBFileStorage: the storage is closed'].
  ^ true.

"Releases the root lock, best effort: it never signals, and answers whether
 it released it. It never releases under a publish (replaceRoot:): the lock
 covers the whole publish, so during one the release is owed to it and it
 performs the release when it ends (logged; false). During a write that is
 not a publish (pushAtom:, flushSegment: one made beside the storage's one
 writer, a contract violation, since that writer is the one that calls
 unlockRoot) the lock is released at once (logged; true): such a write never
 touches space.root, and a caller that retries (the cluster persister) must
 never retry while this storage still holds the lock of its failed attempt
 (the maintainer's decision of Dec 2026: the refusal is a stderr message
 only, and the lock is released before the retry). Before, a write in progress
 refused the release and the lock was kept for the life of the storage. On a
 closed storage it answers false silently: the close released the lock (the
 pattern [replaceRoot: r] ensure: [unlockRoot] meets this when a close was
 completed by the publish). A failure to unlock or to close space.lock, or a
 call on an open storage while the lock is not held, is written to stderr
 (closing the file releases the OS lock in any case). Like the lock, unlockRoot
 belongs to the storage, not to an actor (protoST has no actor identity), so
 the caller's contract is to call it from the actor that took the lock
 (tryLockRoot): the space's round runner, through its publisher or the
 cluster tier's persist:. A call from any other actor releases a lock it does
 not own; unlockRoot cannot detect it. A second unlockRoot while one is
 releasing answers false (logged)."
PBFileStorage >> unlockRoot
  | s mine file released |
  mine := { #writing. Object new. #unlock }.
  "The answer follows from one reading of the state, retried when a
   compare-and-swap is lost to another change of it (Task 17 review, round 3):
   idle is swapped for this call's write mark and the lock released under it;
   a publish in progress is marked to owe the release; another write in
   progress releases at once (_releaseBeside:); closed or a close requested
   answers false silently."
  [s := state value.
   s == #idle ifTrue: [
     (state value: mine ifCurrent: s) ifTrue: [
       [released := rootLock value isNil
           ifTrue: [self _log: 'unlockRoot: the root lock is not held by this storage'. false]
           ifFalse: [self _releaseRootLock. true]]
         ensure: [self _endWrite: mine].
       ^ released]].
   (s isArray and: [s first == #writing]) ifTrue: [
     (self _isPublish: s)
       ifTrue: [
         (s includes: #unlockOwed) ifTrue: [^ false].
         rootLock value isNil ifTrue: [
           self _log: 'unlockRoot: the root lock is not held by this storage'.
           ^ false].
         (state value: (s copyWith: #unlockOwed) ifCurrent: s) ifTrue: [
           self _log: 'unlockRoot during a publish: a write is in progress on this storage; the root lock is released when it ends'.
           ^ false]]
       ifFalse: [
         (s size >= 3 and: [(s at: 3) == #unlock]) ifTrue: [
           self _log: 'unlockRoot: another unlockRoot of this storage is releasing the root lock'.
           ^ false].
         file := rootLock value.
         file isNil ifTrue: [
           self _log: 'unlockRoot: the root lock is not held by this storage'.
           ^ false].
         (self _releaseBeside: file) ifTrue: [
           self _log: 'unlockRoot: a write is in progress on this storage, made beside its one writer; the root lock is released'.
           ^ true]]].
   (s == #idle or: [s isArray and: [s first == #writing]]) ifFalse: [
     "Closed, or a close requested: the close releases the lock."
     ^ false].
   true] whileTrue.

"Releases the root lock aFile while a write that is not a publish is in
 progress; true once released, false when the caller must read the state
 again. The lock is taken from its cell first (a publish that starts after it
 finds no lock and is refused before it writes), then the state is read
 again: a publish that started before could have passed its lock check, so the
 lock is put back and the caller defers the release to that publish. Both
 steps are compare-and-swaps, so a publish either sees the lock gone or is
 seen here; the OS lock is released only when no publish can be under it.
 Putting the lock back cannot lose to another install: tryLockRoot installs
 only a file whose OS lock it took, which aFile still holds meanwhile."
PBFileStorage >> _releaseBeside: aFile
  | s |
  (rootLock value: nil ifCurrent: aFile) ifFalse: [^ false].
  s := state value.
  (s isArray and: [self _isPublish: s]) ifTrue: [
    rootLock value: aFile ifCurrent: nil.
    "A close completed meanwhile released nothing (the cell was empty): release here."
    self _stateKind == #closed ifTrue: [self _releaseRootLock].
    ^ false].
  [aFile unlock] on: Error do: [:e | self _log: 'unlocking ' , self class lockFileName , ' failed: ' , e messageText].
  [aFile close] on: Error do: [:e | self _log: 'closing ' , self class lockFileName , ' failed: ' , e messageText].
  ^ true.

"Whether the write state aState is a publish's (replaceRoot:)."
PBFileStorage >> _isPublish: aState
  ^ aState size >= 3 and: [(aState at: 3) == #publish].

PBFileStorage >> _releaseRootLock
  | file |
  [file := rootLock value.
   file isNil ifTrue: [^ self].
   rootLock value: nil ifCurrent: file] whileFalse.
  [file unlock] on: Error do: [:e | self _log: 'unlocking ' , self class lockFileName , ' failed: ' , e messageText].
  [file close] on: Error do: [:e | self _log: 'closing ' , self class lockFileName , ' failed: ' , e messageText].

"Whether the release of the root lock is owed to the write in progress."
PBFileStorage >> _unlockOwed
  | s |
  s := state value.
  ^ s isArray and: [s first == #writing and: [s includes: #unlockOwed]].

"Whether this storage holds the root lock now."
PBFileStorage >> holdsRootLock
  ^ rootLock value notNil.

"aString on stderr, prefixed with the storage; never signals. A seam: tests
 capture it."
PBFileStorage >> _log: aString
  [Stdio stderr nextPutAll: self printString , ': ' , aString; lf; flush] on: Error do: [:e | nil].

"Whether the space belongs to a cluster: its directory holds cluster/, or the
 SpaceRoot of its current root carries a cluster_term (not nil)."
PBFileStorage >> isCluster
  self _checkOpen.
  ^ (self _clusterReasonAt: self readRoot) notNil.

"Whether the storage was opened in cluster mode (clusterPath:): fixed for its life."
PBFileStorage >> isClusterMode
  ^ clusterMode.

"The cluster_term of the SpaceRoot at aPointer, nil when it has none. Its state is the atom
 cache's when it holds the record (decoded or written by this storage, so a decode by
 loadAt:expecting: would answer that state), else the record decoded by loadAt:expecting:."
PBFileStorage >> _clusterTermAt: aPointer
  | entry |
  entry := atomCache entryAt: aPointer class: PBSpaceRoot.
  ^ (entry isNil
    ifTrue: [self loadAt: aPointer expecting: self class spaceRootTag]
    ifFalse: [(entry at: 4) _pbCachedEnvelopeOf: PBSpaceRoot oid: (entry at: 3) weight: (entry at: 5) in: self])
      state at: 'cluster_term' ifAbsent: [nil].

"Why the space is a cluster node's, with the root record aRootRecord current
 (nil: none), or nil when it is not. The SpaceRoot's state is the atom cache's
 when it holds the record (decoded or written by this storage, so a decode by
 loadAt:expecting: would answer that state), else the record decoded by
 loadAt:expecting:, as before: no class check of PBSpaceRoot is added, so a
 malformed SpaceRoot is reported as it was."
PBFileStorage >> _clusterReasonAt: aRootRecord
  | term |
  (directory / self class clusterDirectoryName) exists ifTrue: [
    ^ 'its directory holds ' , self class clusterDirectoryName , '/'].
  aRootRecord isNil ifTrue: [^ nil].
  term := self _clusterTermAt: aRootRecord pointer.
  term isNil ifTrue: [^ nil].
  ^ 'its SpaceRoot at ' , aRootRecord pointer printString , ' carries the cluster_term ' , term printString.

"Refuses (PBCorruptionError) a pointer that is not a valid SpaceRoot record
 (replaceRoot:). The SpaceRoot this storage pushed last (lastRootPush, which
 only the push of a SpaceRoot record swaps: a record pushed after it does not
 change it) is checked by reading it back, its framing and CRC verified
 (PBSegmentReader >> recordAt:, ProtoBase publish_root's _fetch_record), and
 comparing its payload with the bytes encoded from its envelope. Those bytes passed every check a decode makes
 (PBAtomEnvelope >> encode: the attribute names, each value as a writer must
 write it, the tag in its canonical form, a 16-byte oid, the map t, oid, s),
 so a decode of them could only refuse what the disk changed, which the CRC
 and the comparison catch. Any other pointer is decoded in full as a
 SpaceRoot (loadAt:expecting:)."
PBFileStorage >> _checkRootRecordAt: aPointer
  | last record |
  last := lastRootPush value.
  (last notNil and: [(last at: 1) = aPointer])
    ifFalse: [^ self loadAt: aPointer expecting: self class spaceRootTag].
  record := self recordAt: aPointer.
  ((record at: 1) isAtom and: [(record at: 2) = (last at: 2)]) ifFalse: [
    ^ PBCorruptionError signal: 'PBFileStorage: the record at ' , aPointer printString
      , ' does not hold the bytes of the SpaceRoot written there'].
  ^ self.

"The tag a writer puts in a SpaceRoot record (PBTypeRegistry writerTag:)."
PBFileStorage class >> _spaceRootWriterTag
  ^ PBTypeRegistry writerTag: self spaceRootTag.

"The tag of the SpaceRoot records a root record points to."
PBFileStorage class >> spaceRootTag
  ^ PBTypeRegistry aliasOf: 'proto_db.transactions.SpaceRoot'.

"Publishes aPBRootRecord as the space's root and answers it (see the module
 comment for the order of the steps). Its epoch is the epoch of the root the
 commit was validated against and built on, plus one (1 for a space that had
 none). The publisher (publisher.st) reads that root under the root lock and
 validates every read against it, as ProtoBase's _standalone_round, so a root
 that moved since the transaction started is validated, never overwritten. A
 writer that publishes without such a validation must take the epoch of the
 root it built on, read before its changes, and never a root read again under
 the lock, which would pass this check and overwrite a newer commit. Under the
 lock this check only catches a writer that ignores the lock (format spec,
 minimal writer, step 5). Needs the root lock (PBUserError). Refused, with
 nothing written: a pointer that is not a valid SpaceRoot record
 (PBCorruptionError), an epoch other than the current one plus one
 (PBConflictError), a cluster node's space (PBNotSupportedError), a record
 whose version is below the current root's (PBValidationError: the upgrade is
 one-way, rc6 R63 and format.py:246-262; checked under the lock on the root
 read there, so it does not depend on every caller computing the version
 first). A current root of a version this code does not read is refused by
 readRoot (PBNotSupportedError); every readable version is written (phase 4,
 Task 17, pre-flight F6)."
PBFileStorage >> replaceRoot: aPBRootRecord
  (aPBRootRecord isKindOf: PBRootRecord) ifFalse: [
    ^ PBValidationError signal: 'PBFileStorage replaceRoot: a PBRootRecord was expected, not ' , aPBRootRecord printString].
  ^ self _writeOperation: [
    | current expected reason |
    rootLock value isNil ifTrue: [
      ^ PBUserError signal: 'PBFileStorage replaceRoot: needs the root lock (tryLockRoot)'].
    self _syncSegments.
    self _checkRootRecordAt: aPBRootRecord pointer.
    clusterMode ifTrue: [
      (self _clusterTermAt: aPBRootRecord pointer) isNil ifTrue: [
        ^ PBValidationError signal: 'PBFileStorage replaceRoot: a cluster-mode storage publishes only a SpaceRoot with a cluster_term, and the one at '
          , aPBRootRecord pointer printString , ' has none']].
    current := self readRoot.
    (current notNil and: [aPBRootRecord version < current version]) ifTrue: [
      ^ PBValidationError signal: 'PBFileStorage replaceRoot: the root record is version ' , aPBRootRecord version printString
        , ', below the current root''s version ' , current version printString , ': a root is never lower than the root it replaces'].
    expected := current isNil ifTrue: [1] ifFalse: [current epoch + 1].
    aPBRootRecord epoch = expected ifFalse: [
      ^ PBConflictError signal: 'PBFileStorage replaceRoot: the root epoch is '
        , (current isNil ifTrue: ['none'] ifFalse: [current epoch printString])
        , ', so a commit built on it publishes epoch ' , expected printString , ', not '
        , aPBRootRecord epoch printString , ': the commit was built on another root'].
    clusterMode ifFalse: [
      reason := self _clusterReasonAt: current.
      reason isNil ifFalse: [
        ^ PBNotSupportedError signal: 'PBFileStorage: ' , directory pathString , ' is the space of a cluster node ('
          , reason , '): it is written only through the cluster (PBFileStorage clusterPath: and a coordinator)']].
    self _write: [self _writeRootTemp: aPBRootRecord encode]
      what: 'writing ' , self class rootTempFileName.
    self _stopIfCloseRequested: 'before replacing ' , self class rootFileName , ': nothing was published'.
    self _write: [self _replaceRootFile]
      what: 'replacing ' , self class rootFileName.
    self _write: [self _syncDirectory]
      what: 'syncing the space directory after replacing ' , self class rootFileName.
    aPBRootRecord] publish: true.

"The writer of the segment that receives a record of aSize bytes and of the
 format version anInteger. The first one is created on first use; a segment of
 a lower version (rc6 ruling R151: a segment's version is the version of its
 first record), or one that holds a record and would exceed the cap with this
 one, is sealed (kept until its next sync) and a new segment started at
 anInteger, as ProtoBase's _reserve. Runs inside a write operation."
PBFileStorage >> _segmentFor: aSize version: anInteger
  | w |
  w := writer value.
  (w notNil and: [w version < anInteger or: [w holdsNoRecord not and: [w end + aSize > segmentMax]]]) ifTrue: [
    self _seal: w.
    w := nil].
  w isNil ifTrue: [w := self _startSegment: anInteger].
  ^ w.

"The highest segment version this storage instance wrote (writeVersion before any segment of a later
 one): the root a publish writes is never below it (PBFormat rootVersionOver:, rc6 written_version)."
PBFileStorage >> writtenVersion
  ^ writtenVersion value.

"The engine's read of writtenVersion (the publisher's and the round's, R63). A storage is a PBFileStorage or a
 subclass; a test's stub that writes no segment defines its own _pbWrittenVersion answering PBFormat writeVersion
 (ledger line 58: no extension of Object)."
PBFileStorage >> _pbWrittenVersion
  ^ writtenVersion value.

"Moves aWriter, the segment receiving records, to the sealed segments: it is
 never written again, and is synced and closed by the next sync."
PBFileStorage >> _seal: aWriter
  | list |
  writer value: nil ifCurrent: aWriter.
  [list := sealed value.
   sealed value: (list copyWith: aWriter) ifCurrent: list] whileFalse.

"Creates a new owned segment of the format version aVersion (named by
 newSegmentId): the file, its header and
 sync, then one sync of the directory, so the new name is durable before any
 root can reference it. Runs inside a write operation."
PBFileStorage >> _startSegment: aVersion
  | w id hex |
  id := _PBFrame uuidBytes: self newSegmentId.
  id isNil ifTrue: [^ PBUserError signal: 'PBFileStorage newSegmentId must answer a UUID'].
  hex := id hex asLowercase.
  self _stopIfCloseRequested: 'before creating the segment ' , hex.
  w := self _write: [self _newSegmentWriter: id version: aVersion] what: 'creating the segment ' , hex.
  writer value: w ifCurrent: nil.
  writtenVersion swap: [:highest | highest max: aVersion].
  self _write: [self _syncDirectory] what: 'syncing the space directory after creating the segment ' , hex.
  ^ w.

"The seam that creates the writer of the owned segment aByteArray."
PBFileStorage >> _newSegmentWriter: aByteArray version: anInteger
  ^ PBSegmentWriter create: aByteArray version: anInteger file: (self _segmentFile: aByteArray).

"Syncs every segment written since its last sync (ProtoBase: seg.synced <
 seg.written): the sealed ones first, each closed once synced, then the one
 receiving records."
PBFileStorage >> _syncSegments
  | list w |
  [(list := sealed value) isEmpty] whileFalse: [
    | first |
    first := list first.
    self _write: [first sync] what: 'syncing the segment ' , first segmentHex.
    sealed value: (list copyFrom: 2 to: list size) ifCurrent: list.
    first close].
  w := writer value.
  w isNil ifTrue: [^ self].
  self _write: [w sync] what: 'syncing the segment ' , w segmentHex.

"The seam that makes the space directory's entries durable."
PBFileStorage >> _syncDirectory
  FileSystem syncDirectory: directory.

"The seam that writes aByteArray to space.root.tmp (created or emptied) and
 syncs it."
PBFileStorage >> _writeRootTemp: aByteArray
  | file |
  file := BinaryFile open: directory / self class rootTempFileName options: #(#write #create #truncate).
  [file writeAt: 0 bytes: aByteArray.
   file sync] ensure: [file close].

"The seam that renames space.root.tmp over space.root, atomically."
PBFileStorage >> _replaceRootFile
  FileSystem replace: directory / self class rootTempFileName with: directory / self class rootFileName.

PBFileStorage >> _checkWritable
  self _checkOpen.
  self _checkNotFailed.

PBFileStorage >> _checkNotFailed
  | reason |
  reason := failed value.
  reason isNil ifFalse: [
    ^ PBUnexpectedError signal: 'PBFileStorage: an earlier write to ' , directory pathString , ' failed (' , reason
      , '): this storage accepts no more writes; open a new storage'].

"aBlock's value, as the one write operation in progress on this storage (see
 'The storage state' above): one that finds a write in progress is PBUserError
 (one writer at a time), and so is a write on a closed storage (PBClosedError)
 or a failed one (PBUnexpectedError). When it ends it moves the state back to
 #idle, or, when a close was requested meanwhile, completes that close."
PBFileStorage >> _writeOperation: aBlock
  ^ self _writeOperation: aBlock publish: false.

"As _writeOperation:, marked a publish when aBoolean (replaceRoot:): the
 state is then { #writing. token. #publish }, and unlockRoot during it owes
 the release to it instead of releasing ({ ... #unlockOwed })."
PBFileStorage >> _writeOperation: aBlock publish: aBoolean
  | s mine answer |
  self _checkWritable.
  mine := aBoolean ifTrue: [{ #writing. Object new. #publish }] ifFalse: [{ #writing. Object new }].
  s := state value.
  (s == #idle and: [state value: mine ifCurrent: s]) ifFalse: [
    self _checkOpen.
    ^ PBUserError signal: 'PBFileStorage: a write is in progress on this storage: its writes are made by one actor at a time (the space''s round runner)'].
  [self _checkNotFailed. answer := aBlock value] ensure: [self _endWrite: mine].
  ^ answer.

"Ends the write operation whose state is aState: back to #idle; when
 unlockRoot owed it the release of the root lock ({ ... #unlockOwed }), the
 lock is released first, while no other write can start; when a close was
 requested during it, #closed and the release the close owes."
PBFileStorage >> _endWrite: aState
  | s |
  [(state value: #idle ifCurrent: aState) ifTrue: [^ self].
   s := state value.
   (s isArray and: [(s at: 2) == (aState at: 2)]) ifFalse: [
     ^ PBUnexpectedError signal: 'PBFileStorage: the state of a write changed under it: ' , s printString].
   s first == #closeRequested ifTrue: [
     state value: #closed ifCurrent: s.
     ^ self _release].
   (s first == #writing and: [s includes: #unlockOwed]) ifFalse: [
     ^ PBUnexpectedError signal: 'PBFileStorage: the state of a write changed under it: ' , s printString].
   self _releaseRootLock.
   (state value: #idle ifCurrent: s) ifTrue: [^ self].
   true] whileTrue.

"PBClosedError when a close was requested during the write in progress (a check
 made before a step that may not start once the storage is closing)."
PBFileStorage >> _stopIfCloseRequested: aString
  self _stateKind == #closeRequested ifTrue: [
    ^ PBClosedError signal: 'PBFileStorage: the storage was closed during a write, ' , aString].

"aBlock's value, one step of a write described by aString. A failure that is
 not a PBDBError leaves the storage failed (the first failure is kept) and is
 PBUnexpectedError. A PBDBError passes without failing the storage: the steps
 signal one only before they write anything (an argument or state check), so
 none can follow a partial write; a step that could must not signal a
 PBDBError after writing, or it would let a later root reference a lost
 write. (Wider than ProtoBase, which fails on OSError only: any error of a
 step may follow a partial write.)"
PBFileStorage >> _write: aBlock what: aString
  ^ aBlock on: Error do: [:e |
    (e isKindOf: PBDBError) ifTrue: [e pass].
    failed value: aString , ': ' , e messageText ifCurrent: nil.
    atomCache clear.
    ^ PBUnexpectedError signal: 'PBFileStorage: ' , aString , ' failed: ' , e messageText
      , '; this storage accepts no more writes'].

"Whether a write failed, which ended writing through this storage."
PBFileStorage >> isFailed
  ^ failed value notNil.

"=== _PBAtomCache ============================================================

The atom cache of a PBFileStorage: records this storage decoded or wrote, kept
so that loading them again needs no read and no decode. An entry is one
record, for the class it is loaded as, kept as an atom of that class keeps it
(PBAtom, plan Task 12): the oid and the values (the slots) of a record the
atom keeps as its slots, or else its envelope as a decode gives it (tag, oid,
state; no slots). Its references are stubs of the storage that are never
handed out and never loaded. A load rebuilds the record with new stubs for its
references and checks it against the loading atom's class, as a decode is
checked (PBFileStorage >> _pbLoad:into:within:), so a load answers what a
decode answers, every reader's stubs are its own, and the cache keeps nothing
a reader loaded reachable.

ProtoBase's storage keeps a cache too, of a different kind: the raw bytes of
the records it read, bounded in bytes (FileStorage cache_bytes, 64 MiB). This
one keeps decoded state, to spare protoST the decode, which is where the time
goes; it is bounded both in records and in payload bytes.

Why an entry is the right answer: a record never changes once written
(segments are append-only, never truncated, each written by one storage), so
a pointer names the same bytes for every process, and a decode gives the same
state every time. An entry is added only after a decode that verified the
record's CRCs and tag, or after this storage wrote the record (the state just
encoded, every value checked by the encoder, references as stubs of the
records already written). A record whose state holds a reference inside a
container (a list of atoms, a map keyed by atoms) is not cached.

Bounds and eviction: at most capacity records and byteCapacity bytes of
record payload (the size the record has on disk, a measure of its decoded
state; a record larger than half the byte bound is not cached), in two
generations: the young one takes the insertions until it holds half of either
bound, then becomes the old one, and the previous old one is dropped; an old
entry read again moves to the young one. A generation is a Dictionary keyed by
the record's offset (an Integer hashes far cheaper than a pointer), whose entry
names its segment: a record of another segment at the same offset replaces it
(a miss later, never a wrong answer). Concurrency: the cell holds { young. old.
young bytes. old bytes }, never changed once published; an insertion publishes
a changed copy by compare-and-swap and retries when it loses, so readers never
lock. Invalidation: emptied when the storage closes and when a write fails,
and an insertion that races either empties it again (PBFileStorage >>
_pbCache:at:class:); it belongs to one storage instance, so a reopen, or
another storage on the same directory, starts empty."
Object subclass: #_PBAtomCache instanceVariableNames: 'capacity byteCapacity cell misses'.

_PBAtomCache class >> entries: anInteger bytes: bytes
  ^ self basicNew _setCapacity: anInteger bytes: bytes.

_PBAtomCache >> _setCapacity: anInteger bytes: bytes
  "Runs once, on a fresh instance."
  cell isNil ifFalse: [^ PBUserError signal: '_PBAtomCache is initialised once'].
  capacity := anInteger.
  byteCapacity := bytes.
  cell := Atom on: { Dictionary new. Dictionary new. 0. 0 }.
  misses := Atom on: 0.
  ^ self.

_PBAtomCache >> capacity
  ^ capacity.

_PBAtomCache >> byteCapacity
  ^ byteCapacity.

_PBAtomCache >> isEnabled
  ^ capacity > 0 and: [byteCapacity > 0].

"The lookups of an enabled cache that found no entry for their record and class, since the storage opened (proto_db
 atom_cache_stats()['misses']): a statistic only, counted by compare-and-swap, never cleared."
_PBAtomCache >> misses
  ^ misses value.

_PBAtomCache >> _missed
  | n |
  [n := misses value.
   misses value: n + 1 ifCurrent: n] whileFalse.
  ^ nil.

"The number of records cached."
_PBAtomCache >> size
  | g |
  g := cell value.
  ^ (g at: 1) size + (g at: 2) size.

"The payload bytes of the records cached."
_PBAtomCache >> weight
  | g |
  g := cell value.
  ^ (g at: 3) + (g at: 4).

"The entry { segment bytes. class. oid. record. weight } of aGeneration (a
 Dictionary offset -> entry) for aPointer, or nil. The record is the values
 Array of a record kept as slots, or an envelope (see the class comment)."
_PBAtomCache >> _entryIn: aGeneration at: aPointer
  | entry seg |
  entry := aGeneration at: aPointer offset ifAbsent: [^ nil].
  seg := entry at: 1.
  ^ (seg == aPointer segmentBytes or: [seg = aPointer segmentBytes]) ifTrue: [entry] ifFalse: [nil].

"The entry cached for the record at aPointer and aClass, or nil (an old entry
 read moves to the young generation)."
_PBAtomCache >> entryAt: aPointer class: aClass
  | g entry |
  self isEnabled ifFalse: [^ nil].
  g := cell value.
  entry := self _entryIn: (g at: 1) at: aPointer.
  entry isNil ifTrue: [
    entry := self _entryIn: (g at: 2) at: aPointer.
    (entry isNil or: [(entry at: 2) ~~ aClass]) ifTrue: [^ self _missed].
    ^ self _put: entry at: aPointer].
  (entry at: 2) == aClass ifFalse: [^ self _missed].
  ^ entry.

"Caches aRecord (the values Array of a record kept as slots, or an envelope),
 the record at aPointer for aClass, of the oid anOid, weighing anInteger
 payload bytes, in the young generation, unless one is there already; answers
 the entry cached, or nil when nothing is. A record heavier than half the
 byte bound is not cached."
_PBAtomCache >> at: aPointer class: aClass put: aRecord oid: anOid weight: anInteger
  self isEnabled ifFalse: [^ nil].
  anInteger > ((byteCapacity + 1) // 2) ifTrue: [^ nil].
  ^ self _put: { aPointer segmentBytes. aClass. anOid. aRecord. anInteger } at: aPointer.

"Installs anEntry ({ segment bytes. class. oid. record. weight }), the entry
 of the record at aPointer, in the young generation, unless an entry of that
 record and class is there already; answers the entry installed."
_PBAtomCache >> _put: anEntry at: aPointer
  | half halfBytes off w |
  w := anEntry at: 5.
  halfBytes := (byteCapacity + 1) // 2.
  off := aPointer offset.
  half := (capacity + 1) // 2.
  [| g young installed next |
   g := cell value.
   young := g at: 1.
   installed := self _entryIn: young at: aPointer.
   (installed notNil and: [(installed at: 2) == (anEntry at: 2)]) ifTrue: [^ installed].
   next := (young size >= half or: [(g at: 3) + w > halfBytes])
     ifTrue: [{ Dictionary new at: off put: anEntry; yourself. young. w. g at: 3 }]
     ifFalse: [{ young copy at: off put: anEntry; yourself. g at: 2. (g at: 3) + w. g at: 4 }].
   cell value: next ifCurrent: g] whileFalse.
  ^ anEntry.

"Drops every entry."
_PBAtomCache >> clear
  | g |
  [g := cell value.
   cell value: { Dictionary new. Dictionary new. 0. 0 } ifCurrent: g] whileFalse.

"=== _PBLoadResolver ========================================================="

"The resolver of one record's decoding: references become unloaded atoms of
 its storage (refTo:offset:tag:), and a map key that is a reference is loaded
 at once, within the chain of the records being decoded (loadKey:), since a
 key is identified by its oid. Made per load, never shared, never kept by the
 atoms it makes."
Object subclass: #_PBLoadResolver instanceVariableNames: 'storage chain'.

_PBLoadResolver class >> storage: aStorage chain: anArray
  ^ self basicNew _setStorage: aStorage chain: anArray.

_PBLoadResolver >> _setStorage: aStorage chain: anArray
  "Runs once, on a fresh instance."
  storage isNil ifFalse: [^ PBUserError signal: '_PBLoadResolver is initialised once'].
  storage := aStorage.
  chain := anArray.
  ^ self.

_PBLoadResolver >> refTo: aSegmentBytes offset: anOffset tag: aTag
  ^ storage refTo: aSegmentBytes offset: anOffset tag: aTag.

"Loads anAtom, a map key just decoded, within the chain (PBCorruptionError
 when its record is one being decoded)."
_PBLoadResolver >> loadKey: anAtom
  "The pointer by the engine's read: a key is decoded under the space root (P-C)."
  (PBAtom _pointerOf: anAtom) isNil ifFalse: [anAtom _loadedWithin: chain].

"The records of the segment aUUID (a UUID, its 16 bytes or its 32 hexadecimal
 digits), walked from offset 26: an Array of { offset. PBRecordHeader. payload }.
 A diagnostic of a complete segment, not how the space is read: a torn tail or
 an append in progress is PBCorruptionError (PBSegmentReader >> records)."
PBFileStorage >> recordsOfSegment: aUUID
  | bytes reader |
  bytes := (aUUID isString and: [aUUID isSymbol not and: [aUUID size = 32]])
    ifTrue: [[ByteArray fromHex: aUUID] on: Error do: [:e | nil]]
    ifFalse: [_PBFrame uuidBytes: aUUID].
  (bytes isKindOf: ByteArray) ifFalse: [
    ^ PBValidationError signal: 'PBFileStorage recordsOfSegment: a segment UUID was expected, not ' , aUUID printString].
  self _checkOpen.
  reader := self _readerFor: bytes.
  ^ self _whileOpen: [reader records].

"The number of segment readers cached now (one per segment read since the open;
 0 once closed)."
PBFileStorage >> openSegmentCount
  ^ readers value size.

"The cached reader of the segment aByteArray, opened (and its header checked)
 on first use."
PBFileStorage >> _readerFor: aByteArray
  | hex mine |
  hex := aByteArray hex asLowercase.
  (readers value at: hex ifAbsent: [nil]) ifNotNil: [:cached | ^ cached].
  mine := self _openReader: aByteArray.
  [| current installed |
   current := readers value.
   installed := current at: hex ifAbsent: [nil].
   installed isNil ifFalse: [mine close. ^ self _unlessClosed: installed].
   readers value: (PBFrozenDict withAssociations: current associations , { hex -> mine }) ifCurrent: current]
    whileFalse.
  ^ self _unlessClosed: mine.

"The seam that opens the reader of the segment aByteArray on a cache miss (tests
 override it to force the interleavings of the module comment)."
PBFileStorage >> _openReader: aByteArray
  ^ PBSegmentReader segment: aByteArray file: (self _segmentFile: aByteArray).

"The file of the segment aByteArray: <uuid-hex>.seg in the space directory."
PBFileStorage >> _segmentFile: aByteArray
  ^ directory / (aByteArray hex asLowercase , self class segmentSuffix).

"aReader, an installed reader, unless the storage is closed: a close that ran
 while aReader was being installed may have missed it, so the cache is emptied
 again (which closes aReader) and PBClosedError signalled."
PBFileStorage >> _unlessClosed: aReader
  self isClosed ifTrue: [
    "A requested close releases the readers when its write ends."
    self _stateKind == #closed ifTrue: [self _release].
    ^ PBClosedError signal: 'PBFileStorage: the storage is closed'].
  ^ aReader.

"aBlock's value. An Error from a reader the storage closed meanwhile is
 PBClosedError; a failure of the file system is PBUnexpectedError (ProtoBase:
 an OSError while reading is ProtoUnexpectedError)."
PBFileStorage >> _whileOpen: aBlock
  ^ aBlock on: Error do: [:e |
    (e isKindOf: PBDBError) ifTrue: [e pass].
    self isClosed ifTrue: [^ PBClosedError signal: 'PBFileStorage: the storage was closed during a read'].
    (e isKindOf: FileSystemError) ifTrue: [^ PBUnexpectedError signal: 'PBFileStorage: a read failed: ' , e messageText].
    e pass].

"Closes the storage: later loads, walks, root reads and writes signal
 PBClosedError. Idempotent, and it never waits. On an idle storage it closes
 every segment reader and segment and releases the root lock at once; during a
 write it requests the close, which that write completes when it ends (see
 'The storage state'), so the root lock is never released under a publish."
PBFileStorage >> close
  | s |
  [s := state value.
   s == #closed ifTrue: [^ self].
   s == #idle
     ifTrue: [(state value: #closed ifCurrent: s) ifTrue: [^ self _release]]
     ifFalse: [
       s first == #closeRequested ifTrue: [^ self].
       "The tail is kept ({ #closeRequested. token. #publish ... }): a publish
        stays a publish for _releaseBeside: while its close is requested."
       (state value: { #closeRequested } , s allButFirst ifCurrent: s) ifTrue: [^ self]].
   true] whileTrue.

"The release a close owes, once the state is #closed: every reader closed and
 the cache emptied, every segment closed, the root lock released. Idempotent:
 each part is taken from its cell by compare-and-swap, so a reader or a lock
 installed after a release is released by a later one (_unlessClosed:,
 tryLockRoot)."
PBFileStorage >> _release
  | empty taken w list |
  empty := PBFrozenDict withAssociations: #().
  [taken := readers value.
   readers value: empty ifCurrent: taken] whileFalse.
  taken do: [:reader | reader close].
  [w := writer value.
   writer value: nil ifCurrent: w] whileFalse.
  w isNil ifFalse: [w close].
  [list := sealed value.
   sealed value: #() ifCurrent: list] whileFalse.
  list do: [:each | each close].
  atomCache clear.
  self _releaseRootLock.

PBFileStorage >> printOn: aStream
  aStream nextPutAll: 'PBFileStorage('; nextPutAll: directory pathString; nextPut: $).
