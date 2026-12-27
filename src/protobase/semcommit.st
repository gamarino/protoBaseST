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
      whose cells become preconditions of the commit). Answers a _PBPreparedInstall, or nil when the install
      writes no catalog (rc6 merged_model answers None). A refusal signals here, so nothing of the install stays
      pending. aRegistryOrNil is the registry of the list the install validated (nil: the install builds none, so
      it writes no catalog), aStoredOrNil the catalog model of the snapshot (PBCatalogModel fromAtoms:), which
      installModule: has already read: the selector takes them rather than reading them again (decision P5-30).
  PBSemanticCommit mergeCatalogUnderRoot: aCurrentObjects with: aPreparedOrNil registry: aRegistry
      The one under-root entry point of the semantic catalog (F13): engine code only. The __semanticCatalog record
      to publish for the committed module list (aRegistry's) over the catalog and the statements of
      aCurrentObjects, the root map current at publication, never through the read set: the prepared record when
      nothing it was composed from changed (the catalog record and the statements root are the snapshot's, and the
      committed list is the prepared one), else the composition again over what is current (rc6 recomposes every
      time: the result is the same function of the same inputs). nil when nothing changes. Its refusals are
      merged_model's, which the commit turns into the error of the union (PBTransaction >> _unionConflict:error:).
      Task 13 extends it with the transaction's statements; no other under-root composition exists.
  PBSemanticCommit checkInstalled: aTransaction model: aModel touched: anArray
      rc6 check_installed (F1): at commit, the entities the commit writes against what the transaction's installs
      add (PBMigrations checkInstalled:model:touched:), composed by Task 11's checkCommit:.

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

"What an install that writes the semantic catalog prepared at its call: immutable.
  names            the module list it was composed for, an Array (the registry's key)
  catalogToken     PBTokens of the snapshot's __semanticCatalog (PBTxState missing when absent)
  statementsToken  PBTokens of the snapshot's __semanticStatements
  model            the composed model (a PBItemMap), read only
  atoms            the PBSemanticCatalog record to write, unsaved (PBCatalogModel toAtoms:)"
Object subclass: #_PBPreparedInstall instanceVariableNames: 'names catalogToken statementsToken model atoms'.

_PBPreparedInstall class >> names: anArray catalogToken: aToken statementsToken: anotherToken model: aModel atoms: aRecord
  ^ self basicNew _setNames: anArray catalogToken: aToken statementsToken: anotherToken model: aModel atoms: aRecord.

_PBPreparedInstall >> _setNames: anArray catalogToken: aToken statementsToken: anotherToken model: aModel atoms: aRecord
  "Runs once, on a fresh instance."
  names isNil ifFalse: [^ PBUserError signal: '_PBPreparedInstall is immutable'].
  names := anArray asArray.
  catalogToken := aToken.
  statementsToken := anotherToken.
  model := aModel.
  atoms := aRecord.
  ^ self.

_PBPreparedInstall >> names
  ^ names.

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
  | objects items model |
  aRegistryOrNil isNil ifTrue: [^ nil].
  PBPurity checkNotHoldingRoot: 'the semantic composition of an install'.
  objects := aTransaction _root objects.
  "rc6 _snapshot_statements: the snapshot's statements, read from the version directly, folded over a stored
   catalog only."
  items := aStoredOrNil isNil
    ifTrue: [nil]
    ifFalse: [PBStatements itemsOf: (PBStatements statementsValue: (objects getAt: PBStatements statementsRoot))].
  model := PBSemanticStore mergedModel: aStoredOrNil registry: aRegistryOrNil statements: items.
  model isNil ifTrue: [^ nil].
  aStoredOrNil isNil ifFalse: [PBMigrations auditInstall: aTransaction stored: aStoredOrNil model: model].
  ^ _PBPreparedInstall names: aRegistryOrNil key
    catalogToken: (self _tokenOf: PBCatalogItems catalogRoot in: objects)
    statementsToken: (self _tokenOf: PBStatements statementsRoot in: objects)
    model: model
    atoms: (PBCatalogModel toAtoms: model).

"=== under the space root ========================================================="

PBSemanticCommit class >> mergeCatalogUnderRoot: aCurrentObjects with: aPreparedOrNil registry: aRegistry
  | current stored items model |
  current := PBCatalogItems catalogValue: (aCurrentObjects getAt: PBCatalogItems catalogRoot).
  (current isNil and: [aPreparedOrNil isNil]) ifTrue: [^ nil].
  (aPreparedOrNil notNil
      and: [(PBTokens same: aPreparedOrNil catalogToken as: (self _tokenOf: PBCatalogItems catalogRoot in: aCurrentObjects))
      and: [(PBTokens same: aPreparedOrNil statementsToken as: (self _tokenOf: PBStatements statementsRoot in: aCurrentObjects))
      and: [aPreparedOrNil names = aRegistry key asArray]]])
    ifTrue: [^ aPreparedOrNil atoms].
  stored := current isNil ifTrue: [nil] ifFalse: [PBCatalogModel fromCatalog: current].
  items := PBStatements itemsOf: (PBStatements statementsValue: (aCurrentObjects getAt: PBStatements statementsRoot)).
  model := PBSemanticStore mergedModel: stored registry: aRegistry statements: items.
  model isNil ifTrue: [^ nil].
  ^ PBCatalogModel toAtoms: model.

"=== at commit ===================================================================="

PBSemanticCommit class >> checkInstalled: aTransaction model: aModel touched: anArray
  ^ PBMigrations checkInstalled: aTransaction model: aModel touched: anArray.
