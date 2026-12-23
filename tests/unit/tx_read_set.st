"EXPECT: ok 33"
"The read log of a transaction (phase 4, Task 8; rewritten from the read sets of plan Task 13, decision
 P4-22; rc6 get_root_object, root_names, get_mutable, mutable_names, token), on a copy of the database
 vector: the first read of a root records its unit with the token of its base value (an atom's storage
 pointer, a plain value's exact token, #absent for an absent name); reading again changes nothing (R8);
 rootNames records #rootNames and mutableNames #cellNames, each with the token of the base's name tuple;
 getMutable: records #cell. A collection root records #rootPresence, expecting the type name of its
 class, and answers the transaction's linked copy (Task 9), whose pointer is the base's. A transaction reads the version that was current when it started. Tokens tell
 apart values that are equal keys: 1 and 1.0, Decimal 1 and Decimal 1.00; a value holding atoms is its
 exact token and the atoms' pointers.
 The read log is persistent: a record answers a new log and leaves the previous one unchanged, the
 first-observation order is kept, and a unit is recorded once (the first observation wins, R8)."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_spaces'.

| c base space db tx people invoice reads list token b first second later unit rootUnit wholeUnit presenceUnit cellUnit expected log |
c := Check new.
base := FileSystem temp / ('pbst-tx-read-set-' , Smalltalk pid printString , '-' , Time microsecondClockValue printString).
base ensureCreateDirectory.
'../conformance/vectors/database' asFileReference files do: [:f | f copyTo: base / f basename].
space := PBObjectSpace storage: (PBFileStorage path: base).
db := space openDatabase: 'db'.
unit := [:k :n | PBUnit kind: k root: n key: nil index: nil].
rootUnit := [:n | unit value: #root value: n].
wholeUnit := [:n | unit value: #whole value: n].
presenceUnit := [:n | unit value: #rootPresence value: n].
cellUnit := [:n | PBUnit kind: #cell root: nil key: n index: nil].
expected := [:aTr :aUnit | aTr _readLog expectedFor: aUnit ifAbsent: ['not recorded']].
tx := db newTransaction.
c that: 'nothing read yet' is: tx _readLog isEmpty equals: true.
c that: 'rootNames' is: tx rootNames asArray
  equals: #('bag' 'hash' 'hnsw' 'invoice' 'ivf' 'multi' 'people' 'set' 'tags' 'vectors').
c that: 'rootNames records #rootNames with the base''s name tuple'
  is: (expected value: tx value: (unit value: #rootNames value: nil))
  equals: (PBTokens of: (PBTuple withAll: #('bag' 'hash' 'hnsw' 'invoice' 'ivf' 'multi' 'people' 'set' 'tags' 'vectors'))).
people := tx getRootObject: 'people'.
invoice := tx getRootObject: 'invoice'.
c that: 'an absent root reads nil' is: (tx getRootObject: 'nope') equals: nil.
reads := tx _readLog preconditions.
c that: 'four units' is: reads size equals: 4.
c that: 'in first-observation order' is: (reads collect: [:each | each key kind]) asArray equals: #(#rootNames #rootPresence #root #root).
c that: 'a collection root''s token is its type name, under #rootPresence' is: (expected value: tx value: (presenceUnit value: 'people')) equals: people class typeName.
c that: 'and its linked copy has the base''s pointer' is: people pointer equals: (tx _root objects getAt: 'people') pointer.
c that: 'the record''s, under #root' is: (expected value: tx value: (rootUnit value: 'invoice')) equals: invoice pointer.
c that: 'an absent name''s token' is: (expected value: tx value: (rootUnit value: 'nope')) == #absent equals: true.
tx getRootObject: 'people'. tx getRootObject: 'nope'. tx getRootObject: 'invoice'.
c that: 'reading again changes nothing' is: tx _readLog preconditions equals: reads.
c that: 'the same tokens' is: (expected value: tx value: (presenceUnit value: 'people')) equals: people class typeName.
c that: 'the snapshot value again' is: (tx getRootObject: 'people') pointer equals: people pointer.
"Mutable cells."
c that: 'mutableNames' is: tx mutableNames asArray equals: #('counter').
c that: 'mutableNames records #cellNames'
  is: (expected value: tx value: (unit value: #cellNames value: nil)) equals: (PBTokens of: (PBTuple withAll: #('counter'))).
c that: 'getMutable:' is: ((PBMutableObject name: 'counter') get: tx) equals: 5.
c that: 'a plain value''s token is its exact token' is: (expected value: tx value: (cellUnit value: 'counter')) equals: (PBKeys exactToken: 5).
c that: 'an absent cell' is: (tx getMutable: 'nope') equals: nil.
c that: 'an absent cell''s token' is: (expected value: tx value: (cellUnit value: 'nope')) == #absent equals: true.
c that: 'the cell units follow the root units' is: tx _readLog preconditions size equals: 7.
"Tokens."
c that: '1 and 1.0' isTrue: (PBTokens of: 1) ~= (PBTokens of: 1.0).
c that: 'Decimal 1 and 1.00' isTrue: (PBTokens of: (Decimal fromString: '1')) ~= (PBTokens of: (Decimal fromString: '1.00')).
list := PBCodec canonical: { 1. people. PBTuple withAll: { invoice } }.
token := PBTokens of: list.
c that: 'a value holding atoms' is: token
  equals: (PBTuple withAll: { PBKeys exactToken: list. PBTuple withAll: { people pointer. invoice pointer } }).
tx abort.
space close.
"Snapshot reads: a transaction keeps the version current when it started, even after
 space.root moves on (here rewritten to another SpaceRoot of the same segment)."
b := SpaceBuilder segment: (ByteArray fromHex: '2b2b2b2b2b2b2b2b2b2b2b2b2b2b2b2b').
first := b spaceWithDatabase: 'db' roots: { 'x' -> 1 } mutables: #() oids: 10.
second := b spaceWithDatabase: 'db' roots: { 'x' -> 2. 'y' -> 3 } mutables: #() oids: 60.
space := PBObjectSpace storage: (PBFileStorage path: (b writeTo: base / 'moving' root: first)).
tx := (space openDatabase: 'db') newTransaction.
b writeTo: base / 'moving' root: second.
later := (space openDatabase: 'db') newTransaction.
c that: 'the started transaction reads its version' is: (tx getRootObject: 'x') equals: 1.
c that: 'and its names' is: tx rootNames asArray equals: #('x').
c that: 'a later transaction reads the new one' is: (later getRootObject: 'x') equals: 2.
c that: 'a plain root''s token' is: (expected value: tx value: (rootUnit value: 'x')) equals: (PBKeys exactToken: 1).
tx abort. later abort.
space close.

"The persistent read log."
first := PBReadLog empty record: (rootUnit value: 'b') expected: 2.
second := first record: (rootUnit value: 'a') expected: 1.
c that: 'the earlier log is unchanged' is: first preconditions size equals: 1.
c that: 'and does not hold the new unit' is: (first includes: (rootUnit value: 'a')) equals: false.
c that: 'the new log holds both' is: (second expectedFor: (rootUnit value: 'a') ifAbsent: [nil]) equals: 1.
c that: 'in first-observation order' is: (second preconditions collect: [:each | each key root]) asArray equals: #('b' 'a').
c that: 'a unit is recorded once: the first observation wins'
  is: ((second record: (rootUnit value: 'b') expected: 3) expectedFor: (rootUnit value: 'b') ifAbsent: [nil]) equals: 2.
log := (1 to: 500) inject: PBReadLog empty into: [:m :i | m record: (rootUnit value: 'n' , i printString) expected: i].
c that: 'many reads keep their order' is: (log preconditions collect: [:each | each value]) asArray equals: (1 to: 500) asArray.
c report displayNl.
