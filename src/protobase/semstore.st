"-- semstore.st: PBSemanticStore, the loading rule: a stored semantic catalog verified before anything uses it --

Phase 3 of the rc6 parity programme, Task 11 (spec section 4.4 of proto_db v2.0.0rc6; proto_db/semantic/store.py at
the tag: code_model :97, _trees :196, _checked_stored :209, _plain :242, _field_difference :249, the strength rules
:256-466 (decision D87), _code_difference :469, verified_model :541; session.py _read :187 for a snapshot). A
version's __semanticCatalog is a cache: the composition of the Module items it stores (the code layer) and then of
the statements in force. Before a reader trusts it, the loading rule checks it whole, in rc6's order:

  1. the model itself (PBCatalogModel fromAtoms:, which reads every part and runs check_model);
  2. the stored statements (PBStatements itemsIn:);
  3. the registry of the module list the version lists (aSnapshot registry, built here when the version lists a
     module: a module this process cannot load is refused here, PBNotSupportedError 'Database <db> lists modules
     this process cannot load: ...', decisions P2-2 and P2-3);
  4. no stored catalog: PBNotSupportedError 'The database lists no modules, so it has no semantic catalog', or
     'The database lists the modules [...] and has no semantic catalog; install a module to add it';
  5. the checks that need no code (checkStored:statements:): every expression tree passes check_ast (a refused one
     is PBCorruptionError 'The stored semantic catalog holds an invalid expression: ...'; an operator this revision
     does not implement stays PBNotSupportedError), the stored Module items compose and their composition equals the
     code layer (code_entities, else entities), and that layer composed with the statements in force equals the
     stored model; each failure PBCorruptionError with rc6's text;
  6. the catalog covers the installed list exactly (PBNotSupportedError naming the modules it lacks, or those it
     holds that the database does not list);
  7. each stored Module item (without the install markers) equals the item of the code this process loaded
     (PBCatalogItems moduleItem:in:, compose.py module_contributions). A file that differs only in how strongly it
     holds the data loads as the stored item when it restates either the install's record or the model's strength
     now (D87), and is refused otherwise, naming the path that changes it in the database; any other difference
     is PBValidationError naming the module, the type, the element and the field (R263), never corrected silently.

  PBSemanticStore verifiedModelOf: aSnapshot
      the verified catalog model of the version aSnapshot reads (store.verified_model over session._read). The
      answer is the model PBCatalogModel fromAtoms: read, shared, and a value (PBCatalogModel valueOf:, values
      phases 1-3, Task 13c, decision V-30): each map a PBValueItemMap, each list a ValueSequence, so a caller's
      write into it signals ModificationForbidden; copy answers a PBItemMap to change. A verified model
      is kept in the space, keyed by verifiedKeyOf: (decision P3-18, amending P3-13; proto_db's _VERIFIED), and
      a version of the same key answers it without reading the catalog again; a refusal is never kept (P2-17)
  PBSemanticStore _verifiedEntryOf: aSnapshot
      engine selector: the same, as the memo's entry { key. model. schema or nil } (PBSpaceRegistries; values
      phases 1-3, Task 8): what a session keeps (PBSemanticSession >> _verified), so that it reads the schema
      shared by its key. A version without a key, and a transaction's pending model, answer { nil. model. nil }:
      nothing is shared. The entry is the memo's own Array, read by every session over the key, so no public
      selector answers it (phase 2 review, Important 1)
  PBSemanticStore freshVerifiedModelOf: aSnapshot
      the same verification without the memo, its answer a value too
  PBSemanticStore verifiedKeyOf: aSnapshot
      { catalog record pointer. statements root pointer or nil. module directory. sorted listed names }, or nil
  PBSemanticStore key: aKey matches: anotherKey
      true when both keys name one verification
  PBSemanticStore memoIn: aSpaceRegistries key: aKey verify: aBlock
      the kept model of aKey, else aBlock's as a value (a nil key keeps nothing), kept when it answers
  PBSemanticStore _entryIn: aSpaceRegistries key: aKey verify: aBlock
      engine selector: the same, as the entry kept
  PBSemanticStore verified: aStoredModelOrNil listed: aNames code: aBlock statements: items
      steps 4 to 7 over data: aStoredModelOrNil the model a version stores (nil: none), aNames the installed list
      (an Array of module names, as the version lists them), aBlock answers the code's Module item of a module
      name (called only for the modules of the stored module_set, after steps 4 to 6), items the stored
      statements' items. Answers aStoredModelOrNil
  PBSemanticStore checkStored: aModel statements: items
      step 5 (store._checked_stored): what a reader without the modules' code can still trust
  PBSemanticStore codeModel: aModel
      the code layer of aModel (store.code_model): its parts with entities and enumerations replaced by
      code_entities and code_enumerations when it has them, those two parts left out; shares the items
  PBSemanticStore noCatalog
      'no semantic catalog; install a module to add it' (store.NO_CATALOG)

Every text is rc6's: these refusals name no Python spelling, so rc6_refusal_texts.tsv holds no row for them."

Import from: 'protobase/errors'.
Import from: 'protobase/itemmap'.
Import from: 'protobase/catalogitems'.
Import from: 'protobase/catalogmodel'.
Import from: 'protobase/compose'.
Import from: 'protobase/statements'.

Object subclass: #PBSemanticStore.

"=== constants ======================================================================================="

PBSemanticStore class >> noCatalog
  ^ 'no semantic catalog; install a module to add it'.

"The fields that state how strongly the model holds its data, each group changed as a whole by an audited tighten,
 an accepted relax or a rule_level statement (store.py _STRENGTH_GROUPS, D77, D84)."
PBSemanticStore class >> strengthGroups
  ^ #(#('enforced' 'level') #('required') #('cardinality') #('abstract') #('complete') #('key_enforced')
      #('value_type_enforced') #('atoms_enforced')).

"The levels of a rule, the structural one strongest (_LEVEL_ORDER)."
PBSemanticStore class >> levelOrder
  ^ #('described' 'warned' 'audited' 'structural').

"=== reading a version (session.py _read) ============================================================"

"The verified model of the version aSnapshot. A transaction whose installs write the semantic catalog reads the
 model its commit would write (rc6 session _read: merged_model over its snapshot's catalog and statements, for its
 installed modules, phase 5 Task 8), verified and never memoized (it is the transaction's own); every other version
 reads its stored catalog through the space's memo."
PBSemanticStore class >> verifiedModelOf: aSnapshot
  ^ (self _verifiedEntryOf: aSnapshot) at: 2.

"verifiedModelOf: answered through the memo's entry: { key. model. schema or nil }, the entry the space keeps for
 the version's key; { nil. model. nil } for a transaction's pending model and for a version without a key, which
 the space does not keep (values phases 1-3, Task 8). An engine selector: the kept entry is the memo's own Array."
PBSemanticStore class >> _verifiedEntryOf: aSnapshot
  | merged |
  merged := self _pendingVerifiedModelOf: aSnapshot.
  merged isNil ifFalse: [^ { nil. merged. nil }].
  ^ self _entryIn: aSnapshot database space registries key: (self verifiedKeyOf: aSnapshot)
    verify: [self freshVerifiedModelOf: aSnapshot].

"The verified model the commit of aSnapshot's transaction would write, or nil (a snapshot, a transaction whose
 commit merges no registry root and changes no statement in force, or one whose installs write no catalog and whose
 statements change nothing in force)."
PBSemanticStore class >> _pendingVerifiedModelOf: aSnapshot
  | transaction installState statementState kept model |
  transaction := aSnapshot _transactionOrNil.
  transaction isNil ifTrue: [^ nil].
  installState := transaction _installState.
  statementState := transaction _statementState.
  (installState isPending or: [statementState changes]) ifFalse: [^ nil].
  "A function of the version read and the two immutable pending states: composed and verified once per pending
   state, not at every read of a write (Task 14 fix round 1: a create after an accept read it a dozen times). The
   model is composed from the very states it is kept for (final review F11), never from a second read of them."
  kept := transaction _pendingModelFor: installState items: statementState items.
  kept isNil ifFalse: [^ kept].
  model := self _composePendingModelOf: aSnapshot transaction: transaction installs: installState
    statements: statementState.
  model isNil ifTrue: [^ nil].
  "Kept and answered as a value (PBCatalogModel valueOf:, decision V-30), as every verified model is."
  ^ transaction _keepPendingModel: (PBCatalogModel valueOf: model) for: installState items: statementState items.

"The verified model the commit of aTransaction would write, composed from anInstallState and aStatementState, the
 pending states _pendingVerifiedModelOf: keys it on: the modules listed and the registry they resolve through are
 those of anInstallState (PBTransaction >> _installedNamesIn:, _registryFor:), the pending statements those of
 aStatementState."
PBSemanticStore class >> _composePendingModelOf: aSnapshot transaction: aTransaction installs: anInstallState statements: aStatementState
  | listed stored items merged registry |
  aTransaction _activeState.
  listed := aTransaction _installedNamesIn: anInstallState.
  registry := aTransaction _registryFor: anInstallState.
  stored := PBCatalogModel fromAtoms: aSnapshot.
  "rc6 session _read: the stored statements and this transaction's pending ones (transaction nil, sequence their
   position), so a session reads its own statement changes (phase 5, Task 13)."
  items := (PBStatements itemsIn: aSnapshot) , aStatementState pendingItems.
  (anInstallState isPending and: [listed notEmpty]) ifTrue: [
    merged := self mergedModel: stored registry: registry statements: items.
    merged notNil ifTrue: [
      ^ self verified: merged listed: listed
        code: [:name | PBCatalogItems moduleItem: name in: registry]
        statements: items]].
  (aStatementState changes and: [stored notNil]) ifFalse: [^ nil].
  merged := PBStatements compose: items into: (self codeModel: stored).
  ^ self verified: merged listed: listed
    code: [:name | PBCatalogItems moduleItem: name in: (listed isEmpty ifTrue: [nil] ifFalse: [registry])]
    statements: items.

"verifiedModelOf: without the memo: the version read and verified whole, then made a value (PBCatalogModel
 valueOf:, decision V-30). The loading rule reads the plain model fromAtoms: answers: its comparisons with the
 code's items and with the composition of the stored statements are between plain items, as rc6's."
PBSemanticStore class >> freshVerifiedModelOf: aSnapshot
  | listed stored items registry |
  listed := self listedModulesOf: aSnapshot.
  stored := PBCatalogModel fromAtoms: aSnapshot.
  items := PBStatements itemsIn: aSnapshot.
  registry := listed isEmpty ifTrue: [nil] ifFalse: [aSnapshot registry].
  ^ PBCatalogModel valueOf: (self verified: stored listed: listed
    code: [:name | PBCatalogItems moduleItem: name in: registry]
    statements: items).

"The module names the version aSnapshot reads with (rc6 session _read, listed): the version's list, base first; a
 transaction's session reads with the transaction's installed modules, its own pending installs last (rc6
 _installed_names; phase 5, Task 7)."
PBSemanticStore class >> listedModulesOf: aSnapshot
  | transaction |
  transaction := aSnapshot _transactionOrNil.
  transaction isNil ifFalse: [^ transaction installedModules].
  ^ PBRegistryRoots listedModulesIn: aSnapshot _root objects.

"=== the memo of verified models (decision P3-18; store.py _VERIFIED) ================================="

"The most verified models a space keeps (store.py _VERIFIED_SIZE)."
PBSemanticStore class >> memoSize
  ^ 64.

"What a verification of the version aSnapshot depends on, all of it immutable: { the pointer of its
 __semanticCatalog record. the pointer of its __semanticStatements root, or nil when it has none. the space's module
 directory. the module names the version lists (a transaction's, with its pending installs: listedModulesOf:), sorted
 by code point }, or nil when the version has no key (no
 catalog record, a record or a statements root without a pointer, a root of another type, or a module list that is
 not registry state): it is then verified at every read, as proto_db verifies a model without a key. A stored record
 never changes and its pointer is never reused (decision P2-25), and the module directory a registry is built from
 is fixed for the space's life, so a key names one verification forever. The roots are read as they are, never
 checked here: a malformed one has no key, and the verification refuses it with rc6's text, in rc6's order."
PBSemanticStore class >> verifiedKeyOf: aSnapshot
  | catalog statements names catalogPointer statementsPointer |
  catalog := aSnapshot getRootObject: PBCatalogItems catalogRoot.
  (catalog isNil or: [(PBCatalogItems _is: catalog kindOf: PBSemanticCatalog) not]) ifTrue: [^ nil].
  catalogPointer := catalog pointer.
  catalogPointer isNil ifTrue: [^ nil].
  statements := aSnapshot getRootObject: PBStatements statementsRoot.
  statements isNil
    ifTrue: [statementsPointer := nil]
    ifFalse: [
      (PBCatalogItems _is: statements kindOf: PBDictionary) ifFalse: [^ nil].
      statementsPointer := statements pointer.
      statementsPointer isNil ifTrue: [^ nil]].
  names := [self listedModulesOf: aSnapshot] on: PBCorruptionError do: [:e | e return: nil].
  names isNil ifTrue: [^ nil].
  ^ { catalogPointer. statementsPointer. aSnapshot database space moduleDirectory. PBRegistry _sortByCodePoint: names }.

"True when the keys aKey and anotherKey (verifiedKeyOf:) name one verification: equal pointers, the same module
 directory, equal module lists."
PBSemanticStore class >> key: aKey matches: anotherKey
  ^ (aKey at: 1) = (anotherKey at: 1)
    and: [(aKey at: 2) = (anotherKey at: 2)
    and: [(aKey at: 3) == (anotherKey at: 3)
    and: [(aKey at: 4) asArray = (anotherKey at: 4) asArray]]].

"The model kept in aSpaceRegistries for aKey, else aBlock's verification, kept there when it answers (a refusal
 propagates and keeps nothing, P2-17). A nil key keeps nothing: aBlock runs at every read. The model answered, and
 kept, is a value (PBCatalogModel valueOf:, decision V-30): what aBlock answers is never shared as it is."
PBSemanticStore class >> memoIn: aSpaceRegistries key: aKey verify: aBlock
  ^ (self _entryIn: aSpaceRegistries key: aKey verify: aBlock) at: 2.

"The entry { key. model. schema or nil } kept in aSpaceRegistries for aKey, else the entry of aBlock's
 verification, kept there when it answers (a refusal propagates and keeps nothing, P2-17). A nil key keeps
 nothing: aBlock runs at every read, and the answer is { nil. model. nil }. An engine selector: the kept entry is
 the memo's own Array."
PBSemanticStore class >> _entryIn: aSpaceRegistries key: aKey verify: aBlock
  | found |
  aKey isNil ifTrue: [^ { nil. PBCatalogModel valueOf: aBlock value. nil }].
  found := aSpaceRegistries _verifiedEntryAt: aKey.
  found isNil ifFalse: [^ found].
  ^ aSpaceRegistries _keepVerified: (PBCatalogModel valueOf: aBlock value) schema: nil at: aKey.

"=== the loading rule (verified_model) ==============================================================="

PBSemanticStore class >> verified: aStoredModel listed: aNames code: aBlock statements: items
  | moduleSet lacking extra |
  aStoredModel isNil ifTrue: [
    aNames isEmpty ifTrue: [
      ^ PBNotSupportedError signal: 'The database lists no modules, so it has no semantic catalog'].
    ^ PBNotSupportedError signal: 'The database lists the modules ' , (self repr: aNames asArray) , ' and has '
      , self noCatalog].
  self checkStored: aStoredModel statements: (items isNil ifTrue: [#()] ifFalse: [items]).
  moduleSet := (aStoredModel at: 'module_set') asArray.
  lacking := _PBNames sorted: (aNames asArray reject: [:name | moduleSet includes: name]) asSet asArray.
  lacking isEmpty ifFalse: [
    ^ PBNotSupportedError signal: 'The semantic catalog does not hold the contributions of the installed module(s) '
      , (self repr: lacking) , ' (installed by a writer without the semantic layer); install a module to add them'].
  extra := _PBNames sorted: (moduleSet reject: [:name | aNames asArray includes: name]) asSet asArray.
  extra isEmpty ifFalse: [
    ^ PBNotSupportedError signal: 'The semantic catalog holds the contributions of module(s) the database does not list '
      , (self repr: extra) , '; its semantic model is not supported until those modules are installed'].
  moduleSet do: [:name |
    | storedItem codeItem |
    storedItem := PBCatalogItems plain: (PBCatalogItems withoutInstallMarkers: ((aStoredModel at: 'modules') at: name)).
    codeItem := PBCatalogItems plain: (aBlock value: name).
    ((self _equal: storedItem to: codeItem) not
        and: [self _equal: (self withoutStrength: storedItem) to: (self withoutStrength: codeItem)])
      ifTrue: [
        | refusal |
        refusal := self strengthRefusal: storedItem code: codeItem model: aStoredModel.
        refusal isNil ifFalse: [^ PBValidationError signal: refusal].
        codeItem := self codeAsStored: storedItem code: codeItem model: aStoredModel].
    (self _equal: storedItem to: codeItem) ifFalse: [
      | shape |
      shape := { self withoutStrength: storedItem. self withoutStrength: codeItem }.
      (self _equal: shape first to: shape last) ifTrue: [shape := { storedItem. codeItem }].
      ^ PBValidationError signal: 'The code of the installed modules differs from the stored semantic catalog: '
        , (self codeDifference: name stored: shape first code: shape last)
        , '.  The code is never applied over a stored catalog silently; module evolution is designed, not built']].
  ^ aStoredModel.

"=== the checks that need no code (_checked_stored) ================================================="

PBSemanticStore class >> checkStored: aModel statements: items
  | recomposed code recomposedCode composed |
  (self treesOf: aModel) do: [:tree |
    [PBExpressionText check: tree] on: PBValidationError do: [:e |
      ^ PBCorruptionError signal: 'The stored semantic catalog holds an invalid expression: ' , e messageText]].
  recomposed := [PBComposition composeModules: (aModel at: 'modules')] on: PBValidationError do: [:e |
    ^ PBCorruptionError signal: 'The stored semantic catalog''s contributions do not compose: ' , e messageText].
  code := self codeModel: aModel.
  recomposedCode := PBItemMap new.
  (PBItemMap keysOf: code) do: [:key |
    key = 'enumerations' ifFalse: [
      recomposedCode at: key put: (key = 'entities' ifTrue: [recomposed at: 'entities'] ifFalse: [code at: key])]].
  (recomposed includesKey: 'enumerations') ifTrue: [recomposedCode at: 'enumerations' put: (recomposed at: 'enumerations')].
  (PBCatalogModel canonicalBytes: recomposedCode) = (PBCatalogModel canonicalBytes: code) ifFalse: [
    | names different |
    names := Set new.
    names addAll: (code at: 'entities') keys; addAll: (recomposed at: 'entities') keys.
    different := _PBNames sorted: (names asArray select: [:name |
      (self _equal: ((code at: 'entities') at: name ifAbsent: [nil])
        to: ((recomposed at: 'entities') at: name ifAbsent: [nil])) not]).
    ^ PBCorruptionError signal: 'The stored semantic catalog''s entities or enumerations are not the composition '
      , 'of its modules (the entities differ for ' , (self repr: different) , ')'].
  composed := [PBStatements compose: items into: code] on: PBValidationError do: [:e |
    ^ PBCorruptionError signal: 'The stored statements in force do not compose over the semantic catalog: '
      , e messageText].
  (PBCatalogModel canonicalBytes: composed) = (PBCatalogModel canonicalBytes: aModel) ifFalse: [
    ^ PBCorruptionError signal: 'The stored semantic catalog''s entities are not the composition of its code '
      , 'layer and the stored statements in force'].
  ^ aModel.

"Every expression tree (the ast of an Expression item) in aValue, in the order rc6's stack walk finds them (_trees:
 the last child of a node first; default, examples and ext hold canonical values, never expressions)."
PBSemanticStore class >> treesOf: aValue
  | out stack |
  out := OrderedCollection new.
  stack := OrderedCollection with: aValue.
  [stack isEmpty] whileFalse: [
    | item |
    item := stack removeLast.
    (PBStatements _isMap: item)
      ifTrue: [
        (PBItemMap keysOf: item) do: [:key |
          key = 'ast'
            ifTrue: [out add: (item at: key)]
            ifFalse: [(#('default' 'examples' 'ext') includes: key) ifFalse: [stack addLast: (item at: key)]]]]
      ifFalse: [(PBStatements _isSequence: item) ifTrue: [stack addAll: item asArray]]].
  ^ out asArray.

PBSemanticStore class >> codeModel: aModel
  | out |
  out := PBItemMap new.
  (PBItemMap keysOf: aModel) do: [:key |
    (#('code_entities' 'code_enumerations') includes: key) ifFalse: [out at: key put: (aModel at: key)]].
  out at: 'entities' put: (aModel at: 'code_entities' ifAbsent: [aModel at: 'entities']).
  (aModel includesKey: 'enumerations') ifTrue: [
    out at: 'enumerations' put: (aModel at: 'code_enumerations' ifAbsent: [aModel at: 'enumerations'])].
  ^ out.

"=== the strength of a stored model (D87) ============================================================"

"anItem (a plain Module item) without the fields of strengthGroups in its types, elements and enumerations: what a
 module file must state exactly as its install stored it (_without_strength)."
PBSemanticStore class >> withoutStrength: anItem
  | fields strip out |
  fields := Set new.
  self strengthGroups do: [:group | fields addAll: group].
  strip := [:part |
    | kept |
    kept := PBItemMap new.
    (PBItemMap keysOf: part) do: [:k | (fields includes: k) ifFalse: [kept at: k put: (part at: k)]].
    kept].
  out := PBItemMap new.
  (PBItemMap keysOf: anItem) do: [:k |
    (#('extensions' 'enumerations') includes: k) ifFalse: [out at: k put: (anItem at: k)]].
  out at: 'extensions' put: ((anItem at: 'extensions' ifAbsent: [#()]) asArray collect: [:x |
    | extension entity |
    extension := PBItemMap new.
    (PBItemMap keysOf: x) do: [:k | (#('entity' 'elements') includes: k) ifFalse: [extension at: k put: (x at: k)]].
    entity := strip value: (x at: 'entity' ifAbsent: [PBItemMap new]).
    entity isEmpty ifFalse: [extension at: 'entity' put: entity].
    (x includesKey: 'elements') ifTrue: [
      extension at: 'elements' put: ((x at: 'elements') asArray collect: [:e | strip value: e])].
    extension]).
  out at: 'enumerations' put: ((anItem at: 'enumerations' ifAbsent: [#()]) asArray collect: [:e | strip value: e]).
  ^ out.

"The element of the composed type anExtends of aModel that the Module item element anElement composed into (same
 name, same kind of element), or nil (_held_element)."
PBSemanticStore class >> _heldElement: aModel type: anExtends element: anElement
  | entity kind |
  entity := (aModel at: 'entities') at: anExtends ifAbsent: [^ nil].
  kind := PBComposition elementType: anElement.
  (PBItemMap keysOf: entity) do: [:key |
    | collection |
    collection := entity at: key.
    (PBStatements _isSequence: collection) ifTrue: [
      collection asArray do: [:held |
        ((PBStatements _isMap: held) and: [
            (held at: 'name' ifAbsent: [nil]) = (anElement at: 'name') and: [(PBComposition elementType: held) = kind]])
          ifTrue: [^ held]]]].
  ^ nil.

"{ subject. stored part. code part. held part } for each element, type and enumeration both Module items declare
 (_strength_pairs): extensions paired by position and type, elements and enumerations by name."
PBSemanticStore class >> _strengthPairs: aStoredItem code: aCodeItem model: aModel
  | out storedExt codeExt storedEnums |
  out := OrderedCollection new.
  storedExt := (aStoredItem at: 'extensions' ifAbsent: [#()]) asArray.
  codeExt := (aCodeItem at: 'extensions' ifAbsent: [#()]) asArray.
  1 to: (storedExt size min: codeExt size) do: [:i |
    | s c extends sElements |
    s := storedExt at: i.
    c := codeExt at: i.
    (s at: 'extends' ifAbsent: [nil]) = (c at: 'extends' ifAbsent: [nil]) ifTrue: [
      extends := c at: 'extends'.
      out add: { extends. s at: 'entity' ifAbsent: [PBItemMap new]. c at: 'entity' ifAbsent: [PBItemMap new].
        (aModel at: 'entities') at: extends ifAbsent: [nil] }.
      sElements := Dictionary new.
      (s at: 'elements' ifAbsent: [#()]) do: [:e | sElements at: (e at: 'name') put: e].
      (c at: 'elements' ifAbsent: [#()]) do: [:element |
        (sElements includesKey: (element at: 'name')) ifTrue: [
          out add: { extends , '.' , (element at: 'name'). sElements at: (element at: 'name'). element.
            self _heldElement: aModel type: extends element: element }]]]].
  storedEnums := Dictionary new.
  (aStoredItem at: 'enumerations' ifAbsent: [#()]) do: [:e | storedEnums at: (e at: 'name') put: e].
  (aCodeItem at: 'enumerations' ifAbsent: [#()]) do: [:enumeration |
    (storedEnums includesKey: (enumeration at: 'name')) ifTrue: [
      out add: { 'the enumeration ' , (enumeration at: 'name'). storedEnums at: (enumeration at: 'name'). enumeration.
        (aModel at: 'enumerations' ifAbsent: [PBItemMap new]) at: (enumeration at: 'name') ifAbsent: [nil] }]].
  ^ out asArray.

"How aPart states the strength group aGroup: an Array of { present. value } pairs, one per field (_group; absent is
 told from a stored nil by the first of each pair)."
PBSemanticStore class >> _group: aPart of: aGroup
  ^ aGroup collect: [:field | { aPart includesKey: field. aPart at: field ifAbsent: [nil] }].

PBSemanticStore class >> _sameGroup: aPart as: anotherPart of: aGroup
  ^ self _equal: (self _group: aPart of: aGroup) to: (self _group: anotherPart of: aGroup).

"aCodeItem with every strength group that restates what aModel holds now given back as aStoredItem states it
 (_code_as_stored): a module file that restates a promoted level, or a relaxed one, loads as its install's file."
PBSemanticStore class >> codeAsStored: aStoredItem code: aCodeItem model: aModel
  | out storedExt outExt storedEnums |
  out := PBCatalogItems copy: aCodeItem.
  storedExt := (aStoredItem at: 'extensions' ifAbsent: [#()]) asArray.
  outExt := (out at: 'extensions' ifAbsent: [#()]) asArray.
  1 to: (storedExt size min: outExt size) do: [:i |
    | s c heldEntity sElements |
    s := storedExt at: i.
    c := outExt at: i.
    (s at: 'extends' ifAbsent: [nil]) = (c at: 'extends' ifAbsent: [nil]) ifTrue: [
      heldEntity := (aModel at: 'entities') at: (c at: 'extends') ifAbsent: [nil].
      ((c includesKey: 'entity') or: [s includesKey: 'entity']) ifTrue: [
        | entity |
        entity := self _asStored: (s at: 'entity' ifAbsent: [PBItemMap new])
          code: (c at: 'entity' ifAbsent: [PBItemMap new]) held: heldEntity.
        (entity isEmpty not or: [s includesKey: 'entity'])
          ifTrue: [c at: 'entity' put: entity]
          ifFalse: [c removeKey: 'entity' ifAbsent: [nil]]].
      sElements := Dictionary new.
      (s at: 'elements' ifAbsent: [#()]) do: [:e | sElements at: (e at: 'name') put: e].
      (c includesKey: 'elements') ifTrue: [
        c at: 'elements' put: ((c at: 'elements') asArray collect: [:e |
          (sElements includesKey: (e at: 'name'))
            ifTrue: [self _asStored: (sElements at: (e at: 'name')) code: e
              held: (self _heldElement: aModel type: (c at: 'extends') element: e)]
            ifFalse: [e]])]]].
  storedEnums := Dictionary new.
  (aStoredItem at: 'enumerations' ifAbsent: [#()]) do: [:e | storedEnums at: (e at: 'name') put: e].
  (out includesKey: 'enumerations') ifTrue: [
    out at: 'enumerations' put: ((out at: 'enumerations') asArray collect: [:e |
      (storedEnums includesKey: (e at: 'name'))
        ifTrue: [self _asStored: (storedEnums at: (e at: 'name')) code: e
          held: ((aModel at: 'enumerations' ifAbsent: [PBItemMap new]) at: (e at: 'name') ifAbsent: [nil])]
        ifFalse: [e]])].
  ^ out.

"aCode with each strength group that differs from aStored and states what aHeld holds given aStored's value
 (_as_stored)."
PBSemanticStore class >> _asStored: aStored code: aCode held: aHeld
  | out |
  aHeld isNil ifTrue: [^ aCode].
  out := PBItemMap new.
  (PBItemMap keysOf: aCode) do: [:k | out at: k put: (aCode at: k)].
  self strengthGroups do: [:group |
    ((self _sameGroup: aCode as: aStored of: group) not and: [self _sameGroup: aCode as: aHeld of: group]) ifTrue: [
      group do: [:field |
        out removeKey: field ifAbsent: [nil].
        (aStored includesKey: field) ifTrue: [out at: field put: (aStored at: field)]]]].
  ^ out.

"How aPart states the strength group aGroup, in words (_strength)."
PBSemanticStore class >> _strength: aGroup of: aPart
  | field |
  (aGroup = #('enforced' 'level') and: [aPart includesKey: 'scope']) ifTrue: [
    ^ 'at level ' , (self repr: (PBComposition effectiveLevel: aPart))].
  aGroup = #('required') ifTrue: [
    ^ (self _truthy: (aPart at: 'required' ifAbsent: [nil])) ifTrue: ['required'] ifFalse: ['optional']].
  field := aGroup first.
  field = 'enforced' ifTrue: [
    ^ (self _truthy: (aPart at: 'enforced' ifAbsent: [nil])) ifTrue: ['enforced'] ifFalse: ['described']].
  field = 'cardinality' ifTrue: [^ 'with cardinality ' , (self repr: (aPart at: 'cardinality' ifAbsent: [nil]))].
  ^ (self _truthy: (aPart at: field ifAbsent: [nil])) ifTrue: [field] ifFalse: ['not ' , field].

"1 when aCode states the group stricter than aHeld, -1 looser, 0 when they cannot be ordered (_direction)."
PBSemanticStore class >> _direction: aGroup code: aCode held: aHeld
  (aGroup = #('enforced' 'level') and: [aCode includesKey: 'scope']) ifTrue: [
    ^ ((self levelOrder indexOf: (PBComposition effectiveLevel: aCode))
      > (self levelOrder indexOf: (PBComposition effectiveLevel: aHeld))) ifTrue: [1] ifFalse: [-1]].
  aGroup = #('cardinality') ifTrue: [^ 0].
  ^ (self _truthy: (aCode at: aGroup first ifAbsent: [nil])) ifTrue: [1] ifFalse: [-1].

"The effective levels of aParts (rule items) when aGroup is a rule's level, else nil (_rule_levels)."
PBSemanticStore class >> _ruleLevels: aGroup parts: aParts
  (aGroup = #('enforced' 'level') and: [aParts allSatisfy: [:part | part includesKey: 'scope']]) ifFalse: [^ nil].
  ^ aParts collect: [:part | PBComposition effectiveLevel: part].

"How the database comes to hold aSubject as aCode states it, from aHeld: what a person does, named (_strength_path).
 The texts are rc6's, Python spellings included: the operations they name are the semantic writes."
PBSemanticStore class >> _strengthPath: aGroup subject: aSubject code: aCode held: aHeld direction: anInteger
  | levels |
  levels := self _ruleLevels: aGroup parts: { aCode. aHeld }.
  levels isNil ifFalse: [
    | stated holds |
    stated := levels first.
    holds := levels last.
    (stated ~= 'structural' and: [holds ~= 'structural']) ifTrue: [
      ^ 'accept a ''rule_level'' statement of ' , aSubject , ' (propose("rule_level", ' , (self repr: aSubject) , ', '
        , (self repr: stated) , ') and accept), which records who changed it and why'].
    holds = 'structural' ifTrue: [
      ^ 'accept a ''relax'' migration of ' , aSubject , ' to level ' , (self repr: stated)
        , ' (declare_migration("relax", ...) and accept), which records who loosened it and why']].
  anInteger < 0 ifTrue: [
    ^ 'accept a ''relax'' migration of ' , aSubject , ' (declare_migration("relax", ...) and accept), which '
      , 'records who loosened it and why'].
  ^ 'promote it (promote(' , (self repr: aSubject) , ', reason=...), audited over the stored data)'.

"The refusal of a module file that states the strength of an element as neither its install stored it nor the
 composed aModel holds it now, or nil (_strength_refusal, D87)."
PBSemanticStore class >> strengthRefusal: aStoredItem code: aCodeItem model: aModel
  (self _strengthPairs: aStoredItem code: aCodeItem model: aModel) do: [:pair |
    | subject stored code held |
    subject := pair at: 1.
    stored := pair at: 2.
    code := pair at: 3.
    held := pair at: 4.
    held isNil ifFalse: [
      self strengthGroups do: [:group |
        ((self _sameGroup: code as: stored of: group) or: [self _sameGroup: code as: held of: group]) ifFalse: [
          | stated holds installed since either direction path levels |
          stated := self _strength: group of: code.
          holds := self _strength: group of: held.
          installed := self _strength: group of: stored.
          since := installed = holds ifTrue: [''] ifFalse: ['; its install stored it ' , installed].
          either := installed = holds
            ifTrue: [holds]
            ifFalse: [holds , ' or ' , installed , ' (as its install stored it)'].
          direction := self _direction: group code: code held: held.
          path := self _strengthPath: group subject: subject code: code held: held direction: direction.
          levels := self _ruleLevels: group parts: { code. held. stored }.
          (levels notNil and: [(levels at: 3) ~= (levels at: 2)]) ifTrue: [
            | low high at |
            low := (self levelOrder indexOf: (levels at: 2)) min: (self levelOrder indexOf: (levels at: 3)).
            high := (self levelOrder indexOf: (levels at: 2)) max: (self levelOrder indexOf: (levels at: 3)).
            at := self levelOrder indexOf: (levels at: 1).
            (low < at and: [at < high]) ifTrue: [
              ^ 'The module file declares ' , subject , ' ' , stated , ', which is neither how its install stored '
                , 'it (' , installed , ') nor how the stored model holds it now (' , holds , ').  A module file '
                , 'restates one of these two exactly: the install''s record (the file as it was installed, '
                , 'which loads as the model holds it now) or the model''s level now.  A level between '
                , 'them would be a change of the model that no promotion, relaxation or statement made: '
                , 'declare it ' , holds , ' or ' , installed , '; to hold it ' , stated , ', ' , path
                , ', and then the file may declare it.']].
          direction < 0 ifTrue: [
            ^ 'The module file declares ' , subject , ' ' , stated , ', looser than the stored model, which holds it '
              , holds , since , '.  A module file never weakens the stored model: declare it ' , either , '; to '
              , 'loosen the model, ' , path , ', and then the file may declare it.'].
          direction > 0 ifTrue: [
            (levels notNil and: [((levels copyFrom: 1 to: 2) includes: 'structural') not]) ifTrue: [
              ^ 'The module file declares ' , subject , ' ' , stated , ', stricter than the stored model, which '
                , 'holds it ' , holds , since , '.  A rule''s level is the model''s, changed in the database: '
                , 'declare it ' , either , '; to hold it ' , stated , ', ' , path , ', and then the file may declare it.'].
            ^ 'The module file declares ' , subject , ' ' , stated , ', stricter than the stored model, which holds it '
              , holds , since , '.  Nothing stricter takes effect over stored data without an audit: declare '
              , 'it ' , either , ', or ' , path , ', and then the file may declare it.'].
          ^ 'The module file declares ' , subject , ' ' , stated , ', while the stored model holds it ' , holds , since
            , '.  A module file states the shape of the model, not a new strength: declare it ' , either , ', or '
            , 'change it in the database (promote, audited, or an accepted ''relax'' migration), and then the '
            , 'file may declare it.']]]].
  ^ nil.

"=== where a stored Module item differs from the code's (R263) ======================================="

"{ field. stored value. code value } of the first field (in code-point order, elements left out) whose values
 differ in aStored and aCode, or nil (_field_difference)."
PBSemanticStore class >> _fieldDifference: aStored code: aCode
  | names |
  names := Set new.
  names addAll: (PBItemMap keysOf: aStored); addAll: (PBItemMap keysOf: aCode).
  (_PBNames sorted: names asArray) do: [:field |
    (field ~= 'elements' and: [
        (self _equal: (aStored at: field ifAbsent: [nil]) to: (aCode at: field ifAbsent: [nil])) not])
      ifTrue: [^ { field. aStored at: field ifAbsent: [nil]. aCode at: field ifAbsent: [nil] }]].
  ^ nil.

PBSemanticStore class >> _without: aKey in: aMap
  | out |
  out := PBItemMap new.
  (PBItemMap keysOf: aMap) do: [:k | k = aKey ifFalse: [out at: k put: (aMap at: k)]].
  ^ out.

PBSemanticStore class >> _differs: aFound
  ^ 'field ' , (self repr: (aFound at: 1)) , ': stored ' , (self repr: (aFound at: 2)) , ', code ' , (self repr: (aFound at: 3)).

"Where the stored Module item aStored of the module aName first differs from the code's aCode (_code_difference)."
PBSemanticStore class >> codeDifference: aName stored: aStored code: aCode
  | found storedExt codeExt |
  found := self _fieldDifference: (self _without: 'extensions' in: aStored) code: (self _without: 'extensions' in: aCode).
  found isNil ifFalse: [^ 'module ' , (self repr: aName) , ', ' , (self _differs: found)].
  storedExt := (aStored at: 'extensions' ifAbsent: [#()]) asArray.
  codeExt := (aCode at: 'extensions' ifAbsent: [#()]) asArray.
  1 to: (storedExt size max: codeExt size) do: [:i |
    | s c where sElements cElements names |
    (i > storedExt size or: [i > codeExt size]) ifTrue: [
      | extra side |
      extra := i > storedExt size ifTrue: [codeExt at: i] ifFalse: [storedExt at: i].
      side := i > storedExt size ifTrue: ['the code declares'] ifFalse: ['the stored catalog holds'].
      ^ 'module ' , (self repr: aName) , ', type ' , (self repr: (extra at: 'extends')) , ': ' , side
        , ' an extension the other lacks'].
    s := storedExt at: i.
    c := codeExt at: i.
    where := 'module ' , (self repr: aName) , ', type ' , (self repr: (c at: 'extends')).
    found := self _fieldDifference: s code: c.
    found isNil ifFalse: [^ where , ', ' , (self _differs: found)].
    sElements := PBItemMap new.
    (s at: 'elements' ifAbsent: [#()]) do: [:e | sElements at: (e at: 'name') put: e].
    cElements := PBItemMap new.
    (c at: 'elements' ifAbsent: [#()]) do: [:e | cElements at: (e at: 'name') put: e].
    names := OrderedCollection withAll: (PBItemMap keysOf: sElements).
    (PBItemMap keysOf: cElements) do: [:n | (sElements includesKey: n) ifFalse: [names add: n]].
    names do: [:name |
      ((cElements includesKey: name) and: [sElements includesKey: name]) ifFalse: [
        ^ where , ', element ' , (self repr: name) , ': declared by '
          , ((cElements includesKey: name) ifTrue: ['only the code'] ifFalse: ['only the stored catalog'])].
      found := self _fieldDifference: (sElements at: name) code: (cElements at: name).
      found isNil ifFalse: [^ where , ', element ' , (self repr: name) , ', ' , (self _differs: found)]].
    (self _equal: ((s at: 'elements' ifAbsent: [#()]) asArray collect: [:e | e at: 'name'])
        to: ((c at: 'elements' ifAbsent: [#()]) asArray collect: [:e | e at: 'name'])) ifFalse: [
      ^ where , ': the elements are declared in another order']].
  ^ 'module ' , (self repr: aName).

"=== helpers ========================================================================================="

"Python's a == b over plain items (maps whatever their key order)."
PBSemanticStore class >> _equal: a to: b
  ^ PBStatements _pyEqual: a to: b.

PBSemanticStore class >> _truthy: aValue
  ^ (PBCatalogModel _isFalsy: aValue) not.

PBSemanticStore class >> repr: aValue
  ^ PBCatalogModel repr: aValue.

"=== the writer's composition (store.py merged_model :107, _with_statements :150; phase 5, Task 8) ===================

 What an install writes: the stored Module items kept as stored, plus the contributions of the modules they lack
 (PBCatalogItems moduleItem:in:, marked by PBComposition markEnforcing:relationships:), the entities composed from
 the merged items and then from the statements in force. Its refusals are rc6's, in rc6's order: the composition's
 (PBValidationError, R282 among them), E3's reused names (PBMigrations reusedNames:modules:model:), D103's concept
 names, reused enumeration names, D84's stricter-on-stored, the writer's check_enforceable (PBNotSupportedError),
 a disagreement with a data extension in force (PBDataLayerRefusal), a stored statement that does not compose
 (PBCorruptionError) and D90's kind check of what the install adds. Engine code over catalog items and compiled
 declarations: no module author's code runs (the declarations were compiled outside the root), so the commit runs
 it again under the space root over the catalog current then (P5-6)."

"has_contributions: whether some module of aRegistry makes a semantic declaration."
PBSemanticStore class >> hasContributions: aRegistry
  ^ aRegistry extensions anySatisfy: [:link | PBCatalogItems _isSemantic: link].

"merged_model: the catalog model to store for the module list of aRegistry over the stored model aStoredOrNil, with the
 statement items items (nil: none) composed over it; nil when nothing changes (every listed module has a stored
 Module item), and when there is no stored catalog and no module contributes anything."
PBSemanticStore class >> mergedModel: aStoredOrNil registry: aRegistry statements: items
  ^ self mergedModel: aStoredOrNil names: aRegistry key
    code: [:name | PBCatalogItems moduleItem: name in: aRegistry]
    contributes: [self hasContributions: aRegistry]
    statements: items.

"mergedModel:registry:statements: over the module names aNames, the Module item of a name the stored model lacks
 answered by aCodeBlock (a plain item, copied here before it is marked) and whether some listed module contributes
 by aContributesBlock (asked only when there is no stored model). Engine code over plain items: the commit runs it
 under the space root with the items its install computed outside the root (PBSemanticCommit), so no module
 declaration is sent a message there."
PBSemanticStore class >> mergedModel: aStoredOrNil names: aNames code: aCodeBlock contributes: aContributesBlock statements: items
  | names modules added relationships model composed |
  names := aNames asArray.
  aStoredOrNil isNil
    ifTrue: [
      aContributesBlock value ifFalse: [^ nil].
      modules := PBItemMap new]
    ifFalse: [
      modules := PBItemMap new.
      (PBItemMap keysOf: (aStoredOrNil at: 'modules')) do: [:name |
        modules at: name put: ((aStoredOrNil at: 'modules') at: name)].
      (names allSatisfy: [:name | modules includesKey: name]) ifTrue: [^ nil]].
  added := PBItemMap new.
  names do: [:name |
    (modules includesKey: name) ifFalse: [added at: name put: (PBCatalogItems copy: (aCodeBlock value: name))]].
  relationships := Set new.
  aStoredOrNil isNil ifFalse: [
    (aStoredOrNil at: 'entities') keysAndValuesDo: [:typeName :entity |
      (entity includesKey: 'roles') ifTrue: [relationships add: typeName]]].
  added keysAndValuesDo: [:name :item |
    ((item at: 'extensions' ifAbsent: [#()]) ifNil: [#()]) asArray do: [:extension |
      ((extension at: 'entity' ifAbsent: [PBItemMap new]) at: 'kind' ifAbsent: [nil]) = 'relationship'
        ifTrue: [relationships add: (extension at: 'extends')]]].
  added keysAndValuesDo: [:name :item |
    modules at: name put: (PBComposition markEnforcing: item relationships: relationships)].
  model := PBComposition composeModules: modules.
  aStoredOrNil isNil ifFalse: [
    PBMigrations reusedNames: (aStoredOrNil at: 'entities') modules: added model: model.
    PBMigrations conceptNames: (self _withStatements: aStoredOrNil statements: items) modules: added model: model.
    PBMigrations reusedEnumerationNames: (aStoredOrNil at: 'entities') model: model.
    PBMigrations stricterOnStored: aStoredOrNil model: model].
  PBConstraints checkEnforceable: (model at: 'entities').
  (aStoredOrNil notNil and: [aStoredOrNil includesKey: 'ext']) ifTrue: [
    model at: 'ext' put: (PBCatalogItems copy: (aStoredOrNil at: 'ext'))].
  composed := [PBStatements compose: (items ifNil: [#()]) into: model]
    on: PBValidationError do: [:e |
      (e isKindOf: PBDataLayerRefusal) ifTrue: [e pass].
      ^ PBCorruptionError signal: 'The stored statements in force do not compose over the semantic catalog: '
        , e messageText].
  PBConstraints checkExpressions: (composed at: 'entities') modules: added keys asArray.
  ^ composed.

"_with_statements: the entities of the stored model's code layer composed with items (the stored entities when items
 is empty, or when that composition refuses: the install's own composition states it)."
PBSemanticStore class >> _withStatements: aStored statements: items
  (items isNil or: [items isEmpty]) ifTrue: [^ aStored at: 'entities'].
  ^ [(PBStatements compose: items into: (self codeModel: aStored)) at: 'entities']
    on: PBValidationError do: [:e | e return: (aStored at: 'entities')].
