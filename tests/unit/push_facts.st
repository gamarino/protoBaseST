"EXPECT: ok 16"
"The facts of a push that the save uses (values phase 1, Task 5, S17; decision V-5): the pointer, the writer tag
 and the payload size stay in the push (PBFileStorage >> _pushAtom:saving:state:), and only the SpaceRoot's payload
 is kept for replaceRoot: (_checkRootRecordAt:). Pinned here, before and after the change:
 - after a commit, the atom cache holds the record of every saved atom it can serve, as a cold load decodes it,
   and a stub of it loads without a decode;
 - a save that loses the atom's saved publication caches nothing (a seam: an atom class whose _publishSaved:
   installs another save's place first), and answers the winner's pointer;
 - the SpaceRoot pushed last is checked by its bytes, an earlier SpaceRoot is decoded in full, and a record of
   another type is refused (store_root_check.st pins the rest);
 - a storage closed, or failed, between the push and the cache insertion caches nothing."
Import from: 'protobase'.
Import from: '_check'.

"Records every push as { atom or nil. state or nil. pointer }, counts the full decodes, answers what its atom
 cache holds at a pointer, and fails on request as a failed write leaves it."
PBFileStorage subclass: #FactsStorage instanceVariableNames: 'pushes loads'.
FactsStorage >> pushes
  ^ pushes ifNil: [pushes := OrderedCollection new].
FactsStorage >> loads
  ^ loads ifNil: [0].
FactsStorage >> loadAt: aPointer expecting: aTag within: aChain
  loads := self loads + 1.
  ^ super loadAt: aPointer expecting: aTag within: aChain.
FactsStorage >> _pushAtom: anEnvelope saving: anAtomOrNil state: aStateOrNil
  | ptr |
  ptr := super _pushAtom: anEnvelope saving: anAtomOrNil state: aStateOrNil.
  self pushes add: { anAtomOrNil. aStateOrNil. ptr }.
  ^ ptr.
FactsStorage >> cachedAt: aPointer class: aClass
  ^ atomCache entryAt: aPointer class: aClass.
FactsStorage >> injectFailure
  failed value: 'injected failure' ifCurrent: nil.

"A record whose save meets, at its publication, what Before holds: a place that another save installed first
 (#lose), or its storage closed or failed meanwhile (#close, #fail). nil: a plain save."
PBObject subclass: #SeamRecord classVariableNames: 'Before Place'.
SeamRecord class >> typeName
  ^ 'pushfacts.SeamRecord'.
SeamRecord class >> before: aSymbolOrNil place: aPBPlaceOrNil
  Before := aSymbolOrNil.
  Place := aPBPlaceOrNil.
SeamRecord >> _publishSaved: aPBPlace
  | what |
  what := Before.
  Before := nil.
  what = 'lose' ifTrue: [super _publishSaved: Place].
  what = 'close' ifTrue: [aPBPlace storage close].
  what = 'fail' ifTrue: [aPBPlace storage injectFailure].
  ^ super _publishSaved: aPBPlace.

| c scratch tree st plain space db saved cacheable mismatches loads same rival size0 x answer lostAt p roots r2 other |
c := Check new.
PBTypeRegistry register: SeamRecord.
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/push-facts.XXXXXX' }) output trimSeparators.
"Whether two stubs of one record load the same oid, field names and values (an atom value by class and pointer)."
same := [:a :b | | sa sb ok |
  sa := a state.
  sb := b state.
  ok := a oid = b oid and: [sa keys asArray = sb keys asArray].
  ok ifTrue: [
    1 to: sa size do: [:i | | va vb |
      va := sa _valueAt: i.
      vb := sb _valueAt: i.
      ((va isKindOf: PBAtom)
          ifTrue: [(vb isKindOf: PBAtom) and: [va class == vb class and: [va pointer = vb pointer]]]
          ifFalse: [va class == vb class and: [va = vb]])
        ifFalse: [ok := false]]].
  ok].

"--- a commit's saved atoms are cached as a cold load decodes them ---"
st := FactsStorage path: tree , '/commit'.
space := PBObjectSpace storage: st.
db := space newDatabase: 'facts'.
db run: [:tr |
  tr setRootObject: 'r' value: (tr newObject: { 'name' -> 'a'. 'child' -> (tr newObject: { 'n' -> 1 }) }).
  tr setRootObject: 'set' value: ((tr newSet add: 'a') add: 3).
  tr newMutable: 'cell' value: 3].
db run: [:tr | tr setMutable: 'cell' value: 4].
saved := st pushes select: [:e | (e at: 1) notNil].
c that: 'every push of the commits was a save' is: saved size equals: st pushes size.
c that: 'each saved atom''s place is the pointer its push answered' is: (saved reject: [:e | (e at: 1) pointer = (e at: 3)]) size
  equals: 0.
cacheable := saved select: [:e | ((e at: 1) _pbCacheableState: (e at: 2)) notNil].
c that: 'most saved records can be served by the cache' isTrue: cacheable size * 2 > saved size.
c that: 'the cache holds the record of each of them' is: (cacheable reject: [:e |
  (st cachedAt: (e at: 3) class: (e at: 1) class) notNil]) size equals: 0.
plain := PBFileStorage path: tree , '/commit' atomCacheEntries: 0.
loads := st loads.
mismatches := cacheable reject: [:e | | cls |
  cls := (e at: 1) class.
  same value: (cls unloadedAt: (e at: 3) storage: st) value: (cls unloadedAt: (e at: 3) storage: plain)].
c that: 'each loads from the cache as a cold load decodes it' is: mismatches size equals: 0.
c that: 'without a decode' is: st loads - loads equals: 0.
plain close.

"--- the SpaceRoot pushed last is checked by its bytes; any other pointer is decoded in full ---"
roots := (saved select: [:e | (e at: 1) isKindOf: PBSpaceRoot]) collect: [:e | e at: 3].
r2 := st readRoot pointer.
c that: 'the root is the SpaceRoot pushed last' is: r2 equals: roots last.
loads := st loads.
st _checkRootRecordAt: r2.
c that: 'it is checked by its bytes, not decoded' is: st loads - loads equals: 0.
loads := st loads.
st _checkRootRecordAt: roots first.
c that: 'an earlier SpaceRoot is decoded in full' is: st loads - loads equals: 1.
other := (saved detect: [:e | ((e at: 1) isKindOf: PBSpaceRoot) not]) at: 3.
c that: 'a record of another type is refused' signals: PBCorruptionError during: [st _checkRootRecordAt: other].
space close.

"--- a lost saved publication caches nothing ---"
st := FactsStorage path: tree , '/lost'.
rival := st save: (PBObject withAll: { 'n' -> 0 }).
size0 := st atomCacheSize.
SeamRecord before: 'lose' place: (_PBPlace pointer: rival storage: st).
x := SeamRecord withAll: { 'n' -> 1 }.
answer := st save: x.
lostAt := st pushes last at: 3.
c that: 'the save that lost answers the winner''s pointer' is: answer equals: rival.
c that: 'its own record was pushed' isTrue: lostAt ~= rival.
c that: 'nothing is cached for it' is: { (st cachedAt: lostAt class: SeamRecord) isNil. st atomCacheSize } equals: { true. size0 }.
SeamRecord before: nil place: nil.
p := st save: (SeamRecord withAll: { 'n' -> 2 }).
c that: 'a save of the same class that wins is cached' isTrue: (st cachedAt: p class: SeamRecord) notNil.
st close.

"--- closed, or failed, between the push and the cache insertion: nothing is cached ---"
st := FactsStorage path: tree , '/closed'.
SeamRecord before: 'close' place: nil.
p := st save: (SeamRecord withAll: { 'n' -> 3 }).
c that: 'a storage closed after the push caches nothing' is: { p = (st pushes last at: 3). st atomCacheSize } equals: { true. 0 }.
st := FactsStorage path: tree , '/failed'.
st save: (PBObject withAll: { 'n' -> 4 }).
SeamRecord before: 'fail' place: nil.
p := st save: (SeamRecord withAll: { 'n' -> 5 }).
c that: 'a storage failed after the push caches nothing' is: { p = (st pushes last at: 3). (st cachedAt: p class: SeamRecord) isNil }
  equals: { true. true }.
st close.
c report displayNl.
