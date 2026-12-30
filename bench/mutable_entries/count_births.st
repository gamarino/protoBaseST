"count_births.st: counts the births of protoBaseST's own Smalltalk-level objects (atoms by class, envelopes,
 frozen dicts, sequences, places) and the write-once publications, per phase of the bench workload
 (bench/semantic_write.st: create a Customer, update its credit limit, commit). Natively built Arrays,
 OrderedCollections and Dictionaries cannot be counted from Smalltalk and are not in these figures.
 The oids are seeded. 'PUSHES <p>' is the number of records pushed in all the measured commits
 (PBFileStorage >> _pushAtom:saving:state:, which pushAtom: and every save run through); the run ends
 with 'WORK commits <n> customers <c> total <t>' and 'count_births ok'.
 Usage: STPATH=<repo>/src protost count_births.st <parent dir> <warm-up commits> <measured commits>"
Import from: 'protobase'.
Import from: 'protobase/modules/acme_sales'.
Import from: 'probe_common'.

Object subclass: #Births classVariableNames: 'Counts Phase'.
Births class >> reset
  Counts := Dictionary new.
Births class >> phase: aString
  Phase := aString.
Births class >> note: aName
  | k |
  Counts isNil ifTrue: [^ self].
  k := Phase , ' ' , aName.
  Counts at: k put: (Counts at: k ifAbsent: [0]) + 1.
Births class >> counts
  ^ Counts.

"Copies of the constructors' bodies, with a count first."
PBAtom >> _installSlots: anArray memo: aMemo
  Births note: 'atom ' , self class name.
  memo isNil ifFalse: [^ PBUserError signal: 'PBAtom: the state is installed once'].
  memo := aMemo.
  slots := anArray.
  ^ self.

PBKeyNode >> _installSlots: anArray memo: aMemo orderKey: anOrderKey
  Births note: 'atom ' , self class name.
  memo isNil ifFalse: [^ PBUserError signal: 'PBAtom: the state is installed once'].
  memo := aMemo.
  slots := anArray.
  orderKey := anOrderKey.
  ^ self.

PBAtom >> _publishOid: anOid
  oid isNil ifTrue: [Births note: 'publish oid'].
  self compareAndSet: #oid from: nil to: anOid.
  ^ oid.

PBAtom >> _publishSaved: aPBPlace
  saved isNil ifTrue: [Births note: 'publish saved'].
  self compareAndSet: #saved from: nil to: aPBPlace.
  ^ saved.

PBAtom >> _publishMemo: aMemo
  memo isNil ifTrue: [Births note: 'publish memo (load)'].
  self compareAndSet: #memo from: nil to: aMemo.
  ^ memo.

_PBPlace >> _setPointer: aPointer storage: aStorage
  Births note: '_PBPlace'.
  pointer isNil ifFalse: [^ PBUserError signal: '_PBPlace is immutable'].
  pointer := aPointer.
  storage := aStorage.
  ^ self.

PBAtomEnvelope >> _setTag: aTag oid: aByteArray state: aState slots: anArray size: anInteger parents: aTuple
  Births note: 'PBAtomEnvelope'.
  state isNil ifFalse: [^ PBUserError signal: 'PBAtomEnvelope is immutable'].
  tag := aTag.
  oid := aByteArray.
  state := aState.
  slots := anArray.
  size := anInteger.
  parents := aTuple.
  ^ self.

PBFrozenDict >> _setKeys: aKeyArray values: aValueArray index: aPBMapKeyIndex
  Births note: 'PBFrozenDict'.
  keys isNil ifFalse: [^ PBUserError signal: 'PBFrozenDict is immutable'].
  keys := aKeyArray.
  values := aValueArray.
  index := aPBMapKeyIndex.
  ^ self.

_PBSequence >> _setItems: anArray
  Births note: self class name.
  items isNil ifFalse: [^ PBUserError signal: self class name , ' is immutable'].
  items := anArray.
  ^ self.

PBFileStorage subclass: #CountingStorage.
CountingStorage >> _pushAtom: anEnvelope saving: anAtomOrNil state: aStateOrNil
  Births note: 'pushAtom'.
  ^ super _pushAtom: anEnvelope saving: anAtomOrNil state: aStateOrNil.

| args parent warm n dir space db company step report pushes |
args := Smalltalk arguments.
parent := args first.
warm := (args at: 2) asNumber.
n := (args at: 3) asNumber.
dir := parent , '/space-' , Smalltalk pid printString , '-' , Time millisecondClockValue printString.
space := PBObjectSpace storage: (CountingStorage path: dir).
step := [:i | db run: [:tr | | s c |
  Births phase: '1-session'.
  s := tr semanticSession.
  Births phase: '2-create'.
  c := s create: 'acme.sales.Customer'
    with: { 'name' -> ('Customer ' , i printString). 'credit_limit' -> (Decimal fromString: i printString).
            'company' -> company }.
  Births phase: '3-update'.
  s update: c with: { 'credit_limit' -> (Decimal fromString: (i + 1) printString) }.
  Births phase: '4-commit'.
  1].
  Births phase: '5-after'].
[db := space newDatabase: 'acme'.
 db run: [:tr | tr installModule: 'acme_sales'].
 company := db run: [:tr | (tr semanticSession create: 'acme.core.Company' with: { 'name' -> 'ACME' }) entity].
 1 to: warm do: [:i | step value: i].
 Births reset.
 warm + 1 to: warm + n do: [:i | step value: i]]
  ensure: [space close].
report := Births counts keys asSortedCollection.
report do: [:k | (k , ' ' , (((Births counts at: k) / n) asFloat printString)) displayNl].
pushes := 0.
report do: [:k | (k endsWith: ' pushAtom') ifTrue: [pushes := pushes + (Births counts at: k)]].
('PUSHES ' , pushes printString) displayNl.
WorkReport report: dir warm: warm.
('measured commits ' , n printString) displayNl.
'count_births ok' displayNl.
