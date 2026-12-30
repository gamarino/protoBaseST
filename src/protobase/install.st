"-- install.st: installing registry modules, the add-if-absent merges of the registry roots, the allowed set --

proto_db v2.0.0rc6 transactions.py:3694 install_module, :3899 catalog_object, :3922 set_catalog_object, :4100
_registry_view, :4111 _merged_registry, :4185 _commit_registry; registry.py:1141 merged_module_list, :1154
merged_catalog, :1190 install_plan, :284 _check_allowed; transactions.py:472 _modules_allowed (phase 5, Task 7;
decision P5-28).

  PBInstallPlan        for:installed:modules: (install_plan): { additions (name -> depends, dependencies first,
                       base first when the list lacks it). introduced (the registry names the walked modules'
                       extensions declare, each once) }
  PBRegistryMerge      mergedModuleList:additions: and mergedCatalog:additions:given:updates:context: (the
                       add-if-absent merges), engine code only: they run under the space root against the
                       roots current at publication, and in the pre-pass against R0
  PBAllowedModuleDirectory
                       a module directory with an allowed set (rc6 modules_allowed): PBModuleDirectory >>
                       allowing: aCollection; a space over it (PBObjectSpace storage:directory:) installs and
                       builds only allowed modules, base exempt unless installed explicitly
  _PBInstallState      what a transaction's installs and catalog changes hold until its commit: immutable, kept
                       in an Atom of the transaction
  _PBFrozenInstallState
                       the state frozen when the commit starts (#preparing): the one value the commit publishes;
                       staging on it is refused as on an ended transaction
  _PBDeclarationsNeeded
                       the internal signal of a merge under the root that needs the declaration of a module this
                       transaction never compiled (a module a concurrent commit installed): the commit compiles it
                       outside the root and runs its lock step again (rc6 _import_needed, review I-1)
  _PBModuleItemsNeeded the same signal from the semantic catalog's merge: a module of the committed list has no
                       Module item computed for that list; the commit computes them outside the root and runs its
                       lock step again (phase 5, Task 8 fix round 1, decision P5-30)

The merges never make installs conflict with each other (registry.py docstring): the module list and the catalog
are merged add-if-absent against the roots current at publication, never through the read set. A merged list that
differs from the one the transaction validated is built again under the root, from declarations compiled outside
it: compiling a module's declaration runs the module author's class methods (user code), which never runs while the
space root is held (P-C). A union that cannot be built is a retryable PBConflictError naming the modules a
concurrent commit installed (review N-4), or the build's own error when there are none."

Import from: 'protobase/errors'.
Import from: 'protobase/codec'.
Import from: 'protobase/catalog'.
Import from: 'protobase/modreg'.

"=== PBInstallPlan ================================================================"

Object subclass: #PBInstallPlan.

"{ additions. introduced } for installing the module aName over the module list anArray, its modules found in
 aModuleDirectory (rc6 install_plan, registry.py:1190): PBRegistry installPlanFor:over:from:, with the allowed set
 of aModuleDirectory checked for every module walked, base exempt unless aName is base (rc6 _check_allowed,
 review M8)."
PBInstallPlan class >> for: aName installed: anArray modules: aModuleDirectory
  ^ PBRegistry installPlanFor: aName over: anArray from: aModuleDirectory.

"=== PBRegistryMerge ==============================================================="

Object subclass: #PBRegistryMerge.

"The module list for aCurrentOrNil (the PBModuleList current at commit, or nil) with the name -> depends
 associations of anArray it lacks appended in their order (add-if-absent), or nil when it lacks none of them
 (rc6 merged_module_list, registry.py:1141). The list written always starts with base: a current list that does
 not (another writer's) is repaired here (R235). Engine code: it reads the current list's entries and builds a
 new PBModuleList."
PBRegistryMerge class >> mergedModuleList: aCurrentOrNil additions: anArray
  | entries present added |
  entries := aCurrentOrNil isNil ifTrue: [#()] ifFalse: [self _baseFirst: aCurrentOrNil entries].
  present := Set withAll: (entries collect: [:each | each key]).
  added := anArray reject: [:each | present includes: each key].
  added isEmpty ifTrue: [^ nil].
  ^ PBModuleList modules: (entries , added) asArray.

"rc6 _base_first: anArray of name -> depends with base moved first when it is listed later (an empty list, or one
 whose first entry is base, unchanged); a list that lacks base gains it only through the additions (an install
 adds base first when the list lacks it, R205)."
PBRegistryMerge class >> _baseFirst: anArray
  | base |
  (anArray isEmpty or: [anArray first key = PBRegistryRoots baseModule]) ifTrue: [^ anArray].
  base := anArray detect: [:each | each key = PBRegistryRoots baseModule] ifNone: [nil].
  base isNil ifTrue: [^ { PBRegistryRoots baseModule -> #() } , anArray].
  ^ { base } , (anArray reject: [:each | each key = PBRegistryRoots baseModule]).

"The catalog for aCurrentOrNil (the PBRegistryCatalog current at commit, or nil) with each registry name ->
 catalog object of anAdditions (an Array of Associations) whose name it lacks (add-if-absent) and each update of
 anUpdates (an Array of name -> { the pointer of the entry the transaction's snapshot held. the new version }),
 or nil when nothing changes (rc6 merged_catalog, registry.py:1154). A name already present keeps its object;
 when that object is not the one of anAdditions (by oid) and the name is in aGiven (the transaction handed its
 own object out), PBConflictError: keeping either silently would leave the other unreachable. An update whose
 entry is absent now, or no longer the record at its pointer, is PBConflictError (the first updater wins, R189).
 Additions never conflict with updates of other names. Engine code: reads of the current catalog's entries and
 their oids, and the engine's own writes of a new entries map."
PBRegistryMerge class >> mergedCatalog: aCurrentOrNil additions: anAdditions given: aGiven updates: anUpdates
  | entries changed |
  entries := aCurrentOrNil isNil ifTrue: [nil] ifFalse: [aCurrentOrNil _entries].
  changed := false.
  anUpdates do: [:each | | existing |
    existing := aCurrentOrNil isNil ifTrue: [nil] ifFalse: [aCurrentOrNil at: each key].
    (existing isNil or: [existing pointer ~= each value first]) ifTrue: [
      ^ (PBConflictError text: 'The catalog object of ' , (PBCodec _pyRepr: each key) , ' was changed by a concurrent commit'
        unit: nil database: nil) signal].
    entries := entries _engineAt: each key put: each value last.
    changed := true].
  anAdditions do: [:each | | existing |
    existing := aCurrentOrNil isNil ifTrue: [nil] ifFalse: [aCurrentOrNil at: each key].
    existing isNil
      ifTrue: [
        entries isNil ifTrue: [entries := PBDictionary new].
        entries := entries _engineAt: each key put: each value.
        changed := true]
      ifFalse: [
        ((aGiven includes: each key) and: [existing _oid ~= each value _oid]) ifTrue: [
          ^ (PBConflictError text: 'The catalog object of ' , (PBCodec _pyRepr: each key)
            , ' was created by a concurrent install, and this transaction used its own' unit: nil database: nil) signal]]].
  changed ifFalse: [^ nil].
  ^ PBRegistryCatalog entries: entries.

"=== PBAllowedModuleDirectory ======================================================"

"A module directory with an allowed set (rc6 ObjectSpace(modules_allowed=)): the declarations of another
 directory, of the allowed module names only. A module outside the set is PBValidationError 'Module <name> is not
 allowed by this runtime's configuration' wherever a build or an install meets it (rc6 _check_allowed): base is
 allowed when it is implied (added by an install of another module, or in a list being built: R207), and an
 explicit install of base obeys the set (review M8). Made by PBModuleDirectory >> allowing:."
PBModuleDirectory subclass: #PBAllowedModuleDirectory instanceVariableNames: 'inner allowed'.

"The receiver's declarations restricted to the module names aCollection (rc6 _modules_allowed,
 transactions.py:472): a collection of non-empty Strings (an Array, an OrderedCollection, a Set); a String or
 anything else is PBValidationError 'modules_allowed must be a collection of module names, not <type>', a member
 that is not a non-empty String 'modules_allowed must hold module names (non-empty str)'."
PBModuleDirectory >> allowing: aCollection
  | names |
  (aCollection isClassObject not and: [aCollection isString not and: [(aCollection isKindOf: Array)
      or: [(aCollection isKindOf: OrderedCollection) or: [aCollection isKindOf: Set]]]]) ifFalse: [
    ^ PBValidationError signal: 'modules_allowed must be a collection of module names, not '
      , (PBRegistryRoots _pyTypeName: aCollection)].
  names := aCollection asArray.
  (names allSatisfy: [:each | PBRegistryRoots _isName: each]) ifFalse: [
    ^ PBValidationError signal: 'modules_allowed must hold module names (non-empty str)'].
  ^ PBAllowedModuleDirectory basicNew _setInner: self allowed: (PBRegistry _sortByCodePoint: names asSet asArray).

"PBValidationError when the module aName is outside this directory's allowed set (rc6 _check_allowed): every name
 is allowed here; base is exempt unless isExplicit (an install of base itself)."
PBModuleDirectory >> checkAllowed: aName explicit: isExplicit
  ^ self.

"The allowed module names, sorted by code point, or nil when every module is allowed."
PBModuleDirectory >> allowed
  ^ nil.

PBAllowedModuleDirectory >> _setInner: aModuleDirectory allowed: anArray
  "Runs once, on a fresh instance."
  inner isNil ifFalse: [^ PBUserError signal: 'PBAllowedModuleDirectory is immutable'].
  declarations := #().
  inner := aModuleDirectory.
  allowed := anArray.
  ^ self.

PBAllowedModuleDirectory >> allowed
  ^ allowed copy.

PBAllowedModuleDirectory >> inner
  ^ inner.

PBAllowedModuleDirectory >> checkAllowed: aName explicit: isExplicit
  ((aName ~= PBRegistryRoots baseModule or: [isExplicit]) and: [(allowed includes: aName) not]) ifTrue: [
    ^ PBValidationError signal: 'Module ' , (PBCodec _pyRepr: aName) , ' is not allowed by this runtime''s configuration'].
  ^ self.

"The declaration of the module aName in the inner directory, once the allowed set admits it (base implied)."
PBAllowedModuleDirectory >> declarationNamed: aName
  self checkAllowed: aName explicit: false.
  ^ inner declarationNamed: aName.

PBAllowedModuleDirectory >> missingNoteFor: aName
  ^ inner missingNoteFor: aName.

"The allowed module names the inner directory declares, sorted by code point."
PBAllowedModuleDirectory >> names
  ^ inner names select: [:each | each = PBRegistryRoots baseModule or: [allowed includes: each]].

"Equal when the inner directories are equal and the allowed sets are the same (both answer the same declarations
 for every name)."
PBAllowedModuleDirectory >> = other
  self == other ifTrue: [^ true].
  (other isClassObject not and: [other isKindOf: PBAllowedModuleDirectory]) ifFalse: [^ false].
  ^ inner = other inner and: [allowed = other allowed].

PBAllowedModuleDirectory >> hash
  ^ inner hash bitXor: allowed size hash.

PBAllowedModuleDirectory >> printOn: aStream
  aStream nextPutAll: 'PBAllowedModuleDirectory('; print: allowed; nextPut: $).

"=== _PBInstallState ==============================================================="

"What a transaction's installs and catalog changes hold until its commit (rc6 _installs, _catalog_new,
 _catalog_given, _catalog_updates, _validated_modules, _validated_registry): immutable; each change answers a new
 state, swapped into the transaction's Atom.
  additions     an Array of name -> depends, in installation order (rc6 _installs)
  catalogNew    an Array of registry name -> the catalog object this transaction's installs create (rc6 _catalog_new)
  given         an Array of the registry names whose new object was handed out (rc6 _catalog_given)
  updates       an Array of registry name -> { the snapshot entry's pointer. the new version } (rc6 _catalog_updates)
  validated     the module list the installs were validated against (nil when none was), and registry, its registry
  declarations  module name -> PBModuleDeclaration: every declaration this transaction compiled, outside the root
  semantic      what the last install that built a registry prepared at its call (a _PBPreparedInstall,
                semcommit.st: its Module items, and the catalog it writes, rc6 _semantic_pending), nil while none
                did (phase 5, Task 8)"
Object subclass: #_PBInstallState instanceVariableNames: 'additions catalogNew given updates validated registry declarations semantic'.

_PBInstallState class >> empty
  ^ self basicNew _setAdditions: #() catalogNew: #() given: #() updates: #() validated: nil registry: nil
    declarations: Dictionary new semantic: nil.

_PBInstallState >> _setAdditions: anAdditions catalogNew: aCatalogNew given: aGiven updates: anUpdates validated: aValidated registry: aRegistry declarations: aDeclarations semantic: aPreparedOrNil
  "Runs once, on a fresh instance. The Arrays and the Dictionary are filled before and never changed afterwards."
  declarations isNil ifFalse: [^ PBUserError signal: '_PBInstallState is immutable'].
  semantic := aPreparedOrNil.
  additions := anAdditions.
  catalogNew := aCatalogNew.
  given := aGiven.
  updates := anUpdates.
  validated := aValidated.
  registry := aRegistry.
  declarations := aDeclarations.
  ^ self.

_PBInstallState >> additions
  ^ additions.

_PBInstallState >> catalogNew
  ^ catalogNew.

_PBInstallState >> given
  ^ given.

_PBInstallState >> updates
  ^ updates.

_PBInstallState >> validated
  ^ validated.

_PBInstallState >> registry
  ^ registry.

"The declarations compiled so far (a Dictionary, read only: every change answers a new state)."
_PBInstallState >> declarations
  ^ declarations.

"What the last install of this transaction that built a registry prepared (a _PBPreparedInstall), or nil."
_PBInstallState >> semantic
  ^ semantic.

"The names of the modules this transaction installs, in installation order."
_PBInstallState >> names
  ^ additions collect: [:each | each key].

"Whether the commit merges the registry roots (rc6 _registry_pending, its module-list, catalog and semantic catalog
 part)."
_PBInstallState >> isPending
  ^ additions notEmpty or: [catalogNew notEmpty or: [updates notEmpty or: [semantic notNil and: [semantic writes]]]].

"The catalog object of aName this transaction's installs create, or nil."
_PBInstallState >> newFor: aName
  ^ (catalogNew detect: [:each | each key = aName] ifNone: [nil]) ifNotNil: [:found | found value].

"The update of aName, { pointer. object }, or nil."
_PBInstallState >> updateFor: aName
  ^ (updates detect: [:each | each key = aName] ifNone: [nil]) ifNotNil: [:found | found value].

"A copy with the additions anAdditions appended, the catalog objects aNew added, validated against aList with
 aRegistry (unchanged when anAdditions is empty), the declarations aDictionary kept, and what the install prepared,
 aPreparedOrNil (the receiver's kept when nil). A later install's registry holds every module of an earlier one,
 so when an earlier install writes the catalog, so does every later one over the same snapshot: rc6's
 _semantic_pending is never reset, and neither is this."
_PBInstallState >> adding: anAdditions catalog: aNew validated: aList registry: aRegistry declarations: aDictionary semantic: aPreparedOrNil
  ^ _PBInstallState basicNew _setAdditions: additions , anAdditions catalogNew: catalogNew , aNew given: given
    updates: updates
    validated: (anAdditions isEmpty ifTrue: [validated] ifFalse: [aList])
    registry: (anAdditions isEmpty ifTrue: [registry] ifFalse: [aRegistry])
    declarations: aDictionary
    semantic: (aPreparedOrNil isNil ifTrue: [semantic] ifFalse: [aPreparedOrNil]).

"A copy whose new object of aName is handed out."
_PBInstallState >> giving: aName
  (given includes: aName) ifTrue: [^ self].
  ^ _PBInstallState basicNew _setAdditions: additions catalogNew: catalogNew given: given , { aName } updates: updates
    validated: validated registry: registry declarations: declarations semantic: semantic.

"A copy whose new object of aName is anObject, handed out (an update of an object this transaction creates)."
_PBInstallState >> replacingNew: aName with: anObject
  ^ _PBInstallState basicNew
    _setAdditions: additions
    catalogNew: (catalogNew collect: [:each | each key = aName ifTrue: [aName -> anObject] ifFalse: [each]])
    given: ((given includes: aName) ifTrue: [given] ifFalse: [given , { aName }])
    updates: updates validated: validated registry: registry declarations: declarations semantic: semantic.

"A copy that replaces the entry of aName, whose snapshot record is at aPointer, with anObject at commit."
_PBInstallState >> updating: aName pointer: aPointer with: anObject
  ^ _PBInstallState basicNew _setAdditions: additions catalogNew: catalogNew given: given
    updates: (updates reject: [:each | each key = aName]) , { aName -> { aPointer. anObject } }
    validated: validated registry: registry declarations: declarations semantic: semantic.

"A copy with the declarations aDictionary (a superset of the receiver's)."
_PBInstallState >> withDeclarations: aDictionary
  ^ _PBInstallState basicNew _setAdditions: additions catalogNew: catalogNew given: given updates: updates
    validated: validated registry: registry declarations: aDictionary semantic: semantic.

"A copy whose prepared semantic catalog is aPrepared (the commit's Module items of a committed list added outside
 the root, _PBPreparedInstall >> withMerged:items:)."
_PBInstallState >> withSemantic: aPrepared
  ^ _PBInstallState basicNew _setAdditions: additions catalogNew: catalogNew given: given updates: updates
    validated: validated registry: registry declarations: declarations semantic: aPrepared.

_PBInstallState >> printOn: aStream
  aStream nextPutAll: '_PBInstallState('; print: self names; nextPut: $).

"Whether the commit froze this state (_PBFrozenInstallState): no install or catalog change is staged after it."
_PBInstallState >> isFrozen
  ^ false.

"The frozen copy the commit uses from its #preparing step on (PBTransaction >> _freezeInstalls)."
_PBInstallState >> frozen
  ^ _PBFrozenInstallState basicNew _setAdditions: additions catalogNew: catalogNew given: given updates: updates
    validated: validated registry: registry declarations: declarations semantic: semantic.

"=== _PBFrozenInstallState ========================================================

The install state of a transaction whose commit has started (rc6 freezes nothing: its commit holds the
transaction's lock; protoBaseST has no lock, so the state is frozen instead, review fix round 1). Its installs and
catalog changes are those the commit publishes: the staging selectors of PBTransaction refuse on it as on an ended
transaction, and every staging copy is refused here too. Only the declarations the commit compiles outside the
root are added (withDeclarations:, a frozen copy): a cache of compiled code, never an install."
_PBInstallState subclass: #_PBFrozenInstallState.

_PBFrozenInstallState >> isFrozen
  ^ true.

_PBFrozenInstallState >> frozen
  ^ self.

_PBFrozenInstallState >> _refuseStaging
  ^ PBUserError signal: 'The transaction is committing; start a new one'.

_PBFrozenInstallState >> adding: anAdditions catalog: aNew validated: aList registry: aRegistry declarations: aDictionary semantic: aPreparedOrNil
  ^ self _refuseStaging.

_PBFrozenInstallState >> giving: aName
  ^ self _refuseStaging.

_PBFrozenInstallState >> replacingNew: aName with: anObject
  ^ self _refuseStaging.

_PBFrozenInstallState >> updating: aName pointer: aPointer with: anObject
  ^ self _refuseStaging.

_PBFrozenInstallState >> withDeclarations: aDictionary
  ^ (super withDeclarations: aDictionary) frozen.

"The Module items the commit computes outside the root are a cache of what the declarations give, never an install."
_PBFrozenInstallState >> withSemantic: aPrepared
  ^ (super withSemantic: aPrepared) frozen.

"=== _PBDeclarationsNeeded ========================================================="

"Signalled by a merge under the space root (or in the pre-pass) whose merged module list names modules whose
 declarations this transaction has not compiled: never a PBDBError, never seen by an application (PBTransaction >>
 _commitThrough: compiles them outside the root and runs its lock step again)."
Error subclass: #_PBDeclarationsNeeded.

"Signalled by the merge of the semantic catalog (PBSemanticCommit mergeCatalogUnderRoot:with:names:changes:) when a module of
 the committed list has no Module item computed for that list: the commit compiles the declarations of the list
 published then and computes its items outside the root (PBTransaction >> _prepareItemsOfCurrentList), then runs its
 lock step again."
_PBDeclarationsNeeded subclass: #_PBModuleItemsNeeded.
