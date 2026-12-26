"EXPECT: messages ok rc4 24 rc6 24 invalid rc4 5 rc6 5"
"The message frames of the cluster section (README, 'Using the vectors', 8) and the invalid
 vectors of layer 'message', read with PBClusterMessage, in both vendored editions:
   rc6 messages/*.frame  one frame of each of the 22 types, unknown-root (a commit_query whose
                     root is nil) and fetched-unknown (a fetched carrying the optional unknown):
                     all at v 17, recorded by proto_db v2.0.0rc6, the protocol protoBaseST speaks
                     (phase 4, Task 20): the 4-byte big-endian length equals the body's size; the
                     body decodes (decode:, a receiver's path) to the listed type and sender, and
                     each field of the type, and each optional field the manifest lists, describes
                     (PBNotation describeRaw:) as the manifest's typed value; a root, ranges or after
                     field read into its value (rootFrom:, rangesFrom:, afterFrom:) and written back
                     (rootValue:, rangesValue:) describes the same; encode gives the body byte for
                     byte (Not-confirmed item 6 of the phase-4 plan).
   rc4 messages/*.frame  the same 24 frames at v 14, recorded by proto_db v2.0.0rc4: decode-only
                     history (pre-flight F8): the body decodes at its recorded version
                     (decodeRecorded:protocol: with the listed v, which must be 14) with the same
                     checks; encode gives the body byte for byte but for its version, 17 (the
                     map's first key is v, after a fixmap or map16 header, a positive fixint at
                     both versions); and decode: refuses the recorded body (another version).
   invalid message-* each body (after its 4-byte length) is refused with
                     PBClusterProtocolError, except message-oversized: a length over 64 MiB is
                     the frame layer's refusal (PBClusterFrame), verified by cluster.st. In the
                     rc6 edition each refusal is for the vector's own fault, with the text
                     proto_db v2.0.0rc6's decode_message gives (validate_message): message-version
                     is a message at 16, which a node of 17 refuses by its version; the others are
                     at 17 and are refused for their type, field or shape, never by their version."
Import from: 'protobase'.
Import from: '_vectors'.
| failures body schema typed optional editions counts |
failures := OrderedCollection new.
schema := PBClusterMessage schema.
"proto_db OPTIONAL_FIELDS (the same at v2.0.0rc4 and v2.0.0rc6)."
optional := Dictionary new.
optional at: 'fetched' put: #('unknown'); at: 'commit_info' put: #('unknown').

"The body of a frame: the bytes after its 4-byte big-endian length, which must be their size."
body := [:id :bytes |
  ((bytes size >= 4) and: [(bytes unsignedLongAt: 1 bigEndian: true) = (bytes size - 4)]) ifFalse: [
    failures add: id , ': the length prefix is not the size of the body'].
  bytes copyFrom: 5 to: bytes size].

"The wire value of a field read into its value and written back (the kinds with a reader)."
typed := Dictionary new.
typed at: #root put: [:v | PBClusterMessage rootValue: (PBClusterMessage rootFrom: v)];
  at: #ranges put: [:v | PBClusterMessage rangesValue: (PBClusterMessage rangesFrom: v)];
  at: #after put: [:v | PBClusterMessage afterFrom: v].

"The text proto_db v2.0.0rc6's decode_message gives for each invalid message vector of the rc6 edition
 (validate_message's texts; recorded with the rc6 interop venv, tests/interop/env_rc6.sh)."
editions := Dictionary new.
editions at: 'rc6' put: (Dictionary new
  at: 'message-version' put: 'Unsupported protocol version 16 (this node speaks version 17)';
  at: 'message-unknown-type' put: 'Unknown message type ''nope''';
  at: 'message-ill-typed' put: 'Field ''term'' of a ''renew'' message must be a valid int, got ''7''';
  at: 'message-missing-field' put: 'A ''renew'' message lacks the field ''vs''';
  at: 'message-not-a-map' put: 'A message must be a map, got list';
  yourself).
"The texts of proto_db v2.0.0rc4's decode_message (cluster/protocol.py:286-304, PROTOCOL_VERSION 14) for the
 rc4 edition's invalid vectors, each decoded as a message recorded at protocol 14 (decodeRecorded:protocol:),
 so a vector is refused for its own fault, not for its version (final review M14)."
editions at: 'rc4' put: (Dictionary new
  at: 'message-version' put: 'Unsupported protocol version 13 (this node speaks version 14)';
  at: 'message-unknown-type' put: 'Unknown message type ''nope''';
  at: 'message-ill-typed' put: 'Field ''term'' of a ''renew'' message must be a valid int, got ''7''';
  at: 'message-missing-field' put: 'A ''renew'' message lacks the field ''vs''';
  at: 'message-not-a-map' put: 'A message must be a map, got list';
  yourself).
counts := Dictionary new.

#('rc4' 'rc6') do: [:edition |
  | manifest cluster recorded passed invalid texts refusedInvalid |
  Vectors edition: edition.
  manifest := Vectors manifest.
  cluster := manifest at: 'cluster'.
  recorded := edition = 'rc6' ifTrue: [PBClusterMessage protocolVersion] ifFalse: [14].
  passed := 0.
  (cluster at: 'messages') size = 24 ifFalse: [
    failures add: edition , ': the manifest lists ' , (cluster at: 'messages') size printString , ' frames, not 24'].
  (cluster at: 'messages') do: [:entry |
    | id frameBody message listed problems |
    id := edition , ' ' , (entry at: 'id').
    problems := failures size.
    frameBody := body value: id value: (Vectors bytesOf: (entry at: 'file')).
    listed := Dictionary new.
    ((entry at: 'message') at: 'mpmap') do: [:pair | listed at: ((pair at: 1) at: 'str') put: (pair at: 2)].
    ((listed at: 'v') at: 'int') = (edition = 'rc6' ifTrue: ['17'] ifFalse: ['14']) ifFalse: [
      failures add: id , ': the manifest lists v ' , ((listed at: 'v') at: 'int')].
    edition = 'rc6'
      ifTrue: [
        "A receiver's path: the frame is a message of the protocol this node speaks."
        message := [PBClusterMessage decode: frameBody]
          on: PBDBError do: [:e | failures add: id , ': decode: ' , e class name , ' ' , e messageText. nil]]
      ifFalse: [
        message := [PBClusterMessage decodeRecorded: frameBody protocol: ((listed at: 'v') at: 'int') asNumber]
          on: PBDBError do: [:e | failures add: id , ': ' , e class name , ' ' , e messageText. nil].
        ([PBClusterMessage decode: frameBody. false] on: PBClusterProtocolError do: [:e |
            e return: (e messageText includesSubstring: 'Unsupported protocol version 14')]) ifFalse: [
          failures add: id , ': decode: did not refuse a frame recorded at protocol 14']].
    message isNil ifFalse: [
      (message type = (entry at: 'type') and: [message type = ((listed at: 'type') at: 'str')
          and: [message from = ((listed at: 'from') at: 'str')]])
        ifFalse: [failures add: id , ': type ' , message type printString , ' from ' , message from printString].
      (schema at: message type) do: [:field |
        | value expected |
        value := message at: field key.
        expected := listed at: field key ifAbsent: [nil].
        (PBNotation describeRaw: value) = expected ifFalse: [
          failures add: id , ': field ' , field key , ' is ' , (PBNotation describeRaw: value) printString , ', the manifest says ' , expected printString].
        (typed includesKey: field value) ifTrue: [
          | back |
          back := (typed at: field value) value: value.
          (PBNotation describeRaw: back) = expected ifFalse: [
            failures add: id , ': field ' , field key , ' read and written back is ' , (PBNotation describeRaw: back) printString]]].
      (optional at: message type ifAbsent: [#()]) do: [:name |
        (listed includesKey: name) = (message includesField: name) ifFalse: [
          failures add: id , ': the optional field ' , name , ' is carried: ' , (message includesField: name) printString].
        ((listed includesKey: name) and: [(PBNotation describeRaw: (message at: name)) ~= (listed at: name)]) ifTrue: [
          failures add: id , ': the optional field ' , name , ' is ' , (PBNotation describeRaw: (message at: name)) printString]].
      listed keys size = ((schema at: message type) size + 3
          + ((optional at: message type ifAbsent: [#()]) count: [:name | listed includesKey: name])) ifFalse: [
        failures add: id , ': the manifest lists other fields than the table'].
      edition = 'rc6'
        ifTrue: [
          message encode = frameBody ifFalse: [failures add: id , ': encode differs from the frame body']]
        ifFalse: [
          ([:at | (frameBody copyFrom: at to: at + 2) = #[161 118 14]
              and: [message encode = ((frameBody copyFrom: 1 to: at - 1) , (ByteArray withAll: { 161. 118. PBClusterMessage protocolVersion })
                , (frameBody copyFrom: at + 3 to: frameBody size))]]
            value: ((frameBody at: 1) = 16rDE ifTrue: [4] ifFalse: [2]))
            ifFalse: [failures add: id , ': encode differs from the frame body but for its version']]].
    failures size = problems ifTrue: [passed := passed + 1]].
  counts at: edition put: passed.

  "invalid vectors of layer message"
  texts := editions at: edition.
  refusedInvalid := 0.
  invalid := (manifest at: 'invalid') select: [:e | (e at: 'layer') = 'message'].
  invalid size = 6 ifFalse: [failures add: edition , ': the manifest lists ' , invalid size printString , ' invalid message vectors, not 6'].
  (invalid reject: [:e | (e at: 'id') = 'message-oversized']) do: [:e |
    | outcome wanted |
    (e at: 'error') = 'protocol' ifFalse: [failures add: edition , ' ' , (e at: 'id') , ': the listed error is ' , (e at: 'error')].
    wanted := texts isNil ifTrue: [nil] ifFalse: [texts at: (e at: 'id') ifAbsent: ['(no recorded text)']].
    outcome := [| b | b := body value: (e at: 'id') value: (Vectors bytesOf: (e at: 'file')).
        edition = 'rc4' ifTrue: [PBClusterMessage decodeRecorded: b protocol: 14] ifFalse: [PBClusterMessage decode: b].
        'accepted']
      on: PBDBError do: [:x |
        ((x isKindOf: PBClusterProtocolError) and: [wanted isNil or: [x messageText = wanted]])
          ifTrue: [nil]
          ifFalse: [x class name , ': ' , x messageText printString
            , (wanted isNil ifTrue: [''] ifFalse: [', ' , edition , ' refuses it with ' , wanted printString])]].
    outcome isNil
      ifTrue: [refusedInvalid := refusedInvalid + 1]
      ifFalse: [failures add: edition , ' ' , (e at: 'id') , ': ' , outcome]].
  counts at: edition , ' invalid' put: refusedInvalid].
Vectors edition: 'rc4'.

failures isEmpty ifFalse: [failures do: [:f | ('FAIL ' , f) displayNl]. Smalltalk exit: 1].
'messages ok rc4 ' , (counts at: 'rc4') printString , ' rc6 ' , (counts at: 'rc6') printString
  , ' invalid rc4 ' , (counts at: 'rc4 invalid') printString , ' rc6 ' , (counts at: 'rc6 invalid') printString
