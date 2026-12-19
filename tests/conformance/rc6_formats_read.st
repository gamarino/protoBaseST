"EXPECT: rc6 formats read: 8 spaces, 16 segments, 451 records (324 re-encoded), held record queried"
"Segments and roots of versions 5 to 8 are read (this replaces format5_refused.st, which pinned the rc4
 refusal of the same vectors in rc4's edition). For each of the rc6 sections parents_database,
 registry_database, catalog_database, attribution_database, unknown_database, rules_database and
 reports_database, and for the frozen space rc6/frozen/v6-catalog (its digests, v6-catalog.json,
 checked first):
   the space opens   a copy of the space opens with PBFileStorage and PBObjectSpace; space.root decodes
                     with the manifest's root fields (version 7 or 8; 6 for the frozen space)
   every record      each record of each segment (the listed offsets; for the frozen space, the walk of
                     the segment) loads by PBFileStorage loadAt:expecting: at its pointer with the
                     listed tag, the segment's format being 4 to 8 (the check that refused a version-5
                     segment in rc4's edition)
   canonical         a record whose manifest entry says canonical: true re-encodes to its bytes: a record
                     of tags 22-39, with parents, or holding UNKNOWN or NO_VALUE through the test-only
                     PBAtomEnvelope >> encodeForComparison (encode refuses it, being format 5 to 8)
   the held record   the record held of unknown_database, read through the real storage, is matched by
                     (PBField path: 'tax_id') isNone and not by eq: 'x' (rc6 terms.py, keyspec.py: a
                     field holding UNKNOWN or NO_VALUE is MISSING, and only isNone matches MISSING)
 The contents of each database (roots, objects) are the contents runner's (task 6)."
Import from: 'protobase'.
Import from: '_vectors'.

(Vectors edition: 'rc6') edition.

| manifest names failures spaces segments records reencoded heldChecked fail checkSpace checkWalk |
manifest := Vectors manifest.
names := #('parents_database' 'registry_database' 'catalog_database' 'attribution_database'
  'unknown_database' 'rules_database' 'reports_database').
failures := OrderedCollection new.
spaces := 0. segments := 0. records := 0. reencoded := 0. heldChecked := false.
fail := [:what | failures add: what].

"Opens the space in dir: its root, then PBObjectSpace; answers the storage (left open)."
checkSpace := [:label :dir :rootFields |
  | storage root space |
  storage := PBFileStorage path: dir pathString.
  root := storage readRoot.
  (root notNil and: [root version = (rootFields at: 'version') and: [root segmentHex = (rootFields at: 'segment')
      and: [root offset = (rootFields at: 'offset') and: [root epoch = (rootFields at: 'epoch')]]]])
    ifFalse: [fail value: label , ' space.root is ' , root printString , ', the manifest says ' , rootFields printString].
  space := PBObjectSpace storage: storage.
  space listDatabases do: [:db | space openDatabase: db].
  spaces := spaces + 1.
  storage].

"One record of a segment: payload bytes of the record, the expected tag and type, whether canonical."
checkWalk := [:label :storage :segmentHex :segmentBytes :entry :byOffset |
  | pointer walked header payload envelope |
  pointer := PBAtomPointer segment: (ByteArray fromHex: segmentHex) offset: (entry at: 'offset').
  walked := byOffset at: (entry at: 'offset').
  header := walked at: 2.
  payload := walked at: 3.
  records := records + 1.
  (header kind = 1)
    ifFalse: [(header kind = (entry at: 'kind')) ifFalse: [fail value: label , ' kind of ' , segmentHex , ':' , (entry at: 'offset') printString]]
    ifTrue: [
      | loaded |
      loaded := [storage loadAt: pointer expecting: (entry at: 'tag')] on: PBDBError do: [:e |
        fail value: label , ' ' , segmentHex , ':' , (entry at: 'offset') printString , ' load: ' , e class name , ': ' , e messageText.
        nil].
      (loaded notNil and: [loaded tag ~= (entry at: 'tag')])
        ifTrue: [fail value: label , ' ' , segmentHex , ':' , (entry at: 'offset') printString , ' tag ' , loaded tag printString].
      (entry at: 'canonical' ifAbsent: [false]) == true ifTrue: [
        envelope := [PBAtomEnvelope decode: payload expecting: (entry at: 'type')] on: PBDBError do: [:e |
          fail value: label , ' ' , segmentHex , ':' , (entry at: 'offset') printString , ' decode: ' , e messageText. nil].
        envelope notNil ifTrue: [
          reencoded := reencoded + 1.
          (PBRecordHeader encodeKind: 1 payload: envelope encodeForComparison) hex
            = (segmentBytes copyFrom: (entry at: 'offset') + 1 to: (entry at: 'offset') + (entry at: 'size')) hex
            ifFalse: [fail value: label , ' ' , segmentHex , ':' , (entry at: 'offset') printString , ' does not re-encode to its bytes']]]]].

names do: [:name |
  | section dir storage |
  section := manifest at: name.
  dir := Vectors copySpace: name.
  storage := nil.
  [storage := checkSpace value: name value: dir value: (section at: 'root').
   (Vectors segmentsOf: name) do: [:segment |
     | hex bytes byOffset |
     hex := (segment at: 'segment') copyFrom: 1 to: 32.
     bytes := Vectors bytesOf: (section at: 'dir') , '/' , (segment at: 'segment').
     segments := segments + 1.
     (PBSegmentHeader decode: bytes) version = (segment at: 'format') ifFalse: [
       fail value: name , ' segment ' , hex , ' is version ' , (PBSegmentHeader decode: bytes) version printString , ', listed ' , (segment at: 'format') printString].
     byOffset := Dictionary new.
     (storage recordsOfSegment: hex) do: [:r | byOffset at: (r at: 1) put: r].
     byOffset size = (segment at: 'records') size ifFalse: [fail value: name , ' ' , hex , ' holds ' , byOffset size printString , ' records'].
     (segment at: 'records') do: [:entry |
       checkWalk value: name value: storage value: hex value: bytes value: entry value: byOffset]]]
    ensure: [storage isNil ifFalse: [storage close]. dir deleteAll]].

"The frozen space of proto_db 2.0.0rc4 (format 6): its digests first, then the same checks over the walk of
 each segment (the manifest lists no records for it). Its root is version 6."
[| frozen dir storage root |
 frozen := (Import from: 'json') JSON parse: 'rc6/frozen/v6-catalog.json' asFileReference contents.
 dir := FileSystem temp / ('pbst-copy-' , Smalltalk pid printString , '-frozen-v6-catalog').
 dir deleteAll.
 dir ensureCreateDirectory.
 storage := nil.
 [(frozen at: 'files') associations do: [:each |
    | bytes |
    bytes := ('rc6/frozen/v6-catalog/' , each key) asFileReference binaryContents.
    bytes sha256 hex asLowercase = each value ifFalse: [
      Error signal: 'frozen v6-catalog: ' , each key , ' does not match v6-catalog.json'].
    (dir / each key) binaryContents: bytes].
  root := PBRootRecord decode: (dir / 'space.root') binaryContents.
  root version = (frozen at: 'root_version') ifFalse: [fail value: 'frozen root is version ' , root version printString].
  storage := checkSpace value: 'frozen v6-catalog' value: dir value: (Dictionary new
    at: 'version' put: root version; at: 'segment' put: root segmentHex; at: 'offset' put: root offset; at: 'epoch' put: root epoch; yourself).
  ((frozen at: 'files') keys select: [:name | name endsWith: '.seg']) do: [:name |
    | hex bytes byOffset |
    hex := name copyFrom: 1 to: 32.
    bytes := (dir / name) binaryContents.
    segments := segments + 1.
    byOffset := Dictionary new.
    (storage recordsOfSegment: hex) do: [:r | byOffset at: (r at: 1) put: r].
    byOffset keys asSortedCollection do: [:offset |
      | walked payload entry |
      walked := byOffset at: offset.
      payload := walked at: 3.
      (walked at: 2) kind = 1 ifTrue: [
        | map tag |
        map := MessagePack decodeOrdered: payload strictKeys: false.
        tag := map at: 't' ifAbsent: [0].
        entry := Dictionary new at: 'offset' put: offset; at: 'kind' put: 1; at: 'tag' put: tag;
          at: 'type' put: (PBTypeRegistry nameOfTag: tag); at: 'size' put: 15 + (walked at: 2) length; at: 'canonical' put: false; yourself.
        checkWalk value: 'frozen v6-catalog' value: storage value: hex value: bytes value: entry value: byOffset]]]]
    ensure: [storage isNil ifFalse: [storage close]. dir deleteAll]] value.

"The record held of unknown_database, through the real storage."
[| dir storage section pointer held node ref entry |
 section := manifest at: 'unknown_database'.
 "The record the KeyNode of key 'held' refers to, and its tag, as the manifest lists them."
 node := ((section at: 'segments') inject: #() into: [:all :segment | all , (segment at: 'records') asArray])
   detect: [:r | (r at: 'type') = 'proto_db.avl.KeyNode'
     and: [(((r at: 'state') detect: [:kv | kv first = 'key']) last at: 'str' ifAbsent: [nil]) = 'held']].
 ref := (((node at: 'state') detect: [:kv | kv first = 'value']) last) at: 'ref'.
 entry := (((section at: 'segments') detect: [:segment | (segment at: 'segment') = ((ref at: 'segment') , '.seg')]) at: 'records')
   detect: [:r | (r at: 'offset') = (ref at: 'offset')].
 dir := Vectors copySpace: 'unknown_database'.
 storage := PBFileStorage path: dir pathString.
 [pointer := PBAtomPointer segment: (ByteArray fromHex: (ref at: 'segment')) offset: (ref at: 'offset').
  held := (PBTypeRegistry classForTag: (entry at: 'tag')) unloadedAt: pointer storage: storage.
  ((PBField path: 'tax_id') isNone matches: held) ifFalse: [fail value: 'held: isNone does not match tax_id'].
  ((PBField path: 'score') isNone matches: held) ifFalse: [fail value: 'held: isNone does not match score'].
  (((PBField path: 'tax_id') eq: 'x') matches: held) ifTrue: [fail value: 'held: eq: x matches tax_id'].
  (((PBField path: 'n') eq: 3) matches: held) ifFalse: [fail value: 'held: n = 3 does not match'].
  heldChecked := true]
    ensure: [storage close. dir deleteAll]] value.

failures do: [:f | ('FAIL ' , f) displayNl].
failures isEmpty ifFalse: [Smalltalk exit: 1].
'rc6 formats read: ' , spaces printString , ' spaces, ' , segments printString , ' segments, ' , records printString
  , ' records (' , reencoded printString , ' re-encoded), held record queried'
