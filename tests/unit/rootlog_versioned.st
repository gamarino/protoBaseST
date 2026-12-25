"EXPECT: ok 25"
"The acceptor log of format 3 and its kind-7 entries (cluster/log.st, cluster/rootlog.st; proto_db
 cluster/rootlog.py _unwrap, VERSIONED_KIND), read, and written by a node since phase 4, Task 19. A kind-7 payload is kind (7),
 the storage format version (u16 LE) and a plain entry of kind 1, 2, 5 or 6. Read here, hand-built (their
 writing is cluster_preconditions.st and tests/interop/rootlog_v3_both_ways.sh):
 (1) a version-5 accepted entry decodes as the entry it wraps, its root of version 5, the
 PBLoggedRoots version 5; a plain entry is version 4. (2) The refusals of rootlog.py _unwrap: a
 version of 4 or less, a wrapped kind 3 and a payload of 3 bytes are PBCorruptionError; version 9
 is PBNotSupportedError naming 9. (3) The framing: a header of version 3 scans, another version
 is refused ('this version reads 2 and 3'); an append of a plain entry to a log of header 3 (phase 4,
 Task 19; before it, refused) keeps header 3 and the entries before it."
Import from: 'protobase'.
Import from: '_check'.

| c segment plain wrap loaded v5 dataEntry header header3 scan dir log before |
c := Check new.
segment := ByteArray withAll: ((1 to: 16) collect: [:i | 7]).
plain := [:code :label :epoch |
  | w |
  w := WriteStream on: ByteArray new.
  w nextPutUnsigned: code width: 1 bigEndian: false; nextPutUnsigned: label width: 8 bigEndian: false;
    nextPutUnsigned: epoch width: 8 bigEndian: false; nextPutAll: segment; nextPutUnsigned: 26 width: 8 bigEndian: false.
  w contents].
wrap := [:version :inner | (ByteArray withAll: { 7. version \\ 256. version // 256 }) , inner].

"--- (1) a version-5 entry ---"
loaded := PBAcceptorLog decode: { wrap value: 5 value: (plain value: 1 value: 7 value: 4). wrap value: 5 value: (plain value: 2 value: 7 value: 4) } path: 'x.roots'.
c that: 'the wrapped entries read as kinds 1 and 2' is: (loaded entries collect: [:e | e kind]) equals: #(1 2).
c that: 'the entries are of version 5' is: (loaded entries collect: [:e | e version]) equals: #(5 5).
c that: 'the root of a kind-7 entry is of version 5' is: loaded accepted record version equals: 5.
c that: 'the label and epoch are read' is: { loaded accepted label. loaded accepted epoch. loaded promise. loaded top } equals: #(7 4 0 7).
c that: 'the logged roots are of version 5' is: loaded version equals: 5.
loaded := PBAcceptorLog decode: { plain value: 1 value: 7 value: 4 } path: 'x.roots'.
c that: 'a plain entry is version 4' is: { loaded entries first version. loaded version. loaded accepted record version } equals: #(4 4 4).
c that: 'an empty log is version 4' is: (PBAcceptorLog decode: #() path: 'x.roots') version equals: 4.
c that: 'the highest accepted root gives the version' is:
  (PBAcceptorLog decode: { wrap value: 8 value: (plain value: 1 value: 9 value: 5). plain value: 1 value: 7 value: 4 } path: 'x') version equals: 8.

"--- (1b) kind 5 and kind 6 wrapped: the root and the base root are of the wrapped version ---"
dataEntry := [:kind :ranges |
  | w |
  w := WriteStream on: ByteArray new.
  w nextPutUnsigned: kind width: 1 bigEndian: false.
  kind = 6 ifTrue: [w nextPutUnsigned: 1 width: 1 bigEndian: false].
  w nextPutUnsigned: 7 width: 8 bigEndian: false; nextPutUnsigned: 4 width: 8 bigEndian: false; nextPutAll: segment;
    nextPutUnsigned: 26 width: 8 bigEndian: false; nextPutUnsigned: 3 width: 8 bigEndian: false.
  w nextPutUnsigned: 6 width: 8 bigEndian: false; nextPutUnsigned: 3 width: 8 bigEndian: false; nextPutAll: segment;
    nextPutUnsigned: 10 width: 8 bigEndian: false.
  kind = 6 ifTrue: [w nextPutUnsigned: 0 width: 4 bigEndian: false].
  w nextPutUnsigned: 0 width: 4 bigEndian: false.
  w contents].
#(5 6) do: [:kind |
  | entry |
  entry := (PBAcceptorLog decode: { wrap value: 7 value: (dataEntry value: kind value: 0) } path: 'x') entries first.
  c that: 'wrapped kind ' , kind printString , ': kind, label, version' is: { entry kind. entry label. entry version } equals: { kind. 7. 7 }.
  c that: 'wrapped kind ' , kind printString , ': root and base root are version 7' is:
    { entry root version. entry root epoch. entry pred record version. entry pred label } equals: #(7 4 7 6).
  c that: 'the same entry unwrapped is version 4' is:
    (PBAcceptorLog decode: { dataEntry value: kind value: 0 } path: 'x') entries first root version equals: 4].

"--- (2) the refusals ---"
c that: 'version 4 wrapped is corruption' signals: PBCorruptionError containing: 'versioned entry of version 4' during: [
  PBAcceptorLog decode: { wrap value: 4 value: (plain value: 1 value: 7 value: 4) } path: 'x'].
c that: 'a wrapped kind 3 is corruption' signals: PBCorruptionError containing: 'wrapping kind 3' during: [
  PBAcceptorLog decode: { wrap value: 5 value: (plain value: 3 value: 7 value: 0) } path: 'x'].
c that: 'a wrapped kind 7 is corruption' signals: PBCorruptionError containing: 'wrapping kind 7' during: [
  PBAcceptorLog decode: { wrap value: 5 value: (wrap value: 5 value: (plain value: 1 value: 7 value: 4)) } path: 'x'].
c that: 'a 3-byte entry is corruption' signals: PBCorruptionError containing: 'short versioned entry' during: [
  PBAcceptorLog decode: { #[7 5 0] } path: 'x'].
c that: 'a 1-byte kind 7 is corruption' signals: PBCorruptionError during: [PBAcceptorLog decode: { #[7] } path: 'x'].
c that: 'version 9 is not supported, naming 9' signals: PBNotSupportedError containing: 'storage format 9' during: [
  PBAcceptorLog decode: { wrap value: 9 value: (plain value: 1 value: 7 value: 4) } path: 'x'].
c that: 'a wrapped entry of the wrong size is corruption' signals: PBCorruptionError containing: '40 bytes' during: [
  PBAcceptorLog decode: { wrap value: 5 value: ((plain value: 1 value: 7 value: 4) copyFrom: 1 to: 40) } path: 'x'].

"--- (3) the log of format 3 ---"
header := [:version | ((PBFramedLog header: 'ROOT') copyFrom: 1 to: 8) , (ByteArray withAll: { version. 0 })
  , ((PBFramedLog header: 'ROOT') copyFrom: 11 to: 14)].
header3 := header value: 3.
v5 := wrap value: 6 value: (plain value: 1 value: 7 value: 4).
scan := PBFramedLog scan: header3 , (PBFramedLog frame: v5) kind: 'ROOT' path: 'x.roots'.
c that: 'a header of version 3 scans' is: { scan version. scan payloads size. scan isTorn } equals: { 3. 1. false }.
c that: 'a header of version 2 is version 2' is: (PBFramedLog scan: (PBFramedLog header: 'ROOT') kind: 'ROOT' path: 'x') version equals: 2.
c that: 'a header of version 4 is refused' signals: PBNotSupportedError containing: 'this version reads 2 and 3' during: [
  PBFramedLog scan: (header value: 4) kind: 'ROOT' path: 'x'].
dir := FileSystem temp / ('pbst-rootlog-versioned-' , Smalltalk pid printString).
dir deleteAll.
dir ensureCreateDirectory.
(dir / 'n0.roots') binaryContents: header3 , (PBFramedLog frame: v5).
before := (dir / 'n0.roots') binaryContents.
log := PBFramedLog openAppend: dir / 'n0.roots' kind: 'ROOT'.
[log append: (plain value: 1 value: 8 value: 5) sync: true] ensure: [log close].
c that: 'a plain entry appended to a log of header 3 follows the bytes before it, and the header stays 3'
  is: { ((dir / 'n0.roots') binaryContents copyFrom: 1 to: before size) = before.
    (PBFramedLog scan: (dir / 'n0.roots') binaryContents kind: 'ROOT' path: 'x') version. (PBFramedLog scan: (dir / 'n0.roots') binaryContents kind: 'ROOT' path: 'x') payloads size }
  equals: #(true 3 2).
dir deleteAll.
c report displayNl.
