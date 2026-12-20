"EXPECT: ok 12"
"Registry equality across builds (phase 2, decision P2-24). PBRegistry build:from: compiles the listed modules'
 classes again on every build, so an intent declared in an extension class's descriptors is a fresh PBIntent
 over a fresh closure each time. Two builds of one module list from PBModuleDirectory image must still give
 equal registries with equal hashes, equal chain links, and views and inherited lookups that accept the other
 build's links: in proto_db v2.0.0rc6 a module is imported once per process and registries are cached per
 module set (registry.py:925-976, R257), so the same intent is the same function and compares equal.
 Two different declarations of an intent stay two intents, as two Python functions are never equal."
Import from: 'protobase'.
Import from: '_check'.
Import from: 'protobase/modules/erp_model'.
Import from: 'protobase/modules/erp_labels'.
Import from: 'protobase/modules/erp_crm'.
Import from: 'protobase/modules/acme_sales'.
Import from: 'protobase/modules/acme_delivery'.

"Two extension classes that declare the same intent, spec and block text alike: two declarations."
PBModule subclass: #EqTwinModule.
EqTwinModule class >> moduleName ^ 'eq_twin'.
EqTwinModule class >> extensions ^ { EqTwinA. EqTwinB }.
PBExtension subclass: #EqTwinA.
EqTwinA class >> extends ^ 'eq.A'.
EqTwinA class >> descriptors
  ^ { PBIntent named: 'close' with: { 'meaning' -> 'Close it' } do: [:this | this] }.
PBExtension subclass: #EqTwinB.
EqTwinB class >> extends ^ 'eq.B'.
EqTwinB class >> descriptors
  ^ { PBIntent named: 'close' with: { 'meaning' -> 'Close it' } do: [:this | this] }.

| c textOf build one two link1 link2 record view1 view2 twins |
c := Check new.
"'<error class>: <text>' of what aBlock signals, or its answer's printString."
textOf := [:aBlock | [aBlock value printString] on: PBDBError do: [:e | e class name asString , ': ' , e messageText]].
build := [:list | PBRegistry build: list from: PBModuleDirectory image].

"--- two builds of one list are equal registries with equal hashes ---"
one := build value: #('base' 'erp_model').
two := build value: #('base' 'erp_model').
c that: 'base and erp_model: equal registries, equal hashes' is: { one = two. one hash = two hash } equals: #(true true).
c that: 'the intent move_to of the two builds: two PBIntents, equal, equal hashes'
  is: [| a b |
    a := ((one chainOf: 'erp.Opportunity') first definitionNamed: 'move_to') value.
    b := ((two chainOf: 'erp.Opportunity') first definitionNamed: 'move_to') value.
    { a == b. a block == b block. a = b. a hash = b hash }] value
  equals: #(false false true true).
c that: 'the four ERP modules of chapter M8: equal registries'
  is: (build value: #('base' 'erp_model' 'erp_labels' 'erp_crm')) = (build value: #('base' 'erp_crm' 'erp_labels' 'erp_model'))
  equals: true.
c that: 'acme_sales and acme_delivery (intents add_line and confirm): equal registries, equal hashes'
  is: [| a b | a := build value: #('base' 'acme_sales' 'acme_delivery'). b := build value: #('base' 'acme_sales' 'acme_delivery').
    { a = b. a hash = b hash }] value
  equals: #(true true).

"--- the chain links that hold an intent are equal across builds ---"
link1 := (one chainOf: 'erp.Opportunity') first.
link2 := (two chainOf: 'erp.Opportunity') first.
c that: 'the erp_model link of erp.Opportunity: equal across builds, equal hashes'
  is: { link1 = link2. link1 hash = link2 hash } equals: #(true true).

"--- an inherited lookup accepts the running link of another build of the same list ---"
record := PBObject withAll: #() parents: #('erp.Opportunity').
c that: 'inherited from erp_model''s link of one build, under the other build: past the last definition, a miss'
  is: (textOf value: [(PBResolution resolve: 'stage' in: record registry: two after: link1) isMiss]) equals: 'true'.

"--- two views of one record in a method, under two builds, are equal ---"
"The two views are built as PBObjectView >> _frameFor:registry:name: (extensions.st:637) builds the frame a method
 runs on, through the same private initialiser; the reader and caller are nil, which PBObjectView >> = never reads
 when both views hold a registry. No public path gives views under two builds of one list before installing
 (phase 5). If _frameFor:registry:name: gains state that = reads, this construction must follow it."
view1 := PBObjectView basicNew _setRecord: record reader: nil registry: one running: link1 invoked: 'move_to' caller: nil.
view2 := PBObjectView basicNew _setRecord: record reader: nil registry: two running: link2 invoked: 'move_to' caller: nil.
c that: 'two in-method views of one record under two builds of one list: equal, equal hashes'
  is: { view1 = view2. view1 hash = view2 hash } equals: #(true true).

"--- two declarations stay two intents ---"
twins := build value: #('base' 'eq_twin').
c that: 'two extension classes declaring alike intents: unequal definitions'
  is: ((twins chainOf: 'eq.A') first definitionNamed: 'close') = ((twins chainOf: 'eq.B') first definitionNamed: 'close')
  equals: false.
c that: 'one extension class, two builds: equal definitions'
  is: ((twins chainOf: 'eq.A') first definitionNamed: 'close')
    = (((build value: #('base' 'eq_twin')) chainOf: 'eq.A') first definitionNamed: 'close')
  equals: true.
c that: 'registries of different module lists stay unequal' is: one = twins equals: false.

"--- an extension class is a direct subclass of PBExtension (fix round 1 of P2-24) ---"
"rc6 refuses an Extension subclass whose bases are not (Extension,) (semantic/classes.py _extension_class) and reads
 a class's declarations from its own __dict__ only; a protoST subclass would inherit its superclass's descriptors
 and re-declare its intents under another origin, so it is refused."
PBModule subclass: #EqSubModule.
EqSubModule class >> moduleName ^ 'eq_sub'.
EqSubModule class >> extensions ^ { EqSubB }.
EqTwinA subclass: #EqSubB.
EqSubB class >> extends ^ 'eq.SubB'.
c that: 'an extension class that subclasses another extension class is refused'
  is: (textOf value: [build value: #('base' 'eq_sub')])
  equals: 'PBValidationError: Module ''eq_sub'', extension class EqSubB: an extension class is a direct subclass of PBExtension or PBRelationship, not of EqTwinA; a subclass would inherit its superclass''s declarations'.

"A type declaration that subclasses another type declaration: rc6 takes a semantic class's bases for its
 supertypes; protoBaseST spells them with supertypes, and the refusal says so."
PBModule subclass: #EqSubTypeModule.
EqSubTypeModule class >> moduleName ^ 'eq_subtype'.
EqSubTypeModule class >> extensions ^ { EqBaseType. EqSubType }.
PBExtension subclass: #EqBaseType.
EqBaseType class >> typeName ^ 'eq.Base'.
EqBaseType class >> entity ^ { 'meaning' -> 'A base type' }.
EqBaseType subclass: #EqSubType.
EqSubType class >> typeName ^ 'eq.Sub'.
c that: 'a type declaration that subclasses another type declaration is refused, pointing to supertypes'
  is: (textOf value: [build value: #('base' 'eq_subtype')])
  equals: 'PBValidationError: Module ''eq_subtype'', extension class EqSubType: an extension class is a direct subclass of PBExtension or PBRelationship, not of EqBaseType; a subclass would inherit its superclass''s declarations; a type declaration names its supertypes with supertypes (here EqSubType class >> supertypes ^ #(''eq.Base''))'.

c report displayNl.
