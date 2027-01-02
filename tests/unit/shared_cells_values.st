"EXPECT: ok 6"
"Shared state refuses a reflective write (values phases 1-3, Task 13c fix round 3, decision V-35; review probes p10,
 p11 and p13). The content of a schema's parts cell is a _PBNameMap, a value class over a ValueMap, and every part
 kept in it is a value: up to the fix, ((schema instVarNamed: '_parts') value instVarAt: 1) answered the map's
 Dictionary, an empty invariant list planted under 'invariants acme.sales.Customer' was read by every other session,
 and another transaction committed a Customer with credit_limit -5. A PBAtomPointer (shared by every transaction that
 reads the atom) is a value class: a rewritten offset made a third transaction read another root. A PBRegistry (shared
 by every session over a module list) is a value, its chains and maps value collections, its links and definitions
 value classes. A handle (PBMutableObject) and an unresolved reference are value classes too.
 Red at 4df113e. The work directory is a new mktemp -d under $WORK/scratch when WORK is set, else under
 ../interop/out; it is left in place."
Import from: 'protobase'.
Import from: '_check'.
Import from: 'protobase/modules/acme_sales'.

| c scratch tree space db tried s entries key effect a pa other registry link |
c := Check new.
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/shared-cells-values.XXXXXX' }) output trimSeparators.
space := PBObjectSpace storage: (PBFileStorage path: tree , '/space').
"'refused' when aBlock signals ModificationForbidden, 'written' when it runs, else the error's class."
tried := [:aBlock | [aBlock value. 'written'] on: Error do: [:e |
  e return: ((e isKindOf: ModificationForbidden) ifTrue: ['refused'] ifFalse: [e class name])]].
[db := space newDatabase: 'acme'.
 db run: [:t | t installModule: 'acme_sales'].

 "p13: the parts map of the shared schema."
 s := (PBEntityReader on: db newTransaction semanticSession) schema.
 (s _invariantsOf: 'acme.sales.Customer') size.
 entries := (s instVarNamed: '_parts') value instVarAt: 1.
 key := 'invariants acme.sales.Customer'.
 c that: 'the parts cell holds a value over a ValueMap, and its entries refuse a write'
   is: { (s instVarNamed: '_parts') value class isValueClass. entries class name.
     tried value: [entries at: key put: { (entries at: key) first. ValueSequence new }].
     tried value: [(entries at: key) at: 2 put: ValueSequence new] }
   equals: #(true 'ValueMap' 'refused' 'refused').
 effect := [db run: [:t | | ts company | ts := t semanticSession.
     company := ts create: 'acme.core.Company' with: { 'name' -> 'ACME' }.
     ts create: 'acme.sales.Customer' with: { 'name' -> 'Bob'. 'credit_limit' -> (Decimal fromString: '-5').
       'company' -> company }].
   'committed'] on: PBConstraintError do: [:e | e return: 'refused'].
 c that: 'another transaction is still refused a Customer that breaks the invariant, and every session reads it'
   is: { effect. ((PBEntityReader on: db newTransaction semanticSession) schema _invariantsOf: 'acme.sales.Customer') size }
   equals: #('refused' 1).
 c that: 'the map refuses a write into its field, and a part that is not a value is refused before it is kept'
   is: { tried value: [(s instVarNamed: '_parts') value instVarAt: 1 put: Dictionary new].
     tried value: [s _part: 'probe list' ifAbsent: [OrderedCollection with: 1]].
     ([s _part: 'probe object' ifAbsent: [Object new]] on: PBUserError do: [:e | e return: 'refused']) }
   equals: #('refused' 'written' 'refused').

 "p10: the pointer of an atom every transaction over the version shares."
 db run: [:t | t setRootObject: 'ids' value: ((t newCountedSet add: 'x') add: 'y')].
 db run: [:t | t setRootObject: 'other' value: ((t newCountedSet add: 'q') add: 'r')].
 a := db newTransaction getRootObject: 'ids'.
 pa := a instVarAt: 2.
 other := (db newTransaction getRootObject: 'other') instVarAt: 2.
 c that: 'an atom pointer is a value class and refuses a rewritten offset; a third transaction reads its own root'
   is: { pa class name. pa class isValueClass. tried value: [pa instVarAt: 2 put: other offset].
     tried value: [pa instVarAt: 1 put: other segmentBytes].
     ((db newTransaction getRootObject: 'ids') countOf: 'x'). ((db newTransaction getRootObject: 'ids') countOf: 'q') }
   equals: #('PBAtomPointer' true 'refused' 'refused' 1 0).

 "p11: the registry every session over the module list shares."
 registry := (PBEntityReader on: db newTransaction semanticSession) schema registry.
 link := (registry chainOf: 'acme.sales.Customer') first.
 c that: 'the registry, its links and definitions are values and refuse a write'
   is: { registry class isValueClass. link class isValueClass.
     ((1 to: registry class allInstVarNames size) collect: [:i | (registry instVarAt: i) class name]) asArray.
     tried value: [registry instVarAt: 3 put: ValueSequence new].
     tried value: [registry instVarAt: 4 put: ValueMap new].
     tried value: [(registry instVarAt: 4) at: 'acme.sales.Customer' put: #()].
     tried value: [link instVarAt: 4 put: ValueSequence new].
     PBDefinition isValueClass.
     (registry chainOf: 'acme.sales.Customer') size }
   equals: { true. true.
     #('ValueSequence' 'ValueSequence' 'ValueSequence' 'ValueMap' 'ValueMap' 'ValueMap' 'ValueMap').
     'refused'. 'refused'. 'refused'. 'refused'. true. 1 }.
 c that: 'a handle and an unresolved reference are value classes'
   is: { PBMutableObject isValueClass. PBUnresolvedRef isValueClass.
     tried value: [(PBMutableObject name: 'a') instVarAt: 1 put: 'b'] }
   equals: #(true true 'refused')]
  ensure: [space close].
c report displayNl.
