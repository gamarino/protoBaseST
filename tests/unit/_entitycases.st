"_entitycases.st: the protoBaseST interpreter of the entity-write cases of phase 5, Task 9 (a helper: the runner never
 runs files whose name starts with _). The case file is tests/fixtures/entity_write_cases.json, whose 'about' gives the
 step language; its rc6 interpreter is tests/interop/py_rc6_entity_writes.py, and the outcome of every step is
 compared exactly with the one rc6 answers.

  EntityCases run: aCasesPath group: aGroup in: aDirectory
      runs every case of aGroup, each in a new database 'ew' of a new file space under aDirectory with ew_base
      installed and committed (or the case's 'database' with its 'module') (rc6 runs each in a memory space: the outcomes never name the storage); answers an
      Array of { case name. its outcomes, as canonical text (canonical:) }. A refusal names rc6's counterpart class
      of the error's class (Rc6Refusal counterpartOf:), so a class with no counterpart answers nil.
  EntityCases rc6: aCasesPath group: aGroup
      what proto_db v2.0.0rc6 answers for the same cases (../interop/_rc6_entity_writes.sh run): the same shape, rc6's
      refusal texts mapped through tests/interop/rc6_refusal_texts.tsv (Rc6Refusal expectedText:). nil when rc6 could
      not run them.
  EntityCases differences: mine from: theirs
      the steps whose outcomes differ, as texts naming the case, the step and both outcomes; empty when they agree.
  EntityCases canonical: aValue
      aValue (JSON-ready data: Dictionaries, Arrays, Strings, Integers, Booleans, nil) as Python's json.dumps(value,
      sort_keys=True, ensure_ascii=False) writes it, the one text both sides are compared by."

Import from: 'protobase'.
Import from: '_rc6refusal'.
Import from: '../fixtures/modules/entity_fixtures'.
Import from: '../fixtures/modules/uml_fixtures'.
Import from: '_acmefixtures'.
Import from: 'protobase/modules/acme_sales'.
Import from: 'protobase/modules/acme_delivery'.
Import from: 'protobase/modules/erp_model'.
Import from: 'protobase/modules/erp_sales'.

Object subclass: #EntityCases instanceVariableNames: 'space db txs labels versions oids policy calls marks path held probes other named'
  classVariableNames: 'Patched'.

"The name of the rc6 patch the running step applies (a step's 'patched', Task 16), nil outside one: a test that
 transcribes an rc6 mock (tests/unit/uml_writes.st, rc6 key_token) redefines the engine method to consult it."
EntityCases class >> patched
  ^ Patched.

EntityCases class >> json
  ^ (Import from: 'json') JSON.

EntityCases class >> casesOf: aCasesPath group: aGroup
  ^ ((self json parse: aCasesPath asFileReference contents) at: 'cases') select: [:case | (case at: 'group') = aGroup].

"As run:group:in:, over the cases of aGroup named in aNames only (a group too long for one file runs in two)."
EntityCases class >> run: aCasesPath group: aGroup in: aDirectory only: aNames
  ^ self run: aCasesPath cases: ((self casesOf: aCasesPath group: aGroup) select: [:case | aNames includes: (case at: 'name')])
    in: aDirectory.

"As rc6:group:, keeping the cases named in aNames only."
EntityCases class >> rc6: aCasesPath group: aGroup only: aNames
  | all |
  all := self rc6: aCasesPath group: aGroup.
  all isNil ifTrue: [^ nil].
  ^ (all select: [:each | aNames includes: each first]) asArray.

EntityCases class >> run: aCasesPath group: aGroup in: aDirectory
  ^ self run: aCasesPath cases: (self casesOf: aCasesPath group: aGroup) in: aDirectory.

EntityCases class >> run: aCasesPath cases: aCases in: aDirectory
  ^ self run: aCasesPath cases: aCases in: aDirectory prepare: nil.

"As run:cases:in:, aBlockOrNil given each runner after its space is open and before the case's steps run (a plant:
 semantic_history_plants.st; fix wave, ledger line 299: _task18modes.st runs its cases through here)."
EntityCases class >> run: aCasesPath cases: aCases in: aDirectory prepare: aBlockOrNil
  ^ (aCases collect: [:case | | runner outcomes path |
    path := aDirectory , '/' , (case at: 'name').
    runner := ((case includesKey: 'earlier') or: [(case includesKey: 'seed_steps') or: [(case at: 'erp' ifAbsent: [false]) == true]])
      ifTrue: [self new _seed: aCasesPath case: (case at: 'name') directory: path
        database: (case at: 'database' ifAbsent: ['ew'])]
      ifFalse: [(((self new _policy: (case at: 'policy' ifAbsent: [nil])) _source: (case at: 'source' ifAbsent: [nil]))
        _directory: (case at: 'directory' ifAbsent: [nil]))
        _setDirectory: path
        database: (case at: 'database' ifAbsent: ['ew']) module: (case at: 'module' ifAbsent: ['ew_base'])].
    aBlockOrNil isNil ifFalse: [aBlockOrNil value: runner].
    [outcomes := { case at: 'name'. (runner run: (case at: 'steps')) collect: [:outcome | self canonical: outcome] }]
      ensure: [runner close].
    outcomes]) asArray.

"The runner of the case aName of aCasesPath after its steps, left open over aPath (Task 15: a schedule test starts
 its threads over the world the case writes, and reads its labels through cellOf:, entity: and sid:)."
EntityCases class >> prepared: aCasesPath case: aName in: aPath
  | case runner |
  case := ((self json parse: aCasesPath asFileReference contents) at: 'cases') detect: [:each | (each at: 'name') = aName].
  runner := ((case includesKey: 'earlier') or: [(case includesKey: 'seed_steps') or: [(case at: 'erp' ifAbsent: [false]) == true]])
    ifTrue: [self new _seed: aCasesPath case: aName directory: aPath database: (case at: 'database' ifAbsent: ['ew'])]
    ifFalse: [(((self new _policy: (case at: 'policy' ifAbsent: [nil])) _source: (case at: 'source' ifAbsent: [nil]))
      _directory: (case at: 'directory' ifAbsent: [nil]))
      _setDirectory: aPath
      database: (case at: 'database' ifAbsent: ['ew']) module: (case at: 'module' ifAbsent: ['ew_base'])].
  runner run: (case at: 'steps').
  ^ runner.

EntityCases class >> rc6: aCasesPath group: aGroup
  | done |
  done := OSProcess run: 'bash' arguments: { '../interop/_rc6_entity_writes.sh'. 'run'. aCasesPath. aGroup }.
  done exitCode = 0 ifFalse: [done output displayNl. done errorOutput displayNl. ^ nil].
  ^ ((done output lines select: [:line | line beginsWith: '{']) collect: [:line | | parsed |
    parsed := self json parse: line.
    { parsed at: 'name'. (parsed at: 'outcomes') collect: [:outcome | self canonical: (self _mapped: outcome)] }]) asArray.

"An rc6 outcome with its refusal text as protoBaseST must give it."
EntityCases class >> _mapped: anOutcome
  | refusal |
  (anOutcome includesKey: 'refusal') ifFalse: [^ anOutcome].
  refusal := anOutcome at: 'refusal'.
  refusal at: 'text' put: (Rc6Refusal expectedText: (refusal at: 'text')).
  ^ anOutcome.

"The differences of the cases mine from rc6's theirs, every step's outcome compared exactly (Tasks 9 to 14)."
EntityCases class >> differences: mine from: theirs
  ^ self differences: mine from: theirs unordered: false.

"As differences:from:, a parenthesised list of labelled cells compared as a set (_unordered:): the refusals of
 Task 15 on name entities they found in the order of their cell names, random on each side (ledger line 234: scoped
 to the files of Tasks 15 to 18, which call this; before, every group compared such lists as sets)."
EntityCases class >> unorderedDifferences: mine from: theirs
  ^ self differences: mine from: theirs unordered: true.

EntityCases class >> differences: mine from: theirs unordered: isUnordered
  | out same |
  same := isUnordered
    ifTrue: [[:x :y | (self _unordered: x) = (self _unordered: y)]]
    ifFalse: [[:x :y | x = y]].
  out := OrderedCollection new.
  theirs isNil ifTrue: [^ #('rc6 did not run the cases')].
  mine size = theirs size ifFalse: [^ { 'protoBaseST ran ' , mine size printString , ' cases, rc6 ' , theirs size printString }].
  mine with: theirs do: [:a :b |
    a first = b first ifFalse: [out add: 'case ' , a first , ' is rc6''s ' , b first].
    (a last size = b last size) ifFalse: [
      out add: a first , ': protoBaseST answered ' , a last size printString , ' steps, rc6 ' , b last size printString].
    1 to: (a last size min: b last size) do: [:i |
      (same value: (a last at: i) value: (b last at: i)) ifFalse: [
        out add: a first , ' step ' , (i - 1) printString , ': protoBaseST ' , (a last at: i) , String lf
          , '    rc6 ' , (b last at: i)]]].
  ^ out asArray.

"aText with every parenthesised list of labelled cells, '(<b>, <a>)', in label order (Task 15): a refusal names the
 entities it found in their cell names' order, which is the order of their uuids on either side, so the comparison
 holds the set and leaves the order out."
EntityCases class >> _unordered: aText
  | out i |
  out := WriteStream on: String new.
  i := 1.
  [i <= aText size] whileTrue: [| close items |
    close := ((aText at: i) = $( and: [i < aText size and: [(aText at: i + 1) = $<]])
      ifTrue: [aText indexOf: $) startingAt: i] ifFalse: [0].
    items := close = 0 ifTrue: [nil] ifFalse: [((aText copyFrom: i + 1 to: close - 1) substrings: ', ') asArray].
    (items notNil and: [items allSatisfy: [:x | (x beginsWith: '<') and: [x endsWith: '>']]])
      ifTrue: [out nextPut: $(; nextPutAll: ((items asSortedCollection: [:x :y | x <= y]) asArray
          inject: '' into: [:acc :x | acc isEmpty ifTrue: [x] ifFalse: [acc , ', ' , x]]); nextPut: $).
        i := close + 1]
      ifFalse: [out nextPut: (aText at: i). i := i + 1]].
  ^ self _anyFirst: out contents.

"aText with the label of check_nothing_left's (first: '<label>') made '<?>': the first record left is the first by
 cell name, whose uuid either side draws at random (rc6 migrations.check_nothing_left); the count stays compared."
EntityCases class >> _anyFirst: aText
  | at close rest |
  at := aText findString: '(first: ''<'.
  at = 0 ifTrue: [^ aText].
  rest := aText copyFrom: at + 10 to: aText size.
  close := rest findString: '>'')'.
  close = 0 ifTrue: [^ aText].
  ^ (aText copyFrom: 1 to: at + 9) , '?' , (self _anyFirst: (rest copyFrom: close to: rest size)).

"=== the canonical text (Python json.dumps, sort_keys=True, ensure_ascii=False) ==="

EntityCases class >> canonical: aValue
  | stream |
  stream := WriteStream on: String new.
  self _write: aValue on: stream.
  ^ stream contents.

EntityCases class >> _write: aValue on: aStream
  aValue isNil ifTrue: [^ aStream nextPutAll: 'null'].
  aValue == true ifTrue: [^ aStream nextPutAll: 'true'].
  aValue == false ifTrue: [^ aStream nextPutAll: 'false'].
  aValue isInteger ifTrue: [^ aStream nextPutAll: aValue printString].
  aValue isString ifTrue: [^ self _writeString: aValue on: aStream].
  (aValue isKindOf: Dictionary) ifTrue: [| keys |
    keys := (aValue keys asArray collect: [:k | k asString]) asSortedCollection: [:x :y | x <= y].
    aStream nextPut: ${.
    keys doWithIndex: [:key :i |
      i > 1 ifTrue: [aStream nextPutAll: ', '].
      self _writeString: key on: aStream.
      aStream nextPutAll: ': '.
      self _write: (aValue at: key) on: aStream].
    ^ aStream nextPut: $}].
  ((aValue isKindOf: Array) or: [aValue isKindOf: OrderedCollection]) ifTrue: [
    aStream nextPut: $[.
    aValue asArray doWithIndex: [:each :i |
      i > 1 ifTrue: [aStream nextPutAll: ', '].
      self _write: each on: aStream].
    ^ aStream nextPut: $]].
  ^ aStream nextPutAll: '<no JSON form: ' , aValue printString , '>'.

EntityCases class >> _writeString: aString on: aStream
  aStream nextPut: $".
  aString asString do: [:ch |
    ch = $" ifTrue: [aStream nextPutAll: '\"'] ifFalse: [
    ch = $\ ifTrue: [aStream nextPutAll: '\\'] ifFalse: [
    ch = Character lf ifTrue: [aStream nextPutAll: '\n'] ifFalse: [
    aStream nextPut: ch]]]].
  aStream nextPut: $".

"=== one case ==="

EntityCases >> _setDirectory: aPath database: aDatabaseName module: aModuleName
  path := aPath.
  space := named = 'chain'
    ifTrue: [PBObjectSpace storage: (PBFileStorage path: aPath) directory: EwChainDirectory fresh]
    ifFalse: [held isNil
      ifTrue: [PBObjectSpace storage: (PBFileStorage path: aPath)]
      ifFalse: [PBObjectSpace storage: (PBFileStorage path: aPath) directory: self _withoutHeld]].
  self _applyPolicy.
  db := space newDatabase: aDatabaseName.
  aModuleName isNil ifFalse: [db run: [:t | t installModule: aModuleName]].
  ^ self _setSteps.

"A case with 'earlier' (Task 11) starts from the database an earlier writer left: its installs leave the Module item
 without the enforcement markers (rc6's installed_by_an_earlier_writer), which no install of this revision does, so
 rc6 writes it (py_rc6_entity_writes.py seed) in a file space at aPath, and the case's steps run over it here."
EntityCases >> _seed: aCasesPath case: aName directory: aPath database: aDatabaseName
  | done |
  done := OSProcess run: 'bash' arguments: { '../interop/_rc6_entity_writes.sh'. 'seed'. aCasesPath. aName. aPath }.
  done exitCode = 0 ifFalse: [^ Error signal: 'rc6 could not seed the case ' , aName , ': ' , done errorOutput].
  path := aPath.
  space := PBObjectSpace storage: (PBFileStorage path: aPath).
  db := space openDatabase: aDatabaseName.
  ^ self _setSteps.

"The state of a case's steps: its transactions, its labelled cells and its labelled versions (a subclass that opens
 its space in another mode calls it too)."
EntityCases >> _setSteps
  txs := Dictionary new.
  marks := Dictionary new.
  oids := OrderedCollection new.
  labels := OrderedCollection new.
  versions := Dictionary new.
  probes := OrderedCollection new.
  ^ self.

EntityCases >> close
  other isNil ifFalse: [other close. other := nil].
  space close.

"The case's database (Task 15: a schedule test runs its own threads over a space a seed wrote)."
EntityCases >> db
  ^ db.

"=== the data-type and reclassification steps (phase 5, Task 14; tests/fixtures/data_type_cases.json) ==="

"A case whose source is 'lazy:<module>' (Task 14) holds that module's code back until its import-code step: the
 space's module directory is every loaded module class but the held one's (PBModuleDirectory modules:), as rc6's
 MAPPING imports the module only at its install."
"The case's 'directory' (Task 19 fix round 1): nil, the default; 'chain', an EwChainDirectory."
EntityCases >> _directory: aNameOrNil
  named := aNameOrNil.

EntityCases >> _source: aSourceOrNil
  held := ((aSourceOrNil isString) and: [aSourceOrNil beginsWith: 'lazy:'])
    ifTrue: [aSourceOrNil copyFrom: 6 to: aSourceOrNil size] ifFalse: [nil].

EntityCases >> _withoutHeld
  ^ PBModuleDirectory modules: (PBModule allSubclasses asArray select: [:each |
    (PBModule _isModuleClass: each) and: [([each moduleName] on: Error do: [:e | e return: nil]) notNil
      and: [each moduleName ~= held]]]).

"After import-code loaded the held module's code: the space opened again over the image's directory, which holds it
 (every transaction of the case has ended)."
EntityCases >> _codeLoaded
  | name |
  name := db name.
  space close.
  held := nil.
  space := self _reopen: path.
  db := space openDatabase: name.

"Another writer of the case's file space installs aModuleName and commits (Task 19 fix round 1): a space of its own
 over the case's path and its space's module directory, opened at the first such install and closed with the case."
EntityCases >> _otherWriterInstall: aModuleName
  other isNil ifTrue: [other := PBObjectSpace storage: (PBFileStorage path: path) directory: space moduleDirectory].
  (other openDatabase: db name) run: [:t | t installModule: aModuleName].

"The space at aPath opened again over the image's directory (import-code); a mode's runner opens its own kind."
EntityCases >> _reopen: aPath
  ^ PBObjectSpace storage: (PBFileStorage path: aPath) directory: PBModuleDirectory image.

"The fixture file of a held module's code."
EntityCases class >> codeFileOf: aModuleName
  aModuleName = 'acme_service' ifTrue: [^ '_acmeservice'].
  ^ Error signal: 'no fixture file for the module ' , aModuleName.

"The session of the current version, as rc6's agent operations read it (operations._snapshot)."
EntityCases >> _currentSession
  ^ (db snapshotAt: db history first) semanticSession.

EntityCases >> typeStep: op step: aStep tr: tr session: s
  op = 'declare-type' ifTrue: [
    ^ self statement: aStep id: (s proposeType: (aStep at: 'type')
      supertypes: (self plain: (aStep at: 'supertypes' ifAbsent: [#()]))
      elements: (self plain: (aStep at: 'elements' ifAbsent: [#()]))
      entity: (self plain: (aStep at: 'entity' ifAbsent: [nil]))
      module: (aStep at: 'module' ifAbsent: [nil]))].
  op = 'reclassify' ifTrue: [s reclassify: (self entity: (aStep at: 'target')) as: (aStep at: 'type'). ^ nil].
  op = 'record-type' ifTrue: [^ (s typeOf: (self entity: (aStep at: 'target'))) name].
  op = 'import-code' ifTrue: [
    "The module's code becomes loadable: its fixture file is loaded, and the space is opened again over the image's
     module classes (every transaction of the case has ended: a case commits before this step)."
    Import from: (self class codeFileOf: (aStep at: 'module')).
    tr isActive ifTrue: [tr abort].
    self _codeLoaded.
    txs := Dictionary new.
    ^ nil].
  op = 'view-read' ifTrue: [
    "The attribute read off the cell's record outside the session, through the transaction (rc6 getattr on the
     record tr.get_mutable answers: its class's implicit parents; fix round 1, G4)."
    ^ self form: ((tr view: (tr getMutable: (self cellOf: (aStep at: 'target')))) at: (aStep at: 'attr'))].
  op = 'space-view-read' ifTrue: [| snap |
    "The same through the space, no reader current: the record of the current version, viewed by the space (rc6
     getattr outside any reader block resolves with the space's fallback)."
    snap := db snapshotAt: db history first.
    ^ self form: ((space view: (snap getMutable: (self cellOf: (aStep at: 'target')))) at: (aStep at: 'attr'))].
  op = 'agent-describe' ifTrue: [
    ^ self deep: (((PBAgentRead on: self _currentSession) describe: (aStep at: 'type')) at: (aStep at: 'key') ifAbsent: [nil])].
  op = 'agent-list' ifTrue: [
    ^ (((PBAgentRead on: self _currentSession) listEntities) at: 'entities') asArray
      anySatisfy: [:entity | (entity at: 'type_name') = (aStep at: 'type')]].
  ^ #none.

"=== the migration steps (phase 5, Task 15; tests/fixtures/migration_cases.json) ==="

"The migration, promotion, backfill, dry-run and data-extension steps (Task 15), or #none for any other op."
EntityCases >> migrationStep: op step: aStep tr: tr session: s
  op = 'declare-migration' ifTrue: [
    ^ self statement: aStep id: (s proposeMigration: (aStep at: 'migration') about: (aStep at: 'subject')
      to: (self plain: (aStep at: 'to' ifAbsent: [nil])) conversion: (self plain: (self tree: (aStep at: 'conversion' ifAbsent: [nil])))
      reason: (aStep at: 'reason' ifAbsent: [nil]))].
  op = 'replace-migration' ifTrue: [| id view value |
    "The value in force with 'set' put over it, a map merged one level (rc6 {**value, key: {**value[key], ...}})."
    id := self sid: (aStep at: 'id').
    view := (s statementsAbout: nil kind: nil status: nil) detect: [:each | (each at: 'id') = id].
    value := PBStatements plain: (view at: 'value').
    (aStep at: 'set') keysAndValuesDo: [:key :change | | old |
      old := value at: key ifAbsent: [nil].
      ((change isKindOf: Dictionary) and: [PBStatements _isMap: old])
        ifTrue: [(self plain: change) keysAndValuesDo: [:k :v | old at: k put: v]]
        ifFalse: [value at: key put: (self plain: change)]].
    ^ self statement: aStep id: (s replace: id with: value reason: (aStep at: 'reason' ifAbsent: [nil]))].
  op = 'promote' ifTrue: [
    ^ self statement: aStep id: (s promote: (aStep at: 'subject') reason: (aStep at: 'reason' ifAbsent: [nil])
      to: (self plain: (aStep at: 'to' ifAbsent: [nil])))].
  op = 'extend' ifTrue: [
    ^ self statement: aStep id: (s proposeExtensionOf: (aStep at: 'type')
      elements: (self plain: (aStep at: 'elements'))
      entity: (self plain: (aStep at: 'entity' ifAbsent: [nil]))
      module: (aStep at: 'module' ifAbsent: [nil]))].
  op = 'backfill' ifTrue: [| seen onBatch before stopped answer counts onPending |
    "PBMigrations backfill:id:attributedTo:batch:onBatch:beforeCommit: with the step's hooks: interrupt_after stops it
     after that many batches ({interrupted: batches}); concurrent_update updates the target in another transaction
     before the first batch commits."
    seen := 0.
    stopped := false.
    onBatch := (aStep includesKey: 'interrupt_after') ifTrue: [[:converted |
      seen := seen + 1.
      seen >= (aStep at: 'interrupt_after') ifTrue: [stopped := true. Error new signal: 'interrupted']]] ifFalse: [nil].
    (aStep includesKey: 'count_batches') ifTrue: [onBatch := [:converted | seen := seen + 1]].
    before := (aStep includesKey: 'raw_create') ifTrue: [| done spec |
      done := false.
      spec := aStep at: 'raw_create'.
      [done ifFalse: [
        done := true.
        db run: [:other | other newMutable: (spec at: 'name') value: (self raw: (other getMutable: (self cellOf: (spec at: 'like')))
          with: (self pairs: (spec at: 'with')))].
        labels add: (spec at: 'label') -> (spec at: 'name')]]] ifFalse: [nil].
    before isNil ifTrue: [before := (aStep includesKey: 'concurrent_update') ifTrue: [| done spec |
      done := false.
      spec := aStep at: 'concurrent_update'.
      [done ifFalse: [
        done := true.
        db run: [:other | other semanticSession update: (self entity: (spec at: 'target')) with: (self pairs: (spec at: 'with'))]]]]
      ifFalse: [nil]].
    "count_pending: N, the times pending is asked of each cell's record (rc6 test_batches_visit_each_cell_once
     counts the calls of migrations.pending per cell), answered as rc6 asserts them: { max <= 4. sum <= 4 N }."
    counts := Dictionary new.
    onPending := (aStep includesKey: 'count_pending')
      ifTrue: [[:name | counts at: name put: (counts at: name ifAbsent: [0]) + 1]] ifFalse: [nil].
    answer := [PBMigrations backfill: db id: (self sid: (aStep at: 'id'))
        attributedTo: (self attributionOf: (aStep at: 'attribution' ifAbsent: [nil])) batch: (aStep at: 'batch' ifAbsent: [100])
        onBatch: onBatch beforeCommit: before onPending: onPending]
      on: Error do: [:e | (stopped and: [(e isKindOf: PBDBError) not]) ifTrue: [e return: #interrupted] ifFalse: [e pass]].
    answer == #interrupted ifTrue: [^ Dictionary new at: 'interrupted' put: seen; yourself].
    answer := self deep: answer.
    (aStep includesKey: 'count_batches') ifTrue: [answer at: 'batches' put: seen].
    (aStep includesKey: 'count_pending') ifTrue: [
      answer at: 'pending' put: { (counts values inject: 0 into: [:m :x | m max: x]) <= 4.
        (counts values inject: 0 into: [:a :x | a + x]) <= (4 * (aStep at: 'count_pending')).
        counts notEmpty }].
    ^ answer].
  op = 'stored-count' ifTrue: [
    "how many of the targets' records store the attribute (Task 15)"
    ^ ((aStep at: 'targets') select: [:label |
      ((tr getMutable: (self cellOf: label)) _stateAt: (aStep at: 'attr') ifAbsent: [PBMissing default])
        ~~ PBMissing default]) size].
  "Raw writes (Task 15): a new cell from a labelled record's state, a removal."
  op = 'raw-new' ifTrue: [
    tr newMutable: (aStep at: 'name') value: (self raw: (tr getMutable: (self cellOf: (aStep at: 'like')))
      with: (self pairs: (aStep at: 'with'))).
    labels add: (aStep at: 'label') -> (aStep at: 'name').
    ^ nil].
  op = 'remove-cell' ifTrue: [tr removeMutable: (self cellOf: (aStep at: 'target')). ^ nil].
  op = 'label-defined' ifTrue: [
    (aStep at: 'targets') do: [:label |
      ((tr getMutable: (self cellOf: label)) _stateAt: (aStep at: 'attr') ifAbsent: [PBMissing default]) == PBMissing default
        ifFalse: [labels add: (aStep at: 'label') -> (self cellOf: label). ^ true]].
    ^ false].
  op = 'label-value' ifTrue: [| found |
    found := (tr getMutable: (self cellOf: (aStep at: 'target'))) _stateAt: (aStep at: 'attr') ifAbsent: [nil].
    labels add: (aStep at: 'label') -> (found isString ifTrue: [found] ifFalse: [found name]).
    ^ nil].
  op = 'still-to-convert' ifTrue: [| reading rs item out model entities |
    "rc6 test_semantic_backfill.py still_to_convert: every cell of the current version read, no family computed."
    reading := db newTransaction.
    [rs := reading semanticSession.
     item := PBMigrations inForceMigration: rs _storedStatementItems id: (self sid: (aStep at: 'id')) proposed: false.
     model := rs _verified.
     entities := PBEntityReader on: rs.
     out := OrderedCollection new.
     (reading mutableNames asArray select: [:n | n includes: $#]) do: [:name | | record typeName found |
       record := reading getMutable: name.
       typeName := PBMigrations typeNameOf: record.
       (typeName notNil and: [(model at: 'entities') includesKey: typeName]) ifTrue: [
         found := PBMigrations migrationsOf: typeName in: model migrationItems: rs _migrationItems.
         ((found anySatisfy: [:m | PBMigrations sameMigration: m as: (item at: 'value')])
           and: [PBMigrations pending: record migrations: found target: (item at: 'value')
             reader: (entities conversionReader: (PBMutableObject name: name) schema: entities schema)])
           ifTrue: [out add: (self text: name)]]]]
      ensure: [reading abort].
    ^ (out asSortedCollection: [:x :y | x <= y]) asArray].
  op = 'migration-state' ifTrue: [
    ^ ((PBMigrations inForceMigration: self _currentSession _storedStatementItems id: (self sid: (aStep at: 'id'))
      proposed: false) at: 'value') at: 'state'].
  op = 'mark-version' ifTrue: [marks at: (aStep at: 'label') put: db history first. ^ nil].
  (op = 'read-at' or: [op = 'stored-at']) ifTrue: [| snap |
    snap := db snapshotAt: (marks at: (aStep at: 'mark')).
    op = 'stored-at' ifTrue: [| stored |
      stored := (snap getMutable: (self cellOf: (aStep at: 'target'))) _stateAt: (aStep at: 'attr')
        ifAbsent: [PBMissing default].
      ^ stored == PBMissing default
        ifTrue: [Dictionary new at: 'absent' put: true; yourself] ifFalse: [self form: stored]].
    ^ [:reader | self form: (reader attribute: (aStep at: 'attr') of: (reader versionAt: (self cellOf: (aStep at: 'target'))))]
      value: (PBEntityReader on: snap semanticSession)].
  op = 'backfill-batch' ifTrue: [| result |
    result := PBMigrations backfillBatch: tr id: (self sid: (aStep at: 'id')) batch: (aStep at: 'batch' ifAbsent: [100])
      after: ((aStep includesKey: 'after') ifTrue: [self cellOf: (aStep at: 'after')] ifFalse: [nil]).
    ^ { result first. result at: 2. (result at: 3) isNil ifTrue: [nil] ifFalse: [| cursor alike |
      "which cell is last is the uuids' order: a label of 'alike' is written as all of them"
      cursor := self text: (result at: 3).
      alike := aStep at: 'alike' ifAbsent: [#()].
      (alike includes: (cursor copyFrom: 2 to: cursor size - 1))
        ifTrue: ['<' , ('|' join: alike asArray) , '>'] ifFalse: [cursor]] }].
  op = 'dry-run' ifTrue: [| report out |
    report := db dryRun: (self sid: (aStep at: 'id'))
      asOf: ((aStep includesKey: 'mark') ifTrue: [marks at: (aStep at: 'mark')] ifFalse: [nil])
      sample: (aStep at: 'sample' ifAbsent: [20]).
    out := Dictionary new.
    report keysAndValuesDo: [:k :v |
      out at: k put: (k = 'sample' ifTrue: [self _shownForm: v] ifFalse: [self deep: v])].
    (aStep at: 'sort' ifAbsent: [false]) == true ifTrue: [
      "the failures and the sample in a fixed order (theirs is the uuids')"
      #('failures' 'sample') do: [:key |
        out at: key put: ((out at: key) asArray
          asSortedCollection: [:x :y | (self class canonical: x) <= (self class canonical: y)]) asArray]].
    ^ out].
  ^ #none.

"A dry run's sample with each shown value by its form (a value the sample shows as it is)."
EntityCases >> _shownForm: aSample
  | shown |
  shown := nil.
  shown := [:value |
    ((value isKindOf: Dictionary) or: [value isKindOf: PBItemMap])
      ifTrue: [| out | out := Dictionary new. value keysAndValuesDo: [:k :v | out at: k put: (shown value: v)]. out]
      ifFalse: [
        ((value isKindOf: Array) or: [value isKindOf: OrderedCollection])
          ifTrue: [value asArray collect: [:v | shown value: v]]
          ifFalse: [(value isString and: [value isSymbol not]) ifTrue: [self text: value] ifFalse: [self form: value]]]].
  ^ aSample asArray collect: [:entry |
    Dictionary new at: 'cell' put: (self text: (entry at: 'cell')); at: 'before' put: (shown value: (entry at: 'before'));
      at: 'after' put: (shown value: (entry at: 'after')); yourself].

"=== the statement and note steps (phase 5, Task 13; tests/fixtures/statement_write_cases.json) ==="

"The case's acceptance policy, by its name (nil: the space's default): set on the space before its first transaction
 (_applyPolicy, which a subclass that opens its space in another mode calls too)."
EntityCases >> _policy: aNameOrNil
  policy := aNameOrNil.
  calls := OrderedCollection new.

EntityCases >> _applyPolicy
  | block |
  calls isNil ifTrue: [calls := OrderedCollection new].
  policy isNil ifTrue: [^ self].
  policy = 'always' ifTrue: [block := [:statement :attribution | true]].
  policy = 'never' ifTrue: [block := [:statement :attribution | false]].
  policy = 'recording' ifTrue: [block := [:statement :attribution |
    calls add: { statement at: 'status'. statement at: 'supersedes' ifAbsent: [nil]. attribution }. true]].
  policy = 'root-free' ifTrue: [block := [:statement :attribution | | free |
    free := PBRootHeld isHeld not. calls add: free. free]].
  "'reentrant': accepts the proposal once more from inside its own evaluation, through the main transaction's
   session (Task 19 fix round 1)."
  policy = 'reentrant' ifTrue: [block := [:statement :attribution |
    ((statement at: 'status') = 'accepted' and: [calls isEmpty]) ifTrue: [
      calls add: (statement at: 'supersedes' ifAbsent: [nil]).
      (self tx: 'main') semanticSession accept: (statement at: 'supersedes') reason: nil].
    true]].
  block isNil ifTrue: [^ Error signal: 'unknown policy ' , policy].
  space acceptPolicy: block.

"A step's JSON value as the session takes it: a map a PBItemMap (its keys in code-point order), a list an Array."
"An expression tree with each {decimal: text} as that Decimal (Task 15)."
EntityCases >> tree: aValue
  (aValue isKindOf: Dictionary) ifTrue: [
    (aValue size = 1 and: [aValue includesKey: 'decimal']) ifTrue: [^ Decimal fromString: (aValue at: 'decimal')].
    ^ aValue keys inject: Dictionary new into: [:out :k | out at: k put: (self tree: (aValue at: k)); yourself]].
  ((aValue isKindOf: Array) or: [aValue isKindOf: OrderedCollection]) ifTrue: [^ aValue asArray collect: [:v | self tree: v]].
  ^ aValue.

EntityCases >> t19Copy: aValue
  "A copy of a model, every map and list copied (Task 19's probe-migration)."
  (aValue isKindOf: Dictionary) ifTrue: [| out |
    out := PBItemMap new.
    aValue keysAndValuesDo: [:k :v | out at: k put: (self t19Copy: v)].
    ^ out].
  ((aValue isKindOf: Array) or: [aValue isKindOf: OrderedCollection]) ifTrue: [^ aValue collect: [:v | self t19Copy: v]].
  ^ aValue.

EntityCases >> t19Patch: aModel at: aPath put: aValue
  "aValue put at aPath of aModel: keys, a {name} map picking the element of a list named so (rc6 _patched)."
  | node |
  node := aModel.
  aPath allButLast do: [:part |
    node := (part isKindOf: Dictionary)
      ifTrue: [node detect: [:e | (e at: 'name' ifAbsent: [nil]) = (part at: 'name')]]
      ifFalse: [node at: part]].
  node at: aPath last put: aValue.

EntityCases >> plain: aValue
  (aValue isKindOf: Dictionary) ifTrue: [| out |
    out := PBItemMap new.
    ((aValue keys asArray collect: [:k | k asString]) asSortedCollection: [:x :y | x <= y]) do: [:k |
      out at: k put: (self plain: (aValue at: k))].
    ^ out].
  ((aValue isKindOf: Array) or: [aValue isKindOf: OrderedCollection]) ifTrue: [^ aValue asArray collect: [:v | self plain: v]].
  ^ aValue.

"An answer as JSON data, every labelled cell name and statement id written '<label>', every other one '#<new>'."
EntityCases >> deep: aValue
  aValue isNil ifTrue: [^ nil].
  (aValue == true or: [aValue == false]) ifTrue: [^ aValue].
  aValue isInteger ifTrue: [^ aValue].
  (aValue isString and: [aValue isSymbol not]) ifTrue: [^ self text: aValue].
  aValue isSymbol ifTrue: [^ self text: aValue asString].
  (aValue isKindOf: Decimal) ifTrue: [^ Dictionary new at: 'decimal' put: (PBSemanticJson toJson: aValue); yourself].
  ((aValue isKindOf: Dictionary) or: [(aValue isKindOf: PBItemMap) or: [aValue isKindOf: PBFrozenDict]]) ifTrue: [| out |
    out := Dictionary new.
    aValue keysAndValuesDo: [:k :v | out at: (k isString ifTrue: [self text: k asString] ifFalse: [k]) put: (self deep: v)].
    ^ out].
  ((aValue isKindOf: Array) or: [(aValue isKindOf: OrderedCollection) or: [(aValue isKindOf: PBTuple) or: [aValue isKindOf: PBFrozenList]]])
    ifTrue: [^ aValue asArray collect: [:v | self deep: v]].
  ^ self deep: (PBSemanticJson toJson: aValue).

"The form of a note's value: a sequence the forms of its items, a map the forms of its values."
EntityCases >> noteForm: aValue
  ((aValue isKindOf: Dictionary) or: [(aValue isKindOf: PBItemMap) or: [aValue isKindOf: PBFrozenDict]]) ifTrue: [| out |
    out := Dictionary new.
    aValue keysAndValuesDo: [:k :v | out at: k asString put: (self noteForm: v)].
    ^ out].
  ((aValue isKindOf: Array) or: [(aValue isKindOf: OrderedCollection) or: [(aValue isKindOf: PBTuple) or: [aValue isKindOf: PBFrozenList]]])
    ifTrue: [^ aValue asArray collect: [:v | self noteForm: v]].
  ^ self form: aValue.

"The answer of a statement write: its id as text, kept under the step's label when it has one."
EntityCases >> statement: aStep id: aStatementId
  (aStep includesKey: 'label') ifTrue: [labels add: (aStep at: 'label') -> aStatementId].
  ^ self text: aStatementId.

EntityCases >> sid: aSpec
  ^ (labels detect: [:a | a key = aSpec] ifNone: [nil]) ifNil: [aSpec] ifNotNil: [:a | a value].

EntityCases >> attributionOf: aSpec
  aSpec isNil ifTrue: [^ nil].
  ^ ((aSpec keys asArray collect: [:k | k asString]) asSortedCollection: [:x :y | x <= y]) asArray
    collect: [:k | k -> (aSpec at: k)].

"The statement and note steps (Task 13), or #none for any other op."
EntityCases >> statementStep: op step: aStep tr: tr session: s
  | qualifiers evidence reason value |
  op = 'begin' ifTrue: [
    txs at: (aStep at: 'tx' ifAbsent: ['main'])
      put: (db newTransactionAttributedTo: (self attributionOf: (aStep at: 'attribution' ifAbsent: [nil]))).
    ^ nil].
  qualifiers := (aStep includesKey: 'qualifiers') ifTrue: [self plain: (aStep at: 'qualifiers')] ifFalse: [nil].
  "'evidence_as_given': the value itself, a String too (Task 19)."
  evidence := (aStep includesKey: 'evidence') ifTrue: [(aStep at: 'evidence_as_given' ifAbsent: [false]) == true
    ifTrue: [aStep at: 'evidence'] ifFalse: [(aStep at: 'evidence') asArray]] ifFalse: [nil].
  reason := aStep at: 'reason' ifAbsent: [nil].
  value := (aStep at: 'consts' ifAbsent: [false]) == true
    ifTrue: [self plain: (self _consts: (aStep at: 'value'))]
    ifFalse: [self plain: (aStep at: 'value' ifAbsent: [nil])].
  "{name_of: label} is that cell's name (Task 12)."
  (aStep at: 'cells' ifAbsent: [false]) == true ifTrue: [value := self _named: value].
  op = 'propose' ifTrue: [
    ^ self statement: aStep id: (s propose: (aStep at: 'kind') about: (aStep at: 'subject') value: value
      qualifiers: qualifiers evidence: evidence reason: reason)].
  op = 'accept' ifTrue: [^ self statement: aStep id: (s accept: (self sid: (aStep at: 'id')) reason: reason)].
  op = 'replace' ifTrue: [
    ^ self statement: aStep id: (s replace: (self sid: (aStep at: 'id')) with: value reason: reason)].
  op = 'retract' ifTrue: [^ self statement: aStep id: (s retract: (self sid: (aStep at: 'id')) reason: reason)].
  op = 'withdraw' ifTrue: [^ self statement: aStep id: (s withdraw: (self sid: (aStep at: 'id')) reason: reason)].
  op = 'label-statement' ifTrue: [| found |
    found := (s statementsAbout: (aStep at: 'subject' ifAbsent: [nil]) kind: (aStep at: 'kind' ifAbsent: [nil])
      status: (aStep at: 'status' ifAbsent: [nil])) asArray.
    "with last: true the latest one (Task 15)"
    labels add: (aStep at: 'label') -> (((aStep at: 'last' ifAbsent: [false]) == true
      ifTrue: [found last] ifFalse: [found first]) at: 'id').
    ^ found size].
  op = 'statements' ifTrue: [
    ^ self deep: (s statementsAbout: (aStep at: 'subject' ifAbsent: [nil]) kind: (aStep at: 'kind' ifAbsent: [nil])
      status: (aStep at: 'status' ifAbsent: [nil]))].
  op = 'describe-type' ifTrue: [
    ^ self deep: ((s describe: (aStep at: 'type') qualifiers: qualifiers) at: (aStep at: 'key') ifAbsent: [nil])].
  op = 'attribute' ifTrue: [| found |
    found := ((s describe: (aStep at: 'type') qualifiers: qualifiers) at: 'attributes') asArray
      detect: [:a | (a at: 'name') = (aStep at: 'name')] ifNone: [nil].
    (aStep includesKey: 'key') ifFalse: [^ found notNil].
    ^ found isNil ifTrue: [nil] ifFalse: [self deep: (found at: (aStep at: 'key') ifAbsent: [nil])]].
  op = 'note' ifTrue: [
    "of an atom without identity by its 'version' label (Task 16)"
    s note: ((aStep includesKey: 'version') ifTrue: [versions at: (aStep at: 'version')] ifFalse: [self entity: (aStep at: 'target')])
      named: (aStep at: 'name') value: (self value: (aStep at: 'value')).
    ^ nil].
  op = 'notes' ifTrue: [| out |
    out := Dictionary new.
    ((PBEntityReader on: s) notes: (self entity: (aStep at: 'target'))) keysAndValuesDo: [:k :v |
      out at: k put: (self noteForm: v)].
    ^ out].
  "Fix round 1 (review, IMPORTANT 3): the record and catalog marks, a note through a snapshot, a version's note."
  op = 'mark-record' ifTrue: [
    marks at: (aStep at: 'label') put: (tr getMutable: (self entity: (aStep at: 'target')) name) pointer. ^ nil].
  op = 'same-record' ifTrue: [
    ^ (tr getMutable: (self entity: (aStep at: 'target')) name) pointer = (marks at: (aStep at: 'label'))].
  op = 'mark-catalog' ifTrue: [marks at: (aStep at: 'label') put: (self class canonical: (self deep: s catalog)). ^ nil].
  op = 'same-catalog' ifTrue: [| after |
    after := self class canonical: (self deep: s catalog).
    ^ { after = (marks at: (aStep at: 'label')). after includesSubstring: (aStep at: 'contains') }].
  op = 'snapshot-note' ifTrue: [
    (db snapshotAt: tr snapshotRef) semanticSession note: (self entity: (aStep at: 'target')) named: (aStep at: 'name')
      value: (self value: (aStep at: 'value')).
    ^ nil].
  op = 'version-note' ifTrue: [
    "A 'version' label: the version a step gave (Task 19)."
    ((aStep includesKey: 'version') ifTrue: [versions at: (aStep at: 'version')]
      ifFalse: [(PBEntityReader on: s) versionAt: (self entity: (aStep at: 'target')) name])
      note: (aStep at: 'name') value: (self value: (aStep at: 'value')).
    ^ nil].
  op = 'version-notes' ifTrue: [| out |
    out := Dictionary new.
    ((PBEntityReader on: s) versionAt: (self entity: (aStep at: 'target')) name) notes keysAndValuesDo: [:k :v |
      out at: k put: (self noteForm: v)].
    ^ out].
  op = 'policy-calls' ifTrue: [^ self deep: calls asArray].
  op = 'policy-under-root' ifTrue: [
    PBRootHeld during: [PBStatements runAcceptPolicy: PBStatements defaultAcceptPolicy statement: PBItemMap new
      attribution: (PBItemMap new at: 'agent' put: 'ann'; yourself)].
    ^ nil].
  op = 'bad-policy' ifTrue: [space acceptPolicy: (aStep at: 'value'). ^ nil].
  "PBMigrations declared:op:subject:to:conversion: over a copy of the session's model with 'patch' put over it
   (Task 19: what no fixture module declares; rc6 migrations.declared)."
  op = 'probe-migration' ifTrue: [| model to conversion item |
    "'before': declared over the model as it is, checked over the patched one (a migration accepted after the
     model changed under it)."
    model := self t19Copy: s _verified.
    to := self plain: (aStep at: 'to' ifAbsent: [nil]).
    conversion := self plain: (self tree: (aStep at: 'conversion' ifAbsent: [nil])).
    (aStep at: 'before' ifAbsent: [false]) == true ifTrue: [
      item := PBMigrations declared: (self t19Copy: model) op: (aStep at: 'migration') subject: (aStep at: 'subject')
        to: to conversion: conversion].
    (aStep at: 'patch' ifAbsent: [#()]) do: [:each | self t19Patch: model at: each first put: (self plain: each last)].
    item notNil ifTrue: [PBMigrations checkDeclarable: model subject: (aStep at: 'subject') item: item. ^ nil].
    PBMigrations declared: model op: (aStep at: 'migration') subject: (aStep at: 'subject') to: to conversion: conversion.
    ^ nil].
  "A PBValidationReport of the fields given (Task 19; rc6 ValidationReport(**fields))."
  op = 'validation-report' ifTrue: [
    PBValidationReport withFields: (self plain: (aStep at: 'fields')).
    ^ nil].
  "space openDatabase: name, a database of the space (Task 19)."
  op = 'open-database' ifTrue: [space openDatabase: (aStep at: 'name'). ^ nil].
  op = 'snapshot-propose' ifTrue: [
    ^ (db snapshotAt: tr snapshotRef) semanticSession propose: (aStep at: 'kind') about: (aStep at: 'subject')
      value: value].
  op = 'reserved-root' ifTrue: [| t answer |
    t := db newTransaction.
    [answer := (t _reservedRoot: (aStep at: 'name')) notNil] ensure: [t abort].
    ^ answer].
  ^ #none.

"aValue with each {name_of: label} (a PBItemMap of that one key, as plain: makes it) the name of that labelled cell."
EntityCases >> _named: aValue
  (aValue isKindOf: PBItemMap) ifTrue: [| out |
    ((PBItemMap keysOf: aValue) asArray = #('name_of')) ifTrue: [^ self cellOf: (aValue at: 'name_of')].
    out := PBItemMap new.
    (PBItemMap keysOf: aValue) do: [:k | out at: k put: (self _named: (aValue at: k))].
    ^ out].
  (aValue isKindOf: Array) ifTrue: [^ aValue collect: [:v | self _named: v]].
  ^ aValue.

"=== the rule, audit and report steps (phase 5, Task 12; tests/fixtures/rule_report_cases.json) ==="

"A report's form: its fields with the violators written '<label>' or '#<new>'; with 'ordered' whether the violators
 are in code-point order, with 'sort' their forms sorted."
EntityCases >> reportForm: aReport step: aStep
  | out |
  out := self deep: aReport.
  (aStep at: 'ordered' ifAbsent: [false]) == true ifTrue: [| names |
    names := (aReport at: 'violators') asArray.
    out at: 'ordered' put: names = (_PBNames sorted: names) asArray].
  (aStep at: 'sort' ifAbsent: [false]) == true ifTrue: [
    out at: 'violators' put: ((out at: 'violators') asArray asSortedCollection: [:x :y | x <= y]) asArray].
  ^ out.

"The snapshot of the database's history entry at the position aPosition (0 the latest)."
EntityCases >> historyAt: aPosition
  ^ db snapshotAt: (db history at: aPosition + 1).

"The rule, audit and report steps (Task 12), or #none for any other op."
EntityCases >> reportStep: op step: aStep tr: tr session: s
  op = 'audit' ifTrue: [^ self reportForm: (s audit: (aStep at: 'rule')) step: aStep].
  op = 'snapshot-audit' ifTrue: [
    ^ self reportForm: ((db snapshotAt: tr snapshotRef) semanticSession audit: (aStep at: 'rule')) step: aStep].
  op = 'audit-at' ifTrue: [
    ^ self reportForm: (PBRules auditAt: (self historyAt: (aStep at: 'at')) rule: (aStep at: 'rule')) step: aStep].
  (#('commit-report' 'reports' 'write-reports') includes: op) ifTrue: [| session found out |
    session := (aStep includesKey: 'at') ifTrue: [(self historyAt: (aStep at: 'at')) semanticSession] ifFalse: [s].
    op = 'commit-report' ifTrue: [^ session commitReport asArray collect: [:r | self reportForm: r step: aStep]].
    found := op = 'reports' ifTrue: [session reports] ifFalse: [session writeReports].
    out := Dictionary new.
    found keysAndValuesDo: [:rule :r | out at: (self text: rule) put: (self reportForm: r step: aStep)].
    ^ out].
  op = 'history-version' ifTrue: [^ (db history at: (aStep at: 'at') + 1) version].
  op = 'caveats' ifTrue: [| tree |
    tree := Dictionary new.
    tree at: 'from' put: ({ 'via'. { 'cell'. self cellOf: ((aStep at: 'from') at: 2) } } , ((aStep at: 'from') allButFirst: 2));
      at: 'aggregate' put: (aStep at: 'aggregate').
    ^ self deep: ((s query: tree) at: 'caveats' ifAbsent: [nil])].
  op = 'label-cell' ifTrue: [| found |
    "the one cell whose name starts with 'prefix', labelled"
    found := tr mutableNames asArray select: [:name | name beginsWith: (aStep at: 'prefix')].
    labels add: (aStep at: 'label') -> found first.
    ^ found size].
  op = 'stored-version' ifTrue: [
    "the format version of the cell's stored record, from its features (PBFormat; rc6 reads it from the bytes)"
    ^ PBFormat versionOfFeatures: (PBFormat featuresOf: (tr getMutable: (self cellOf: (aStep at: 'target'))))].
  ^ #none.

EntityCases >> tx: aName
  | tr |
  tr := txs at: aName ifAbsent: [nil].
  (tr isNil or: [tr isActive not]) ifTrue: [tr := db newTransaction. txs at: aName put: tr].
  ^ tr.

"The value a label names: its latest binding (a later step that reuses a label rebinds it, as the rc6 runner's
 dictionary does)."
EntityCases >> cellOf: aLabel
  ^ (labels reverse detect: [:a | a key = aLabel]) value.

EntityCases >> labelOf: aCellName
  ^ (labels detect: [:a | a value = aCellName] ifNone: [nil]) ifNil: [self class unlabelled: aCellName] ifNotNil: [:a | a key].

"aText with every labelled cell name replaced by '<label>', the longest first."
EntityCases >> text: aText
  | out |
  out := aText.
  ((labels asArray asSortedCollection: [:x :y | x value size >= y value size]) asArray) do: [:a |
    out := out copyReplaceAll: a value with: '<' , a key , '>'].
  ^ self class unlabelled: out.

"aText with the uuid of every cell name no step labelled ('<type>#<32 hex digits>', a refused write's new cell or an
 unlabelled one) written '#<new>': a new cell's name is random on each side. Two different uuids in one text are told
 apart (ledger line 137): the first written '#<new>', the next '#<new2>', '#<new3>', ..., in order of first appearance,
 so a text naming two unlabelled cells never reads as one naming a single cell twice."
EntityCases class >> unlabelled: aText
  | out i seen |
  out := WriteStream on: String new.
  seen := OrderedCollection new.
  i := 1.
  [i <= aText size] whileTrue: [
    ((aText at: i) = $# and: [i + 32 <= aText size and: [
        (aText copyFrom: i + 1 to: i + 32) allSatisfy: [:ch | '0123456789abcdef' includes: ch]]])
      ifTrue: [| uuid number |
        uuid := aText copyFrom: i + 1 to: i + 32.
        (seen includes: uuid) ifFalse: [seen addLast: uuid].
        number := seen indexOf: uuid.
        out nextPutAll: (number = 1 ifTrue: ['#<new>'] ifFalse: ['#<new' , number printString , '>']).
        i := i + 33]
      ifFalse: [out nextPut: (aText at: i). i := i + 1]].
  ^ out contents.

EntityCases >> value: aSpec
  (aSpec isKindOf: Dictionary) ifFalse: [^ aSpec].
  (aSpec includesKey: 'ref') ifTrue: [^ PBMutableObject name: (self cellOf: (aSpec at: 'ref'))].
  (aSpec includesKey: 'cell') ifTrue: [^ PBMutableObject name: (aSpec at: 'cell')].
  (aSpec includesKey: 'raw') ifTrue: [^ aSpec at: 'raw'].
  "{name_of: label}: that labelled cell's name, a text (Task 15)."
  (aSpec includesKey: 'name_of') ifTrue: [^ self cellOf: (aSpec at: 'name_of')].
  (aSpec includesKey: 'float') ifTrue: [^ (aSpec at: 'float') asNumber asFloat].
  "{tuple: [values]}: an Array of those values (Task 16)."
  (aSpec includesKey: 'tuple') ifTrue: [^ ((aSpec at: 'tuple') collect: [:each | self value: each]) asArray].
  ^ PBSemanticJson fromJson: aSpec kind: 'record'.

EntityCases >> entity: aSpec
  aSpec isString ifTrue: [^ PBMutableObject name: (self cellOf: aSpec)].
  ^ self value: aSpec.

"aRecord with each of aPairs put over its state, in place when it holds the name, else after (rc6 record.with_)."
EntityCases >> raw: aRecord with: aPairs
  | out |
  out := OrderedCollection new.
  aRecord state keysAndValuesDo: [:name :value | out add: name -> value].
  aPairs do: [:pair | | at |
    at := 0.
    1 to: out size do: [:i | (at = 0 and: [(out at: i) key = pair key]) ifTrue: [at := i]].
    at = 0 ifTrue: [out add: pair] ifFalse: [out at: at put: pair]].
  ^ aRecord _pbMigratedWithState: (PBFrozenDict withAssociations: out asArray).

EntityCases >> pairs: anArray
  ^ (anArray collect: [:pair | pair first -> (self value: pair last)]) asArray.

EntityCases >> form: aValue
  aValue isNil ifTrue: [^ nil].
  (aValue == true or: [aValue == false]) ifTrue: [^ aValue].
  (aValue isClassObject not and: [aValue isKindOf: PBEntityVersion]) ifTrue: [
    aValue entity isNil ifTrue: [^ Dictionary new at: 'atom' put: true; yourself].
    ^ Dictionary new at: 'cell' put: (self labelOf: aValue entity name); yourself].
  (aValue isClassObject not and: [aValue isKindOf: PBMutableObject]) ifTrue: [
    ^ Dictionary new at: 'cell' put: (self labelOf: aValue name); yourself].
  ((aValue respondsTo: #isPBMembers) and: [aValue isPBMembers == true]) ifTrue: [
    ^ Dictionary new at: 'members' put: (aValue asArray collect: [:m | self form: m]); yourself].
  aValue == PBUnknown default ifTrue: [^ Dictionary new at: 'unknown' put: true; yourself].
  aValue == PBNoValue default ifTrue: [^ Dictionary new at: 'no_value' put: true; yourself].
  aValue == PBMissing default ifTrue: [^ Dictionary new at: 'missing' put: true; yourself].
  aValue isInteger ifTrue: [^ aValue].
  (aValue isString and: [aValue isSymbol not]) ifTrue: [^ aValue].
  (aValue isKindOf: Decimal) ifTrue: [^ Dictionary new at: 'decimal' put: (PBSemanticJson toJson: aValue); yourself].
  (aValue isKindOf: Float) ifTrue: [^ Dictionary new at: 'float' put: (PBCodec _pyRepr: aValue); yourself].
  (aValue isKindOf: CalendarDate) ifTrue: [^ Dictionary new at: 'date' put: (PBSemanticJson toJson: aValue); yourself].
  (aValue isKindOf: PBItemMap) ifTrue: [| row |
    "a query row that selects: {row: its paths' forms}"
    row := Dictionary new.
    aValue keysAndValuesDo: [:k :v | row at: k put: (self form: v)].
    ^ Dictionary new at: 'row' put: row; yourself].
  ^ Dictionary new at: 'no form' put: aValue printString; yourself.

EntityCases >> unitForm: aUnit
  | key |
  key := aUnit key.
  key isString ifTrue: [key := self text: key].
  ^ Dictionary new
    at: 'kind' put: (self class snake: aUnit kind);
    at: 'root' put: aUnit root;
    at: 'key' put: key;
    at: 'index' put: aUnit index;
    yourself.

"The names of the indexes a query plan reads (rc6 test_semantic_relations.py _indexes_used): every 'index' map's
 'index' in the tree."
EntityCases class >> indexesUsed: aTree
  | found stack |
  found := Set new.
  stack := OrderedCollection with: aTree.
  [stack isEmpty] whileFalse: [| node |
    node := stack removeLast.
    ((node isKindOf: Dictionary) or: [(node isKindOf: PBFrozenDict) or: [node isKindOf: PBItemMap]])
      ifTrue: [| index |
        index := node at: 'index' ifAbsent: [nil].
        ((index isKindOf: Dictionary) or: [(index isKindOf: PBFrozenDict) or: [index isKindOf: PBItemMap]])
          ifTrue: [found add: (index at: 'index')].
        node keysAndValuesDo: [:k :v | stack add: v]]
      ifFalse: [((node isKindOf: Array) or: [(node isKindOf: OrderedCollection) or: [node isKindOf: PBFrozenList]])
        ifTrue: [node do: [:v | stack add: v]]]].
  ^ found asArray.

"rc6's UnitKind value of a protoBaseST unit kind: #rootPresence is 'root_presence'."
EntityCases class >> snake: aSymbol
  | out |
  out := WriteStream on: String new.
  aSymbol asString do: [:ch |
    ch isUppercase ifTrue: [out nextPut: $_; nextPut: ch asLowercase] ifFalse: [out nextPut: ch]].
  ^ out contents.

EntityCases >> query: aStep
  | tree from |
  tree := Dictionary new.
  aStep keysAndValuesDo: [:k :v | (#('op' 'tx' 'count' 'explain') includes: k) ifFalse: [tree at: k put: v]].
  from := tree at: 'from'.
  "a via path keeps every step after its start (Task 11: a path of more than one step)"
  from first = 'via' ifTrue: [tree at: 'from' put: ({ 'via'. { 'cell'. self cellOf: (from at: 2) } } , (from allButFirst: 2))].
  "a const's {'date'|'decimal': text} is that value (Task 11)"
  (tree includesKey: 'where') ifTrue: [tree at: 'where' put: (self _consts: (tree at: 'where'))].
  ^ tree.

EntityCases >> _consts: aTree
  (aTree isString or: [aTree isKindOf: Dictionary]) ifTrue: [^ aTree].
  (aTree isKindOf: SequenceableCollection) ifFalse: [^ aTree].
  (aTree size = 2 and: [aTree first = 'const' and: [aTree last isKindOf: Dictionary]])
    ifTrue: [^ { 'const'. self value: aTree last }].
  ^ (aTree collect: [:each | self _consts: each]) asArray.

"The text with each label of aLabels written '<a|b>': labels the text may name either of (which one a refusal
 names first is the order of uuids, Task 11)."
EntityCases >> text: aText alike: aLabels
  | out |
  out := self text: aText.
  aLabels do: [:label | out := out copyReplaceAll: '<' , label , '>' with: '<' , ('|' join: aLabels) , '>'].
  ^ out.

EntityCases >> step: aStep
  | op tr s |
  op := aStep at: 'op'.
  tr := self tx: (aStep at: 'tx' ifAbsent: ['main']).
  s := tr semanticSession.
  op = 'probe' ifTrue: [^ self probe: aStep session: s].
  op = 'create' ifTrue: [| version |
    version := s create: (aStep at: 'type') with: (self pairs: (aStep at: 'with')).
    (aStep includesKey: 'label') ifTrue: [labels add: (aStep at: 'label') -> version entity name].
    ^ self form: version].
  op = 'update' ifTrue: [
    s update: ((aStep includesKey: 'version') ifTrue: [versions at: (aStep at: 'version')] ifFalse: [self entity: (aStep at: 'target')])
      with: (self pairs: (aStep at: 'with')).
    ^ nil].
  op = 'link' ifTrue: [
    s link: (self entity: (aStep at: 'source')) role: (aStep at: 'role') to: (self entity: (aStep at: 'target')).
    ^ nil].
  op = 'unlink' ifTrue: [
    s unlink: (self entity: (aStep at: 'source')) role: (aStep at: 'role') from: (self entity: (aStep at: 'target')).
    ^ nil].
  op = 'relate' ifTrue: [| version |
    version := s relate: (aStep at: 'type') with: (self pairs: (aStep at: 'with')).
    (aStep includesKey: 'label') ifTrue: [labels add: (aStep at: 'label') -> version entity name].
    (aStep includesKey: 'version') ifTrue: [versions at: (aStep at: 'version') put: version].
    ^ self form: version].
  op = 'unrelate' ifTrue: [
    "With 'with' too, which rc6 refuses for a version (Task 19)."
    (aStep includesKey: 'version') ifTrue: [
      s unrelate: (versions at: (aStep at: 'version')) with: (self pairs: (aStep at: 'with' ifAbsent: [#()])). ^ nil].
    "'stored': the stored record of a labelled cell itself (Task 19 fix round 1)."
    (aStep includesKey: 'stored') ifTrue: [
      s unrelate: (tr getMutable: (self cellOf: (aStep at: 'stored'))) with: #(). ^ nil].
    (aStep includesKey: 'target') ifTrue: [s unrelate: (self entity: (aStep at: 'target')) with: #(). ^ nil].
    s unrelate: (aStep at: 'type') with: (self pairs: (aStep at: 'with')).
    ^ nil].
  op = 'supersede' ifTrue: [| atom version |
    atom := (aStep includesKey: 'version')
      ifTrue: [versions at: (aStep at: 'version')] ifFalse: [self entity: (aStep at: 'target')].
    version := s supersede: atom at: (self value: (aStep at: 'at')) with: (self pairs: (aStep at: 'with')).
    (aStep includesKey: 'label') ifTrue: [labels add: (aStep at: 'label') -> version entity name].
    ^ self form: version].
  op = 'lineage' ifTrue: [
    ^ ((s lineageOf: (self entity: (aStep at: 'target'))) collect: [:m |
      Dictionary new
        at: 'entity' put: (self form: (m at: 'entity'));
        at: 'start' put: (self form: (m at: 'start'));
        at: 'end' put: (self form: (m at: 'end'));
        at: 'predecessors' put: ((m at: 'predecessors') asArray collect: [:h | self form: h]);
        at: 'successors' put: ((m at: 'successors') asArray collect: [:h | self form: h]);
        yourself]) asArray].
  op = 'entries' ifTrue: [| collection out |
    "The end's stored elements: { key or '<none>'. member } of each entry, sorted."
    collection := ((PBEntityReader on: s) navigate: (aStep at: 'end') from: (self entity: (aStep at: 'target'))) collection.
    out := OrderedCollection new.
    collection isNil ifFalse: [collection do: [:e | | key |
      key := e _stateAt: 'key' ifAbsent: [PBMissing default].
      out add: { key == PBMissing default ifTrue: ['<none>'] ifFalse: [self form: key]. self form: (e _stateAt: 'member' ifAbsent: [nil]) }]].
    ^ (out asArray asSortedCollection: [:x :y | (self class canonical: x) <= (self class canonical: y)]) asArray].
  op = 'index-names' ifTrue: [| collection |
    collection := ((PBEntityReader on: s) navigate: (aStep at: 'end') from: (self entity: (aStep at: 'target'))) collection.
    ^ collection isNil ifTrue: [nil] ifFalse: [collection indexNames asArray]].
  op = 'stored' ifTrue: [| stored |
    "The value the cell's record stores for the attribute, or {absent: true} (rc6 _own)."
    stored := (tr getMutable: (self cellOf: (aStep at: 'target'))) _stateAt: (aStep at: 'attr') ifAbsent: [PBMissing default].
    stored == PBMissing default ifTrue: [^ Dictionary new at: 'absent' put: true; yourself].
    "A stored end's collection: its size (Task 11)."
    (stored isClassObject not and: [stored isKindOf: PBIndexedCollection])
      ifTrue: [^ Dictionary new at: 'collection' put: stored size; yourself].
    "A stored cell name, written '<label>' (Task 15)."
    ((aStep at: 'named' ifAbsent: [false]) == true and: [stored isString and: [stored isSymbol not]])
      ifTrue: [^ self text: stored].
    ^ self form: stored].
  op = 'read' ifTrue: [| reader answer |
    reader := PBEntityReader on: s.
    (aStep includesKey: 'each') ifTrue: [| members |
      "the forms of the attribute 'each' of every member of the end, sorted (Task 11)"
      members := reader attribute: (aStep at: 'attr') of: (reader versionAt: (self cellOf: (aStep at: 'target'))).
      ^ (((members isNil ifTrue: [#()] ifFalse: [members asArray]) collect: [:m |
          self form: (reader attribute: (aStep at: 'each') of: m)])
        asSortedCollection: [:x :y | (self class canonical: x) <= (self class canonical: y)]) asArray].
    answer := self form: (reader attribute: (aStep at: 'attr') of: (reader versionAt: (self cellOf: (aStep at: 'target')))).
    "The members of an unordered end, in label order (a set's order is its hash order: never compared)."
    ((aStep at: 'sorted' ifAbsent: [false]) == true and: [(answer isKindOf: Dictionary) and: [answer includesKey: 'members']])
      ifTrue: [answer at: 'members' put: ((answer at: 'members') asArray
        asSortedCollection: [:x :y | (self class canonical: x) <= (self class canonical: y)]) asArray].
    ^ answer].
  op = 'oid' ifTrue: [
    "the oid of the target's current version, kept under the step's label (Task 11)"
    oids add: (aStep at: 'label') -> ((PBEntityReader on: s) versionAt: (self cellOf: (aStep at: 'target'))) record _oid.
    ^ nil].
  op = 'bindings' ifTrue: [| reader seen out |
    "each member of the target's end, in its order: the version its role binds, as { its attr's form. '<label>' when
     its oid is one an oid step kept, else '#<n>' (the order of first appearance). with 'count' the number of members
     of that end of the bound version } (Task 11, version binding)"
    reader := PBEntityReader on: s.
    seen := OrderedCollection new.
    out := OrderedCollection new.
    (reader attribute: (aStep at: 'end') of: (reader versionAt: (self cellOf: (aStep at: 'target')))) asArray do: [:member |
      | bound oid named row |
      bound := reader attribute: (aStep at: 'role') of: member.
      oid := bound record _oid.
      named := (oids detect: [:a | a value = oid] ifNone: [nil]) ifNotNil: [:a | '<' , a key , '>'].
      named isNil ifTrue: [
        (seen includes: oid) ifFalse: [seen add: oid].
        named := '#' , ((seen indexOf: oid) - 1) printString].
      row := OrderedCollection new.
      row add: (self form: (reader attribute: (aStep at: 'attr') of: bound)); add: named.
      (aStep includesKey: 'count') ifTrue: [row add: (reader attribute: (aStep at: 'count') of: bound) asArray size].
      out add: row asArray].
    ^ out asArray].
  op = 'invoke' ifTrue: [| given selector call answer |
    "an intent invoked through the session (invoke:on:with:) or through a version (a keyword message to it): the
     first argument positional, the others by their keywords (S1's argument rule)"
    given := self pairs: (aStep at: 'with' ifAbsent: [#()]).
    selector := given isEmpty
      ifTrue: [#value]
      ifFalse: [('value:' , ('' join: (given allButFirst collect: [:a | a key , ':']))) asSymbol].
    call := PBCall selector: selector arguments: (given collect: [:a | a value]) asArray.
    answer := (aStep at: 'via' ifAbsent: [nil]) = 'version'
      ifTrue: [| version |
        version := (PBEntityReader on: s) versionAt: (self cellOf: (aStep at: 'target')).
        given isEmpty
          ifTrue: [(version perform: (aStep at: 'intent') asSymbol) value]
          ifFalse: [version perform: ((aStep at: 'intent') , ':' , ('' join: (given allButFirst collect: [:a | a key , ':']))) asSymbol
            withArguments: (given collect: [:a | a value]) asArray]]
      ifFalse: [s invoke: (aStep at: 'intent') on: (self entity: (aStep at: 'target')) with: call].
    (aStep includesKey: 'label') ifTrue: [
      labels add: (aStep at: 'label') -> ((answer isKindOf: PBEntityVersion) ifTrue: [answer entity name] ifFalse: [answer name])].
    ^ self form: answer].
  op = 'describe' ifTrue: [| rule |
    "the value of 'key' of the constraint named 'constraint' of the type's describe (Task 11)"
    rule := ((s describe: (aStep at: 'type')) at: 'constraints') detect: [:c | (c at: 'name') = (aStep at: 'constraint')].
    ^ rule at: (aStep at: 'key') ifAbsent: [nil]].
  op = 'verbalization' ifTrue: [
    "the number of the type's verbalization lines that contain 'contains' (Task 11)"
    ^ ((s verbalization: (aStep at: 'type')) select: [:line | line includesSubstring: (aStep at: 'contains')]) size].
  op = 'cells' ifTrue: [^ tr mutableNames size].
  op = 'commit' ifTrue: [tr commit. ^ 'committed'].
  op = 'report' ifTrue: [tr setRootObject: 'report' value: (tr newObject: { 'done' -> true }). ^ nil].
  op = 'root' ifTrue: [| list |
    list := tr newList.
    (aStep at: 'refs') do: [:label | list := list appendLast: (PBMutableObject name: (self cellOf: label))].
    tr setRootObject: (aStep at: 'name') value: list.
    ^ nil].
  op = 'query' ifTrue: [| answer rows |
    answer := s query: (self query: aStep).
    rows := answer at: 'rows'.
    "The number of rows only: which rows a limit without an order keeps is not defined."
    (aStep at: 'count' ifAbsent: [false]) == true ifTrue: [^ Dictionary new at: 'count' put: rows size; yourself].
    "With the number of terms the plan answers through an index, and the indexes it reads."
    (aStep at: 'explain' ifAbsent: [false]) == true ifTrue: [
      ^ Dictionary new
        at: 'rows' put: (rows collect: [:row | self form: row]) asArray;
        at: 'indexed' put: ((answer at: 'explain') at: 'indexed') size;
        at: 'indexes' put: ((self class indexesUsed: (answer at: 'explain')) asSortedCollection: [:x :y | x <= y]) asArray;
        yourself].
    ^ Dictionary new at: 'rows' put: (rows collect: [:row | self form: row]) asArray; yourself].
  op = 'snapshot-query' ifTrue: [| sn rows |
    sn := (db snapshotAt: tr snapshotRef) semanticSession.
    sn describe: 'ew.Shop'.
    rows := (sn query: (self query: aStep)) at: 'rows'.
    s describe: 'ew.Shop'.
    ^ Dictionary new at: 'rows' put: (rows collect: [:row | self form: row]) asArray; yourself].
  op = 'install' ifTrue: [tr installModule: (aStep at: 'module'). ^ nil].
  "another writer of the case's file space installs the module and commits: a space of its own over the path, on
   the module directory of the case's space (rc6: a process of its own, Task 19 fix round 1)"
  op = 'other-writer-install' ifTrue: [self _otherWriterInstall: (aStep at: 'module'). ^ nil].
  "each lookup of an ew_chain_<k> module in the case's EwChainDirectory has another writer install ew_chain_<k+1>
   (rc6: each import of its Python module)"
  op = 'arm-chain' ifTrue: [
    space moduleDirectory hook: ((aStep at: 'off' ifAbsent: [false])
      ifTrue: [nil]
      ifFalse: [[:k | self _otherWriterInstall: 'ew_chain_' , (k + 1) printString]]).
    ^ nil].
  op = 'installed' ifTrue: [
    ^ ((tr installedModules collect: [:m | m asString]) asArray asSortedCollection: [:x :y | x <= y]) asArray].
  op = 'element' ifTrue: [| entity element |
    entity := ((s catalog at: 'entities') at: (aStep at: 'type')).
    element := ((entity at: 'attributes' ifAbsent: [#()]) asArray , (entity at: 'roles' ifAbsent: [#()]) asArray)
      detect: [:e | (e at: 'name') = (aStep at: 'name')].
    ^ element at: (aStep at: 'key') ifAbsent: [nil]].
  op = 'pick-atom' ifTrue: [| reader members found |
    "the atom of the end whose attribute equals the value, kept as 'version' (Task 15)"
    reader := PBEntityReader on: s.
    members := reader attribute: (aStep at: 'end') of: (reader versionAt: (self cellOf: (aStep at: 'target'))).
    found := (members isNil ifTrue: [#()] ifFalse: [members asArray]) select: [:atom |
      (aStep includesKey: 'attr') not or: [(reader attribute: (aStep at: 'attr') of: atom) = (self value: (aStep at: 'equals'))]].
    "without 'attr': the first atom the end yields (Task 16)"
    ((aStep includesKey: 'attr') not and: [found notEmpty]) ifTrue: [found := { found first }].
    versions at: (aStep at: 'version') put: found first.
    ^ found size].
  (op = 'module-record' or: [op = 'field-record']) ifTrue: [| stored record marker get |
    "[the marker the stored catalog record holds (nil: none), its features] (Task 15); the catalog root and its
     tables are PBDictionary objects (getAt:) or records (at:)"
    get := [:d :k | (d isKindOf: PBDictionary) ifTrue: [d getAt: k] ifFalse: [d at: k]].
    stored := tr getRootObject: PBCatalogItems catalogRoot.
    op = 'module-record'
      ifTrue: [record := get value: (get value: stored value: 'modules') value: (aStep at: 'module').
        marker := 'value_types_enforced']
      ifFalse: [
        record := ((get value: (get value: stored value: 'entities') value: (aStep at: 'type')) at: 'attributes') asArray detect: [:a |
          (a isKindOf: PBCatalogAttribute) and: [(a at: 'name') = (aStep at: 'name')]].
        marker := 'value_type_enforced'].
    ^ { (record hasField: marker) ifTrue: [record at: marker] ifFalse: [nil]. PBFormat featuresOf: record }].
  op = 'entity-retired' ifTrue: [
    "[the catalog's retired flag of the type, whether listEntities lists it] (Task 15)"
    ^ { ((s catalog at: 'entities') at: (aStep at: 'type')) at: 'retired' ifAbsent: [false].
        (s listEntities asArray collect: [:e | e at: 'type_name']) includes: (aStep at: 'type') }].
  op = 'constraint' ifTrue: [| found |
    "[its effective level, whether it states a level] (Task 15)"
    found := ((((s catalog at: 'entities') at: (aStep at: 'type')) at: 'constraints') asArray)
      detect: [:c | (c at: 'name') = (aStep at: 'name')].
    ^ { PBComposition effectiveLevel: found. found includesKey: 'level' }].
  op = 'engine-with' ifTrue: [| cell record changes state |
    "An engine write (rc6's tests write a record's undeclared state so): the record in the cell with the changes, its
     fields in their order and the new ones after them (rc6 with_); a {list: labels} value a new list of handles."
    cell := self cellOf: (aStep at: 'target').
    record := tr getMutable: cell.
    changes := (aStep at: 'with') collect: [:pair | | v |
      v := pair last.
      ((v isKindOf: Dictionary) and: [v includesKey: 'list'])
        ifTrue: [| list |
          list := tr newList.
          (v at: 'list') do: [:label | list := list appendLast: (PBMutableObject name: (self cellOf: label))].
          pair first -> list]
        ifFalse: [pair first -> (self value: v)]].
    state := OrderedCollection new.
    record state keysAndValuesDo: [:k :v | state add: k -> v].
    changes do: [:change | | at |
      at := 0.
      1 to: state size do: [:i | (at = 0 and: [(state at: i) key = change key]) ifTrue: [at := i]].
      at = 0 ifTrue: [state add: change] ifFalse: [state at: at put: change]].
    tr setMutable: cell value: (PBEntityRecord typeName: (PBMigrations typeNameOf: record)
      state: (PBFrozenDict withAssociations: state asArray) parents: nil).
    ^ nil].
  (self reportStep: op step: aStep tr: tr session: s) ifNotNil: [:answer | answer == #none ifFalse: [^ answer]]
    ifNil: [^ nil].
  (self statementStep: op step: aStep tr: tr session: s) ifNotNil: [:answer | answer == #none ifFalse: [^ answer]]
    ifNil: [^ nil].
  (self typeStep: op step: aStep tr: tr session: s) ifNotNil: [:answer | answer == #none ifFalse: [^ answer]]
    ifNil: [^ nil].
  (self migrationStep: op step: aStep tr: tr session: s) ifNotNil: [:answer | answer == #none ifFalse: [^ answer]]
    ifNil: [^ nil].
  (self umlStep: op step: aStep tr: tr session: s) ifNotNil: [:answer | answer == #none ifFalse: [^ answer]]
    ifNil: [^ nil].
  op = 'units' ifTrue: [
    ^ ((tr _readLog preconditions collect: [:p | self unitForm: p key]) asArray
      asSortedCollection: [:x :y | (self class canonical: x) <= (self class canonical: y)]) asArray].
  ^ Error signal: 'unknown step ' , op.

"aStep's answer, under the rc6 patch its 'patched' names (Task 16): Patched holds the name while it runs."
EntityCases >> _patchedStep: aStep
  | answer |
  (aStep includesKey: 'patched') ifFalse: [^ self step: aStep].
  Patched := aStep at: 'patched'.
  [answer := self step: aStep] ensure: [Patched := nil].
  ^ answer.

EntityCases >> run: aSteps
  ^ (aSteps collect: [:aStep |
    [self _outcomeOf: aStep] on: Error do: [:e |
      (e isKindOf: PBDBError) ifTrue: [e pass].
      e return: (Dictionary new at: 'error' put: e class name , ': ' , e messageText printString; yourself)]]) asArray.

"The outcome of aStep: its answer, or the refusal a PBDBError gives (anything else is not an outcome rc6 can give, and
 run: answers it as an error that no rc6 outcome equals)."
EntityCases >> _outcomeOf: aStep
  ^ [Dictionary new at: 'answer' put: (self _patchedStep: aStep); yourself]
      on: PBDBError do: [:e | | out refusal |
        refusal := Dictionary new
          at: 'class' put: (Rc6Refusal counterpartOf: e class);
          at: 'text' put: (self text: e messageText alike: (aStep at: 'alike' ifAbsent: [#()]));
          yourself.
        out := Dictionary new at: 'refusal' put: refusal; yourself.
        (e isKindOf: PBConflictError) ifTrue: [
          out at: 'unit' put: (e unit isNil ifTrue: [nil] ifFalse: [self unitForm: e unit])].
        ((Smalltalk at: #PBConstraintError ifAbsent: [nil]) notNil and: [e isKindOf: (Smalltalk at: #PBConstraintError)])
          ifTrue: [
            out at: 'constraint' put: (Dictionary new
              at: 'constraint' put: e constraint;
              at: 'meaning' put: e meaning;
              at: 'entity' put: (e entity isNil ifTrue: [nil] ifFalse: [self text: e entity]);
              at: 'values' put: ((e values keys asArray collect: [:k | k asString]) asSortedCollection: [:x :y | x <= y]) asArray;
              yourself).
            (aStep at: 'forms' ifAbsent: [false]) == true ifTrue: [| forms |
              "the values the error carries, by their forms (a step that asks for them)"
              forms := Dictionary new.
              "(a cell name a value holds written '<label>', Task 16)"
              e values keysAndValuesDo: [:k :v | forms at: k asString
                put: ((v isString and: [v isSymbol not]) ifTrue: [self text: v] ifFalse: [self form: v])].
              (out at: 'constraint') at: 'forms' put: forms]].
        e return: out].

"=== the calls over uncommitted writes (phase 5, Task 17; tests/fixtures/pending_cases.json) ==="

"The raw outcome of every probe step run so far, in step order: {answer, members} or {refusal: {class, text}}, as
 PBSemanticJson writes them, nothing labelled (the corpus replay compares them with rc6's records, ids mapped:
 _pendingreplay.st)."
EntityCases >> probes
  ^ probes asArray.

"The answer of a probe step (Task 17): the call it names asked of aSession (_probeCall:session:), its whole answer in
 the semantic recorder's JSON form (PBSemanticJson toJson:), every labelled cell name and statement id written
 '<label>' and every other one '#<new>' (deep:), a query's 'explain' and 'terms' written '<present>' (Python's
 planner output, compared by presence only as compare_semantic.py compares it) and the ref of its version '<ref>'
 (it names the database's random origin). The raw outcome is kept (probes)."
EntityCases >> probe: aStep session: aSession
  | answer members json full |
  answer := [self _probeCall: aStep session: aSession] on: PBDBError do: [:e |
    probes add: (Dictionary new
      at: 'refusal' put: (Dictionary new at: 'class' put: e class name asString; at: 'text' put: e messageText; yourself);
      at: 'members' put: nil;
      yourself).
    e pass].
  "The answer is made JSON once (ledger line 273); a query's members are kept apart from the rest of its answer."
  full := PBSemanticJson toJson: answer.
  json := self _present: full call: (aStep at: 'call').
  members := nil.
  ((aStep at: 'call') = 'query' and: [(full isKindOf: Dictionary) and: [full includesKey: 'members']]) ifTrue: [| rest |
    members := full at: 'members'.
    rest := full copy.
    rest removeKey: 'members'.
    full := rest].
  probes add: (Dictionary new at: 'answer' put: full; at: 'members' put: members; yourself).
  ^ self deep: json.

"aJson with a query answer's 'explain' and 'terms' written '<present>' and its version's ref '<ref>' (when aCall is
 'query')."
EntityCases >> _present: aJson call: aCall
  | out |
  (aCall = 'query' and: [aJson isKindOf: Dictionary]) ifFalse: [^ aJson].
  out := Dictionary new.
  aJson keysAndValuesDo: [:k :v | out at: k put: ((#('explain' 'terms') includes: k) ifTrue: ['<present>'] ifFalse: [v])].
  ((out at: 'version' ifAbsent: [nil]) isKindOf: Dictionary) ifTrue: [| version |
    version := Dictionary new.
    (out at: 'version') keysAndValuesDo: [:k :v | version at: k put: (k = 'ref' ifTrue: ['<ref>'] ifFalse: [v])].
    out at: 'version' put: version].
  ^ out.

"The call a probe step names, asked of the session s: describe {type}, list_entities {filter?}, catalog, notes
 {target} or query {query: a tree as a query step gives it, members?}."
EntityCases >> _probeCall: aStep session: s
  | call |
  call := aStep at: 'call'.
  call = 'describe' ifTrue: [^ s describe: (aStep at: 'type')].
  call = 'list_entities' ifTrue: [^ s listEntities: (aStep at: 'filter' ifAbsent: [nil])].
  call = 'catalog' ifTrue: [^ s catalog].
  call = 'notes' ifTrue: [^ (PBEntityReader on: s) notes: (self entity: (aStep at: 'target'))].
  call = 'query' ifTrue: [
    ^ s query: (self query: (aStep at: 'query')) members: (aStep at: 'members' ifAbsent: [false]) == true].
  ^ Error signal: 'unknown probe call ' , call printString.

"=== the ER/UML steps (phase 5, Task 16; tests/fixtures/uml_cases.json) ==="

"The ER/UML steps (Task 16; the case file's 'about' says what each answers), or #none for any other op."
EntityCases >> umlStep: op step: aStep tr: tr session: s
  op = 'label-where' ifTrue: [| reader found prefix |
    reader := PBEntityReader on: s.
    prefix := (aStep at: 'type') , '#'.
    found := ((tr mutableNames asArray select: [:name | name beginsWith: prefix])
      asSortedCollection: [:x :y | x <= y]) asArray select: [:name |
        (reader attribute: (aStep at: 'attr') of: (reader versionAt: name)) = (self value: (aStep at: 'equals'))].
    found size = 1 ifTrue: [labels add: (aStep at: 'label') -> found first].
    ^ found size].
  op = 'linked' ifTrue: [| out |
    "the cells linked through each stored end of the record, by end, sorted (rc6 linked_cells)"
    out := Dictionary new.
    (tr getMutable: (self cellOf: (aStep at: 'target'))) state keysAndValuesDo: [:name :value |
      (value isClassObject not and: [value isKindOf: PBMutableObject])
        ifTrue: [out at: name put: { self labelOf: value name }]
        ifFalse: [(value isClassObject not and: [value isKindOf: PBIndexedCollection]) ifTrue: [| cells |
          cells := OrderedCollection new.
          value do: [:e | (e isClassObject not and: [e isKindOf: PBMutableObject]) ifTrue: [cells add: (self labelOf: e name)]].
          out at: name put: (cells asArray asSortedCollection: [:x :y | x <= y]) asArray]]].
    ^ out].
  op = 'update-members' ifTrue: [| tree listed count |
    "each member of the end whose attr is not 'unless' updated to 'set'"
    tree := Dictionary new.
    tree at: 'from' put: { 'via'. { 'cell'. self cellOf: (aStep at: 'target') }. aStep at: 'end' };
      at: 'select' put: { aStep at: 'attr' }.
    listed := s query: tree members: true.
    count := 0.
    (listed at: 'rows') with: (listed at: 'members') do: [:row :member |
      (row at: (aStep at: 'attr')) = (aStep at: 'unless') ifFalse: [
        s update: member with: { (aStep at: 'attr') -> (self value: (aStep at: 'set')) }.
        count := count + 1]].
    ^ count].
  op = 'diagnosed-query' ifTrue: [| answer found |
    "a query's rows and the { code. severity } of its diagnostics (nil: none)"
    answer := s query: (self query: aStep).
    found := answer at: 'diagnostics' ifAbsent: [nil].
    ^ Dictionary new
      at: 'rows' put: ((answer at: 'rows') collect: [:row | self form: row]) asArray;
      at: 'diagnostics' put: (found isNil ifTrue: [nil] ifFalse: [(found collect: [:d | { d at: 'code'. d at: 'severity' }]) asArray]);
      yourself].
  op = 'entity-key' ifTrue: [
    ^ self deep: (((s catalog at: 'entities') at: (aStep at: 'type')) at: (aStep at: 'key') ifAbsent: [nil])].
  op = 'enumeration' ifTrue: [| table |
    table := (aStep at: 'code' ifAbsent: [false]) == true ifTrue: ['code_enumerations'] ifFalse: ['enumerations'].
    ^ self deep: (((s catalog at: table) at: (aStep at: 'name')) at: (aStep at: 'key') ifAbsent: [nil])].
  op = 'describe-enumeration' ifTrue: [
    ^ self deep: ((s describeEnumeration: (aStep at: 'name')) at: (aStep at: 'key') ifAbsent: [nil])].
  op = 'links' ifTrue: [| state |
    "{ predecessors. successors } the record stores"
    state := (tr getMutable: (self cellOf: (aStep at: 'target'))) state.
    ^ #('~predecessors' '~successors') collect: [:key |
      ((state at: key ifAbsent: [#()]) asArray collect: [:h | self form: h]) asArray]].
  op = 'reopen' ifTrue: [| name |
    "the file space closed and opened again (every transaction of the case has ended)"
    name := db name.
    space close.
    space := self _reopen: path.
    db := space openDatabase: name.
    txs := Dictionary new.
    ^ nil].
  op = 'read-at-date' ifTrue: [| session reader value |
    "an attribute path of the target read by a session of the current version at the date valid_at"
    session := self _currentSession validAt: (self value: (aStep at: 'valid_at')).
    reader := PBEntityReader on: session.
    value := reader versionAt: (self cellOf: (aStep at: 'target')).
    (aStep at: 'path') do: [:name | value := reader attribute: name of: value].
    ^ self form: value].
  op = 'raw-add-atom' ifTrue: [| cell record collection atom |
    "an engine write: the end's first atom, with the changes, added to the end (rc6 record.with_)"
    cell := self cellOf: (aStep at: 'target').
    record := tr getMutable: cell.
    collection := record _stateAt: (aStep at: 'end') ifAbsent: [nil].
    atom := nil.
    collection do: [:e | atom isNil ifTrue: [atom := e]].
    tr setMutable: cell value: (self raw: record with: { (aStep at: 'end') ->
      (collection add: (self raw: atom with: (self pairs: (aStep at: 'with')))) }).
    ^ nil].
  op = 'raw-elements' ifTrue: [| out |
    "the elements of the end the record stores, sorted: a handle's form, or an entry's {member, key} forms"
    out := OrderedCollection new.
    ((tr getMutable: (self cellOf: (aStep at: 'target'))) _stateAt: (aStep at: 'end') ifAbsent: [#()]) do: [:e |
      (e isClassObject not and: [e isKindOf: PBMutableObject])
        ifTrue: [out add: (self form: e)]
        ifFalse: [out add: (Dictionary new
          at: 'member' put: (self form: (e _stateAt: 'member' ifAbsent: [nil]));
          at: 'key' put: (self form: (e _stateAt: 'key' ifAbsent: [nil])); yourself)]].
    ^ (out asArray asSortedCollection: [:x :y | (self class canonical: x) <= (self class canonical: y)]) asArray].
  op = 'cell-exists' ifTrue: [^ tr mutableNames asArray includes: (self cellOf: (aStep at: 'target'))].
  op = 'cells-named' ifTrue: [
    ^ (tr mutableNames asArray select: [:name | name beginsWith: (aStep at: 'prefix')]) size].
  ^ #none.
