"EXPECT: ok 24"
"Descriptor resolution (plan phase 2, Task 9d; decision P2-15; resolution.py _walk and _bound, descriptors.py
 value; rc6 tests test_semantic_classes.py, whose rows in declarations_checklist.tsv name the checks below). A
 descriptor of S1-D is a definition of kind #descriptor: a Field answers its default, at its position {k. j}; a
 Field without a default answers undeclared and the walk passes it over to an older module's default (R150); when
 nothing after it answers, the hit is the first Field passed over, its value nil; an end answers nil; a computed
 attribute or an aggregate is a hit at its exact position whose value is refused (PBNotSupportedError: evaluation
 is phase 3). An own attribute is found before any descriptor. An intent is a method; through a view, and through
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
      PBRelationDescriptor named: 'customer' target: 'res.Customer' with: { 'cardinality' -> 'many-to-one'. 'inverse' -> 'orders' }.
      PBComputedDescriptor named: 'double' expression: 'number * 2'.
      PBAggregateDescriptor named: 'total' with: { 'over' -> 'lines'. 'sum' -> 'amount' }.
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

| c errorOf t modules roots tmp space db snap registry rec stored view hit refusal |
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
refusal := 'PBNotSupportedError: The computed attribute ''double'' of ''res.Order'': evaluating an expression is not implemented in this version (not-done.md)'.
hit := PBResolution resolve: 'double' in: rec registry: registry.
c that: 'a computed hit''s position is exact' is: { hit kind. hit position. hit module. hit descriptor pythonName } equals: { #descriptor. #(1 1). 'res_model'. 'Computed' }.
c that: 'a computed hit''s value is refused' is: (errorOf value: [hit value]) equals: refusal.
c that: 'a view refuses a computed value' is: (errorOf value: [view double]) equals: refusal.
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
