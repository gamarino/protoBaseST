"EXPECT: ok 42"
"PBClusterMessage (cluster/protocol.st): the protocol-17 messages of proto_db
 cluster/protocol.py at v2.0.0rc6 (validate_message, _check_field, OPTIONAL_FIELDS,
 encode_root, decode_labeled_root; the layout of protocol 14 at v2.0.0rc4). A received map
 is validated against the field table of its type: extra fields are ignored and never
 re-encoded; an int field refuses a Float, a number field takes one; a root is nil,
 [0, nil, nil, label] (the empty space) or [epoch, 16 segment bytes, offset, label], and the
 3-item form reads with label 0 (CC17); a 5-item root (a format version above 4) is read at that
 version, of 5 to 8, and written so (a root of version 4 keeps 4 items), with proto_db's two
 refusals: a fifth item <= 4 or not an Integer is malformed and a version above 8 is one this node
 does not read; a range has start <= end; a map key that is not a str
 (or bin, msgpack-python's strict_map_key) is refused. The optional field unknown of fetched
 and commit_info (R240L) may be absent (it reads false) or a Boolean, checked when present,
 carried and re-encoded; on any other type it is an extra field, ignored. Every refusal of received bytes is
 PBClusterProtocolError, a PBCorruptionError; a message built wrong by protoBaseST itself is
 PBValidationError (a bug of ours, not a peer's).
 Pinned where proto_db's code is followed over its format spec's wording (docs/deviations.md,
 'Cluster wire messages'): a bin key is accepted by the decoder, so a bin v is a missing v and
 an extra bin key is ignored; v written as the Float 17.0 is version 17 (Python's 17.0 == 17),
 true is not; a timestamp ext (type -1) anywhere in the map, extra fields included, is refused
 when msgpack-python's Timestamp would refuse it (data of 4, 8 or 12 bytes, nanoseconds below
 10^9). A message built with an integer outside msgpack's range (2^64 or more) or with the
 3-item root form (never written, CC17) is PBValidationError."
Import from: 'protobase'.
Import from: '_check'.
| c raw head seg request fields root rejectFields refuses done permit release sample fetched |
c := Check new.
raw := [:assocs | MessagePack encode: (MessagePackMap withAll: assocs)].
head := [:type | { 'v' -> 17. 'type' -> type. 'from' -> 'n1' }].
seg := Check bytes: '5eed0000000040008000000000001004'.
fields := { 'term' -> 7. 'rid' -> 1. 'inc' -> 41. 'vs' -> 3 }.
request := PBClusterMessage type: 'request' from: 'n1' fields: fields.

"An extra field is ignored: decoded, then re-encoded without it."
c that: 'an extra field decodes, ignored' is: ((PBClusterMessage decode: (raw value: (head value: 'request') , fields , { 'extra' -> #(1 2) }))
  at: 'vs') equals: 3.
c that: 'an extra field is not re-encoded' is: (PBClusterMessage decode: (raw value: (head value: 'request') , { 'extra' -> 'x' } , fields)) encode
  equals: request encode.

"int and number fields."
c that: 'term as a Float is refused' signals: PBClusterProtocolError containing: 'term'
  during: [PBClusterMessage decode: (raw value: (head value: 'request') , { 'term' -> 7.0. 'rid' -> 1. 'inc' -> 41. 'vs' -> 3 })].
rejectFields := [:remaining | { 'term' -> 7. 'rid' -> 1. 'inc' -> 41. 'root' -> nil. 'certain' -> true. 'reason' -> 'promised'.
  'highest' -> 9. 'remaining' -> remaining }].
c that: 'remaining as a Float is accepted' is: ((PBClusterMessage decode: (raw value: (head value: 'reject') , (rejectFields value: 0.5)))
  at: 'remaining') equals: 0.5.

"Roots (CC17)."
root := PBClusterMessage rootFrom: { 0. nil. nil. 9 }.
c that: '[0, nil, nil, 9] is the empty space of label 9' is: { root label. root record. root epoch } equals: { 9. nil. 0 }.
root := PBClusterMessage rootFrom: { 3. seg. 16534 }.
c that: 'the 3-item root reads with label 0' is: { root label. root epoch. root record segment. root record offset }
  equals: { 0. 3. seg. 16534 }.
c that: 'a root of a 15-byte segment is refused' signals: PBClusterProtocolError containing: 'root'
  during: [PBClusterMessage decode: (raw value: (head value: 'commit_query') , { 'rid' -> 9. 'inc' -> 43.
    'root' -> { 4. seg copyFrom: 1 to: 15. 26. 7 } })].

"Ranges and map keys."
c that: 'a range with start > end is refused' signals: PBClusterProtocolError containing: 'ranges'
  during: [PBClusterMessage decode: (raw value: (head value: 'commit_info') , { 'rid' -> 9. 'inc' -> 43. 'persisted' -> false.
    'ranges' -> { { seg. 184. 26 } } })].
c that: 'a map with an integer key is refused' signals: PBClusterProtocolError
  during: [PBClusterMessage decode: (raw value: (head value: 'request') , fields , { 5 -> 1 })].

c that: 'PBClusterProtocolError is a PBCorruptionError' isTrue: (PBClusterProtocolError inheritsFrom: PBCorruptionError).

"Built wrong by protoBaseST: PBValidationError."
c that: 'building a message without one of its fields is refused' signals: PBValidationError containing: 'vs'
  during: [PBClusterMessage type: 'request' from: 'n1' fields: (fields copyFrom: 1 to: 3)].
c that: 'building a message with a field of another type is refused' signals: PBValidationError containing: 'root'
  during: [PBClusterMessage type: 'request' from: 'n1' fields: fields , { 'root' -> nil }].

"proto_db's code over its format spec's wording."
c that: 'a bin v is a missing v' signals: PBClusterProtocolError containing: 'version'
  during: [PBClusterMessage decode: (raw value: { #[118] -> 17. 'type' -> 'want'. 'from' -> 'n1' })].
c that: 'an extra bin key is ignored' is: (PBClusterMessage decode: (raw value: (head value: 'want') , { #[120] -> 1 })) encode
  equals: (raw value: (head value: 'want')).
c that: 'v as the Float 17.0 is version 17' is: (PBClusterMessage decode: (raw value: { 'v' -> 17.0. 'type' -> 'want'. 'from' -> 'n1' })) type
  equals: 'want'.
c that: 'v as true is refused' signals: PBClusterProtocolError containing: 'version'
  during: [PBClusterMessage decode: (raw value: { 'v' -> true. 'type' -> 'want'. 'from' -> 'n1' })].

"Timestamp exts, as msgpack-python's Timestamp reads them."
c that: 'a 2-byte timestamp in an extra field is refused' signals: PBClusterProtocolError containing: 'timestamp'
  during: [PBClusterMessage decode: (raw value: (head value: 'want') , { 'extra' -> { MessagePackExt type: -1 data: #[0 0] } })].
c that: 'a 12-byte timestamp of 10^9 nanoseconds is refused' signals: PBClusterProtocolError containing: 'timestamp'
  during: [PBClusterMessage decode: (raw value: (head value: 'want') , { 'extra' -> (MessagePackMap withAll: {
    'k' -> (MessagePackExt type: -1 data: (Check bytes: '3b9aca000000000000000000')) }) })].
c that: 'a valid timestamp and another ext in extra fields are ignored' is: (PBClusterMessage decode: (raw value: (head value: 'want')
    , { 'a' -> (MessagePackExt type: -1 data: (Check bytes: '3b9ac9ff0000000000000000')). 'b' -> (MessagePackExt type: 5 data: #[0 0]) })) type
  equals: 'want'.

"Built wrong: integers outside msgpack's range, the 3-item root."
c that: 'an int field of 2^64 is refused when built' signals: PBValidationError containing: 'term'
  during: [PBClusterMessage type: 'request' from: 'n1' fields: { 'term' -> (2 raisedTo: 64). 'rid' -> 1. 'inc' -> 41. 'vs' -> 3 }].
c that: 'a range end of 2^64 is refused when built' signals: PBValidationError containing: 'ranges'
  during: [PBClusterMessage type: 'commit_info' from: 'n1' fields: { 'rid' -> 9. 'inc' -> 43. 'persisted' -> false.
    'ranges' -> { { seg. 26. 2 raisedTo: 64 } } }].
c that: 'the 3-item root form is refused when built' signals: PBValidationError containing: 'root'
  during: [PBClusterMessage type: 'commit_query' from: 'n1' fields: { 'rid' -> 9. 'inc' -> 43. 'root' -> { 3. seg. 16534 } }].

"The rows of proto_db test_cluster_protocol.py the families above do not cover (Task 18): a
 received field of the wrong shape is refused, whatever the message type."
refuses := [:type :assocs | [PBClusterMessage decode: (raw value: (head value: type) , assocs). 'decoded']
  on: PBClusterProtocolError do: [:e | 'refused']].
done := [:copies | { 'term' -> 1. 'seq' -> 1. 'inc' -> 1. 'outcome' -> 'committed'. 'root' -> { 2. seg. 64. 4 }.
  'copies' -> copies. 'ranges' -> nil }].
c that: 'copies must be an Array of member ids' is:
  ({ nil. 'n1'. #(1). { #[110 49] }. #('n1' 'n2') } collect: [:bad | refuses value: 'done' value: (done value: bad)])
  equals: #('refused' 'refused' 'refused' 'refused' 'decoded').
permit := { 'term' -> 9. 'rid' -> 2. 'seq' -> 5. 'inc' -> 7. 'root' -> nil. 'certain' -> false. 'valid' -> 0.5 }.
c that: 'a permit after is nil or a positive seq and a member, and required' is:
  (({ #(0 'n2'). #(4). #(4 2). 'n2'. #(4 'n2' 1). nil. #(4 'n2') } collect: [:bad |
      refuses value: 'permit' value: permit , { 'after' -> bad }]) copyWith: (refuses value: 'permit' value: permit))
  equals: #('refused' 'refused' 'refused' 'refused' 'refused' 'decoded' 'decoded' 'refused').
release := { 'term' -> 9. 'inc' -> 11. 'root' -> nil. 'committed' -> nil. 'certain' -> true. 'held' -> true }.
c that: 'the release fairness hints are typed' is:
  ({ { 'next' -> 3. 'more' -> true }. { 'next' -> #[110 50]. 'more' -> true }. { 'next' -> 'n2'. 'more' -> 1 }.
     { 'next' -> 'n2' }. { 'next' -> nil. 'more' -> false } } collect: [:bad | refuses value: 'release' value: release , bad])
  equals: #('refused' 'refused' 'refused' 'refused' 'decoded').
c that: 'another protocol version is refused' signals: PBClusterProtocolError containing: 'version'
  during: [PBClusterMessage decode: (raw value: { 'v' -> 13. 'type' -> 'request'. 'from' -> 'n1' } , fields)].
"proto_db test_protocol_version_17 (rc6 tests/unit/test_format_v7.py; R51, D75): the protocol version is 17, a
 query message carries v 17, and the same message with v 15 or 16 is refused."
c that: 'rc6 test_protocol_version_17' is: [ | map |
    map := MessagePack decode: (PBClusterMessage type: 'query' from: 'n0'
      fields: { 'rid' -> 1. 'inc' -> 1. 'ballot' -> 1. 'vs' -> 0 }) encode.
    { PBClusterMessage protocolVersion. (map associations detect: [:a | a key = 'v']) value } ,
      (#(15 16) collect: [:older |
        [PBClusterMessage decode: (raw value: (map associations collect: [:a |
            a key = 'v' ifTrue: ['v' -> older] ifFalse: [a]])). 'decoded']
          on: PBClusterProtocolError do: [:e | e return: 'refused']]) ] value
  equals: #(17 17 'refused' 'refused').
c that: 'garbage bytes and a map that is not one are refused' is:
  ({ #[193 193 193]. MessagePack encode: #(1 2 3) } collect: [:bytes |
    [PBClusterMessage decode: bytes. 'decoded'] on: PBClusterProtocolError do: [:e | 'refused']])
  equals: #('refused' 'refused').
"proto_db's text for a body that is not a map names the Python type msgpack-python decodes (validate_message,
 type(msg).__name__); the bodies are msgpack.packb of [1, 2, 3], 5, 'x', b'x', 1.5, True, None, ExtType(5, b'')
 and Timestamp(1, 0), and the texts those of proto_db v2.0.0rc6's decode_message (recorded with the rc6 venv)."
c that: 'a body that is not a map is refused naming its Python type, as proto_db does'
  is: (#('93010203' '05' 'a178' 'c40178' 'cb3ff8000000000000' 'c3' 'c0' 'c70005' 'd6ff00000001') collect: [:hex |
    [PBClusterMessage decode: (Check bytes: hex). 'decoded'] on: PBClusterProtocolError do: [:e | e return: e messageText]])
  equals: #('A message must be a map, got list' 'A message must be a map, got int' 'A message must be a map, got str'
    'A message must be a map, got bytes' 'A message must be a map, got float' 'A message must be a map, got bool'
    'A message must be a map, got NoneType' 'A message must be a map, got ExtType' 'A message must be a map, got Timestamp').
"proto_db test_replicate_no_longer_carries_pred_committed (rc6 tests/unit/test_cluster_protocol.py:102): the
 replicate message has no pred_committed field (protocol 13, D55), and the protocol version is 17 (16: the
 precondition model, R51; 17: format-8 records, D75)."
c that: 'rc6 test_replicate_no_longer_carries_pred_committed'
  is: { (PBClusterMessage schema at: 'replicate') anySatisfy: [:f | f key = 'pred_committed']. PBClusterMessage protocolVersion }
  equals: #(false 17).
c that: 'records and segments are validated; replicate has no pred_committed' is:
  { refuses value: 'records' value: { 'term' -> 1. 'rid' -> 1. 'inc' -> 1. 'index' -> 0. 'records' -> { { #[1 2 3 4 5]. 1. nil } } }.
    refuses value: 'records' value: { 'term' -> 1. 'rid' -> 1. 'inc' -> 1. 'index' -> 0. 'records' -> { { seg. 1. nil } } }.
    refuses value: 'fetch' value: { 'rid' -> 1. 'inc' -> 1. 'segment' -> #[120]. 'offset' -> 0 }.
    ((PBClusterMessage schema at: 'replicate') anySatisfy: [:f | f key = 'pred_committed']).
    PBClusterMessage protocolVersion }
  equals: { 'refused'. 'decoded'. 'refused'. false. 17 }.
"proto_db test_every_message_carries_the_protocol_version_and_sender and
 test_message_roundtrip_through_a_frame: the map of a built message holds v 17, its type and
 its sender; one message of every type of the table, with every optional field set and with
 every one of them nil, comes back from a frame equal, byte for byte."
c that: 'every message carries the protocol version, its type and its sender'
  is: [ | map | map := MessagePack decode: request encode.
    { (map associations detect: [:a | a key = 'v']) value. (map associations detect: [:a | a key = 'type']) value.
      (map associations detect: [:a | a key = 'from']) value. request type. request from } ] value
  equals: #(17 'request' 'n1' 'request' 'n1').
sample := [:kind :full | kind = #int ifTrue: [3] ifFalse: [
  kind = #number ifTrue: [0.25] ifFalse: [
  kind = #str ifTrue: ['busy'] ifFalse: [
  kind = #bool ifTrue: [full] ifFalse: [
  kind = #root ifTrue: [full ifTrue: [{ 5. seg. 80. 3 }] ifFalse: [nil]] ifFalse: [
  kind = #records ifTrue: [full ifTrue: [{ { seg. 80. #[1 2 3] }. { seg. 26. nil } }] ifFalse: [#()]] ifFalse: [
  kind = #uuid ifTrue: [seg] ifFalse: [
  kind = #optBytes ifTrue: [full ifTrue: [#[1 2 3]] ifFalse: [nil]] ifFalse: [
  kind = #optStr ifTrue: [full ifTrue: ['n2'] ifFalse: [nil]] ifFalse: [
  kind = #ranges ifTrue: [full ifTrue: [{ { seg. 26. 90 } }] ifFalse: [nil]] ifFalse: [
  kind = #strs ifTrue: [full ifTrue: [#('n1' 'n4')] ifFalse: [#()]] ifFalse: [
  kind = #after ifTrue: [full ifTrue: [#(4 'n2')] ifFalse: [nil]] ifFalse: [
  Error signal: 'no sample for ' , kind printString]]]]]]]]]]]]].
c that: 'one message of every type round-trips through a frame'
  is: ((PBClusterMessage schema keys asSortedCollection asArray) reject: [:type |
    #(true false) allSatisfy: [:full | | m back |
      m := PBClusterMessage type: type from: 'peer-a' fields: ((PBClusterMessage schema at: type) collect: [:f |
        f key -> (sample value: f value value: full)]).
      back := PBClusterFrame decode: (PBClusterFrame encode: m to: 'n2' key: nil) to: 'n2' key: nil.
      back type = type and: [back from = 'peer-a' and: [back encode = m encode]]]])
  equals: #().

"The optional field unknown of fetched and commit_info (protocol 14 on, OPTIONAL_FIELDS, R240L), and
 the 5-item root (encode_root, decode_labeled_root; written since protocol 16)."
fetched := { 'rid' -> 8. 'inc' -> 43. 'segment' -> seg. 'offset' -> 26. 'data' -> nil }.
c that: 'a fetched without unknown reads unknown false and re-encodes without it'
  is: [ | m | m := PBClusterMessage decode: (raw value: (head value: 'fetched') , fetched).
    { m at: 'unknown'. m includesField: 'unknown'. m encode = (raw value: (head value: 'fetched') , fetched) } ] value
  equals: #(false false true).
c that: 'a fetched with unknown true carries it and re-encodes it byte for byte'
  is: [ | bytes m | bytes := raw value: (head value: 'fetched') , fetched , { 'unknown' -> true }.
    m := PBClusterMessage decode: bytes.
    { m at: 'unknown'. m includesField: 'unknown'. m encode = bytes } ] value
  equals: #(true true true).
c that: 'an unknown that is not a Boolean is refused' signals: PBClusterProtocolError containing: 'unknown'
  during: [PBClusterMessage decode: (raw value: (head value: 'fetched') , fetched , { 'unknown' -> 1 })].
c that: 'a commit_info with unknown false carries it'
  is: [ | bytes m | bytes := raw value: (head value: 'commit_info') , { 'rid' -> 9. 'inc' -> 43. 'persisted' -> false.
      'ranges' -> nil. 'unknown' -> false }.
    m := PBClusterMessage decode: bytes.
    { m at: 'unknown'. m includesField: 'unknown'. m encode = bytes } ] value
  equals: #(false true true).
c that: 'unknown on another type is an extra field, ignored and not re-encoded'
  is: (PBClusterMessage decode: (raw value: (head value: 'request') , fields , { 'unknown' -> 5 })) encode
  equals: request encode.
c that: 'a built fetched may carry unknown, encoded after the fields'
  is: (PBClusterMessage type: 'fetched' from: 'n1' fields: fetched , { 'unknown' -> true }) encode
  equals: (raw value: (head value: 'fetched') , fetched , { 'unknown' -> true }).
c that: 'a 5-item root whose fifth item is 4 or less or not an Integer is malformed'
  is: ({ 4. 2. 5.0. true. nil } collect: [:version |
    [PBClusterMessage rootFrom: { 4. seg. 26. 7. version }. 'accepted']
      on: PBClusterProtocolError do: [:e | (e messageText includesSubstring: 'Malformed root format version')
        ifTrue: ['malformed'] ifFalse: [e messageText]]])
  equals: #('malformed' 'malformed' 'malformed' 'malformed' 'malformed').
c that: 'a 5-item root of format 5 to 8 is read at its version, and written back with it'
  is: ({ 5. 6. 7. 8 } collect: [:version | | m |
    m := PBClusterMessage decode: (raw value: (head value: 'commit_query') , { 'rid' -> 9. 'inc' -> 43.
        'root' -> { 4. seg. 26. 7. version } }).
    { (PBClusterMessage rootFrom: (m at: 'root')) record version. PBClusterMessage rootValue: (PBClusterMessage rootFrom: (m at: 'root')) }])
  equals: ({ 5. 6. 7. 8 } collect: [:version | { version. { 4. seg. 26. 7. version } }]).
c that: 'a 5-item root above format 8 is a version this node does not read'
  is: ({ 9. 10 } collect: [:version |
    [PBClusterMessage decode: (raw value: (head value: 'commit_query') , { 'rid' -> 9. 'inc' -> 43.
        'root' -> { 4. seg. 26. 7. version } }). 'accepted']
      on: PBClusterProtocolError do: [:e | (e messageText includesSubstring: 'A root of format version ' , version printString
          , ', which this version does not read') ifTrue: ['unread'] ifFalse: [e messageText]]])
  equals: #('unread' 'unread').

c report displayNl.
