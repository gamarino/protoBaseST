"EXPECT: rc6 expressions ok (119 cases: 111 plain, 5 with cells, 3 with defaults)"
"The evaluation vectors of the expression language (rc6 manifest section expressions, phase 3 Task 7; format
 spec, 'The expression language'; tests/conformance/rc6/README.md item 14). Each manifest entry holds a tree
 (ast, every const operand a value description), an element (a stored-object description of an unsaved
 record), the expected value or refusal, and possibly cells ([cell name, record] pairs: what the identity
 handles it holds designate) and defaults ([attribute, value] pairs: the catalogued defaults of the element's
 own type; the other records of the entry have none).

 Every entry is run as proto_db's own generator runs it (tests/conformance/generate.py evaluate_vector at
 v2.0.0rc6): the tree is checked as outside a query (PBExpressionText check:), then evaluated on the element
 (PBExpressionEvaluator evaluate:element:cells:defaults:reader:) with the entry's cells and defaults. The
 result is described with PBNotation describeObject: and compared with the expected description as JSON text,
 so a Decimal is compared by its text (its exponent included), an Integer is never equal to a Decimal, a via
 answers a tuple of the members reached in first-reached order, and absent, unknown and no value are told
 apart. A PBValidationError is {error: validation}, a PBNotSupportedError {error: not_supported}, whether the
 check or the evaluation raises it; any other error fails the case."
Import from: 'protobase'.
Import from: '_vectors'.

| entries build buildTree failures plain withCells withDefaults outcome |
entries := (Vectors edition: 'rc6') manifest at: 'expressions'.

"The value a description names: a stored-object description (object, collection) or a value description,
 whose list, tuple and map items may themselves be stored objects."
build := nil.
build := [:d |
  (d includesKey: 'object')
    ifTrue: [
      PBObject withAll: ((d at: 'attrs') collect: [:pair | (pair at: 1) -> (build value: (pair at: 2))]) asArray]
    ifFalse: [
  (d includesKey: 'collection')
    ifTrue: [
      (d at: 'collection') = 'proto_db.collections.List' ifFalse: [
        Error signal: 'a collection of kind ' , (d at: 'collection') printString].
      PBList new extend: ((d at: 'elements') collect: [:each | build value: each]) asArray]
    ifFalse: [
  (d includesKey: 'list')
    ifTrue: [PBFrozenList withAll: ((d at: 'list') collect: [:each | build value: each]) asArray]
    ifFalse: [
  (d includesKey: 'tuple')
    ifTrue: [PBTuple withAll: ((d at: 'tuple') collect: [:each | build value: each]) asArray]
    ifFalse: [
  (d includesKey: 'map')
    ifTrue: [
      PBFrozenDict withAssociations: ((d at: 'map') collect: [:pair |
        (build value: (pair at: 1)) -> (build value: (pair at: 2))]) asArray]
    ifFalse: [PBNotation build: d]]]]]].

"A tree as Arrays, every const operand built from its description."
buildTree := nil.
buildTree := [:node |
  node isString
    ifTrue: [node]
    ifFalse: [
      (node isKindOf: Dictionary)
        ifTrue: [build value: node]
        ifFalse: [(node collect: [:each | buildTree value: each]) asArray]]].

"The described outcome of one entry: the result's description, or {error: validation | not_supported}."
outcome := [:entry |
  | cells defaults tree element |
  cells := (entry includesKey: 'cells')
    ifTrue: [
      | d |
      d := Dictionary new.
      (entry at: 'cells') do: [:pair | d at: (pair at: 1) put: (build value: (pair at: 2))].
      d]
    ifFalse: [nil].
  defaults := (entry includesKey: 'defaults')
    ifTrue: [
      | d |
      d := Dictionary new.
      (entry at: 'defaults') do: [:pair | d at: (pair at: 1) put: (build value: (pair at: 2))].
      d]
    ifFalse: [nil].
  tree := buildTree value: (entry at: 'ast').
  element := build value: (entry at: 'element').
  [PBExpressionText check: tree.
    PBNotation describeObject: (PBExpressionEvaluator evaluate: tree element: element cells: cells
      defaults: defaults reader: nil)]
    on: PBNotSupportedError do: [:e | e return: (Dictionary new at: 'error' put: 'not_supported'; yourself)]
    on: PBValidationError do: [:e | e return: (Dictionary new at: 'error' put: 'validation'; yourself)]].

failures := OrderedCollection new.
plain := 0. withCells := 0. withDefaults := 0.
entries do: [:entry |
  | actual expected |
  (entry includesKey: 'cells')
    ifTrue: [withCells := withCells + 1]
    ifFalse: [(entry includesKey: 'defaults') ifTrue: [withDefaults := withDefaults + 1] ifFalse: [plain := plain + 1]].
  actual := [PBNotation jsonText: (outcome value: entry)] on: Error do: [:e |
    e return: 'unexpected ' , e class name , ': ' , e messageText printString].
  expected := PBNotation jsonText: (entry at: 'expected').
  actual = expected ifFalse: [
    failures add: (entry at: 'id') , ': ' , actual , ', the vector says ' , expected]].

failures isEmpty ifFalse: [
  failures do: [:each | ('FAIL ' , each) displayNl].
  Error signal: failures size printString , ' of ' , entries size printString , ' expression vectors differ from rc6'].
('rc6 expressions ok (' , entries size printString , ' cases: ' , plain printString , ' plain, '
  , withCells printString , ' with cells, ' , withDefaults printString , ' with defaults)') displayNl.
