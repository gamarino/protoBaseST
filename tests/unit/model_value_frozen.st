"EXPECT: ok 17"
"The verified catalog model is a value (values phases 1-3, Task 13c, decision V-30). Every public selector that
 answers the model or a part of it answers the one model every session over the key shares: PBSemanticStore
 verifiedModelOf: and memoIn:key:verify:, PBSchema >> model, entities, element:name:, lookup:name: and
 intent:name:, PBEntityWriter >> model, and the model of PBSpaceRegistries >> verifiedEntries. Before Task 13c its
 maps were PBItemMaps and its lists Arrays, so a caller's at:put: on what one of them answered changed what every
 later session over the version read. Now each map is a PBValueItemMap and each list a ValueSequence, at any depth:
 a write signals ModificationForbidden and changes nothing, and a later session reads the model a fresh
 verification reads (the same canonical bytes).

 Pinned per selector and at each depth of an item: the model, a part (entities), an item (an entity), its lists
 (attributes, key, constraints), an element, its maps (an expression, a label), the lists inside an element (the
 values of an Enum, an intent's parameters and one parameter pair). An expression tree of a stored catalog is the
 stored value as it is (a PBFrozenList, which has no writer: at:put: is not understood). A free-form map (an ext)
 is a value at every depth. A transaction's pending model (one that stages an install) is a value as well, down to
 its expression trees, which are the stored form too (Task 13c fix round 1: they were the Arrays the declarations
 built, see pending_model_invariant.st), and so is the model memoIn:key:verify: keeps for a nil key. The work directory is a new mktemp -d under $WORK/scratch when WORK is set, else under
 ../interop/out; it is left in place."
Import from: 'protobase'.
Import from: '_check'.
Import from: 'protobase/modules/acme_sales'.
Import from: 'protobase/modules/acme_delivery'.

| c scratch tree space db session snapshot schema model writer refused customer name constraint order addLine state
  attempts later laterModel bytes pending t kept copied fresh catalog nested noWriter pendingAst |
c := Check new.
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/model-value-frozen.XXXXXX' }) output trimSeparators.
space := PBObjectSpace storage: (PBFileStorage path: tree , '/space').
"aBlock is a write: 'refused' when it signals ModificationForbidden, 'written' when it ran."
refused := [:aBlock |
  [aBlock value. 'written']
    on: ModificationForbidden do: [:e | e return: 'refused']].
"aBlock writes with at:put: into a canonical value (a PBFrozenList): 'no writer' when exactly that selector is not
 understood, 'written' when it ran; any other error is not caught."
noWriter := [:aBlock |
  [aBlock value. 'written']
    on: MessageNotUnderstood do: [:e |
      e message selector asString = 'at:put:' ifTrue: [e return: 'no writer'] ifFalse: [e pass]]].
[db := space newDatabase: 'acme'.
 db run: [:tx | tx installModule: 'acme_sales'].
 session := db newTransaction semanticSession.
 snapshot := session snapshot.
 schema := (PBEntityReader on: session) schema.
 model := schema model.
 writer := PBEntityWriter on: db newTransaction semanticSession.
 c that: 'every public selector answers the one shared model'
   is: { (PBSemanticStore verifiedModelOf: snapshot) == model.
     (PBSemanticStore memoIn: space registries key: (PBSemanticStore verifiedKeyOf: snapshot) verify: [nil]) == model.
     writer model == model. (space registries verifiedEntries first at: 2) == model. schema entities == (model at: 'entities') }
   equals: #(true true true true true).
 c that: 'the model and its parts are values: a PBValueItemMap for each map, a ValueSequence for each list'
   is: { model class name. (model at: 'module_set') class name. (model at: 'modules') class name.
     schema entities class name. (schema entities at: 'acme.sales.Customer') class name }
   equals: #('PBValueItemMap' 'ValueSequence' 'PBValueItemMap' 'PBValueItemMap' 'PBValueItemMap').
 c that: 'a write into the model or one of its parts is refused (verifiedModelOf:, model, verifiedEntries)'
   is: { refused value: [(PBSemanticStore verifiedModelOf: snapshot) at: 'entities' put: nil].
     refused value: [model removeKey: 'modules'].
     refused value: [(model at: 'module_set') at: 1 put: 'planted'].
     refused value: [(model at: 'modules') at: 'planted' put: nil].
     refused value: [(space registries verifiedEntries first at: 2) at: 'module_set' put: #()] }
   equals: #('refused' 'refused' 'refused' 'refused' 'refused').
 customer := schema entities at: 'acme.sales.Customer'.
 c that: 'a write into the entities, an entity, or a list of the entity is refused (entities)'
   is: { refused value: [schema entities at: 'acme.sales.Customer' put: nil].
     refused value: [customer at: 'meaning' put: 'planted'].
     refused value: [(customer at: 'attributes') at: 1 put: nil].
     refused value: [(customer at: 'key') at: 1 put: 'planted'].
     refused value: [(customer at: 'constraints') add: nil] }
   equals: #('refused' 'refused' 'refused' 'refused' 'refused').
 name := schema element: 'acme.sales.Customer' name: 'name'.
 c that: 'element:name: and lookup:name: answer the model''s element, a value'
   is: { name == ((customer at: 'attributes') detect: [:each | (each at: 'name') = 'name']).
     (schema lookup: 'acme.sales.Customer' name: 'name') == name. name class name }
   equals: #(true true 'PBValueItemMap').
 c that: 'a write into an element or a map it holds is refused (element:name:, lookup:name:)'
   is: { refused value: [name at: 'required' put: false].
     refused value: [(schema lookup: 'acme.sales.Customer' name: 'name') at: 'sensitivity' put: 'public'].
     refused value: [(name at: 'label') at: 'und' put: 'planted'].
     refused value: [name removeKey: 'label' ifAbsent: [nil]] }
   equals: #('refused' 'refused' 'refused' 'refused').
 constraint := (customer at: 'constraints') first.
 c that: 'a write into a constraint, its expression, or its expression tree is refused (at any depth)'
   is: { refused value: [constraint at: 'enforced' put: false].
     refused value: [(constraint at: 'expression') at: 'ast' put: #('const' true)].
     ((constraint at: 'expression') at: 'ast') class name.
     noWriter value: [((constraint at: 'expression') at: 'ast') at: 1 put: 'planted'] }
   equals: #('refused' 'refused' 'PBFrozenList' 'no writer').
 order := schema entities at: 'acme.sales.Order'.
 state := schema element: 'acme.sales.Order' name: 'state'.
 addLine := schema intent: 'acme.sales.Order' name: 'add_line'.
 c that: 'intent:name: answers the model''s intent, a value'
   is: { addLine == ((order at: 'intents') detect: [:each | (each at: 'name') = 'add_line']). addLine class name.
     (addLine at: 'parameters') class name. (addLine at: 'parameters') first class name }
   equals: #(true 'PBValueItemMap' 'ValueSequence' 'ValueSequence').
 c that: 'a write into an intent, its parameters, a parameter pair, or the values of an Enum is refused'
   is: { refused value: [addLine at: 'name' put: 'planted'].
     refused value: [(addLine at: 'parameters') at: 1 put: nil].
     refused value: [(addLine at: 'parameters') first at: 1 put: 'planted'].
     refused value: [(state at: 'values') at: 1 put: 'planted'].
     refused value: [(state at: 'values') addFirst: 'planted'] }
   equals: #('refused' 'refused' 'refused' 'refused' 'refused').
 c that: 'the refusal names the update to use'
   is: ([name at: 'required' put: false] on: ModificationForbidden do: [:e | e return: e messageText])
   equals: 'a PBValueItemMap is a value: at:put: cannot change it; send copy for a PBItemMap of its pairs'.
 c that: 'copy answers a PBItemMap the caller owns and may change, the model unchanged'
   is: { copied := name copy. copied at: 'required' put: false. copied class name. copied at: 'required'.
     name at: 'required' } allButFirst allButFirst
   equals: #('PBItemMap' false true).
 later := PBEntityReader on: db newTransaction semanticSession.
 laterModel := later schema model.
 bytes := PBCatalogModel canonicalBytes: (PBCatalogModel fromAtoms: snapshot).
 c that: 'a later session reads the shared model, unchanged by every refused write: a fresh read''s canonical bytes'
   is: { laterModel == model. (PBCatalogModel canonicalBytes: laterModel) = bytes.
     ((later schema element: 'acme.sales.Customer' name: 'name') at: 'required').
     ((later schema intent: 'acme.sales.Order' name: 'add_line') at: 'name').
     ((later schema element: 'acme.sales.Order' name: 'state') at: 'values') asArray }
   equals: { true. true. true. 'add_line'. #('open' 'confirmed' 'cancelled') }.
 c that: 'the fresh verification answers a value equal to the shared one, and canonical bytes equal to the stored ones'
   is: { fresh := PBSemanticStore freshVerifiedModelOf: snapshot. fresh class name. fresh = model.
     fresh == model. (PBCatalogModel canonicalBytes: fresh) = bytes } allButFirst
   equals: #('PBValueItemMap' true false true).
 kept := PBSemanticStore memoIn: space registries key: nil verify: [PBCatalogModel fromAtoms: snapshot].
 c that: 'memoIn:key:verify: answers a value for a nil key too: its block''s model is never answered as it is'
   is: { kept class name. refused value: [kept at: 'entities' put: nil]. kept = model }
   equals: #('PBValueItemMap' 'refused' true).
 t := db newTransaction.
 [t installModule: 'acme_delivery'.
  pending := PBSemanticStore verifiedModelOf: t semanticSession snapshot.
  attempts := { pending class name. pending == model. (pending at: 'modules') includesKey: 'acme_delivery'.
    refused value: [pending at: 'entities' put: nil].
    refused value: [((pending at: 'entities') at: 'acme.sales.Customer') at: 'meaning' put: 'planted'] }.
  pendingAst := ((((pending at: 'entities') at: 'acme.sales.Customer') at: 'constraints') first at: 'expression') at: 'ast'.
  attempts := attempts , {
    refused value: [((((pending at: 'entities') at: 'acme.sales.Customer') at: 'constraints') first at: 'expression')
      at: 'ast' put: #('const' true)].
    pendingAst class name. (pendingAst at: 2) class name.
    noWriter value: [pendingAst at: 1 put: 'planted'].
    noWriter value: [(pendingAst at: 2) at: 2 put: 'credit_limit'].
    pendingAst = (((((model at: 'entities') at: 'acme.sales.Customer') at: 'constraints') first at: 'expression') at: 'ast').
    ((((((PBSemanticStore verifiedModelOf: t semanticSession snapshot) at: 'entities') at: 'acme.sales.Customer')
      at: 'constraints') first at: 'expression') at: 'ast') printString }]
   ensure: [t abort].
 c that: 'a transaction''s pending model (an install staged) is a value too, down to its expression trees'
   is: attempts equals: { 'PBValueItemMap'. false. true. 'refused'. 'refused'. 'refused'. 'PBFrozenList'. 'PBFrozenList'.
     'no writer'. 'no writer'. true. (((((model at: 'entities') at: 'acme.sales.Customer') at: 'constraints') first
       at: 'expression') at: 'ast') printString }.
 c that: 'the session''s catalog is still a copy the caller owns (a PBItemMap)'
   is: { catalog := session catalog. catalog class name. catalog at: 'planted' put: 1. catalog size > 3.
     (model includesKey: 'planted') } allButFirst
   equals: #('PBItemMap' 1 true false)]
  ensure: [space close].
"A free-form map of a model (its ext) is a value at every depth too."
nested := PBCatalogModel valueOf: (PBItemMap new
  at: 'ext' put: (PBItemMap new at: 'k' put: (PBItemMap new at: 'z' put: (Array with: 1 with: 2); yourself); yourself);
  yourself).
c that: 'valueOf: freezes a free-form map at every depth (an ext map, a map inside it, a list inside that)'
  is: { refused value: [(nested at: 'ext') at: 'k' put: nil].
    refused value: [((nested at: 'ext') at: 'k') at: 'z' put: nil].
    refused value: [(((nested at: 'ext') at: 'k') at: 'z') at: 1 put: 0].
    (((nested at: 'ext') at: 'k') at: 'z') asArray }
  equals: #('refused' 'refused' 'refused' #(1 2)).
c report displayNl.
