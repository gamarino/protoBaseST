"EXPECT: ok 6"
"The atom cache keeps the parents of a record it caches (format 5, the envelope key p): the records of the
 rc6 parents vector (tests/conformance/rc6/vectors/parents, copied) are read twice through one storage, and
 the second read is a cache hit (no decode) that answers the same parents: the registry names, and the
 stored records as new stubs of this storage (a reference is rebuilt on every load, as a state value is),
 never the objects of the first read. A record without parents is unchanged."
Import from: 'protobase'.
Import from: '_check'.

"Counts the decodes (loadAt:expecting:within:)."
PBFileStorage subclass: #CountingParentsStorage instanceVariableNames: 'loads'.
CountingParentsStorage >> loads
  ^ loads ifNil: [0].
CountingParentsStorage >> loadAt: aPointer expecting: aTag within: aChain
  loads := self loads + 1.
  ^ super loadAt: aPointer expecting: aTag within: aChain.

| c base dir st space db read first second before |
c := Check new.
base := FileSystem temp / ('pbst-store-cache-parents-' , Smalltalk pid printString).
base deleteAll.
dir := base / 'space'.
dir ensureCreateDirectory.
#('5eed0000000040008000000000005004.seg' '5eed0000000040008000000000005016.seg' 'space.root') do: [:name |
  (dir / name) binaryContents: ('../conformance/rc6/vectors/parents/' , name) asFileReference binaryContents].
st := CountingParentsStorage path: dir pathString.
space := PBObjectSpace storage: st.
db := space openDatabase: 'db'.
"What a read of the three roots answers: the parents of each, described, and the state of each parent record."
read := [
  | snap |
  snap := db snapshotAt: db history first.
  #('base' 'named' 'order') collect: [:name |
    | o parents |
    o := snap getRootObject: name.
    parents := o parents.
    { o. parents. parents isNil ifTrue: [nil] ifFalse: [parents asArray collect: [:p |
      p isString ifTrue: [p] ifFalse: [p state keys asArray]]] }]].
first := read value.
before := st loads.
second := read value.
c that: 'the second read is a cache hit' is: st loads equals: before.
c that: 'named: the registry name' is: ((second at: 2) at: 3) equals: #('acme.sales.Order').
c that: 'order: the parents of the second read are those of the first' is: ((second at: 3) at: 3) equals: ((first at: 3) at: 3).
c that: 'order: three parents, the registry name last' is: ((second at: 3) at: 2) asArray last equals: 'acme.sales.Order'.
c that: 'order: the parent records are new stubs of the second read'
  isTrue: (((second at: 3) at: 2) asArray first ~~ ((first at: 3) at: 2) asArray first).
c that: 'base has none' is: ((second at: 1) at: 2) equals: nil.
space close.
base deleteAll.
c report displayNl.
