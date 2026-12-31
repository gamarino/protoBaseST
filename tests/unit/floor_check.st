"EXPECT: ok 6"
"The floor check (src/protobase/floor.st, final review I1) on the floor: every probe passes, so
 the package loads, and check answers true. The refusal's text names the floor and each missing
 capability (the refusal itself, at load time, is floor_refuses_without_bytes_written.st,
 floor_refuses_without_compare_and_set.st, floor_refuses_without_kmeans_primitive.st,
 floor_refuses_without_scoped_value.st, floor_refuses_without_file_identity.st,
 floor_refuses_without_ensure_once.st and floor_refuses_without_value_collections.st). The probes cover what
 protoBaseST calls of the floor, or relies on: the value collections and value classes the verified catalog model
 is made of (protoST 0.20.0, decisions V-30 and V-33), an ensure: cleanup run once and JSON parse: answering correctly rounded Floats (protoST 0.19.1, decision P5-50),
 ScopedValue (the purity and root-held scopes, decision P4-100), the open-file
 identity of BinaryFile and the open option #nonBlocking (read_data_file, modules/base.st),
 Object >> compareAndSet:from:to: (the write-once publishers), ConnectionTimedOut >> bytesWritten (the TCP
 sender) and the four Float primitives of the vector kernel."
Import from: 'protobase'.
Import from: '_check'.

| c |
c := Check new.
c that: 'on the floor binary no capability is missing'
  is: PBFloor missing equals: #().
c that: 'check answers true on the floor'
  is: PBFloor check equals: true.
c that: 'the probes name the value collections and value classes, the run-once ensure:, the rounded JSON Floats, the scoped values, the open-file identity, the write-once CAS, the transport capability and the four vector primitives, each with its release'
  is: (PBFloor probes collect: [:each | each first])
  equals: #('ValueSequence, ValueMap and ValueSet (protoST 0.20.0)'
    'Object class >> valueSubclass:instanceVariableNames: (protoST 0.20.0)'
    'ensure: runs a cleanup that returns after a normal exit once (protoST 0.19.1)'
    'JSON parse: answers correctly rounded Floats (protoST 0.19.1)'
    'ScopedValue class >> default:, ScopedValue >> value:during: and value (protoST 0.19.0)'
    'BinaryFile >> stat (protoST 0.18.0)' 'BinaryFile >> realPath (protoST 0.18.0)'
    'BinaryFile >> isSameFileAs: (protoST 0.18.0)'
    'BinaryFile class >> options with #nonBlocking (protoST 0.18.0)'
    'Object >> compareAndSet:from:to: (protoST 0.17.0)'
    'ConnectionTimedOut >> bytesWritten (protoST 0.16.1, protoIO 0.7.1)'
    'Float class >> fsum: (protoST 0.15.0)' 'Float class >> fsumOfProducts:with: (protoST 0.15.0)'
    'Float class >> fsumOfSquaredDifferences:with: (protoST 0.15.0)'
    'Float class >> fsumOfPowSquaredDifferences:with: (protoST 0.16.0)').
c that: 'the requirement names the release, the protoST floor and its protoIO'
  is: PBFloor requirement equals: 'protoBaseST 0.7.0 requires protoST 0.20.0 or later (protoIO 0.8.0)'.
c that: 'the refusal states the requirement, then every missing capability'
  is: (PBFloor refusalFor: #('A' 'B'))
  equals: 'protoBaseST 0.7.0 requires protoST 0.20.0 or later (protoIO 0.8.0); this protoST lacks A, B. Build protoST 0.20.0 or later against protoIO 0.8.0 (README, Requirements).'.
c that: 'each probe answers a Boolean, the same twice'
  is: ((1 to: 2) collect: [:i | PBFloor probes collect: [:each | (each at: 2) value]])
  equals: ((1 to: 2) collect: [:i | PBFloor probes collect: [:each | true]]).
c report displayNl.
