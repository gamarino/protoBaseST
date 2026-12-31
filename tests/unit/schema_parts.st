"EXPECT: ok 9"
"The parts of a PBSchema (values phases 1-3, Task 8; entities.st PBSchema >> _part:ifAbsent:, decisions V-7, V-23).
 A schema of a stored version is shared by every session over its verified key (PBSpaceRegistries), so a part is
 computed on first use, outside any compare-and-swap, and kept by one compare-and-swap in the schema's one Atom.
 Checked:
   - a part is computed once per key: a second call answers the kept value without running its block; another key
     is computed on its own;
   - a block that answers nil keeps nothing (a part is never nil), so '_part: k ifAbsent: [nil]' only reads;
   - a block that signals keeps nothing: the error propagates and the next call computes again (P2-17);
   - two actors racing one key agree on one value, the one kept. Each actor's block resolves its own 'started'
     Future and then waits on one 'release' Future, which the test resolves only after both have started: both
     computed before either installed, so one of the two swaps is lost. The order is made by the Futures, never by
     time; the values differ on purpose, so agreement shows the loser answered the winner's value;
   - the space keeps one schema per verified key (PBSpaceRegistries _keepVerified:schema:at:, V-23): what is kept
     first for a key stays (a second verification and a second schema answer the kept entry), a schema of another
     model than the kept one is answered but not kept, and two actors keeping two schemas of one key answer one
     schema, the one kept. That race forces the compare-and-swap loss: GatedRegistries holds each keeper between
     its read of the memo and its swap (in _copyVerified:without:into:, which runs between the two) until both
     have read it, ordered by Futures, so one swap is certain to lose and its retry answers the winner's entry."
Import from: 'protobase'.
Import from: '_check'.

Object subclass: #PartRacer.

"A PBSpaceRegistries whose first two copies of the memo (_keepVerified:schema:at:, between its read and its swap)
 after gate:release: each resolve one arrival Future and wait for the release Future: the keepers read the same
 memo before either swaps. Other copies run through."
PBSpaceRegistries subclass: #GatedRegistries instanceVariableNames: 'arrivals release copies'.
GatedRegistries >> gate: anArray release: aFuture
  arrivals := Atom on: anArray.
  release := aFuture.
  copies := Atom on: 0.
GatedRegistries >> copies
  ^ copies value.
GatedRegistries >> _copyVerified: aCurrent without: anIndex into: anArray
  | mine |
  arrivals isNil ifTrue: [^ super _copyVerified: aCurrent without: anIndex into: anArray].
  copies swap: [:n | n + 1].
  arrivals swap: [:list |
    mine := list isEmpty ifTrue: [nil] ifFalse: [list first].
    list isEmpty ifTrue: [list] ifFalse: [list allButFirst]].
  mine isNil ifFalse: [
    mine resolve: true.
    release waitWithin: 60000].
  ^ super _copyVerified: aCurrent without: anIndex into: anArray.

"Keeps aSchema for aKey in aRegistries; answers the schema the space keeps then."
PartRacer >> keep: aSchema model: aModel at: aKey in: aRegistries
  ^ (aRegistries _keepVerified: aModel schema: aSchema at: aKey) at: 3.

"aSchema's part aKey, its block announcing on aStarted that it runs, then waiting for aRelease before it answers
 aValue: the block computes while the other racer's block computes too."
PartRacer >> part: aSchema key: aKey started: aStarted release: aRelease value: aValue
  ^ aSchema _part: aKey ifAbsent: [
    aStarted resolve: true.
    aRelease waitWithin: 60000.
    aValue].

| c schema runs first second other refusal startedA startedB release futureA futureB answerA answerB kept
  registries key m1 m2 s1 s2 s3 e1 |
c := Check new.
schema := PBSchema on: (PBItemMap new at: 'entities' put: PBItemMap new; yourself) registry: nil.

"--- computed once per key ----------------------------------------------------------------------------------"
runs := 0.
first := schema _part: 'members acme.T' ifAbsent: [runs := runs + 1. Array with: 1 with: 2].
second := schema _part: 'members acme.T' ifAbsent: [runs := runs + 1. Array with: 3 with: 4].
c that: 'a part is computed once per key; the second call answers the kept value'
  is: { runs. first == second. first } equals: { 1. true. #(1 2) }.
other := schema _part: 'members acme.U' ifAbsent: [runs := runs + 1. Array with: 5].
c that: 'another key is computed on its own' is: { other. runs } equals: { #(5). 2 }.

"--- nil and a refusal keep nothing --------------------------------------------------------------------------"
c that: 'a block that answers nil keeps nothing: the next call computes'
  is: { schema _part: 'probe acme.T' ifAbsent: [nil]. schema _part: 'probe acme.T' ifAbsent: [#kept] }
  equals: #(nil #kept).
refusal := [schema _part: 'refused acme.T' ifAbsent: [PBValidationError signal: 'refused']]
  on: PBValidationError do: [:e | e return: e messageText].
c that: 'a block that signals keeps nothing: the error propagates and the next call computes'
  is: { refusal. schema _part: 'refused acme.T' ifAbsent: [#again] } equals: #('refused' #again).

"--- two actors racing one key -------------------------------------------------------------------------------"
startedA := Future new.
startedB := Future new.
release := Future new.
futureA := PartRacer new asActor part: schema key: 'raced acme.T' started: startedA release: release
  value: (Array with: #a).
futureB := PartRacer new asActor part: schema key: 'raced acme.T' started: startedB release: release
  value: (Array with: #b).
"Both blocks run (each read the map without the key) before either may answer."
startedA waitWithin: 60000.
startedB waitWithin: 60000.
release resolve: true.
answerA := futureA waitWithin: 60000.
answerB := futureB waitWithin: 60000.
kept := schema _part: 'raced acme.T' ifAbsent: [#never].
c that: 'two actors racing one key both computed, and agree on one value: the one kept'
  is: { answerA == answerB. answerA == kept. (Array with: #(#a) with: #(#b)) includes: kept }
  equals: #(true true true).
c that: 'the race kept one entry for the key beside the others'
  is: { schema _part: 'members acme.T' ifAbsent: [#never]. schema _part: 'members acme.U' ifAbsent: [#never] }
  equals: { #(1 2). #(5) }.

"--- one schema per verified key in the space -----------------------------------------------------------------"
registries := PBSpaceRegistries space: Object new.
key := { 1. nil. Object new. #('acme_sales') }.
m1 := PBItemMap new at: 'entities' put: PBItemMap new; yourself.
m2 := PBItemMap new at: 'entities' put: PBItemMap new; yourself.
s1 := PBSchema on: m1 registry: nil.
s2 := PBSchema on: m1 registry: nil.
s3 := PBSchema on: m2 registry: nil.
e1 := registries _keepVerified: m1 schema: nil at: key.
c that: 'what is kept first for a key stays: a second verification answers the kept entry, then a schema is added to it'
  is: { (registries _keepVerified: m2 schema: nil at: key) == e1. (e1 at: 2) == m1.
    ((registries _keepVerified: m1 schema: s1 at: key) at: 3) == s1. (registries schemaAt: key) == s1.
    registries verifiedEntries size }
  equals: #(true true true true 1).
c that: 'a second schema of the key answers the kept one; a schema of another model is answered, not kept'
  is: { ((registries _keepVerified: m1 schema: s2 at: key) at: 3) == s1.
    ((registries _keepVerified: m2 schema: s3 at: key) at: 3) == s3. (registries schemaAt: key) == s1.
    registries verifiedEntries size }
  equals: #(true true true 1).
registries := GatedRegistries space: Object new.
key := { 2. nil. key at: 3. #('acme_sales') }.
registries _keepVerified: m1 schema: nil at: key.
startedA := Future new.
startedB := Future new.
release := Future new.
registries gate: { startedA. startedB } release: release.
futureA := PartRacer new asActor keep: s1 model: m1 at: key in: registries.
futureB := PartRacer new asActor keep: s2 model: m1 at: key in: registries.
"Both keepers read the memo (the entry without a schema) and are held before their swaps."
startedA waitWithin: 60000.
startedB waitWithin: 60000.
release resolve: true.
answerA := futureA waitWithin: 60000.
answerB := futureB waitWithin: 60000.
c that: 'two actors keeping two schemas of one key, both past their read before either swaps, answer one schema, the one kept'
  is: { answerA == answerB. answerA == (registries schemaAt: key). (answerA == s1) | (answerA == s2).
    registries verifiedEntries size. registries copies }
  equals: #(true true true 1 2).
c report displayNl.
