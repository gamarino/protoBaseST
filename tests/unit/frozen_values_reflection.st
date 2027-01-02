"EXPECT: ok 7"
"The canonical containers and the schema refuse a reflective write (values phases 1-3, Task 13c fix round 2,
 decisions V-33 and V-35; review probes p7 and p8). PBFrozenList, PBTuple and PBFrozenDict are value classes, and
 what they hold is a value too: the items, keys and values ValueSequences, the key index a value class over a
 ValueMap whose ids are values (a String, a value-class PBOrderKey or PBIdentityKey, a ValueSequence). A stored
 model's expression tree is read by every session over its version: up to the fix, (ast instVarAt: 1) answered the
 tree's Array, a swap of its operands ran, and another transaction then created and committed a Customer with
 credit_limit -5, which the declared invariant refuses. Now the read answers a ValueSequence, the swap and every
 field write signal ModificationForbidden, and the other transaction is refused. A PBSchema is a value class: its
 model, registry, retirements and closed aliases refuse a write, and its one mutable cell, the parts Atom (a
 derived field), is born with each schema, so a schema a generated update answers never shares it; the parts cell,
 the retirements and the closed aliases have no public reader.
 Red at f427549 (the checks answer 'written' and the -5 Customer is committed). The work directory is a new
 mktemp -d under $WORK/scratch when WORK is set, else under ../interop/out; it is left in place."
Import from: 'protobase'.
Import from: '_check'.
Import from: 'protobase/modules/acme_sales'.

| c scratch tree space db ast inner tried effect d index ids s other |
c := Check new.
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/frozen-values-reflection.XXXXXX' }) output trimSeparators.
space := PBObjectSpace storage: (PBFileStorage path: tree , '/space').
"'refused' when aBlock signals ModificationForbidden, 'written' when it runs, else the error's class."
tried := [:aBlock | [aBlock value. 'written'] on: Error do: [:e |
  e return: ((e isKindOf: ModificationForbidden) ifTrue: ['refused'] ifFalse: [e class name])]].
[db := space newDatabase: 'acme'.
 db run: [:t | t installModule: 'acme_sales'].
 "p7: the Customer invariant's tree in the stored model, read through the public verifiedModelOf:."
 ast := (((((PBSemanticStore verifiedModelOf: db newTransaction semanticSession snapshot) at: 'entities')
   at: 'acme.sales.Customer') at: 'constraints') first at: 'expression') at: 'ast'.
 inner := ast instVarAt: 1.
 c that: 'the stored tree''s storage, read by reflection, is a value that refuses the swap of its operands'
   is: { inner class name. tried value: [| left | left := inner at: 2. inner at: 2 put: (inner at: 3); at: 3 put: left] }
   equals: #('ValueSequence' 'refused').
 c that: 'the stored tree refuses a reflective write into its field'
   is: { tried value: [ast instVarAt: 1 put: inner]. tried value: [ast instVarNamed: '_items' put: inner] }
   equals: #('refused' 'refused').
 effect := [db run: [:t | | ts company |
     ts := t semanticSession.
     company := ts create: 'acme.core.Company' with: { 'name' -> 'ACME' }.
     ts create: 'acme.sales.Customer' with: {
       'name' -> 'Bob'. 'credit_limit' -> (Decimal fromString: '-5'). 'company' -> company }].
   'committed'] on: PBConstraintError do: [:e | e return: e messageText].
 c that: 'another transaction is still refused a Customer that breaks the stored invariant'
   is: (effect includesSubstring: 'exceeds the credit limit of Bob by 5') equals: true.
 "A map of a String, an Integer and a tuple key: every field, its storage, its index and the index's ids refuse."
 d := PBFrozenDict withAssociations: { 'a' -> 1. 7 -> 2. (PBTuple withAll: #(1 2)) -> 3 }.
 index := d instVarAt: 3.
 ids := OrderedCollection new.
 (index instVarAt: 1) keysAndValuesDo: [:k :v | k isString ifFalse: [ids add: k]].
 c that: 'a PBFrozenDict, its keys, values and index, and the index''s ids refuse every write'
   is: (({ tried value: [d instVarAt: 1 put: (d instVarAt: 1)]. tried value: [d instVarAt: 2 put: (d instVarAt: 2)].
       tried value: [d instVarAt: 3 put: index]. tried value: [(d instVarAt: 1) at: 1 put: 'z'].
       tried value: [(d instVarAt: 2) at: 1 put: 0]. tried value: [index instVarAt: 1 put: (index instVarAt: 1)].
       tried value: [(index instVarAt: 1) at: 'a' put: 9] } ,
     (ids asArray collect: [:k | (k isKindOf: ValueSequence)
       ifTrue: [tried value: [k at: 1 put: nil]] ifFalse: [tried value: [k instVarAt: 1 put: (k instVarAt: 1)]]]))
     asSet asArray)
   equals: #('refused').
 c that: 'the map still answers by the map-key rule, and its ids are values'
   is: { d at: 7.0. d at: (PBTuple withAll: #(1 2)). ids size.
     ids allSatisfy: [:k | (k isKindOf: ValueSequence) or: [k class isValueClass]] }
   equals: #(2 3 2 true).
 c that: 'the canonical containers and the key index are value classes'
   is: ({ PBFrozenList. PBTuple. PBFrozenDict. PBMapKeyIndex. PBOrderKey. PBIdentityKey } collect: [:k | k isValueClass])
   equals: #(true true true true true true).
 "p8: a session's schema, shared by every session over its key."
 s := (PBEntityReader on: db newTransaction semanticSession) schema.
 other := [:aSchema | | born |
   "A generated update that gives birth (withModel: of the identical model answers the receiver itself)."
   born := aSchema with_closed: (aSchema instVarNamed: '_closed') asArray.
   { born == aSchema. born model == aSchema model. (born instVarNamed: '_parts') == (aSchema instVarNamed: '_parts') }].
 c that: 'a PBSchema refuses a write into its fields; another session reads its model; an update has parts of its own'
   is: { tried value: [s instVarNamed: 'model' put: nil]. tried value: [s instVarAt: 1 put: nil].
     tried value: [s instVarNamed: '_parts' put: nil].
     [((PBEntityReader on: db newTransaction semanticSession) schema model at: 'entities') notNil]
       on: Error do: [:e | e return: 'the shared schema lost its model'].
     [other value: s] on: MessageNotUnderstood do: [:e | e return: 'no update']. PBSchema isValueClass.
     { #parts. #closed. #retiredBy } anySatisfy: [:k | s respondsTo: k] }
   equals: #('refused' 'refused' 'refused' true #(false true false) true false)]
  ensure: [space close].
c report displayNl.
