"protoBaseST: the semantic catalog an install writes (plan phase 5, Task 8; pre-flight F1, F9, F10, F13; decision
 P5-30).

 proto_db v2.0.0rc6 transactions.py:3694 install_module (its semantic part, :3757-3790), :4136
 _merged_semantic_catalog; semantic/store.py:107 merged_model, :166 merged_semantic_catalog, model.py:468 to_atoms;
 semantic/migrations.py:829 check_installed, :1121 audit_install.

  PBSemanticCommit prepareInstall: aTransaction registry: aRegistryOrNil stored: aStoredOrNil
      At the installModule: call (F9): in the caller, outside every lock, before anything of the install is staged.
      The composition the install's commit would write (PBSemanticStore mergedModel:registry:statements: over the
      catalog and the statements of the transaction's snapshot, every catalog check rc6 runs there included) and,
      over a stored catalog, the audit of what it adds to stored types (PBMigrations auditInstall:stored:model:,
      whose cells become preconditions of the commit). Answers a _PBPreparedInstall: the Module item of every
      module of the list, computed here from the module declarations (so the commit never sends a declaration a
      message under the root), and, when the install writes the catalog (rc6 merged_model answers a model; rc6's
      _semantic_pending), the model and its record; nil when aRegistryOrNil is nil (the install builds no
      registry). A refusal signals here, so nothing of the install stays pending. aRegistryOrNil is the registry
      of the list the install validated, aStoredOrNil the catalog model of the snapshot (PBCatalogModel
      fromAtoms:), which installModule: has already read: the selector takes them rather than reading them again
      (decision P5-30).
  PBSemanticCommit mergeCatalogUnderRoot: aCurrentObjects with: aPreparedOrNil names: aNames
      The one under-root entry point of the semantic catalog (F13): engine code only. The __semanticCatalog record
      to publish for the committed module list aNames over the catalog and the statements of
      aCurrentObjects, the root map current at publication, never through the read set: the prepared record when
      nothing it was composed from changed (the catalog record and the statements root are the snapshot's, and the
      committed list is the prepared one), else the composition again over what is current (rc6 recomposes every
      time: the result is the same function of the same inputs). nil when nothing changes. The Module items of the
      modules the current catalog lacks are the ones computed outside the root for the committed list: the call's,
      or, when the committed list is another (a concurrent commit installed modules), the commit's: the merge
      signals _PBModuleItemsNeeded, and the commit computes them from the declarations outside the root and runs its
      lock step again, as rc6's _commit_registry imports and reruns (decision P5-30). A recomposition that adds to a
      stored type what the call's audit did not read is a retryable PBConflictError (decision P5-31, stricter than
      rc6). Its refusals are merged_model's, which the commit turns into the error of the union
      (PBTransaction >> _unionConflict:error:).
      Task 13 extends it with the transaction's statements; no other under-root composition exists.
  PBSemanticCommit checkInstalled: aTransaction model: aModel touched: anArray reader: aReader
      rc6 check_installed (F1): at commit, the entities the commit writes against what the transaction's installs
      add, an added invariant evaluated through aReader (PBMigrations checkInstalled:model:touched:reader:), called
      by PBConstraints checkCommit:.

 A concurrently changed catalog is never lost: the merge runs over the catalog current at publication, adds the
 Module items it lacks for the committed list and recomposes, so two concurrent installs publish the union
 (test_semantic_install_concurrency), and a list is never published that the catalog does not cover."

Import from: 'protobase/errors'.
Import from: 'protobase/catalogmodel'.
Import from: 'protobase/statements'.
Import from: 'protobase/semstore'.
Import from: 'protobase/migrations'.

Object subclass: #PBSemanticCommit.

"=== _PBPreparedInstall ==========================================================="

"What an install prepared at its call: immutable.
  names            the module list it was composed for, an Array (the registry's key)
  items            module name -> its Module item (plain, read only), for every module of names
  catalogToken     PBTokens of the snapshot's __semanticCatalog (PBTxState missing when absent)
  statementsToken  PBTokens of the snapshot's __semanticStatements
  model            the composed model (a PBItemMap), read only; nil when the install writes no catalog
  atoms            the PBSemanticCatalog record to write, unsaved (PBCatalogModel toAtoms:); nil with model
  covered          the findings of the call's audit (PBMigrations installFindings:model:), an Array of texts
  merged           nil, or { a committed list. its Module items }, computed by the commit outside the root"
Object subclass: #_PBPreparedInstall instanceVariableNames: 'names items catalogToken statementsToken model atoms covered merged'.

_PBPreparedInstall class >> names: anArray items: aMap catalogToken: aToken statementsToken: anotherToken model: aModel atoms: aRecord covered: aCovered
  ^ self basicNew _setNames: anArray items: aMap catalogToken: aToken statementsToken: anotherToken model: aModel
    atoms: aRecord covered: aCovered merged: nil.

"What an install that prepared nothing at its call (its list built no registry) holds when its commit needs Module
 items for a committed list (withMerged:items:)."
_PBPreparedInstall class >> empty
  ^ self names: #() items: PBItemMap new catalogToken: nil statementsToken: nil model: nil atoms: nil covered: #().

_PBPreparedInstall >> _setNames: anArray items: aMap catalogToken: aToken statementsToken: anotherToken model: aModel atoms: aRecord covered: aCovered merged: aMergedOrNil
  "Runs once, on a fresh instance."
  names isNil ifFalse: [^ PBUserError signal: '_PBPreparedInstall is immutable'].
  names := anArray asArray.
  items := aMap.
  catalogToken := aToken.
  statementsToken := anotherToken.
  model := aModel.
  atoms := aRecord.
  covered := aCovered asArray.
  merged := aMergedOrNil.
  ^ self.

"A copy that also holds aMap, the Module item of every module of the committed list aNames, computed outside the
 root by the commit (PBTransaction >> _prepareItemsOfCurrentList) when the merge under the root asked for them."
_PBPreparedInstall >> withMerged: aNames items: aMap
  ^ self class basicNew _setNames: names items: items catalogToken: catalogToken statementsToken: statementsToken
    model: model atoms: atoms covered: covered merged: { aNames asArray. aMap }.

"The Module items of every module of the list aNames (module name -> item), computed outside the root for exactly
 that list: the call's for the list the install validated, the commit's for a committed list (withMerged:items:);
 nil when neither was computed for aNames (an item depends on the registry it is read from, so a list another commit
 changed needs its own)."
_PBPreparedInstall >> itemsFor: aNames
  | wanted |
  wanted := aNames asArray.
  names = wanted ifTrue: [^ items].
  (merged notNil and: [merged first = wanted]) ifTrue: [^ merged last].
  ^ nil.

"What the call's audit covered: the findings (PBMigrations installFindings:model:) of the composition over the
 snapshot's catalog, each a text; the merge under the root refuses a recomposition that finds another."
_PBPreparedInstall >> covered
  ^ covered.

_PBPreparedInstall >> names
  ^ names.

_PBPreparedInstall >> items
  ^ items.

"Whether the install writes the semantic catalog (rc6 _semantic_pending)."
_PBPreparedInstall >> writes
  ^ model notNil.

_PBPreparedInstall >> catalogToken
  ^ catalogToken.

_PBPreparedInstall >> statementsToken
  ^ statementsToken.

_PBPreparedInstall >> model
  ^ model.

_PBPreparedInstall >> atoms
  ^ atoms.

_PBPreparedInstall >> printOn: aStream
  aStream nextPutAll: '_PBPreparedInstall('; print: names; nextPut: $).

"=== at the call ================================================================="

"PBTokens of the root aName of the root map anObjects (PBTxState missing when absent). Engine code."
PBSemanticCommit class >> _tokenOf: aName in: anObjects
  ^ PBTokens of: (anObjects getAt: aName default: PBTxState missing).

PBSemanticCommit class >> prepareInstall: aTransaction registry: aRegistryOrNil stored: aStoredOrNil
  | objects items modules model |
  aRegistryOrNil isNil ifTrue: [^ nil].
  PBPurity checkNotHoldingRoot: 'the semantic composition of an install'.
  objects := aTransaction _root objects.
  modules := PBItemMap new.
  aRegistryOrNil key do: [:name | modules at: name put: (PBCatalogItems moduleItem: name in: aRegistryOrNil)].
  "rc6 _snapshot_statements: the snapshot's statements, read from the version directly, folded over a stored
   catalog only."
  items := aStoredOrNil isNil
    ifTrue: [nil]
    ifFalse: [PBStatements itemsOf: (PBStatements statementsValue: (objects getAt: PBStatements statementsRoot))].
  model := PBSemanticStore mergedModel: aStoredOrNil names: aRegistryOrNil key code: [:name | modules at: name]
    contributes: [PBSemanticStore hasContributions: aRegistryOrNil] statements: items.
  (model notNil and: [aStoredOrNil notNil]) ifTrue: [
    PBMigrations auditInstall: aTransaction stored: aStoredOrNil model: model].
  ^ _PBPreparedInstall names: aRegistryOrNil key items: modules
    catalogToken: (self _tokenOf: PBCatalogItems catalogRoot in: objects)
    statementsToken: (self _tokenOf: PBStatements statementsRoot in: objects)
    model: model
    atoms: (model isNil ifTrue: [nil] ifFalse: [PBCatalogModel toAtoms: model])
    covered: ((model notNil and: [aRegistryOrNil notNil and: [aStoredOrNil notNil]])
      ifTrue: [PBMigrations installFindings: aStoredOrNil model: model] ifFalse: [#()]).

"=== under the space root ========================================================="

PBSemanticCommit class >> mergeCatalogUnderRoot: aCurrentObjects with: aPreparedOrNil names: aNames
  | current stored statements source model |
  current := PBCatalogItems catalogValue: (aCurrentObjects getAt: PBCatalogItems catalogRoot).
  (current isNil and: [aPreparedOrNil isNil or: [aPreparedOrNil writes not]]) ifTrue: [^ nil].
  (aPreparedOrNil notNil and: [aPreparedOrNil writes
      and: [(PBTokens same: aPreparedOrNil catalogToken as: (self _tokenOf: PBCatalogItems catalogRoot in: aCurrentObjects))
      and: [(PBTokens same: aPreparedOrNil statementsToken as: (self _tokenOf: PBStatements statementsRoot in: aCurrentObjects))
      and: [aPreparedOrNil names = aNames asArray]]]])
    ifTrue: [^ aPreparedOrNil atoms].
  stored := current isNil ifTrue: [nil] ifFalse: [PBCatalogModel fromCatalog: current].
  statements := PBStatements itemsOf: (PBStatements statementsValue: (aCurrentObjects getAt: PBStatements statementsRoot)).
  source := aPreparedOrNil isNil ifTrue: [nil] ifFalse: [aPreparedOrNil itemsFor: aNames].
  model := PBSemanticStore mergedModel: stored names: aNames
    code: [:name |
      "A module of the committed list whose item was never computed for it: the commit computes the items of the
       list outside the root and runs its lock step again (rc6 _commit_registry imports and reruns)."
      source isNil ifTrue: [^ _PBModuleItemsNeeded new signal: 'module items needed'].
      source at: name]
    contributes: [true]
    statements: statements.
  model isNil ifTrue: [^ nil].
  stored isNil ifFalse: [self _checkCovered: (aPreparedOrNil isNil ifTrue: [#()] ifFalse: [aPreparedOrNil covered])
    stored: stored model: model].
  ^ PBCatalogModel toAtoms: model.

"Refuse (a retryable PBConflictError) a composition under the root that adds to the stored types of aStored what the
 call's audit did not read (decision P5-31, stricter than rc6): a requirement, a value type, a key, an invariant, a
 change of identity or of period found over the current catalog (PBMigrations installFindings:model:, engine code
 over catalog maps only) and not among aCovered, the findings over the snapshot's catalog that the audit at the
 installModule: call evaluated against the stored records. Its retry audits them at the call."
PBSemanticCommit class >> _checkCovered: aCovered stored: aStored model: aModel
  | uncovered |
  uncovered := (PBMigrations installFindings: aStored model: aModel) reject: [:each | aCovered includes: each].
  uncovered isEmpty ifTrue: [^ self].
  ^ (PBConflictError text: 'The semantic catalog a concurrent commit changed makes this install add to the stored '
    , 'types what its audit at the installModule: call did not read (' , uncovered first , '); the retry audits it'
    unit: nil database: nil) signal.

"=== at commit ===================================================================="

PBSemanticCommit class >> checkInstalled: aTransaction model: aModel touched: anArray reader: aReader
  ^ PBMigrations checkInstalled: aTransaction model: aModel touched: anArray reader: aReader.
