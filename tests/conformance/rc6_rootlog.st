"EXPECT: rc6 cluster: segment, 4 logs, roots_log_v5 (2 kind-7 entries, version 5), invalid log 3/3, roots_log 5/5"
"The cluster section of the rc6 edition, except its messages (phase 4): the segment, the framed logs
 roots.log, roots-torn.log, ranges.log and segments.log (the same bytes as rc4's), the acceptor
 log of format 3 roots-v5.log, and the invalid vectors of the layers log and roots_log. The
 checks of framing_logs.st, rootlog.st and cluster_segment.st are made again over the rc6
 manifest, so the edition's section is held by its own test; roots-v5.log is new in rc6:
   roots_log_v5   scans as a log of header version 3 (log_version), two kind-7 entries; decode:path:
                  answers kinds 1 and 2 of version 5 whose roots (segment, offset, epoch) and label are
                  the manifest's, and loaded accepted, committed and version 5 as the manifest says
   roots_log      every entry's kind and label, the loaded values, and the entry count
   the rest       the entry counts, valid_end and torn flag, the segment UUIDs, the ranges payload
                  sizes, and the segment's SpaceRoot read through PBFileStorage
   invalid        log-version-4 PBNotSupportedError, the other two PBCorruptionError; the five roots_log
                  vectors PBCorruptionError for the reason of rootlog.py"
Import from: 'protobase'.
Import from: '_vectors'.
Import from: 'uuid'.

(Vectors edition: 'rc6') edition.
| manifest cluster failures scan entry roots listed invalid reasons describeRoot describeLabeled copy segmentEntry reader read base counted v5 |
manifest := Vectors manifest.
cluster := manifest at: 'cluster'.
failures := OrderedCollection new.
(cluster keys asSortedCollection asArray = #('messages' 'ranges_log' 'roots_log' 'roots_log_torn' 'roots_log_v5' 'segment' 'segments_log'))
  ifFalse: [failures add: 'the cluster section holds ' , cluster keys asSortedCollection asArray printString].
describeRoot := [:aRecord |
  aRecord isNil ifTrue: [nil] ifFalse: [
    Dictionary new at: 'segment' put: aRecord segmentHex; at: 'offset' put: aRecord offset; at: 'epoch' put: aRecord epoch; yourself]].
describeLabeled := [:aLabeledRoot |
  aLabeledRoot isNil ifTrue: [nil] ifFalse: [{ aLabeledRoot label. describeRoot value: aLabeledRoot record }]].

"--- roots.log ---"
entry := cluster at: 'roots_log'.
listed := entry at: 'entries'.
scan := PBFramedLog scan: (Vectors bytesOf: (entry at: 'file')) kind: (entry at: 'kind') path: (entry at: 'file').
(scan isTorn not and: [scan version = 2 and: [scan payloads size = listed size]])
  ifFalse: [failures add: 'roots.log: not a whole log of header 2 of the listed entries'].
roots := PBAcceptorLog decode: scan payloads path: (entry at: 'file').
roots entries size = listed size ifFalse: [failures add: 'roots.log decodes to ' , roots entries size printString , ' entries'].
(1 to: (roots entries size min: listed size)) do: [:i |
  | e fields |
  e := roots entries at: i.
  fields := (listed at: i) at: 'fields'.
  { e kind. e label. describeRoot value: e root } = { fields at: 'kind'. fields at: 'label'. fields at: 'root' }
    ifFalse: [failures add: ((listed at: i) at: 'name') , ': kind, label or root differ'].
  e version = 4 ifFalse: [failures add: ((listed at: i) at: 'name') , ': version ' , e version printString , ', not 4']].
[:spec |
  { describeLabeled value: roots accepted. describeLabeled value: roots committed. roots promise. roots top }
    = { spec at: 'accepted'. spec at: 'committed'. spec at: 'promised'. spec at: 'top' }
    ifFalse: [failures add: 'roots.log: the loaded values differ'].
  roots isRejoined = (spec at: 'empty') not ifFalse: [failures add: 'roots.log: isRejoined differs from the manifest empty']] value: (entry at: 'loaded').

"--- roots-torn.log, segments.log, ranges.log ---"
entry := cluster at: 'roots_log_torn'.
scan := PBFramedLog scan: (Vectors bytesOf: (entry at: 'file')) kind: (entry at: 'kind') path: (entry at: 'file').
(scan payloads size = (entry at: 'entries') and: [scan validEnd = (entry at: 'valid_end') and: [scan isTorn]])
  ifFalse: [failures add: 'roots-torn.log: ' , scan payloads size printString , ' payloads, validEnd ' , scan validEnd printString].
(PBAcceptorLog decode: scan payloads path: 'roots-torn.log') entries size = (entry at: 'entries')
  ifFalse: [failures add: 'roots-torn.log: its entries do not all decode'].
entry := cluster at: 'segments_log'.
scan := PBFramedLog scan: (Vectors bytesOf: (entry at: 'file')) kind: (entry at: 'kind') path: (entry at: 'file').
((scan payloads asArray = ((entry at: 'entries') collect: [:hex | ByteArray fromHex: hex])) and: [scan isTorn not])
  ifFalse: [failures add: 'segments.log payloads differ from the listed UUIDs'].
entry := cluster at: 'ranges_log'.
scan := PBFramedLog scan: (Vectors bytesOf: (entry at: 'file')) kind: (entry at: 'kind') path: (entry at: 'file').
((scan payloads size = (entry at: 'entries') size) and: [scan isTorn not and: [(1 to: scan payloads size) allSatisfy: [:i | (scan payloads at: i) size = (44 + (32 * (((entry at: 'entries') at: i) at: 'ranges') size))]]])
  ifFalse: [failures add: 'ranges.log: the entries are not of 44 + 32 bytes per range'].

"--- roots-v5.log: the acceptor log of format 3 ---"
entry := cluster at: 'roots_log_v5'.
listed := entry at: 'entries'.
scan := PBFramedLog scan: (Vectors bytesOf: (entry at: 'file')) kind: (entry at: 'kind') path: (entry at: 'file').
(scan version = (entry at: 'log_version') and: [scan isTorn not and: [scan payloads size = listed size]])
  ifFalse: [failures add: 'roots-v5.log: not a whole log of header version ' , (entry at: 'log_version') printString].
(scan payloads allSatisfy: [:p | (p at: 1) = (entry at: 'entry_kind')])
  ifFalse: [failures add: 'roots-v5.log: an entry is not of kind 7'].
roots := PBAcceptorLog decode: scan payloads path: (entry at: 'file').
(1 to: (roots entries size min: listed size)) do: [:i |
  | e fields |
  e := roots entries at: i.
  fields := (listed at: i) at: 'fields'.
  { e kind. e label. describeRoot value: e root. e version. e root version. (scan payloads at: i) size }
    = { fields at: 'kind'. fields at: 'label'. fields at: 'root'. fields at: 'version'. fields at: 'version'. (listed at: i) at: 'size' }
    ifFalse: [failures add: ((listed at: i) at: 'name') , ': kind, label, root, version or size differ']].
roots entries size = listed size ifFalse: [failures add: 'roots-v5.log decodes to ' , roots entries size printString , ' entries'].
[:spec |
  { describeLabeled value: roots accepted. describeLabeled value: roots committed. roots version }
    = { spec at: 'accepted'. spec at: 'committed'. spec at: 'version' }
    ifFalse: [failures add: 'roots-v5.log: the loaded values differ: ' , roots version printString]] value: (entry at: 'loaded').
"A node opens it and appends to it (phase 4, Task 19; before it, refused): a versioned accepted entry of
 version 7 follows the manifest's bytes, the header stays 3, and the log loads with the new accepted root at
 version 7."
base := FileSystem temp / ('pbst-rc6-rootlog-' , Smalltalk pid printString).
base deleteAll.
base ensureCreateDirectory.
(base / 'n0.roots') binaryContents: (Vectors bytesOf: (entry at: 'file')).
counted := PBAcceptorLog path: base / 'n0.roots'.
[counted load version = 5 ifFalse: [failures add: 'load of roots-v5.log: version ' , counted load version printString].
 counted append: #accepted label: 9
   root: (PBRootRecord version: 7 segment: (ByteArray new: 16) offset: 26 epoch: 4)]
  ensure: [counted close].
read := (base / 'n0.roots') binaryContents.
((read copyFrom: 1 to: (Vectors bytesOf: (entry at: 'file')) size) = (Vectors bytesOf: (entry at: 'file'))
    and: [(read at: 9) = 3])
  ifFalse: [failures add: 'an append to roots-v5.log changed the bytes before it or its header'].
counted := PBAcceptorLog path: base / 'n0.roots'.
[| loaded |
 loaded := counted load.
 { loaded accepted label. loaded accepted record version. loaded version } = #(9 7 7)
   ifFalse: [failures add: 'roots-v5.log after a version-7 append loads ' , { loaded accepted label. loaded accepted record version. loaded version } printString]]
  ensure: [counted close].

"--- the segment ---"
segmentEntry := (cluster at: 'segment') at: 'records'.
segmentEntry size = 1 ifFalse: [failures add: 'the segment lists ' , segmentEntry size printString , ' records'].
segmentEntry := segmentEntry first.
copy := base / 'seg'.
copy ensureCreateDirectory.
(copy / '5eed0000000040008000000000002002.seg') binaryContents: (Vectors bytesOf: ((cluster at: 'segment') at: 'file')).
reader := PBFileStorage path: copy pathString.
[read := PBSpaceRoot unloadedAt: (PBAtomPointer segment: (UUID fromString: '5eed0000000040008000000000002002')
   offset: (segmentEntry at: 'offset')) storage: reader.
 { read clusterTerm. read clusterEpoch. read oid hex asLowercase }
   = { 7. 4. segmentEntry at: 'oid' }
   ifFalse: [failures add: 'the segment reads as ' , { read clusterTerm. read clusterEpoch. read oid } printString]]
  ensure: [reader close].
base deleteAll.

"--- the invalid vectors of the layers log and roots_log ---"
invalid := (manifest at: 'invalid') select: [:e | (e at: 'layer') = 'log'].
invalid size = 3 ifFalse: [failures add: 'the manifest lists ' , invalid size printString , ' invalid log vectors, not 3'].
invalid do: [:e |
  | outcome cls |
  cls := (e at: 'error') = 'not_supported' ifTrue: [PBNotSupportedError] ifFalse: [PBCorruptionError].
  outcome := [PBFramedLog scan: (Vectors bytesOf: (e at: 'file')) kind: (e at: 'kind') path: (e at: 'file'). 'accepted']
    on: PBDBError do: [:x | (x isKindOf: cls) ifTrue: [nil] ifFalse: [x class name , ': ' , x messageText]].
  outcome isNil ifFalse: [failures add: (e at: 'id') , ': ' , outcome]].
invalid := (manifest at: 'invalid') select: [:e | (e at: 'layer') = 'roots_log'].
invalid size = 5 ifFalse: [failures add: 'the manifest lists ' , invalid size printString , ' invalid roots_log vectors, not 5'].
reasons := Dictionary new.
reasons at: 'rootlog-unknown-flags' put: 'unknown flags 3';
  at: 'rootlog-range-reversed' put: 'inverted range';
  at: 'rootlog-same-label-epoch' put: 'two different roots carry label 7 and epoch 3';
  at: 'rootlog-short-entry' put: 'an entry of 40 bytes';
  at: 'rootlog-unknown-kind' put: 'unknown kind 9'.
invalid do: [:e |
  | outcome reason |
  reason := reasons at: (e at: 'id') ifAbsent: [failures add: (e at: 'id') , ': no expected reason'. ''].
  outcome := [PBAcceptorLog decode: (PBFramedLog scan: (Vectors bytesOf: (e at: 'file')) kind: 'ROOT' path: (e at: 'file')) payloads
      path: (e at: 'file'). 'accepted']
    on: PBDBError do: [:x | ((x isKindOf: PBCorruptionError) and: [x messageText includesSubstring: reason])
      ifTrue: [nil] ifFalse: [x class name , ': ' , x messageText]].
  outcome isNil ifFalse: [failures add: (e at: 'id') , ': ' , outcome]].
failures isEmpty ifFalse: [failures do: [:f | ('FAIL ' , f) displayNl]. Smalltalk exit: 1].
'rc6 cluster: segment, 4 logs, roots_log_v5 (2 kind-7 entries, version 5), invalid log 3/3, roots_log 5/5' displayNl
