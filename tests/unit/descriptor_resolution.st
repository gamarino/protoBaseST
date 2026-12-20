"EXPECT: ok 45"
"Descriptor resolution (plan phase 2, Task 9d; decision P2-15; resolution.py _walk and _bound, descriptors.py
 value; rc6 tests test_semantic_classes.py, whose rows in declarations_checklist.tsv name the checks below). A
 descriptor of S1-D is a definition of kind #descriptor: a Field answers its default, at its position {k. j}; a
 Field without a default answers undeclared and the walk passes it over to an older module's default (R150); when
 nothing after it answers, the hit is the first Field passed over, its value nil; an end answers nil; a computed
 attribute or an aggregate is a hit at its exact position. A computed attribute that reads only its record's own
 fields is evaluated (phase 3, Task 7), an absent result read as nil; one that navigates a role, and an aggregate,
 is refused until Task 12b (PBNotSupportedError, P2-15). The computed values expected are rc6's: the computed
 vectors (../conformance/vectors-computed/cases.json, pinned; recorded by tests/interop/py_rc6_computed_vectors.py
 from tests/interop/rc6_computed_modules/res_model.py and res_label.py, the Python version of the two modules
 below) read double, twice, is_open, loop1, cust_name and with_total on three records. Two answers differ until
 Task 12b, and the checks name them: cust_name (a path through a role), and with_total ('total + 1') on a record
 that does not hold the aggregate total, refused with the aggregate's name where rc6 sums no members. On a record
 that holds total, with_total reads the stored value, as rc6's does. An own attribute is found before any descriptor. An intent is a method; through a view, and through
 inherited, it is refused as proto_db refuses a call off a semantic session.

 Two modules over base: res_model declares the type res.Order; res_label, which depends on it, extends it with a
 Field state without a default and a method that calls the intent through inherited. The snapshot listing the
 three modules is built in memory, as object_view.st builds it."
Import from: 'protobase'.
Import from: '_check'.

PBModule subclass: #ResModelModule.
ResModelModule class >> moduleName ^ 'res_model'.
ResModelModule class >> extensions ^ { ResModelOrder }.
PBExtension subclass: #ResModelOrder.
ResModelOrder class >> typeName ^ 'res.Order'.
ResModelOrder class >> descriptors
  ^ { PBFieldDescriptor named: 'number' type: 'int'.
      PBFieldDescriptor named: 'state' type: (PBEnum values: #('open' 'confirmed')) with: { 'default' -> 'open' }.
      PBFieldDescriptor named: 'note' type: 'str' with: { 'default' -> nil }.
      PBFieldDescriptor named: 'marker' type: 'str' with: { 'default' -> 'undeclared' }.
      PBRelationDescriptor named: 'customer' target: 'res.Customer' with: { 'cardinality' -> 'many-to-one'. 'inverse' -> 'orders' }.
      PBComputedDescriptor named: 'double' expression: 'number * 2'.
      PBComputedDescriptor named: 'twice' expression: 'double + 1'.
      PBComputedDescriptor named: 'is_open' expression: 'state == ''open'''.
      PBComputedDescriptor named: 'loop1' expression: 'loop2 + 1'.
      PBComputedDescriptor named: 'loop2' expression: 'loop1 + 1'.
      PBComputedDescriptor named: 'cust_name' expression: 'customer.name'.
      PBAggregateDescriptor named: 'total' with: { 'over' -> 'lines'. 'sum' -> 'amount' }.
      PBComputedDescriptor named: 'with_total' expression: 'total + 1'.
      PBIntent named: 'confirm' with: { 'meaning' -> 'Confirm the order' } do: [:this | nil] }.

PBModule subclass: #ResLabelModule.
ResLabelModule class >> moduleName ^ 'res_label'.
ResLabelModule class >> depends ^ #('res_model').
ResLabelModule class >> extensions ^ { ResLabelOrder }.
PBExtension subclass: #ResLabelOrder.
ResLabelOrder class >> extends ^ 'res.Order'.
ResLabelOrder class >> descriptors
  ^ { PBFieldDescriptor named: 'state' type: (PBEnum values: #('open' 'confirmed')) with: { 'label' -> 'State' } }.
ResLabelOrder class >> confirmInherited ^ [:this | this inherited confirm].
ResLabelOrder class >> olderHas ^ [:this :name | this inherited includes: name].

| c errorOf t modules roots tmp space db snap registry rec stored view hit refusal pinned bytes listed cases json valueOf answerOf |
c := Check new.
errorOf := [:aBlock | [aBlock value. 'no error'] on: PBDBError do: [:e | e class name asString , ': ' , e messageText]].
t := [:items | PBTuple withAll: items].
modules := [:pairs | PBModuleList _unsavedWithState: (PBFrozenDict withAssociations: { 'modules' -> (t value: pairs) })].
roots := [:list | PBDictionary new setAt: '__currentModules' value: (modules value: list)].

tmp := FileSystem temp / ('pbst-descriptor-resolution-' , Smalltalk pid printString).
tmp deleteAll.
tmp ensureCreateDirectory.
[space := PBObjectSpace storage: (PBFileStorage path: tmp pathString)
  modules: { PBBaseModule. ResModelModule. ResLabelModule }.
db := space newDatabase: 'db'.
snap := PBSnapshot basicNew
  _setRoot: (PBDatabaseRoot objects: (roots value: { t value: { 'base'. t value: #() }.
      t value: { 'res_model'. t value: #() }. t value: { 'res_label'. t value: #('res_model') } })
    mutables: PBDictionary new version: 1 committedAt: db history first committedAt origin: nil previous: nil)
  database: db.
registry := snap registry.
rec := PBObject withAll: #() parents: { 'res.Order' }.
stored := PBObject withAll: { 'number' -> 7. 'state' -> 'confirmed' } parents: { 'res.Order' }.
view := snap view: rec.

c that: 'the chain of res.Order' is: ((registry chainOf: 'res.Order') collect: [:l | l module]) equals: #('res_label' 'res_model').

"--- test_a_redefinition_without_a_default_keeps_the_earlier_default ---"
hit := PBResolution resolve: 'state' in: rec registry: registry.
c that: 'a field without a default is passed over to the older default'
  is: { hit kind. hit value. hit position. hit module. hit registryName }
  equals: { #descriptor. 'open'. #(1 1). 'res_model'. 'res.Order' }.
c that: 'the hit names its descriptor' is: hit descriptor pythonName equals: 'Field'.
c that: 'a view reads the older default' is: view state equals: 'open'.
c that: 'the item form reads the older default' is: (view at: 'state') equals: 'open'.
c that: 'a field passed over is defined' is: (view includes: 'state') equals: true.

"--- a field with a default at its position, a field with none ---"
hit := PBResolution resolve: 'note' in: rec registry: registry.
c that: 'a field''s default nil is its value at its position' is: { hit kind. hit value. hit position } equals: { #descriptor. nil. #(1 1) }.
hit := PBResolution resolve: 'number' in: rec registry: registry.
c that: 'a field without a default anywhere: nil at the first field passed over'
  is: { hit kind. hit value. hit position. hit module } equals: { #descriptor. nil. #(1 1). 'res_model' }.
c that: 'a view reads nil for a field without a default' is: view number equals: nil.
c that: 'inherited includes: a field passed over with nothing after it (its position is answered), and a miss'
  is: { view olderHas: 'number'. view olderHas: 'state'. view olderHas: 'nothing' } equals: { true. true. false }.

"--- test_stored_field_read_does_not_call_the_descriptor ---"
hit := PBResolution resolve: 'number' in: stored registry: registry.
c that: 'a stored field is an own attribute' is: { hit kind. hit value. hit position } equals: #(#own 7 0).
c that: 'a view reads the stored field' is: { (snap view: stored) number. (snap view: stored) state } equals: #(7 'confirmed').

"--- test_an_absent_field_needs_the_registry ---"
c that: 'an absent field without a registry'
  is: ((errorOf value: [PBResolution resolve: 'state' in: rec registry: nil]) beginsWith: 'PBNotSupportedError: ')
  equals: true.

"--- an end ---"
hit := PBResolution resolve: 'customer' in: rec registry: registry.
c that: 'an end answers nil at its position' is: { hit kind. hit value. hit position. hit descriptor pythonName } equals: { #descriptor. nil. #(1 1). 'Relation' }.
c that: 'a view reads nil for an end' is: view customer equals: nil.

"--- a computed hit ---"
hit := PBResolution resolve: 'double' in: rec registry: registry.
c that: 'a computed hit''s position is exact' is: { hit kind. hit position. hit module. hit descriptor pythonName } equals: { #descriptor. #(1 1). 'res_model'. 'Computed' }.
c that: 'a computed hit''s value is evaluated for its record' is: { hit value. (PBResolution resolve: 'double' in: stored registry: registry) value } equals: #(nil 14).

"The computed vectors: rc6's answer of each read, compared as a value form or a refusal (class and text)."
pinned := '4e121141dfa04ae02231944f8eece9641e35716c313f215a60378afe86e1b0ad'.
bytes := '../conformance/vectors-computed/cases.json' asFileReference binaryContents.
listed := '../conformance/vectors-computed/cases.sha256' asFileReference contents copyFrom: 1 to: 64.
(bytes sha256 hex asLowercase = listed and: [listed = pinned]) ifFalse: [
  Error signal: 'vectors-computed/cases.json does not match cases.sha256 and the pinned digest ' , pinned].
json := (Import from: 'json') JSON.
cases := json parse: '../conformance/vectors-computed/cases.json' asFileReference contents.
"The catalog Module items of the two modules equal rc6's of the mirror modules (fix round 2): the vectors' item
 cases, recorded as plain JSON from compose.module_contributions."
(cases select: [:case | (case at: 'kind') = 'item']) do: [:case |
  c that: 'a module''s catalog item equals rc6''s of the mirror module'
    is: { case at: 'module'. (json parse: (PBNotation jsonText: (PBCatalogItems plain:
      (PBCatalogItems moduleItem: (case at: 'module') in: registry)))) = (case at: 'item') }
    equals: { case at: 'module'. true }].
cases := cases select: [:case | (case at: 'kind') = 'read'].
valueOf := [:v |
  (v includesKey: 'none') ifTrue: [nil] ifFalse: [
  (v includesKey: 'bool') ifTrue: [v at: 'bool'] ifFalse: [
  (v includesKey: 'int') ifTrue: [(v at: 'int') asInteger] ifFalse: [
  (v includesKey: 'str') ifTrue: [v at: 'str'] ifFalse: [Error signal: 'no value form: ' , v printString]]]]].
answerOf := [:v |
  (v includesKey: 'error')
    ifTrue: [((v at: 'error') copyReplaceAll: 'Proto' with: 'PB') , ': ' , (v at: 'text')]
    ifFalse: [valueOf value: v]].
c that: 'the computed vectors hold 18 reads of res.Order' is: cases size equals: 18.
cases do: [:case |
  | record actual wanted deferred |
  record := PBObject withAll: ((case at: 'attrs') collect: [:pair | (pair at: 1) -> (valueOf value: (pair at: 2))]) asArray
    parents: #('res.Order').
  actual := errorOf value: [(snap view: record) perform: (case at: 'attr') asSymbol].
  actual = 'no error' ifTrue: [actual := (snap view: record) perform: (case at: 'attr') asSymbol].
  wanted := answerOf value: (case at: 'answer').
  deferred := (case at: 'attr') = 'cust_name'
    ifTrue: ['cust_name']
    ifFalse: [((case at: 'attr') = 'with_total' and: [((case at: 'attrs') anySatisfy: [:pair | (pair at: 1) = 'total']) not])
      ifTrue: ['total'] ifFalse: [nil]].
  deferred isNil
    ifTrue: [c that: 'a view reads a computed value as rc6 does' is: { case at: 'id'. actual } equals: { case at: 'id'. wanted }]
    ifFalse: [
      "rc6 answers a value (None for cust_name, 1 for with_total: a sum over no lines, plus one); protoBaseST
       refuses the computed attribute that follows a role, or the aggregate one reads, until Task 12b (P2-15)."
      c that: 'a computed value that follows a role or reads an absent aggregate is refused until Task 12b'
        is: { case at: 'id'. actual. (case at: 'answer') includesKey: 'error'. wanted }
        equals: { case at: 'id'. 'PBNotSupportedError: The computed attribute ''' , deferred
          , ''' of ''res.Order'': evaluating an expression is not implemented in this version (not-done.md)'. false.
          deferred = 'cust_name' ifTrue: [nil] ifFalse: [1] }]].

"A default that is the text of the no-default marker is a default (fix round 2): PBResolution undeclared is an
 object no declaration can spell, and protoST makes a short String identical to the Symbol of its characters."
hit := PBResolution resolve: 'marker' in: rec registry: registry.
c that: 'a default ''undeclared'' (the characters of the marker''s Symbol) is a default, not the absence of one'
  is: { hit kind. hit value. hit position. view marker. PBResolution undeclared == #undeclared }
  equals: { #descriptor. 'undeclared'. #(1 1). 'undeclared'. false }.
c that: 'a view refuses an aggregate''s value'
  is: (errorOf value: [view total])
  equals: 'PBNotSupportedError: The computed attribute ''total'' of ''res.Order'': evaluating an expression is not implemented in this version (not-done.md)'.
c that: 'a descriptor is not called with arguments'
  is: (errorOf value: [view state: 3])
  equals: 'PBValidationError: ''state:'' is not a method: it is a descriptor (found at (1, 1)) and cannot be called with arguments'.

"--- test_an_intent_off_a_session_is_refused ---"
hit := PBResolution resolve: 'confirm' in: rec registry: registry.
c that: 'an intent is a method hit' is: { hit kind. hit position. hit value class } equals: { #method. #(1 1). PBIntent }.
c that: 'an intent through a view is refused'
  is: (errorOf value: [view confirm])
  equals: 'PBUserError: The intent ''confirm'' of ''proto_db.core.dbobject.DBObject'' is invoked on a version obtained from a SemanticSession; this version was not'.
c that: 'an intent through inherited is refused'
  is: (errorOf value: [view confirmInherited])
  equals: 'PBUserError: The intent ''confirm'' of ''proto_db.core.dbobject.DBObject'' is invoked on a version obtained from a SemanticSession; this version was not'.
c that: 'an intent of a bound method is refused'
  is: (errorOf value: [(view at: 'confirm') value])
  equals: 'PBUserError: The intent ''confirm'' of ''proto_db.core.dbobject.DBObject'' is invoked on a version obtained from a SemanticSession; this version was not'.
space close]
  ensure: [tmp deleteAll].

c report displayNl.
