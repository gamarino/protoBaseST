"EXPECT: ok 46"
"Installing registry modules, the catalog objects, the allowed set and the reads of the installing transaction
 (phase 5, Task 7; decision P5-28). Ported from proto_db v2.0.0rc6 tests/unit/test_registry_roots.py,
 test_base_module.py, test_registry_modules.py, test_registry_database.py, test_dbobject_parents.py,
 test_resolution.py, test_registry_resolution.py, test_semantic_catalog_store.py and test_precondition_roots.py,
 over the Smalltalk versions of rc6's fixture modules (tests/fixtures/modules/reg_fixtures.st: reg7_*, reg8_*).
 Each check labelled with an rc6 test function's name is the assertion of that function. The concurrent rows, run
 in the standalone, group and cluster modes, are in registry_install_concurrency.st.

 rc6's modules_mapping and modules_allowed are the space's module directory here (PBObjectSpace storage:directory:,
 PBModuleDirectory >> allowing:): a module outside the allowed set is rc6's PBValidationError, a module the
 directory has no Smalltalk version of rc6's PBNotSupportedError (the unimportable module). rc6's _writes seam (an
 application value written into a reserved root) is RawWriter, a PBTransaction subclass whose rawWrite:value:
 bypasses the reserved-name check. The concurrent rows, and the trace of where a commit compiles
 declarations (test_the_commit_builds_the_registry_before_its_lock_step), are in registry_install_concurrency.st. The work directory is a new mktemp -d under $WORK/scratch when WORK is set,
 else under ../interop/out; it is left for the caller."
Import from: 'protobase'.
Import from: '_check'.
Import from: '../fixtures/modules/reg_fixtures'.
Import from: 'protobase/modules/erp_crm'.

"rc6's tr._writes[name] = value: a write of a reserved root, as a writer of another language may make it."
PBTransaction subclass: #RawWriter.
RawWriter >> rawWrite: aName value: aValue
  bookkeeping swap: [:st | st checkActive withWrite: aName value: aValue].

"A transaction whose commit, once in #preparing, tries to stage installs and catalog changes (what a concurrent
 caller of the same transaction could do then): their answers are kept."
PBTransaction subclass: #PreparingInstall instanceVariableNames: 'attempts'.
PreparingInstall >> attempts
  ^ attempts value.
PreparingInstall >> _prepareCommit
  | texts |
  texts := { [self installModule: 'reg7_a'. 'no error']. [self setCatalogObject: 'reg7.Partner' to: (PBObject withAll: #() parents: #('reg7.Partner')). 'no error'] }
    collect: [:each | each on: Error do: [:e | e return: e class name asString , ': ' , e messageText]].
  attempts := Atom on: texts.
  ^ super _prepareCommit.

"A transaction whose install read its state before a commit of the same transaction started and stages after: the
 commit's first steps (its claim, #preparing, the freeze) run in the install's last window, after its last read of
 the install state and before its staging step (_stage:over:, whose check of the claim and compare-and-set are one
 step since Task 9 fix round 2), as a concurrent commit would interleave there."
PBTransaction subclass: #RacingInstall instanceVariableNames: 'race'.
RacingInstall >> arm
  race := Atom on: #armed.
RacingInstall >> _stage: aNext over: aState
  (race notNil and: [race value == #armed]) ifTrue: [
    race swap: [:old | #done].
    bookkeeping swap: [:current | (current withClaim: #ending) withState: #preparing].
    self _freezeInstalls].
  ^ super _stage: aNext over: aState.
"The commit's first step alone in the install's last window (ledger line 117): its #ending claim taken, the state
 still #active and nothing frozen, as a commit that has claimed the transaction but not yet moved to #preparing."
RacingInstall subclass: #EndingInstall.
EndingInstall >> _stage: aNext over: aState
  (race notNil and: [race value == #armed]) ifTrue: [
    race swap: [:old | #done].
    bookkeeping swap: [:current | current withClaim: #ending]].
  ^ super _stage: aNext over: aState.

| c scratch fresh open textOf look installed versions space db tr tr2 first second pending catalog lead kept current
  refused before entries dir s1 s2 partner thing fresh2 view trace calls parent child newer loaded pair top level
  depth frames kindRec baseRec childRec o storageDir model sess |
c := Check new.
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
fresh := [(OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/registry-install.XXXXXX' }) output trimSeparators].
open := [:aDir | PBObjectSpace storage: (PBFileStorage path: aDir)].
"'<error class>: <text>' of what aBlock signals, or 'no error'."
textOf := [:aBlock | [aBlock value. 'no error'] on: Error do: [:e | e return: e class name asString , ': ' , e messageText]].
"aBlock's value over a new transaction of aDb, which is aborted."
look := [:aDb :aBlock | | t r | t := aDb newTransaction. r := aBlock value: t. t abort. r].
installed := [:aDb | look value: aDb value: [:t | t installedModules]].
versions := [:aDb | aDb history size].

"=== install ==="
space := open value: fresh value.
db := space newDatabase: 'db'.
tr := db newTransaction.
before := tr installedModules.
tr installModule: 'reg7_crm'.
c that: 'test_install_adds_module_and_deps'
  is: { before. tr installedModules. [tr commit. installed value: db] value.
    look value: db value: [:t | (t getRootObject: '__currentModules') entries] }
  equals: { #(). #('base' 'reg7_base' 'reg7_contacts' 'reg7_crm'). #('base' 'reg7_base' 'reg7_contacts' 'reg7_crm').
    { 'base' -> #(). 'reg7_base' -> #(). 'reg7_contacts' -> #('reg7_base'). 'reg7_crm' -> #('reg7_contacts') } }.
space close.

space := open value: fresh value.
db := space newDatabase: 'db'.
tr := db newTransaction.
tr installModule: 'reg7_contacts'; installModule: 'reg7_contacts'; installModule: 'reg7_base'.
first := tr installedModules.
tr commit.
before := versions value: db.
tr := db newTransaction.
tr installModule: 'reg7_contacts'; installModule: 'reg7_base'.
tr commit.
second := versions value: db.
db newTransactionDo: [:t | t installModule: 'reg7_crm'].
c that: 'test_install_is_idempotent'
  is: { first. second - before. installed value: db }
  equals: { #('base' 'reg7_base' 'reg7_contacts'). 0. #('base' 'reg7_base' 'reg7_contacts' 'reg7_crm') }.
space close.

space := open value: fresh value.
db := space newDatabase: 'db'.
tr := db newTransaction.
tr installModule: 'reg7_crm'.
tr abort.
c that: 'test_install_is_discarded_with_an_aborted_transaction' is: (installed value: db) equals: #().

db run: [:t | t setRootObject: 'x' value: 1].
tr := db newTransaction.
tr installModule: 'reg7_base'.
tr setRootObject: 'x' value: (tr getRootObject: 'x') + 1.
db run: [:t | t setRootObject: 'x' value: 10].
c that: 'test_installing_transaction_keeps_its_own_ordinary_conflicts'
  is: { textOf value: [tr commit]. installed value: db }
  equals: { 'PBConflictError: Root ''x'' of database ''db'' was changed by a concurrent commit (unit ROOT)'. #() }.
space close.

"=== installs frozen when the commit starts (review fix round 1) ==="
space := open value: fresh value.
db := space newDatabase: 'db'.
tr := PreparingInstall _on: db.
tr installModule: 'reg7_base'.
tr commit.
c that: 'an install or a catalog update staged once the commit is preparing is refused, and the commit publishes its own'
  is: { tr attempts. installed value: db. look value: db value: [:t | t catalogObject: 'reg7.Only_a'] }
  equals: { #('PBUserError: The transaction is preparing; start a new one' 'PBUserError: The transaction is preparing; start a new one').
    #('base' 'reg7_base'). nil }.
tr := RacingInstall _on: db.
tr installModule: 'reg7_contacts'.
before := tr _installState.
tr arm.
c that: 'an install whose state was read before the commit froze it fails its swap and is refused; the frozen value is the one staged'
  is: { textOf value: [tr installModule: 'reg7_crm']. tr _installState isFrozen. tr _installState names. tr _installState additions = before additions }
  equals: { 'PBUserError: The transaction is preparing; start a new one'. true. #('reg7_contacts'). true }.
tr := EndingInstall _on: db.
tr installModule: 'reg7_contacts'.
before := tr _installState.
tr arm.
c that: 'an install whose staging step meets only the commit''s #ending claim is refused, and nothing of it is staged'
  is: { (textOf value: [tr installModule: 'reg7_crm']) beginsWith: 'PBUserError: '. tr _installState == before }
  equals: #(true true).
space close.

"=== refusals ==="
space := open value: fresh value.
db := space newDatabase: 'db'.
tr := db newTransaction.
c that: 'test_unimportable_module_is_refused_and_leaves_nothing_pending'
  is: { textOf value: [tr installModule: 'reg7_missing']. (textOf value: [tr installModule: '']) copyFrom: 1 to: 18.
    tr installedModules. tr installsPending }
  equals: { 'PBNotSupportedError: Module ''reg7_missing'' has no Smalltalk version in this image: no PBModule subclass declares it (load its file with Import from:)'.
    'PBValidationError:'. #(). false }.
tr abort.
space close.

space := PBObjectSpace storage: (PBFileStorage path: fresh value)
  directory: (PBModuleDirectory image allowing: #('reg7_contacts' 'reg7_crm')).
db := space newDatabase: 'db'.
tr := db newTransaction.
c that: 'test_module_outside_the_allowed_set_is_refused_and_leaves_nothing_pending'
  is: { textOf value: [tr installModule: 'reg7_crm']. tr installedModules. tr catalogObject: 'reg7.Lead'.
    [tr commit. versions value: db] value }
  equals: { 'PBValidationError: Module ''reg7_base'' is not allowed by this runtime''s configuration'. #(). nil. 1 }.
space close.

c that: 'test_allowed_and_mapping_are_validated'
  is: { textOf value: [PBModuleDirectory image allowing: 'reg7_base']. textOf value: [PBModuleDirectory image allowing: #('')].
    textOf value: [PBModuleDirectory image allowing: 3]. textOf value: [PBObjectSpace storage: nil directory: 3] }
  equals: { 'PBValidationError: modules_allowed must be a collection of module names, not str'.
    'PBValidationError: modules_allowed must hold module names (non-empty str)'.
    'PBValidationError: modules_allowed must be a collection of module names, not int'.
    'PBValidationError: PBObjectSpace storage:directory: a PBModuleDirectory was expected, not 3' }.

dir := PBModuleDirectory image allowing: #('reg7_base' 'reg7_contacts').
c that: 'test_module_outside_allowed_is_refused'
  is: { (PBRegistry build: #('base' 'reg7_base' 'reg7_contacts') from: dir) key.
    textOf value: [PBRegistry build: #('base' 'reg7_base' 'reg7_contacts' 'reg7_crm') from: dir] }
  equals: { #('base' 'reg7_base' 'reg7_contacts').
    'PBValidationError: Module ''reg7_crm'' is not allowed by this runtime''s configuration' }.

"Applications still cannot write a reserved root; a reserved root of the wrong type is corrupt for every reader."
space := open value: fresh value.
db := space newDatabase: 'db'.
tr := RawWriter _on: db.
tr rawWrite: '__currentModules' value: 5.
tr rawWrite: '__catalog' value: (PBObject withAll: { 'kind' -> 'not a catalog' }).
tr commit.
tr := db newTransaction.
c that: 'a reserved root of the wrong type is PBCorruptionError for installedModules, installModule: and catalogObject:'
  is: { textOf value: [tr installedModules]. textOf value: [tr installModule: 'reg7_base']. textOf value: [tr catalogObject: 'reg7.Partner'] }
  equals: { 'PBCorruptionError: Registry root ''__currentModules'': its value is a int, not a proto_db.registry.ModuleList: it is not registry state'.
    'PBCorruptionError: Registry root ''__currentModules'': its value is a int, not a proto_db.registry.ModuleList: it is not registry state'.
    'PBCorruptionError: Registry root ''__catalog'': its value is a DBObject, not a proto_db.registry.Catalog: it is not registry state' }.
tr abort.
space close.

"=== the catalog ==="
space := open value: fresh value.
db := space newDatabase: 'db'.
tr := db newTransaction.
tr installModule: 'reg7_crm'.
pending := tr catalogObject: 'reg7.Lead'.
first := { pending class. pending _persistedParents asArray }.
tr commit.
tr := db newTransaction.
catalog := #('reg7.Partner' 'reg7.Contact' 'reg7.Lead') collect: [:name | tr catalogObject: name].
second := { catalog collect: [:each | { each class. each _persistedParents asArray }]. (catalog at: 3) _oid = pending _oid.
  tr catalogObject: 'reg7.Unknown'. (textOf value: [tr catalogObject: '']) copyFrom: 1 to: 18 }.
tr abort.
db newTransactionDo: [:t | t installModule: 'reg7_a'].
tr := db newTransaction.
c that: 'test_catalog_object_created_for_new_registry_names'
  is: { first. second. (tr catalogObject: 'reg7.Lead') _oid = pending _oid.
    (tr catalogObject: 'reg7.Partner') _oid = (catalog at: 1) _oid. (tr catalogObject: 'reg7.Only_a') notNil.
    (tr getRootObject: '__catalog') names asArray }
  equals: { { PBObject. #('reg7.Lead') }.
    { { { PBObject. #('reg7.Partner') }. { PBObject. #('reg7.Contact') }. { PBObject. #('reg7.Lead') } }. true. nil. 'PBValidationError:' }.
    true. true. true. #('base' 'reg7.Contact' 'reg7.Lead' 'reg7.Only_a' 'reg7.Partner' 'reg7.Shared') }.
tr abort.
space close.

space := open value: fresh value.
db := space newDatabase: 'db'.
tr := db newTransaction.
tr installModule: 'reg7_crm'.
lead := tr view: (PBObject withAll: #() parents: { (tr catalogObject: 'reg7.Lead') withAll: { 'stage' -> 'catalog' } }).
c that: 'test_catalog_object_comes_before_its_registry_name'
  is: { lead stage. lead role. lead kind } equals: #('catalog' 'contact' 'partner').
tr abort.

tr := db newTransaction.
tr installModule: 'reg7_crm'.
c that: 'an install whose catalog object is handed out writes it (_writtenAtoms), and the transaction sees its own'
  is: { (tr catalogObject: 'reg7.Lead') == (tr catalogObject: 'reg7.Lead'). tr installsPending } equals: #(true true).
tr abort.
space close.

storageDir := fresh value.
space := open value: storageDir.
db := space newDatabase: 'db'.
db run: [:t | t setRootObject: 'x' value: 1].
first := { space storage readRoot version. space storage writtenVersion }.
db run: [:t | t installModule: 'reg7_crm'].
second := { space storage readRoot version. space storage writtenVersion }.
space close.
space := open value: storageDir.
db := space openDatabase: 'db'.
c that: 'test_a_space_with_an_install_writes_format_5_and_reopens'
  is: { first. second. installed value: db. look value: db value: [:t | (t catalogObject: 'reg7.Lead') _persistedParents asArray] }
  equals: { #(7 4). #(7 5). #('base' 'reg7_base' 'reg7_contacts' 'reg7_crm'). #('reg7.Lead') }.
space close.

space := open value: fresh value.
db := space newDatabase: 'db'.
db run: [:t | t installModule: 'reg7_base'].
tr := db newTransaction.
tr installModule: 'reg7_crm'.
first := { (tr getRootObject: '__currentModules') names. tr installedModules. (tr getRootObject: '__catalog') names asArray }.
tr abort.
c that: 'test_installing_transaction_sees_its_pending_list_through_both_reads'
  is: { first. look value: db value: [:t | (t getRootObject: '__currentModules') names] }
  equals: { { #('base' 'reg7_base' 'reg7_contacts' 'reg7_crm'). #('base' 'reg7_base' 'reg7_contacts' 'reg7_crm').
    #('base' 'reg7.Contact' 'reg7.Lead' 'reg7.Partner') }. #('base' 'reg7_base') }.
space close.

"=== catalog updates (R189) ==="
space := open value: fresh value.
db := space newDatabase: 'db'.
db run: [:t | t installModule: 'reg7_base'].
kept := look value: db value: [:t | t catalogObject: 'reg7.Partner'].
tr := db newTransaction.
tr setCatalogObject: 'reg7.Partner' to: ((tr catalogObject: 'reg7.Partner') withAll: { 'note' -> 'v2' }).
first := (tr catalogObject: 'reg7.Partner') at: 'note'.
tr commit.
current := look value: db value: [:t | t catalogObject: 'reg7.Partner'].
c that: 'test_a_catalog_object_update_lands'
  is: { first. current at: 'note'. current _oid = kept _oid. current _persistedParents asArray }
  equals: { 'v2'. 'v2'. false. #('reg7.Partner') }.
space close.

space := open value: fresh value.
db := space newDatabase: 'db'.
tr := db newTransaction.
tr installModule: 'reg7_base'.
tr setCatalogObject: 'reg7.Partner' to: ((tr catalogObject: 'reg7.Partner') withAll: { 'note' -> 'first' }).
tr commit.
c that: 'test_a_catalog_update_of_an_object_created_in_the_same_transaction'
  is: (look value: db value: [:t | (t catalogObject: 'reg7.Partner') at: 'note']) equals: 'first'.

tr := db newTransaction.
current := tr catalogObject: 'reg7.Partner'.
refused := {
  textOf value: [tr setCatalogObject: 'reg7.Partner' to: (current withParents: #('reg7.Other'))].
  textOf value: [tr setCatalogObject: 'reg7.Partner' to: ((current withAll: { 'note' -> 1 }) withParents: #())].
  textOf value: [tr setCatalogObject: 'reg7.Unknown' to: current].
  textOf value: [tr setCatalogObject: 'reg7.Partner' to: 'not an object'].
  textOf value: [tr setCatalogObject: 'reg7.Partner' to: (PBModuleList modules: #())].
  textOf value: [tr setCatalogObject: 'reg7.Unknown' to: (current withParents: #('reg7.Unknown'))] }.
before := versions value: db.
tr commit.
c that: 'test_a_catalog_update_must_be_a_version_of_the_entry'
  is: { refused. (versions value: db) - before }
  equals: { { 'PBValidationError: The catalog object of ''reg7.Partner'' must keep ''reg7.Partner'' among its parents'.
    'PBValidationError: The catalog object of ''reg7.Partner'' must keep ''reg7.Partner'' among its parents'.
    'PBValidationError: The catalog object of ''reg7.Unknown'' must keep ''reg7.Unknown'' among its parents'.
    'PBValidationError: The catalog object of ''reg7.Partner'' must be a DBObject, not str'.
    'PBValidationError: The catalog object of ''reg7.Partner'' must be a DBObject, not ModuleList'.
    'PBValidationError: ''reg7.Unknown'' has no catalog object; install a module that extends it' }. 0 }.
space close.

"=== base (R205, R207, R235) ==="
space := open value: fresh value.
db := space newDatabase: 'db'.
tr := db newTransaction.
tr installModule: 'reg7_crm'.
first := tr installedModules.
tr commit.
tr := db newTransaction.
entries := (tr getRootObject: '__currentModules') entries.
second := { entries first. tr registry key first }.
tr installModule: 'reg7_base'; installModule: 'base'.
c that: 'test_base_is_installed_first_and_has_no_deps'
  is: { first. second. tr installedModules. tr installsPending }
  equals: { #('base' 'reg7_base' 'reg7_contacts' 'reg7_crm'). { 'base' -> #(). 'base' }. #('base' 'reg7_base' 'reg7_contacts' 'reg7_crm'). false }.
tr abort.
space close.

space := open value: fresh value.
db := space newDatabase: 'db'.
db run: [:t | t setRootObject: 'x' value: 1].
first := look value: db value: [:t | { t installedModules. t getRootObject: '__currentModules'. t registry }].
db run: [:t | t installModule: 'base'].
c that: 'test_installing_base_alone_and_a_database_without_modules'
  is: { first. installed value: db } equals: { { #(). nil. nil }. #('base') }.
space close.

space := open value: fresh value.
db := space newDatabase: 'db'.
first := db newTransaction.
second := db newTransaction.
first installModule: 'reg7_base'.
second installModule: 'reg7_contacts'.
first commit.
second commit.
c that: 'test_two_installs_add_base_once' is: (installed value: db) equals: #('base' 'reg7_base' 'reg7_contacts').
space close.

space := PBObjectSpace storage: (PBFileStorage path: fresh value) directory: (PBModuleDirectory image allowing: #()).
db := space newDatabase: 'db'.
tr := db newTransaction.
first := { textOf value: [tr installModule: 'base']. tr installedModules }.
tr abort.
space close.
space := PBObjectSpace storage: (PBFileStorage path: fresh value) directory: (PBModuleDirectory image allowing: #('base')).
db := space newDatabase: 'db'.
db run: [:t | t installModule: 'base'].
c that: 'test_an_explicit_install_of_base_obeys_the_allowed_set'
  is: { first. installed value: db }
  equals: { { 'PBValidationError: Module ''base'' is not allowed by this runtime''s configuration'. #() }. #('base') }.
space close.

space := PBObjectSpace storage: (PBFileStorage path: fresh value) directory: (PBModuleDirectory image allowing: #('reg7_base')).
db := space newDatabase: 'db'.
db run: [:t | t installModule: 'reg7_base'].
c that: 'test_base_is_exempt_from_the_allowed_set'
  is: { installed value: db. (PBRegistry build: #('base' 'reg7_base') from: (PBModuleDirectory image allowing: #('reg7_base'))) key }
  equals: { #('base' 'reg7_base'). #('base' 'reg7_base') }.
space close.

#( #('reg7_base') #('reg7_base' 'base') ) do: [:foreign |
  | writer |
  storageDir := fresh value.
  space := open value: storageDir.
  db := space newDatabase: 'db'.
  writer := RawWriter _on: db.
  writer rawWrite: '__currentModules' value: (PBModuleList modules: (foreign collect: [:name | name -> #()])).
  writer commit.
  space close.
  space := open value: storageDir.
  db := space openDatabase: 'db'.
  tr := db newTransaction.
  partner := tr view: (PBObject withAll: #() parents: #('reg7.Partner')).
  first := { tr installedModules. tr registry key. partner kind. partner includes: 'read_data_file' }.
  tr installModule: 'reg7_contacts'.
  tr commit.
  c that: 'test_a_list_without_base_first_reads_with_base_first_and_is_repaired'
    is: { first. look value: db value: [:t | (t getRootObject: '__currentModules') entries] }
    equals: { { #('base' 'reg7_base'). #('base' 'reg7_base'). 'partner'. true }.
      { 'base' -> #(). 'reg7_base' -> #(). 'reg7_contacts' -> #('reg7_base') } }.
  space close].

"=== the registry of the installing transaction (test_registry_database.py) ==="
space := open value: fresh value.
db := space newDatabase: 'db'.
db run: [:t | t installModule: 'reg8_base'].
db run: [:t | t setRootObject: 'thing' value: (PBObject withAll: { 'label' -> 't' } parents: #('reg8.Thing'))].
tr := db newTransaction.
tr2 := db newTransaction.
tr installModule: 'reg8_extra'.
first := { tr registry key. (tr view: (PBObject withAll: #() parents: #('reg8.Thing'))) greet.
  (tr view: (tr getRootObject: 'thing')) greet. (tr2 view: (PBObject withAll: #() parents: #('reg8.Thing'))) greet.
  tr2 registry key }.
tr commit.
tr2 abort.
c that: 'test_installing_transaction_sees_its_module'
  is: { first. look value: db value: [:t | { t registry key. (t view: (t getRootObject: 'thing')) greet }] }
  equals: { { #('base' 'reg8_base' 'reg8_extra'). 'extra+base'. 'extra+base'. 'base'. #('base' 'reg8_base') }.
    { #('base' 'reg8_base' 'reg8_extra'). 'extra+base' } }.
space close.

space := open value: fresh value.
db := space newDatabase: 'db'.
db run: [:t | t installModule: 'reg8_base'].
tr := db newTransaction.
fresh2 := tr view: (PBObject withAll: #() parents: #('reg8.Thing')).
first := { fresh2 greet. fresh2 kind }.
tr installModule: 'reg8_extra'.
c that: 'test_a_second_inherited_lookup_does_not_revalidate'
  is: { first. fresh2 greet. tr registry == tr registry } equals: { #('base' 'thing'). 'extra+base'. true }.
tr abort.
space close.

space := open value: fresh value.
db := space newDatabase: 'db'.
tr := db newTransaction.
c that: 'test_the_lock_step_refuses_to_build'
  is: { textOf value: [PBRootHeld during: [tr installModule: 'reg8_other']]. tr installsPending }
  equals: { 'PBUnexpectedError: installModule: was reached with the space root held: no user code runs there (P-C); this is a defect of proto_db, please report it'. false }.
tr abort.
space close.

storageDir := fresh value.
space := open value: storageDir.
db := space newDatabase: 'db'.
db run: [:t | t installModule: 'reg8_base'].
space close.
space := PBObjectSpace storage: (PBFileStorage path: storageDir) directory: (PBModuleDirectory modules: { PBBaseModule }).
db := space openDatabase: 'db'.
db run: [:t | t setRootObject: 'plain' value: (PBObject withAll: { 'x' -> 1 })].
c that: 'test_a_commit_that_needs_no_registry_ignores_an_unimportable_module'
  is: (look value: db value: [:t | (t getRootObject: 'plain') at: 'x']) equals: 1.
space close.

"=== records with parents (format 5) ==="
storageDir := fresh value.
space := open value: storageDir.
db := space newDatabase: 'db'.
db run: [:t |
  parent := PBObject withAll: { 'kind' -> 'parent' }.
  t setRootObject: 'pair' value: (PBObject withAll: {
    'first' -> (PBObject withAll: { 'n' -> 1 } parents: { parent. 'acme.Base' }).
    'second' -> (PBObject withAll: { 'n' -> 2. 'ref' -> parent } parents: { 'acme.Other'. parent }) })].
pair := [:t | | p f s | p := t getRootObject: 'pair'. f := p at: 'first'. s := p at: 'second'.
  { (f _persistedParents asArray first) pointer = (s _persistedParents asArray last) pointer.
    (s at: 'ref') pointer = (f _persistedParents asArray first) pointer.
    f _persistedParents asArray collect: [:e | e isString ifTrue: [e] ifFalse: [e at: 'kind']].
    s _persistedParents asArray collect: [:e | e isString ifTrue: [e] ifFalse: [e at: 'kind']] }].
first := look value: db value: pair.
c that: 'test_unsaved_parent_is_saved_once_with_the_child'
  is: first equals: { true. true. #('parent' 'acme.Base'). #('acme.Other' 'parent') }.
space close.
space := open value: storageDir.
db := space openDatabase: 'db'.
c that: 'test_parents_round_trip_through_every_storage'
  is: { look value: db value: pair. space storage writtenVersion } equals: { first. 4 }.
space close.

space := open value: fresh value.
db := space newDatabase: 'db'.
depth := 48.
db run: [:t | | obj |
  obj := PBObject withAll: { 'level' -> 0 }.
  1 to: depth - 1 do: [:lv | obj := PBObject withAll: { 'level' -> lv } parents: { obj }].
  t setRootObject: 'top' value: obj].
c that: 'test_a_chain_of_unsaved_parents_deeper_than_the_save_nesting_saves_in_one_commit'
  is: (look value: db value: [:t | | obj out |
    obj := t getRootObject: 'top'.
    out := OrderedCollection new.
    [out add: (obj at: 'level'). obj _persistedParents isNil] whileFalse: [obj := obj _persistedParents asArray first].
    out asArray])
  equals: ((depth - 1 to: 0 by: -1) asArray).
space close.

space := open value: fresh value.
db := space newDatabase: 'db'.
c that: 'test_an_object_may_not_be_its_own_parent'
  is: ((textOf value: [db run: [:t | | p ch |
      p := PBObject withAll: { 'n' -> 1 }.
      ch := PBObject withAll: #() parents: { p }.
      ch _publishOid: p _oid.
      t setRootObject: 'c' value: ch]]) includesSubstring: 'an object may not be its own parent')
  equals: true.

db run: [:t |
  baseRec := PBObject withAll: { 'kind' -> 'base' }.
  t setRootObject: 'child' value: (PBObject withAll: { 'n' -> 1 } parents: { baseRec. 'acme.sales.Order' })].
c that: 'test_a_parents_record_declares_the_feature_and_encodes_atoms_as_refs'
  is: { space storage writtenVersion. look value: db value: [:t | | ch |
    ch := t getRootObject: 'child'.
    { ch _persistedParents asArray first pointer notNil. ch _persistedParents asArray first class. ch _persistedParents asArray last. ch at: 'n' }] }
  equals: { 5. { true. PBObject. 'acme.sales.Order'. 1 } }.
c that: 'test_parents_survive_a_load_through_a_direct_context'
  is: (look value: db value: [:t | | ch | ch := t getRootObject: 'child'. (ch _persistedParents asArray first) at: 'kind'])
  equals: 'base'.

db run: [:t | | p ch nw |
  p := PBObject withAll: { 'x' -> 1. 'y' -> 2 }.
  t setRootObject: 'parent' value: p.
  ch := t view: (PBObject withAll: #() parents: { p }).
  nw := ch record withAll: { 'x' -> 10 }.
  t setRootObject: 'child' value: nw].
c that: 'test_writes_never_reach_a_parent'
  is: (look value: db value: [:t | | p ch |
    p := t getRootObject: 'parent'. ch := t view: (t getRootObject: 'child').
    { p at: 'x'. p at: 'y'. ch x. ch y. (t getRootObject: 'child') state keys asArray }])
  equals: { 1. 2. 10. 2. #('x') }.

frames := [:aDepth | | d |
  d := (open value: fresh value) newDatabase: 'db'.
  d run: [:t | | k |
    k := PBObject withAll: { 'kind_version' -> 0 }.
    t setRootObject: 'kind' value: k.
    t setRootObject: 'base' value: (PBObject withAll: { 'version' -> 0 } parents: { k })].
  1 to: aDepth do: [:v | d run: [:t | | k b |
    k := t getRootObject: 'kind'.
    k := k withAll: { 'kind_version' -> v. 'previous' -> k }.
    t setRootObject: 'kind' value: k.
    b := t getRootObject: 'base'.
    t setRootObject: 'base' value: ((b withAll: { 'version' -> v. 'previous' -> b }) withParents: { k })]].
  d run: [:t | t setRootObject: 'child' value: (PBObject withAll: #() parents: { t getRootObject: 'base' })].
  look value: d value: [:t | | ch | ch := t getRootObject: 'child'.
    { (PBResolution linearize: ch registry: nil) size. (t view: ch) kind_version }]].
c that: 'test_cost_does_not_depend_on_history_depth'
  is: { frames value: 10. frames value: 60 } equals: #(#(3 10) #(3 60)).
space close.

space := open value: fresh value.
db := space newDatabase: 'db'.
db run: [:t | t installModule: 'reg8_extra'].
db run: [:t | | cat |
  cat := PBObject withAll: { 'label' -> 'Thing' } parents: #('reg8.Thing').
  t setRootObject: 'o' value: (PBObject withAll: { 'n' -> 1 } parents: { cat })].
c that: 'test_saved_parents_resolve_through_the_registry'
  is: ((1 to: 2) collect: [:i | look value: db value: [:t | | v | v := t view: (t getRootObject: 'o').
    { v label. v kind. v greet. v n }]]) asArray
  equals: #(#('Thing' 'thing' 'extra+base' 1) #('Thing' 'thing' 'extra+base' 1)).
space close.

"=== the semantic catalog: a database without semantic modules (test_semantic_catalog_store.py) ==="
space := open value: fresh value.
db := space newDatabase: 'db'.
db run: [:t | t installModule: 'reg7_crm'].
c that: 'test_a_database_without_semantic_modules_writes_no_v6_segment'
  is: { space storage writtenVersion. look value: db value: [:t | t getRootObject: '__semanticCatalog'] } equals: #(5 nil).
before := versions value: db.
db run: [:t | t installModule: 'base'].
c that: 'test_reinstall_on_a_database_without_a_catalog_keeps_rc4_behaviour'
  is: { (versions value: db) - before. space storage writtenVersion. look value: db value: [:t | t getRootObject: '__semanticCatalog'] }
  equals: #(0 5 nil).
tr := db newTransaction.
c that: 'an install whose commit writes the semantic catalog composes at the call and is pending (Task 8 retired F11)'
  is: { textOf value: [tr installModule: 'erp_crm']. tr installedModules. tr installsPending }
  equals: { 'no error'. #('base' 'reg7_base' 'reg7_contacts' 'reg7_crm' 'erp_model' 'erp_labels' 'erp_crm'). true }.
tr commit.
c that: 'its commit writes a catalog covering the whole list, in a version 8 segment (value types enforced, as rc6)'
  is: { space storage writtenVersion.
    look value: db value: [:t | ((t getRootObject: '__semanticCatalog') at: 'module_set') asArray] }
  equals: { 8. #('base' 'erp_crm' 'erp_labels' 'erp_model' 'reg7_base' 'reg7_contacts' 'reg7_crm') }.
"F11's other branch (ledger line 84): a stored catalog that already lists every module of the list. rc6's merged_model
 answers None, so a reinstall writes no catalog; with nothing else written the commit publishes no version."
before := versions value: db.
catalog := look value: db value: [:t | PBCatalogModel canonicalBytes: (PBCatalogModel fromAtoms: t)].
db run: [:t | t installModule: 'erp_crm'].
c that: 'a reinstall over a stored catalog that lists every module writes no catalog and publishes no version'
  is: { (versions value: db) - before.
    (look value: db value: [:t | PBCatalogModel canonicalBytes: (PBCatalogModel fromAtoms: t)]) = catalog }
  equals: #(0 true).

"P5-27: a session over a transaction that stages installs reads with its installed modules (rc6 _stamp, session.py),
 never with a memo of its base: over a database without a catalog, a staged plain install makes the list one whose
 catalog is missing, rc6's refusal."
space := open value: fresh value.
db := space newDatabase: 'db'.
tr := db newTransaction.
sess := tr semanticSession.
first := textOf value: [(sess catalog at: 'module_set') asArray].
tr installModule: 'reg7_base'.
c that: 'a session over a transaction reads the module list it stages, not its base''s memo (P5-27)'
  is: { first. textOf value: [sess catalog]. textOf value: [tr semanticSession catalog] }
  equals: { 'PBNotSupportedError: The database lists no modules, so it has no semantic catalog'.
    'PBNotSupportedError: The database lists the modules [''base'', ''reg7_base''] and has no semantic catalog; install a module to add it'.
    'PBNotSupportedError: The database lists the modules [''base'', ''reg7_base''] and has no semantic catalog; install a module to add it' }.
tr abort.
space close.

c report displayNl.
