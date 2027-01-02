"EXPECT: ok 4"
"The value forms of a schema's shared parts (values phases 1-3, Task 13c fix rounds 1 and 2, decisions V-25 and
 V-27; re-review 1, Minor R1). schema_rules_oracle.st compares a part's contents and the readers' differential
 renders answers without their classes, so neither sees a part that slides back to an Array or a Dictionary: this
 file pins the class of each part and a refused write into it. Each Task 11 part (the subtypes, the invariants, the
 keyed relationship ends, the single ends, the aggregates over an end and the operands of an invariant) is a
 ValueSequence; an element map is a _PBElementMap, a value class whose maps are ValueMaps; the retirements are a
 ValueMap and the closed aliases a ValueSequence. The work directory is a new mktemp -d under $WORK/scratch when WORK
 is set, else under ../interop/out; it is left in place."
Import from: 'protobase'.
Import from: '_check'.
Import from: 'protobase/modules/acme_sales'.

| c scratch tree space db s parts emap tried |
c := Check new.
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/schema-parts-forms.XXXXXX' }) output trimSeparators.
space := PBObjectSpace storage: (PBFileStorage path: tree , '/space').
tried := [:aBlock | [aBlock value. 'written'] on: Error do: [:e |
  e return: ((e isKindOf: ModificationForbidden) ifTrue: ['refused'] ifFalse: [e class name])]].
[db := space newDatabase: 'acme'.
 db run: [:t | t installModule: 'acme_sales'].
 s := (PBEntityReader on: db newTransaction semanticSession) schema.
 parts := { s _subtypesOf: 'acme.sales.Order'. s _invariantsOf: 'acme.sales.Customer'.
   s _relKeysOf: 'acme.sales.Customer'. s _singleEndsOf: 'acme.sales.Order'.
   s _aggregatesOf: 'acme.sales.Customer' over: 'orders'. s _operandsOf: 'acme.sales.Customer' at: 1 }.
 c that: 'each Task 11 part is a ValueSequence'
   is: (parts collect: [:p | p class name]) equals: #('ValueSequence' 'ValueSequence' 'ValueSequence' 'ValueSequence' 'ValueSequence' 'ValueSequence').
 c that: 'a write into each part is refused'
   is: (parts collect: [:p | tried value: [p add: nil]]) equals: #('refused' 'refused' 'refused' 'refused' 'refused' 'refused').
 emap := s _elementMapOf: 'acme.sales.Customer'.
 c that: 'an element map is a value class over ValueMaps and refuses a write'
   is: { emap class name. emap class isValueClass. (emap instVarNamed: 'named') class name.
     (emap instVarNamed: 'members') class name.
     tried value: [emap instVarNamed: 'named' put: nil]. tried value: [(emap instVarNamed: 'named') at: 'x' put: 1] }
   equals: #('_PBElementMap' true 'ValueMap' 'ValueSequence' 'refused' 'refused').
 c that: 'the retirements are a ValueMap and the closed aliases a ValueSequence, and both refuse a write'
   is: { s _retiredBy class name. (s instVarNamed: '_closed') class name.
     tried value: [s _retiredBy at: 'x' put: 1]. tried value: [(s instVarNamed: '_closed') add: nil] }
   equals: #('ValueMap' 'ValueSequence' 'refused' 'refused')]
  ensure: [space close].
c report displayNl.
