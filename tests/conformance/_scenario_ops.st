"_scenario_ops.st: protoBaseST's interpreter of proto_db v2.0.0rc6's concurrency scenarios (phase 4, Task 3;
 rc6 spec R60 and R62), shared by concurrency_scenarios.st (a helper: the runner never runs files whose name
 starts with _). It ports rc6's runner, tests/conformance/test_concurrency_scenarios.py, function by function:

  ScenarioOps build: aDesc in: t            the value a root notation describes, built in t (build :43)
  ScenarioOps seed: aBase in: aDatabase     the base: its roots and cells, in one transaction (seed)
  ScenarioOps run: anOp in: t               one operation of A or B (run_op, WRITES, READS)
  ScenarioOps describe: aValue              the root notation of a committed value (describe, _pairs)
  ScenarioOps stateOf: aDatabase            {roots, mutables} read in a new transaction (state)
  ScenarioOps text: aValue                  rc6's _text: json.dumps(value, sort_keys=True), that is the ', ' and
                                            ': ' separators, ensure_ascii (every character outside ' '..'~'
                                            escaped, surrogate pairs past U+FFFF), Python's float repr (1e+16,
                                            1e-05, 10.0), keys sorted by code point
  ScenarioOps pySort: anArray               Python's sorted: numbers by value (true and false are 1 and 0),
                                            texts by code point, lists item by item; stable, so 10 and 10.0
                                            keep their order; anything else cannot be ordered (an error, as
                                            Python's TypeError)
  ScenarioOps writesRepeatedKeys: aScenario whether protoBaseST would have to write a RepeatedKeysDictionary
                                            to run the scenario (P4-10: it stays read only, R58)

 The notation is the scenario file's 'notation' entry. A value comes from the JSON as a protoST value: an
 object is a Dictionary, a list an Array, 10 an Integer and 10.0 a Float. An operation or a method that
 protoBaseST does not understand yet signals MessageNotUnderstood, which the runner counts as the scenario
 failing (pre-flight F12)."
Import from: 'protobase'.

Object subclass: #ScenarioOps.

"=== build (:43) and seed ========================================================================="

"The index of a kind (rc6 _index): 'equality' is EqualityIndex('e', KeySpec.element()), 'range' is
 RangeIndex('r', KeySpec.element())."
ScenarioOps class >> index: aKind
  aKind = 'equality' ifTrue: [^ PBEqualityIndex name: 'e' keySpec: PBKeySpec element].
  aKind = 'range' ifTrue: [^ PBRangeIndex name: 'r' keySpec: PBKeySpec element].
  ^ Error signal: 'ScenarioOps: unknown index kind ' , aKind printString.

ScenarioOps class >> indexName: aKind
  aKind = 'equality' ifTrue: [^ 'e'].
  aKind = 'range' ifTrue: [^ 'r'].
  ^ Error signal: 'ScenarioOps: unknown index kind ' , aKind printString.

ScenarioOps class >> build: aDesc in: t
  | kind value |
  (aDesc includesKey: 'value') ifTrue: [^ aDesc at: 'value'].
  kind := #('dictionary' 'hash_dictionary' 'dictionary_items' 'hash_dictionary_items')
    detect: [:each | aDesc includesKey: each] ifNone: [nil].
  kind notNil
    ifTrue: [ | pairs |
      value := (kind beginsWith: 'hash') ifTrue: [t newHashDictionary] ifFalse: [t newDictionary].
      pairs := (kind endsWith: '_items')
        ifTrue: [aDesc at: kind]
        ifFalse: [ | out |
          "A JSON object of the notation: its keys are texts, and their order is not part of it."
          out := OrderedCollection new.
          (aDesc at: kind) keysAndValuesDo: [:k :v | out add: { k. v }].
          out asArray].
      pairs do: [:pair | value := value setAt: (pair at: 1) value: (pair at: 2)]]
    ifFalse: [
      (aDesc includesKey: 'set')
        ifTrue: [
          value := t newSet.
          (aDesc at: 'set') do: [:e | value := value add: e]]
        ifFalse: [
          (aDesc includesKey: 'counted_set')
            ifTrue: [
              value := t newCountedSet.
              (aDesc at: 'counted_set') do: [:pair |
                (pair at: 2) timesRepeat: [value := value add: (pair at: 1)]]]
            ifFalse: [
              (aDesc includesKey: 'rkd') ifTrue: [
                ^ PBNotSupportedError signal: 'ScenarioOps: a RepeatedKeysDictionary is read only in protoBaseST (P4-10, R58)'].
              (aDesc includesKey: 'list')
                ifTrue: [value := t newList extend: (aDesc at: 'list')]
                ifFalse: [^ Error signal: 'ScenarioOps: unknown root notation ' , (self text: aDesc)]]]].
  (aDesc at: 'indexes' ifAbsent: [#()]) do: [:each | value := value addIndex: (self index: each)].
  ^ value.

ScenarioOps class >> seed: aBase in: aDatabase
  aDatabase newTransactionDo: [:t |
    (aBase at: 'roots' ifAbsent: [Dictionary new]) keysAndValuesDo: [:name :desc |
      t setRootObject: name value: (self build: desc in: t)].
    (aBase at: 'mutables' ifAbsent: [Dictionary new]) keysAndValuesDo: [:name :value |
      t newMutable: name value: value]].

"Whether the scenario needs a RepeatedKeysDictionary written: its base holds one (every scenario that writes
 one builds it in its base; none creates one in A or B)."
ScenarioOps class >> writesRepeatedKeys: aScenario
  | roots |
  roots := (aScenario at: 'base') at: 'roots' ifAbsent: [Dictionary new].
  ^ roots values anySatisfy: [:desc | desc includesKey: 'rkd'].

"=== the operations (run_op, WRITES, READS) ======================================================="

"The version aMethod answers on aCollection with anArgs (WRITES): the version a write returns."
ScenarioOps class >> write: aMethod on: c args: anArgs
  | arg |
  arg := [:i | anArgs at: i].
  aMethod = 'set_at' ifTrue: [^ c setAt: (arg value: 1) value: (arg value: 2)].
  aMethod = 'remove_at' ifTrue: [^ c removeAt: (arg value: 1)].
  aMethod = 'add' ifTrue: [^ c add: (arg value: 1)].
  aMethod = 'remove' ifTrue: [^ c remove: (arg value: 1)].
  aMethod = 'union' ifTrue: [^ c union: (arg value: 1)].
  aMethod = 'difference' ifTrue: [^ c difference: (arg value: 1)].
  aMethod = 'intersection' ifTrue: [^ c intersection: (arg value: 1)].
  aMethod = 'remove_record' ifTrue: [^ c removeRecord: (arg value: 1) value: (arg value: 2)].
  aMethod = 'remove_key' ifTrue: [^ c removeKey: (arg value: 1)].
  aMethod = 'append_last' ifTrue: [^ c appendLast: (arg value: 1)].
  aMethod = 'append_first' ifTrue: [^ c appendFirst: (arg value: 1)].
  aMethod = 'extend' ifTrue: [^ c extend: (arg value: 1)].
  aMethod = 'insert_at' ifTrue: [^ c insertAt: (arg value: 1) value: (arg value: 2)].
  aMethod = 'slice' ifTrue: [^ c sliceFrom: (arg value: 1) to: (arg value: 2)].
  aMethod = 'add_index' ifTrue: [^ c addIndex: (self index: (arg value: 1))].
  aMethod = 'remove_index' ifTrue: [^ c removeIndex: (self indexName: (arg value: 1))].
  ^ Error signal: 'ScenarioOps: unknown write ' , aMethod printString.

"A query on c (rc6 _plan): planned, executed and its answer discarded; what it records is the point."
ScenarioOps class >> query: c where: aTermOrNil
  ^ (PBPlanner plan: c where: aTermOrNil orderBy: nil limit: nil offset: 0) execute.

"A read of aMethod on aCollection (READS): its answer is discarded; what it records is the point."
ScenarioOps class >> read: aMethod on: c args: anArgs
  | arg |
  arg := [:i | anArgs at: i].
  aMethod = 'get_at' ifTrue: [^ c getAt: (arg value: 1)].
  aMethod = 'get' ifTrue: [
    "rc6's c.get(k) is two methods: Dictionary's and HashDictionary's get(key, default=None), which
     protoBaseST spells getAt:default:, and RepeatedKeysDictionary's get = get_at (dictionaries.py:641, no
     default), which it spells getAt: (decision P4-93). The class is told as rc6's alias is: by the receiver's
     class."
    (c isKindOf: PBRepeatedKeysDictionary) ifTrue: [^ c getAt: (arg value: 1)].
    ^ c getAt: (arg value: 1) default: nil].
  aMethod = 'has' ifTrue: [^ c has: (arg value: 1)].
  aMethod = 'count_of' ifTrue: [^ c countOf: (arg value: 1)].
  aMethod = 'len' ifTrue: [^ c size].
  aMethod = 'count' ifTrue: [^ c count].
  aMethod = 'items' ifTrue: [^ c items].
  aMethod = 'elements' ifTrue: [^ c elements].
  aMethod = 'keys' ifTrue: [^ c keys].
  aMethod = 'key_at_position' ifTrue: [^ c keyAtPosition: (arg value: 1)].
  aMethod = 'position_of' ifTrue: [^ c positionOf: (arg value: 1)].
  aMethod = 'index_names' ifTrue: [^ c indexNames].
  aMethod = 'get_index' ifTrue: [^ c getIndex: (self indexName: (arg value: 1))].
  aMethod = 'lookup' ifTrue: [^ self query: c where: (PBTerm path: nil op: '==' value: (arg value: 1))].
  aMethod = 'greater_than' ifTrue: [^ self query: c where: (PBTerm path: nil op: '>' value: (arg value: 1))].
  aMethod = 'scan' ifTrue: [^ self query: c where: nil].
  ^ Error signal: 'ScenarioOps: unknown read ' , aMethod printString.

ScenarioOps class >> run: anOp in: t
  | kind args |
  kind := anOp first.
  args := anOp allButFirst.
  kind = 'set_root' ifTrue: [^ t setRootObject: (args at: 1) value: (self build: (args at: 2) in: t)].
  kind = 'remove_root' ifTrue: [^ t removeRootObject: (args at: 1)].
  kind = 'get_root' ifTrue: [^ t getRootObject: (args at: 1)].
  kind = 'root_names' ifTrue: [^ t rootNames].
  kind = 'new_mutable' ifTrue: [^ t newMutable: (args at: 1) value: (args at: 2)].
  kind = 'set_mutable' ifTrue: [^ t setMutable: (args at: 1) value: (args at: 2)].
  kind = 'remove_mutable' ifTrue: [^ t removeMutable: (args at: 1)].
  kind = 'get_mutable' ifTrue: [^ t getMutable: (args at: 1)].
  kind = 'mutable_names' ifTrue: [^ t mutableNames].
  kind = 'write' ifTrue: [
    ^ t setRootObject: (args at: 1)
      value: (self write: (args at: 2) on: (t getRootObject: (args at: 1)) args: (args allButFirst: 2))].
  kind = 'copy' ifTrue: [ | value |
    value := t getRootObject: (args at: 1).
    args size > 2 ifTrue: [value := self write: (args at: 3) on: value args: (args allButFirst: 3)].
    ^ t setRootObject: (args at: 2) value: value].
  kind = 'nest' ifTrue: [
    ^ t setRootObject: (args at: 2) value: (t newObject: { (args at: 3) -> (t getRootObject: (args at: 1)) })].
  kind = 'copy_to_mutable' ifTrue: [^ t newMutable: (args at: 2) value: (t getRootObject: (args at: 1))].
  kind = 'wrap' ifTrue: [^ t setRootObject: (args at: 2) value: (PBTuple withAll: { t getRootObject: (args at: 1) })].
  kind = 'wrap_to_mutable' ifTrue: [^ t newMutable: (args at: 2) value: (PBTuple withAll: { t getRootObject: (args at: 1) })].
  kind = 'read' ifTrue: [
    ^ self read: (args at: 2) on: (t getRootObject: (args at: 1)) args: (args allButFirst: 2)].
  ^ Error signal: 'ScenarioOps: unknown scenario operation ' , (self text: anOp).

"=== describe, _pairs and state ==================================================================="

"A dictionary's notation (rc6 _pairs): a JSON object when every key is a text, else the pairs [k, v] sorted by
 the exact JSON text of the key (10 and 10.0 are one key of two forms)."
ScenarioOps class >> pairs: aCollection named: aName
  | items desc |
  items := aCollection items collect: [:each | { each key. each value }].
  (items allSatisfy: [:pair | self isText: (pair at: 1)])
    ifTrue: [ | object |
      object := Dictionary new.
      items do: [:pair | object at: (pair at: 1) put: (pair at: 2)].
      desc := Dictionary new.
      desc at: aName put: object.
      ^ desc].
  desc := Dictionary new.
  desc at: aName , '_items' put: (self stableSort: items by: [:x :y |
    (self compareText: (self text: (x at: 1)) with: (self text: (y at: 1))) <= 0]).
  ^ desc.

ScenarioOps class >> isText: aValue
  ^ aValue isString.

"The root notation of a committed value (rc6 describe; the classes compared exactly, as type(value) is)."
ScenarioOps class >> describe: aValue
  | kind desc names |
  aValue isNil ifFalse: [kind := aValue class].
  kind == PBDictionary
    ifTrue: [desc := self pairs: aValue named: 'dictionary']
    ifFalse: [
  kind == PBHashDictionary
    ifTrue: [desc := self pairs: aValue named: 'hash_dictionary']
    ifFalse: [
  kind == PBSet
    ifTrue: [desc := Dictionary new. desc at: 'set' put: (self pySort: aValue elements asArray)]
    ifFalse: [
  kind == PBCountedSet
    ifTrue: [
      desc := Dictionary new.
      desc at: 'counted_set' put: (self pySort: (aValue items collect: [:each | { each key. each value }]))]
    ifFalse: [
  kind == PBRepeatedKeysDictionary
    ifTrue: [
      desc := Dictionary new.
      desc at: 'rkd' put: (self pySort: (aValue items collect: [:each | | records |
        records := OrderedCollection new.
        each value items do: [:r | r value timesRepeat: [records add: r key]].
        { each key. self pySort: records asArray }]))]
    ifFalse: [
  kind == PBList
    ifTrue: [desc := Dictionary new. desc at: 'list' put: aValue elements asArray]
    ifFalse: [
      desc := Dictionary new.
      desc at: 'value' put: aValue.
      ^ desc]]]]]].
  names := aValue indexNames.
  names isEmpty ifFalse: [
    desc at: 'indexes' put: (self pySort: (names asArray collect: [:n |
      n = 'e' ifTrue: ['equality'] ifFalse: [
        n = 'r' ifTrue: ['range'] ifFalse: [^ Error signal: 'ScenarioOps: an index the notation does not name: ' , n printString]]]))].
  ^ desc.

"{roots, mutables} of aDatabase, read in a new transaction (rc6 state): every root described, every cell's
 value, both by sorted name."
ScenarioOps class >> stateOf: aDatabase
  | t roots mutables state |
  t := aDatabase newTransaction.
  [roots := Dictionary new.
   (self pySort: t rootNames asArray) do: [:n | roots at: n put: (self describe: (t getRootObject: n))].
   mutables := Dictionary new.
   (self pySort: t mutableNames asArray) do: [:n | mutables at: n put: (t getMutable: n)]]
    ensure: [t isActive ifTrue: [t abort]].
  state := Dictionary new.
  state at: 'roots' put: roots; at: 'mutables' put: mutables.
  ^ state.

"=== rc6's _text: json.dumps(value, sort_keys=True) ================================================"

ScenarioOps class >> text: aValue
  | out |
  out := WriteStream on: String new.
  self write: aValue on: out.
  ^ out contents.

ScenarioOps class >> write: v on: out
  v isNil ifTrue: [^ out nextPutAll: 'null'].
  v == true ifTrue: [^ out nextPutAll: 'true'].
  v == false ifTrue: [^ out nextPutAll: 'false'].
  v isString ifTrue: [^ self writeString: v on: out].
  v isInteger ifTrue: [^ out nextPutAll: v printString].
  v isFloat ifTrue: [
    "json.dumps writes a float with float.__repr__, and NaN, Infinity and -Infinity (allow_nan)."
    v isNaN ifTrue: [^ out nextPutAll: 'NaN'].
    v isInfinite ifTrue: [^ out nextPutAll: (v > 0 ifTrue: ['Infinity'] ifFalse: ['-Infinity'])].
    ^ out nextPutAll: (PBCodec pyStr: v)].
  (v isKindOf: Dictionary) ifTrue: [ | keys |
    keys := v keys asArray.
    (keys allSatisfy: [:k | self isText: k]) ifFalse: [
      ^ Error signal: 'ScenarioOps text: a key that is not a text cannot be sorted with the others'].
    keys := self stableSort: keys by: [:x :y | (self compareText: x with: y) <= 0].
    out nextPut: ${.
    keys doWithIndex: [:k :i |
      i > 1 ifTrue: [out nextPutAll: ', '].
      self writeString: k on: out.
      out nextPutAll: ': '.
      self write: (v at: k) on: out].
    ^ out nextPut: $}].
  ((v isKindOf: Array) or: [(v isKindOf: OrderedCollection) or: [v isKindOf: PBTuple]]) ifTrue: [
    out nextPut: $[.
    v asArray doWithIndex: [:each :i |
      i > 1 ifTrue: [out nextPutAll: ', '].
      self write: each on: out].
    ^ out nextPut: $]].
  ^ Error signal: 'ScenarioOps text: ' , v class name , ' is not JSON serializable'.

"A text as json.dumps writes it with ensure_ascii (json.encoder py_encode_basestring_ascii): in double quotes;
 a double quote and a backslash after a backslash; the escapes n r t b f; every other character outside
 ' '..'~' as uXXXX after a backslash, past U+FFFF as a surrogate pair."
ScenarioOps class >> writeString: aString on: out
  out nextPut: $".
  aString do: [:ch | | code |
    code := ch asInteger.
    code = 34 ifTrue: [out nextPutAll: '\"'] ifFalse: [
    code = 92 ifTrue: [out nextPutAll: '\\'] ifFalse: [
    code = 10 ifTrue: [out nextPutAll: '\n'] ifFalse: [
    code = 13 ifTrue: [out nextPutAll: '\r'] ifFalse: [
    code = 9 ifTrue: [out nextPutAll: '\t'] ifFalse: [
    code = 8 ifTrue: [out nextPutAll: '\b'] ifFalse: [
    code = 12 ifTrue: [out nextPutAll: '\f'] ifFalse: [
    (code between: 32 and: 126)
      ifTrue: [out nextPut: ch]
      ifFalse: [
        code > 16rFFFF
          ifTrue: [ | v |
            v := code - 16r10000.
            self writeEscape: 16rD800 + (v bitShift: -10) on: out.
            self writeEscape: 16rDC00 + (v bitAnd: 16r3FF) on: out]
          ifFalse: [self writeEscape: code on: out]]]]]]]]]].
  out nextPut: $".

ScenarioOps class >> writeEscape: aCode on: out
  | hex |
  hex := (aCode printString: 16) asLowercase.
  out nextPutAll: '\u'; nextPutAll: (String new: 4 - hex size withAll: $0); nextPutAll: hex.

"=== Python's ordering ============================================================================"

"-1, 0 or 1: aText against anotherText by code point (Python's str comparison)."
ScenarioOps class >> compareText: aText with: anotherText
  | n |
  n := aText size min: anotherText size.
  1 to: n do: [:i | | a b |
    a := (aText at: i) asInteger.
    b := (anotherText at: i) asInteger.
    a = b ifFalse: [^ a < b ifTrue: [-1] ifFalse: [1]]].
  aText size = anotherText size ifTrue: [^ 0].
  ^ aText size < anotherText size ifTrue: [-1] ifFalse: [1].

ScenarioOps class >> numberOf: aValue
  aValue == true ifTrue: [^ 1].
  aValue == false ifTrue: [^ 0].
  (aValue isInteger or: [aValue isFloat]) ifTrue: [^ aValue].
  ^ nil.

ScenarioOps class >> isSequence: aValue
  ^ (aValue isKindOf: Array) or: [(aValue isKindOf: OrderedCollection) or: [aValue isKindOf: PBTuple]].

"-1, 0 or 1 as Python's < and == order a and b (numbers, texts, lists); an error for kinds Python cannot
 order (its TypeError)."
ScenarioOps class >> pyCompare: a with: b
  | x y |
  x := self numberOf: a.
  y := self numberOf: b.
  (x notNil and: [y notNil]) ifTrue: [
    x < y ifTrue: [^ -1].
    y < x ifTrue: [^ 1].
    ^ 0].
  (a isString and: [b isString]) ifTrue: [^ self compareText: a with: b].
  ((self isSequence: a) and: [self isSequence: b]) ifTrue: [ | p q |
    p := a asArray.
    q := b asArray.
    1 to: (p size min: q size) do: [:i | | c |
      c := self pyCompare: (p at: i) with: (q at: i).
      c = 0 ifFalse: [^ c]].
    p size = q size ifTrue: [^ 0].
    ^ p size < q size ifTrue: [-1] ifFalse: [1]].
  ^ Error signal: 'ScenarioOps: Python cannot order ' , (self text: a) , ' and ' , (self text: b).

ScenarioOps class >> pySort: anArray
  ^ self stableSort: anArray by: [:x :y | (self pyCompare: x with: y) <= 0].

"anArray sorted by aBlock (x before or with y), stably: an insertion sort (the scenarios' collections are
 small), so that equal items, 10 and 10.0, keep their order as Python's sorted keeps it."
ScenarioOps class >> stableSort: anArray by: aBlock
  | out |
  out := OrderedCollection new.
  anArray do: [:each | | i |
    i := out size.
    [i > 0 and: [(aBlock value: (out at: i) value: each) not]] whileTrue: [i := i - 1].
    out add: each beforeIndex: i + 1].
  ^ out asArray.

"=== the repository ==============================================================================="

"The repository's root: the parent of the $STPATH directory that holds protobase.st (every run of protoBaseST
 sets STPATH to <repo>/src)."
ScenarioOps class >> repo
  | stpath |
  stpath := (Smalltalk getenv: 'STPATH') ifNil: [''].
  (stpath subStrings: ':') do: [:each |
    (each asFileReference / 'protobase.st') exists ifTrue: [^ each asFileReference parent]].
  ^ Error signal: 'ScenarioOps: no directory of STPATH (' , stpath printString , ') holds protobase.st'.

"=== one scenario (rc6 test_concurrency_scenarios, standalone) ====================================="

"=== the group mode (rc6 tests/support/modes.py, phase 4 Task 10) ================================="

"A space whose every round holds two commits (rc6 modes.py, the group mode): before the entries a round took
 are built, a filler commit (the root 'n' of the database 'filler', never the test's own) is prepared and
 published first in that round, so each commit of the test is the round's second entry: the root it finds is
 the filler's, never its pre-pass's R0, and it is validated by the diff R0 -> R1 (R65) and reapplied on R1
 (R32), whatever the test's sequence. Deterministic: the filler is made inside the round (PBTransaction >>
 _commitThrough:), no thread, no wait. A filler that does not land fails the round's entries (rc6: the group
 mode never degrades silently to a one-commit round); a round that finds the root lock held lands nothing and
 is retried with a new filler."
PBObjectSpace subclass: #GroupModeSpace instanceVariableNames: 'fillers'.
GroupModeSpace >> _newRunner
  fillers := Atom on: 0.
  ^ PBRoundRunner space: self publisher: (GroupModePublisher space: self).
GroupModeSpace >> fillers
  ^ fillers value.
GroupModeSpace >> _nextFiller
  | n |
  fillers swap: [:old | n := old + 1. n].
  ^ n.

PBPublisher subclass: #GroupModePublisher.
GroupModePublisher >> publishGroup: entries
  | filler results |
  (entries anySatisfy: [:e | e transaction notNil]) ifFalse: [^ super publishGroup: entries].
  filler := (space openDatabase: 'filler') newTransaction.
  filler setRootObject: 'n' value: space _nextFiller.
  filler _commitThrough: [:entry |
    results := super publishGroup: { entry } , entries.
    (results first == true or: [results first == #locked]) ifFalse: [
      ^ (Array new: entries size) atAllPut: (PBUnexpectedError new messageText:
        'group mode: the filler commit did not land (' , results first printString , ')'); yourself]].
  ^ results allButFirst.

"The cluster mode (phase 4, Task 20; rc6 tests/support/modes.py 'cluster'): three in-process coordinators,
 n0, n1 and n2, over one PBInProcessNetwork, each node opening the scenario's directory with its own
 storage (PBFileStorage clusterPath:), as the cluster tests of tests/unit do (_cluster_commit.st's CommitKit);
 rc6 runs its tiered cluster, which protoBaseST does not have (A12, Phase D), so the shared tier stands in.
 The scenario's space is n0's, so every commit is built under n0's write permission (R38). Every coordinator
 decides leases on one frozen clock, the coordinator's #clock option (rc6's FakeClock through the
 coordinator's clock seam): a block answering the same microseconds for ever, so no lease, grant or
 permission ever ends and a commit never ends unknown or refused because a lease ran out under load. The
 clock is the kit's own, per cluster instance (no process-wide state). The startup grace is 0, as rc6's
 TieredCluster sets it (FAST startup_grace=0.0): on a frozen clock a grace would never end, and every log is
 new. A frozen clock also freezes the request waits (rc6 keeps them on the real clock): on one in-process
 network every request is answered, so a wait ends with its answer; a scenario that hung would fail the
 file by the runner's RUN_TIMEOUT, never pass."
Object subclass: #ScenarioCluster instanceVariableNames: 'network peers nodes spaces frozen'.

"A cluster built, not started (startIn:), so a caller holds it before any node runs and its shutdown stops
 whatever startIn: started, even when startIn: signals part way (final review M7.3)."
ScenarioCluster class >> new
  ^ self basicNew.

ScenarioCluster class >> in: aDirectory
  ^ self new startIn: aDirectory.

ScenarioCluster >> startIn: aDirectory
  ^ self setUpIn: aDirectory.

ScenarioCluster >> setUpIn: aDirectory
  nodes := OrderedCollection new.
  spaces := OrderedCollection new.
  frozen := Time microsecondClockValue.
  network := PBInProcessNetwork new.
  peers := (1 to: 3) asArray collect: [:i | PBPeer nodeId: 'n' , (i - 1) printString host: '127.0.0.1' port: 7300 + i].
  peers do: [:p | | n |
    n := PBClusterCoordinator nodeId: p nodeId peers: peers options: (Dictionary new
      at: #clock put: [frozen]; at: #startupGrace put: 0; at: #transport put: network endpoint;
      at: #seed put: (peers indexOf: p) + 11; yourself).
    n start.
    nodes add: n].
  nodes do: [:n | spaces add: (PBObjectSpace storage: (PBFileStorage clusterPath: aDirectory pathString) coordinator: n)].

"n0's space: the scenario's."
ScenarioCluster >> space
  ^ spaces first.

ScenarioCluster >> coordinator
  ^ nodes first.

"The clock every node reads (microseconds): one value, for ever."
ScenarioCluster >> now
  ^ frozen.

"Whether every node finished its first rejoin within 60 s (rc6 TieredCluster _await_first_rejoins), polled
 every 10 ms: a deadline on a condition, never a duration the scenario relies on."
ScenarioCluster >> awaitRejoins
  | deadline |
  deadline := Time millisecondClockValue + 60000.
  [nodes allSatisfy: [:n | (n stats at: 'rejoining') not]] whileFalse: [
    Time millisecondClockValue > deadline ifTrue: [^ false].
    (Future after: 10) wait].
  ^ true.

"Every space closed and every node stopped (waited, 60 s each at most), those startIn: started only; never
 signals, and answers the errors it met, in order, as texts (empty when none: final review M7.4)."
ScenarioCluster >> shutdown
  | errors |
  errors := OrderedCollection new.
  spaces isNil ifFalse: [spaces do: [:s | [s close] on: Error do: [:e |
    errors add: 'closing a space: ' , e class name , ': ' , e messageText printString. e return: nil]]].
  nodes isNil ifFalse: [nodes do: [:n | [n stop waitWithin: 60000] on: Error do: [:e |
    errors add: 'stopping ' , n nodeId , ': ' , e class name , ': ' , e messageText printString. e return: nil]]].
  ^ errors asArray.

Object subclass: #ScenarioRun instanceVariableNames: 'mode'.

"The mode the scenarios run in: 'standalone' (the default), 'group' (GroupModeSpace) or 'cluster'
 (ScenarioCluster)."
ScenarioRun >> mode: aString
  mode := aString.

"A new space of the run's mode over aDirectory, with the database 'filler' of the group mode created."
ScenarioRun >> spaceIn: aDirectory
  | space |
  mode = 'group' ifFalse: [^ PBObjectSpace storage: (PBFileStorage path: aDirectory pathString)].
  space := GroupModeSpace storage: (PBFileStorage path: aDirectory pathString).
  (space newDatabase: 'filler') verifyDelta: true.
  space _traceCommits: true.
  ^ space.

"nil when the group mode held: every commit of the database 'db' was validated by the diff R0 -> R1
 (#delta in the space's trace), none published its candidate as it was or was validated fully, and at least
 one filler landed; else the reason."
ScenarioRun >> groupModeHeldIn: aSpace
  | trace |
  mode = 'group' ifFalse: [^ nil].
  trace := aSpace _commitTrace.
  aSpace fillers < 1 ifTrue: [^ 'group mode: no filler commit'].
  (trace anySatisfy: [:e | (e first == #candidate or: [e first == #full]) and: [(e at: 2) database name = 'db']])
    ifTrue: [^ 'group mode: a commit of db was not the second entry of its round'].
  (trace anySatisfy: [:e | e first == #delta and: [(e at: 2) database name = 'db']])
    ifFalse: [^ 'group mode: no commit of db was validated by the diff'].
  ^ nil.

"Runs aScenario on a new space in aDirectory: nil when it passes, else the reason it fails. Every error,
 MessageNotUnderstood included, is a reason (pre-flight F12): the run goes on. In the group mode, the
 filler commits must have landed: one per commit of the scenario that wrote something, at least. The
 cluster mode runs it on n0 of a ScenarioCluster (runClusterScenario:in:)."
ScenarioRun >> runScenario: aScenario in: aDirectory
  | space outcome |
  mode = 'cluster' ifTrue: [^ self runClusterScenario: aScenario in: aDirectory].
  ^ [space := self spaceIn: aDirectory.
     [outcome := (self run: aScenario on: (space newDatabase: 'db')) ifNil: [self groupModeHeldIn: space]]
       ensure: [space close].
     outcome]
    on: Error do: [:e | e return: e class name , ': ' , e messageText printString].

"The cluster mode (rc6 test_concurrency_scenarios, :262-284): the database 'db' made once (rc6
 new_database_once), the base seeded, then the coordinator's recovery count read; the scenario runs as in the
 other modes, and the count must not have moved: the commits under test ran on certain leases, so no
 recovery round ran (on the frozen clock no grant ends and no term becomes suspect). The cluster is stopped
 after it, whatever its outcome."
ScenarioRun >> runClusterScenario: aScenario in: aDirectory
  | kit outcome stopped ran |
  kit := ScenarioCluster new.
  outcome := [[kit startIn: aDirectory.
      ran := kit awaitRejoins
        ifFalse: ['cluster mode: a node did not finish its first rejoin within 60 s']
        ifTrue: [self runInCluster: aScenario kit: kit]]
       ensure: [stopped := kit shutdown].
     ran]
    on: Error do: [:e | e return: e class name , ': ' , e messageText printString].
  "A scenario that passed but whose cluster did not stop cleanly fails, naming the first error of the stop."
  (outcome isNil and: [stopped notNil and: [stopped notEmpty]]) ifTrue: [^ 'cluster mode: ' , stopped first].
  ^ outcome.

ScenarioRun >> runInCluster: aScenario kit: kit
  | db recoveries outcome replications versions |
  db := self newDatabaseOnceIn: kit space.
  db isString ifTrue: [^ db].
  ScenarioOps seed: (aScenario at: 'base') in: db.
  recoveries := kit coordinator stats at: 'recoveries'.
  "Read after the seed (final review M7.1): the seed's own commit already replicated."
  replications := kit coordinator stats at: 'replications'.
  versions := db history size.
  outcome := self runSteps: aScenario on: db.
  outcome isNil ifFalse: [^ outcome].
  (kit coordinator stats at: 'recoveries') = recoveries ifFalse: [
    ^ 'a scenario step ran a recovery round (recoveries ' , recoveries printString , ' -> '
      , (kit coordinator stats at: 'recoveries') printString , ')'].
  "Every commit the scenario published was replicated: the count grows by at least the versions it added."
  ((kit coordinator stats at: 'replications') - replications) < (db history size - versions) ifTrue: [
    ^ 'cluster mode: the scenario published ' , (db history size - versions) printString , ' commit(s), '
      , ((kit coordinator stats at: 'replications') - replications) printString , ' replicated'].
  ^ nil.

"rc6 tests/support/outcomes.py new_database_once: the database 'db' of aSpace created exactly once, whatever
 its attempts report, in at most 10 attempts. A conflict or a timeout applied nothing, so the step is tried
 again; after an unknown outcome the next attempt decides (it finds the database, the unknown commit took
 effect, or creates it); 'already exists' without an earlier unknown outcome is a real error. Answers the
 database, or the reason it was not made (a String)."
ScenarioRun >> newDatabaseOnceIn: aSpace
  | unknown |
  unknown := 0.
  10 timesRepeat: [ | db |
    db := [aSpace newDatabase: 'db']
      on: PBDBError do: [:e |
        ((e isKindOf: PBConflictError) or: [e isKindOf: PBTimeoutError])
          ifTrue: [e return: nil]
          ifFalse: [
            (e isKindOf: PBOutcomeUnknownError)
              ifTrue: [unknown := unknown + 1. e return: nil]
              ifFalse: [
                ((e isKindOf: PBValidationError) and: [unknown > 0 and: [e messageText includesSubstring: 'already exists']])
                  ifTrue: [e return: (aSpace openDatabase: 'db')]
                  ifFalse: [e pass]]]].
    db isNil ifFalse: [^ db]].
  ^ 'cluster mode: the database db was not created in 10 attempts'.

ScenarioRun >> run: aScenario on: db
  ScenarioOps seed: (aScenario at: 'base') in: db.
  ^ self runSteps: aScenario on: db.

"A and B opened on the seeded base, their operations run, the two commits in the scenario's order, and the
 expected outcome checked (rc6 test_concurrency_scenarios): nil when it holds, else the reason."
ScenarioRun >> runSteps: aScenario on: db
  | txs order expect afterFirst outcome |
  txs := Dictionary new.
  txs at: 'a' put: db newTransaction; at: 'b' put: db newTransaction.
  #('a' 'b') do: [:side |
    (aScenario at: side) do: [:op | ScenarioOps run: op in: (txs at: side)]].
  order := aScenario at: 'order'.
  (txs at: (order at: 1)) commit.
  expect := aScenario at: 'expect'.
  (expect includesKey: 'conflict')
    ifTrue: [
      afterFirst := ScenarioOps text: (ScenarioOps stateOf: db).
      outcome := [(txs at: (order at: 2)) commit. nil]
        on: PBConflictError do: [:e | e return: e].
      outcome isNil ifTrue: [^ 'the second commit published; a conflict was expected'].
      (outcome respondsTo: #unit) ifFalse: [^ 'PBConflictError >> unit is not understood: ' , outcome messageText printString].
      (self unitOf: outcome unit asDictionary matches: (expect at: 'conflict')) ifFalse: [
        ^ 'the conflict unit is ' , (ScenarioOps text: outcome unit asDictionary)
          , ', expected ' , (ScenarioOps text: (expect at: 'conflict'))].
      (outcome respondsTo: #database) ifFalse: [^ 'PBConflictError >> database is not understood'].
      outcome database = 'db' ifFalse: [^ 'the conflict names the database ' , outcome database printString , ', not ''db'''].
      (ScenarioOps text: (ScenarioOps stateOf: db)) = afterFirst ifFalse: [
        ^ 'the failed commit changed the state: ' , (ScenarioOps text: (ScenarioOps stateOf: db))]]
    ifFalse: [(txs at: (order at: 2)) commit].
  (expect includesKey: 'state') ifTrue: [ | got wanted |
    got := ScenarioOps text: (ScenarioOps stateOf: db).
    wanted := ScenarioOps text: (expect at: 'state').
    got = wanted ifFalse: [^ 'the state is ' , got , ', expected ' , wanted]].
  ^ nil.

"rc6: {k: got.get(k) for k in wanted} == wanted, compared here as exact JSON text (a missing field is null): stricter
 than rc6's == (10 is not 10.0, P4-93)."
ScenarioRun >> unitOf: aDictionary matches: aWanted
  | picked |
  picked := Dictionary new.
  aWanted keysAndValuesDo: [:k :v | picked at: k put: (aDictionary at: k ifAbsent: [nil])].
  ^ (ScenarioOps text: picked) = (ScenarioOps text: aWanted).
