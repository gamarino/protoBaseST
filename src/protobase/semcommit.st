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
      With the transaction's statements (phase 5, Task 13): aCurrentObjects is then the root map current at
      publication with this commit's statements already stamped into __semanticStatements (stampStatements:version:
      attribution:, then statementsRoot:with:), so the composition folds the stored statements and this commit's in
      commit order, in one pass: the code modules, then layer 2 (the data modules), then the statements in force;
      the prepared record is reused only when the commit changes no statement in force; aNames nil marks a commit
      that installs nothing, whose catalog is recomposed over its code layer when the in-force set changes (rc6
      recomposed_semantic_catalog). No other under-root composition exists.
  PBSemanticCommit stampStatements: anArray version: anInteger attribution: aMapOrNil
      The pending statement items anArray stamped for the commit that makes the version anInteger (rc6
      _merged_semantic_catalog, transactions.py:4170): transaction anInteger, sequence the position in the
      transaction (0 first), attribution a copy of aMapOrNil (an empty map when the commit declares none, D95).
      Engine code only.
  PBSemanticCommit statementsRoot: aRootOrNil with: aStampedArray
      The __semanticStatements value with the Statement record of each stamped item added (PBStatements recordOf:).
  PBSemanticCommit notesRoot: aRootOrNil with: aPendingNotes
      The __semanticNotes value with the pending notes merged into each entity's entry (rc6 _notes_table): an entry
      left empty is removed; nil when the root is absent and stays empty (removing notes that do not exist creates
      no root).
  PBSemanticCommit auditStatementChanges: aTransaction
      At commit, outside the root, when the transaction changes the in-force set: the structural rules its statement
      changes make stricter over the stored data (PBMigrations rulesReaudited:after:, rc6 rules_reaudited, from the
      composition with the transaction's installs but without its statement changes to its final composition) are
      refused with the write gate's text naming Task 15, which ports rc6's audit_transaction; none, the common case,
      passes (decision P5-39). The rules an install adds are audit_install's (Task 8), never listed here.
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

"=== _PBStatementState (phase 5, Task 13) ======================================================

What a transaction's statement writes and notes hold until its commit (rc6 _statements_pending,
_statements_change, _notes_pending): immutable, kept in the transaction's Atom and replaced by compare-and-set
(PBTransaction >> _stage:over:in:). Frozen by the commit's start (PBTransaction >> _freezeInstalls), so a write
that read the state before is refused, never lost.
  items      the pending statements, in the order written: PBItemMaps of their fields, without transaction and
             sequence (the commit stamps them)
  changes    whether one of them changes the statements in force (an acceptance, a replacement, a retraction)
  notes      the pending notes, { cell name. an Array of note name -> value (nil: removed) } per entity, in the
             order of their first note; a name written again keeps its place and takes the last value (a dict)
  frozen     whether the commit froze the state"
Object subclass: #_PBStatementState instanceVariableNames: 'items changes notes frozen'.

_PBStatementState class >> empty
  ^ self basicNew _setItems: #() changes: false notes: #() frozen: false.

_PBStatementState >> _setItems: anItems changes: aBoolean notes: aNotes frozen: isFrozen
  "Runs once, on a fresh instance."
  items isNil ifFalse: [^ PBUserError signal: '_PBStatementState is immutable'].
  items := anItems.
  changes := aBoolean.
  notes := aNotes.
  frozen := isFrozen.
  ^ self.

_PBStatementState >> items
  ^ items.

_PBStatementState >> changes
  ^ changes.

_PBStatementState >> notes
  ^ notes.

_PBStatementState >> isFrozen
  ^ frozen.

"Whether the commit writes nothing of this state."
_PBStatementState >> isEmpty
  ^ items isEmpty and: [notes isEmpty].

"The pending items as rc6's _pending_items gives them: copies with transaction nil and sequence their position."
_PBStatementState >> pendingItems
  | out |
  out := OrderedCollection new.
  items doWithIndex: [:item :position | | copy |
    copy := PBItemMap new.
    (PBItemMap keysOf: item) do: [:k | copy at: k put: (item at: k)].
    copy at: 'transaction' put: nil; at: 'sequence' put: position - 1.
    out add: copy].
  ^ out asArray.

_PBStatementState >> withItem: anItem changes: aBoolean
  ^ self class basicNew _setItems: (items copyWith: anItem) changes: (changes or: [aBoolean]) notes: notes frozen: frozen.

_PBStatementState >> withNote: aCellName name: aName value: aValueOrNil
  | out found |
  found := false.
  out := notes collect: [:pair |
    pair first = aCellName
      ifTrue: [found := true.
        { pair first. (pair last anySatisfy: [:each | each key = aName])
          ifTrue: [pair last collect: [:each | each key = aName ifTrue: [aName -> aValueOrNil] ifFalse: [each]]]
          ifFalse: [pair last copyWith: aName -> aValueOrNil] }]
      ifFalse: [pair]].
  found ifFalse: [out := out copyWith: { aCellName. { aName -> aValueOrNil } }].
  ^ self class basicNew _setItems: items changes: changes notes: out frozen: frozen.

"The pending notes of aCellName, an Array of name -> value (nil: removed), in the order written."
_PBStatementState >> notesOf: aCellName
  ^ (notes detect: [:pair | pair first = aCellName] ifNone: [{ aCellName. #() }]) last.

_PBStatementState >> frozen
  ^ self class basicNew _setItems: items changes: changes notes: notes frozen: true.

_PBStatementState >> printOn: aStream
  aStream nextPutAll: '_PBStatementState('; print: items size; nextPutAll: ' statements, '; print: notes size;
    nextPutAll: ' entities noted)'.

"=== _PBReportState (phase 5, Task 12) ===========================================

What a transaction's audits and its commit's reports hold until its commit (rc6 _audit_reports, _commit_reports):
immutable, kept in the transaction's Atom and replaced by compare-and-set (PBTransaction >> _stage:over:in:). Frozen by
the commit's start (PBTransaction >> _freezeInstalls), so an audit that read the state before is refused, never lost.
  audits         the audit reports, an Array of rule -> report (a PBItemMap of rc6's fields), in the order first
                 audited; an audit of a rule audited again replaces its report in place (a dict)
  commitReports  the reports PBRules commitReports:touched:items:reader: computed at the commit's start (no version:
                 the build adds it, under the root), an Array of PBItemMaps in rule order
  frozen         whether the commit froze the state"
Object subclass: #_PBReportState instanceVariableNames: 'audits commitReports frozen'.

_PBReportState class >> empty
  ^ self basicNew _setAudits: #() commitReports: #() frozen: false.

_PBReportState >> _setAudits: anAudits commitReports: aReports frozen: isFrozen
  "Runs once, on a fresh instance."
  audits isNil ifFalse: [^ PBUserError signal: '_PBReportState is immutable'].
  audits := anAudits.
  commitReports := aReports.
  frozen := isFrozen.
  ^ self.

_PBReportState >> audits
  ^ audits.

_PBReportState >> commitReports
  ^ commitReports.

_PBReportState >> isFrozen
  ^ frozen.

"Whether the commit writes an audit report (an intention: rc6's _commit returns early only without one)."
_PBReportState >> hasAudits
  ^ audits notEmpty.

_PBReportState >> withAudit: aRule report: aReport
  | out |
  out := (audits anySatisfy: [:each | each key = aRule])
    ifTrue: [audits collect: [:each | each key = aRule ifTrue: [aRule -> aReport] ifFalse: [each]]]
    ifFalse: [audits copyWith: aRule -> aReport].
  ^ self class basicNew _setAudits: out commitReports: commitReports frozen: frozen.

_PBReportState >> withCommitReports: anArray
  ^ self class basicNew _setAudits: audits commitReports: anArray frozen: frozen.

_PBReportState >> frozen
  ^ self class basicNew _setAudits: audits commitReports: commitReports frozen: true.

_PBReportState >> printOn: aStream
  aStream nextPutAll: '_PBReportState('; print: audits size; nextPutAll: ' audits, '; print: commitReports size;
    nextPutAll: ' commit reports)'.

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
  ^ self mergeCatalogUnderRoot: aCurrentObjects with: aPreparedOrNil names: aNames changes: false.

"mergeCatalogUnderRoot:with:names: when isChanging tells that the commit changes the statements in force (its
 statements are stamped into aCurrentObjects' __semanticStatements already); aNames nil when it installs nothing."
PBSemanticCommit class >> mergeCatalogUnderRoot: aCurrentObjects with: aPreparedOrNil names: aNames changes: isChanging
  | current stored statements source model |
  current := PBCatalogItems catalogValue: (aCurrentObjects getAt: PBCatalogItems catalogRoot).
  (current isNil and: [aPreparedOrNil isNil or: [aPreparedOrNil writes not]]) ifTrue: [^ nil].
  (isChanging not and: [aPreparedOrNil notNil and: [aPreparedOrNil writes
      and: [(PBTokens same: aPreparedOrNil catalogToken as: (self _tokenOf: PBCatalogItems catalogRoot in: aCurrentObjects))
      and: [(PBTokens same: aPreparedOrNil statementsToken as: (self _tokenOf: PBStatements statementsRoot in: aCurrentObjects))
      and: [aPreparedOrNil names = aNames asArray]]]]])
    ifTrue: [^ aPreparedOrNil atoms].
  stored := current isNil ifTrue: [nil] ifFalse: [PBCatalogModel fromCatalog: current].
  statements := PBStatements itemsOf: (PBStatements statementsValue: (aCurrentObjects getAt: PBStatements statementsRoot)).
  model := nil.
  aNames isNil ifFalse: [
    source := aPreparedOrNil isNil ifTrue: [nil] ifFalse: [aPreparedOrNil itemsFor: aNames].
    model := PBSemanticStore mergedModel: stored names: aNames
      code: [:name |
        "A module of the committed list whose item was never computed for it: the commit computes the items of the
         list outside the root and runs its lock step again (rc6 _commit_registry imports and reruns)."
        source isNil ifTrue: [^ _PBModuleItemsNeeded new signal: 'module items needed'].
        source at: name]
      contributes: [true]
      statements: statements].
  model isNil ifTrue: [
    "rc6 recomposed_semantic_catalog: the transaction's preconditions held, so the catalog is the one its statements
     were checked against; its code layer is recomposed with the statements in force."
    (isChanging and: [stored notNil]) ifFalse: [^ nil].
    ^ PBCatalogModel toAtoms: (PBStatements compose: statements into: (PBSemanticStore codeModel: stored))].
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

"=== the statements and notes a commit writes (phase 5, Task 13) ======================"

PBSemanticCommit class >> stampStatements: anArray version: anInteger attribution: aMapOrNil
  | out |
  out := OrderedCollection new.
  anArray asArray doWithIndex: [:item :position | | stamped attribution |
    stamped := PBItemMap new.
    (PBItemMap keysOf: item) do: [:k |
      (#('transaction' 'sequence' 'attribution') includes: k) ifFalse: [stamped at: k put: (item at: k)]].
    attribution := PBItemMap new.
    aMapOrNil isNil ifFalse: [(PBItemMap keysOf: aMapOrNil) do: [:k | attribution at: k put: (aMapOrNil at: k)]].
    stamped at: 'transaction' put: anInteger; at: 'sequence' put: position - 1; at: 'attribution' put: attribution.
    out add: stamped].
  ^ out asArray.

PBSemanticCommit class >> statementsRoot: aRootOrNil with: aStampedArray
  | root |
  root := aRootOrNil isNil ifTrue: [PBDictionary new] ifFalse: [aRootOrNil].
  aStampedArray do: [:item | root := root _engineAt: (item at: 'id') put: (PBStatements recordOf: item)].
  ^ root.

"aPendingNotes: an Array of { cell name. an Array of note name -> value (nil: removed) } (_PBStatementState notes),
 merged in code-point order of the cells and of the names, as rc6's sorted() does."
PBSemanticCommit class >> notesRoot: aRootOrNil with: aPendingNotes
  | table byCell |
  table := aRootOrNil isNil ifTrue: [PBDictionary new] ifFalse: [aRootOrNil].
  byCell := Dictionary new.
  aPendingNotes do: [:pair | byCell at: pair first put: pair last].
  (_PBNames sorted: byCell keys asArray) do: [:cell | | entry changes byName |
    entry := table getAt: cell.
    entry isNil ifTrue: [entry := PBDictionary new].
    byName := Dictionary new.
    (byCell at: cell) do: [:change | byName at: change key put: change].
    (_PBNames sorted: byName keys asArray) do: [:name | | change |
      change := byName at: name.
      change value isNil
        ifTrue: [(entry has: name) ifTrue: [entry := entry _engineRemoveKey: name]]
        ifFalse: [entry := entry _engineAt: name put: change value]].
    entry count > 0
      ifTrue: [table := table _engineAt: cell put: entry]
      ifFalse: [(table has: cell) ifTrue: [table := table _engineRemoveKey: cell]]].
  (aRootOrNil isNil and: [table count = 0]) ifTrue: [^ nil].
  ^ table.

"=== the report roots (phase 5, Task 12; rc6 transactions.py _applied_maps :4737-4752) ===================="

"The ValidationReport record of aReport (a PBItemMap of rc6's report fields) of aKind at aVersion: violators a tuple,
 present only when there is one (rc6 _audit_table, _commit_report). Engine code only."
PBSemanticCommit class >> reportRecord: aReport kind: aKind version: aVersion
  | fields violators |
  fields := OrderedCollection new.
  fields add: 'rule' -> (aReport at: 'rule'); add: 'kind' -> aKind; add: 'version' -> aVersion;
    add: 'checked' -> (aReport at: 'checked'); add: 'conforming' -> (aReport at: 'conforming');
    add: 'exempted' -> (aReport at: 'exempted').
  violators := (aReport at: 'violators') asArray.
  violators isEmpty ifFalse: [fields add: 'violators' -> (PBTuple withAll: violators)].
  ^ PBValidationReport withFields: fields asArray.

"anObjects (the root map being built over aCurrentObjects, the roots current where the build runs) with the report
 roots of this commit, which produces the version aVersion, from aState (a _PBReportState): each audit report set under
 its rule in __semanticReports (the current table, or a new one); __semanticWriteReports with the entry of each rule
 audited removed, then each commit report set under its rule (D99), left as it is when nothing changes; __commitReport
 the List of the commit reports, or, when there are none, removed unless the transaction wrote it itself (aWrites, its
 raw root writes; D77). A report table that is not a Dictionary is PBCorruptionError. No precondition is recorded:
 the tables are merged onto the current roots (rc6 _audit_table, _write_reports_table). Engine code only (P-C): no
 rule is evaluated here, every report was computed outside the root."
PBSemanticCommit class >> reportsInto: anObjects current: aCurrentObjects state: aState version: aVersion writes: aWrites
  | out records reportsRoot writeRoot commitRoot |
  out := anObjects.
  reportsRoot := PBSemanticSession reportsRoot.
  writeRoot := PBSemanticSession writeReportsRoot.
  commitRoot := PBSemanticSession commitReportRoot.
  aState hasAudits ifTrue: [| table |
    table := (PBSemanticSession reportTableValue: (aCurrentObjects getAt: reportsRoot) root: reportsRoot)
      ifNil: [PBDictionary new].
    (_PBNames sorted: (aState audits collect: [:each | each key])) do: [:rule | | report |
      report := (aState audits detect: [:each | each key = rule]) value.
      table := table _engineAt: rule put: (self reportRecord: report kind: 'audit' version: (report at: 'version'))].
    out := out _engineAt: reportsRoot put: table].
  records := aState commitReports collect: [:report | self reportRecord: report kind: 'commit' version: aVersion].
  (aState hasAudits or: [records notEmpty]) ifTrue: [| table removed |
    table := (PBSemanticSession reportTableValue: (aCurrentObjects getAt: writeRoot) root: writeRoot)
      ifNil: [PBDictionary new].
    removed := (_PBNames sorted: (aState audits collect: [:each | each key])) select: [:rule | table has: rule].
    (removed notEmpty or: [records notEmpty]) ifTrue: [
      removed do: [:rule | table := table _engineRemoveKey: rule].
      records do: [:record | table := table _engineAt: (record at: 'rule') put: record].
      out := out _engineAt: writeRoot put: table]].
  records notEmpty
    ifTrue: [out := out _engineAt: commitRoot put: (PBList new extend: records)]
    ifFalse: [((aWrites includesKey: commitRoot) not and: [aCurrentObjects has: commitRoot]) ifTrue: [
      out := out _engineRemoveKey: commitRoot]].
  ^ out.

PBSemanticCommit class >> auditStatementChanges: aTransaction
  | session stored final found fresh snapshot storedItems own families refusal |
  PBPurity checkNotHoldingRoot: 'the audit of a transaction''s statement changes'.
  session := aTransaction semanticSession.
  final := session _verified.
  "The baseline is the composition with this transaction's installs and without its statement changes: only the
   rules the statement changes make stricter are listed; those an install adds are audit_install's (Task 8)."
  stored := (PBSemanticStore installedModelOf: session snapshot)
    ifNil: [(aTransaction database snapshotAt: aTransaction snapshotRef) semanticSession _verified].
  found := PBMigrations rulesReaudited: stored after: final.
  found isEmpty ifTrue: [^ self].
  "The rules of a type this transaction's statements declare (a data type accepted; phase 5, Task 14) are audited
   here: the version read stores no entity of the type, so each is newly structural over an empty family. Any other
   rule a statement change makes stricter is a promotion, a migration or a data extension: Task 15's."
  fresh := found select: [:each | ((stored at: 'entities') includesKey: each first) not].
  snapshot := aTransaction database snapshotAt: aTransaction snapshotRef.
  families := Dictionary new.
  fresh do: [:each |
    families at: each first ifAbsentPut: [PBMigrations familyRecords: final type: each first transaction: snapshot]].
  (fresh size = found size and: [families allSatisfy: [:family | family last isEmpty]]) ifFalse: [| other |
    other := (found reject: [:each | fresh includes: each]) ifEmpty: [found].
    ^ PBNotSupportedError signal: (PBNotSupportedError
      semanticGateText: 'semantic/migrations.py:2263 audit_transaction (the structural rule '
        , (PBMigrations ruleName: other first first constraint: (other first at: 2))
        , ', which this transaction''s statement changes make stricter over the stored data)'
      task: 15)].
  storedItems := session _storedStatementItems.
  own := session _ownStatementItems.
  refusal := nil.
  fresh do: [:each | | rule report exceptions |
    rule := PBMigrations ruleName: each first constraint: (each at: 2).
    report := PBRules _report: rule kind: 'audit' version: snapshot version checked: 0 conforming: 0 exempted: 0
      violators: #().
    aTransaction _stageCommitAudit: rule report: report.
    exceptions := ((PBRules exempted: storedItems rule: rule) asSet
      addAll: (PBRules exempted: storedItems , own rule: rule); yourself) size.
    (exceptions > 0 and: [refusal isNil]) ifTrue: [refusal := { rule. each at: 2. report. exceptions }]].
  families do: [:family | PBMigrations readThrough: aTransaction names: family first].
  refusal isNil ifTrue: [^ self].
  ^ PBValidationError signal: 'The structural rule ' , (PBStatements repr: (refusal at: 1))
    , ((PBStatements _truthy: ((refusal at: 2) at: 'meaning' ifAbsent: [nil]))
      ifTrue: [' (' , ((refusal at: 2) at: 'meaning') , ')'] ifFalse: [''])
    , ', which this transaction adds, does not hold over the stored data under the composition the transaction '
    , 'commits: at version ' , ((refusal at: 3) at: 'version') printString , ', 0 violator(s) () and '
    , (refusal at: 4) printString , ' exception(s) in force: nothing stricter takes effect over stored data without an '
    , 'audit.  Give those entities conforming values first, or add the rule without the statement changes that it '
    , 'does not hold under.'.

"=== at commit ===================================================================="

PBSemanticCommit class >> checkInstalled: aTransaction model: aModel touched: anArray reader: aReader
  ^ PBMigrations checkInstalled: aTransaction model: aModel touched: anArray reader: aReader.
