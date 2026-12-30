"-- _install_concurrency.st: the rows of registry_install_concurrency.st and registry_install_concurrency_cluster.st
 (phase 5, Task 7; split in the fix wave, final review F4: the one file ran 276 s alone, over the 250 s a file may
 take). The helper classes and every row, run for the modes a file names; the comment of
 registry_install_concurrency.st describes the rows. Never run as a test on its own (the runner skips files
 starting with '_'). --"
Import from: 'protobase'.
Import from: '_check'.
Import from: '_group_mode'.
Import from: '_cluster_commit'.
Import from: '../fixtures/modules/reg_fixtures'.
Import from: 'protobase/modules/erp_crm'.
Import from: '../fixtures/modules/semantic_fixtures'.

Import from: '../fixtures/modules/gate_fixtures'.

GroupModeSpace subclass: #InstallGroupSpace.

"rc6's tr._writes[name] = value (an application value in a reserved root)."
PBTransaction subclass: #InstallRawWriter.
InstallRawWriter >> rawWrite: aName value: aValue
  bookkeeping swap: [:st | st checkActive withWrite: aName value: aValue].

"A module directory that records, at every declaration it compiles, whether the space root is held."
PBModuleClassDirectory subclass: #InstallTracingDirectory instanceVariableNames: 'trace'.
InstallTracingDirectory class >> on: anAtom
  ^ (self basicNew _setClasses: nil) _setTrace: anAtom.
InstallTracingDirectory >> _setTrace: anAtom
  trace := anAtom.
  ^ self.
InstallTracingDirectory >> declarationNamed: aName
  trace swap: [:old | old , { aName -> PBRootHeld isHeld }].
  ^ super declarationNamed: aName.

"A transaction whose pre-pass is followed, once, by a block (a concurrent commit between the pre-pass and the lock
 step, so the build under the root runs on a root the pre-pass never read), and that counts the rounds its commit
 compiled declarations outside the root in."
PBTransaction subclass: #InstallRacedTransaction instanceVariableNames: 'after rounds'.
InstallRacedTransaction >> after: aBlock
  after := Atom on: aBlock.
  rounds := Atom on: 0.
InstallRacedTransaction >> rounds
  ^ rounds value.
InstallRacedTransaction >> _prepass: aCatchUps
  | candidate block |
  candidate := super _prepass: aCatchUps.
  block := after value.
  after swap: [:old | nil].
  block isNil ifFalse: [block value].
  ^ candidate.
InstallRacedTransaction >> _compileDeclarationsOfCurrentList
  rounds swap: [:n | n + 1].
  ^ super _compileDeclarationsOfCurrentList.

"An installer actor: installs aName and writes its own root, then commits directly (never retried), answering 'ok'
 or the error; or, through run: with retries, answering 'ok' or the error."
Object subclass: #Installer.
Installer >> commit: aTransaction installing: aName root: aRoot value: aValue
  ^ [aTransaction installModule: aName. aTransaction setRootObject: aRoot value: aValue. aTransaction commit. 'ok']
    on: Error do: [:e | e return: { e class name. e messageText }].
Installer >> run: aDatabase installing: aName root: aRoot value: aValue
  ^ [aDatabase run: [:t | t installModule: aName. t setRootObject: aRoot value: aValue] retries: 10000 backoff: #(1 50). 'ok']
    on: Error do: [:e | e return: { e class name. e messageText }].


"Every row of the file for the modes named in aModes (a subset of #('standalone' 'group' 'cluster')): the
 per-mode rows run in each; the rows over two storage instances in the standalone and group modes among them; the
 two-node cluster rows when aModes includes the cluster mode. The checks go to aCheck."
Object subclass: #InstallConcurrencyRows.
InstallConcurrencyRows class >> modes: aModes check: aCheck
  | shapeOf scratch fresh textOf look installed modes newMode mode space db peer close first second reader installer writer
    updater t1 t2 late answers txs kept results trace dir s1 s2 db1 db2 names finalOf modules c |
  c := aCheck.
  scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
  scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
  scratch asFileReference ensureCreateDirectory.
  fresh := [(OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/registry-install-concurrency.XXXXXX' }) output trimSeparators].
  textOf := [:aBlock | [aBlock value. 'no error'] on: Error do: [:e | e return: e class name asString , ': ' , e messageText]].
  "aBlock's value over a new transaction of aDb, aborted; on a cluster node, after a commit of the node (its own
   root 'sync'), so that its snapshot is the committed root, whichever node committed last."
  look := [:aDb :aBlock | | t r |
    aDb space coordinator isNil ifFalse: [aDb run: [:x | x setRootObject: 'sync' value: ((x getRootObject: 'sync') ifNil: [0]) + 1]].
    t := aDb newTransaction. r := aBlock value: t. t abort. r].
  installed := [:aDb | look value: aDb value: [:t | t installedModules]].
  "A mode: { the space under test. a block answering the database of a name the concurrent commits go through (n1's
   in the cluster mode, the space's own otherwise). a block closing the mode }. The space has the database 'db'."
  newMode := [:aName | | d |
    d := fresh value.
    aName = 'standalone' ifTrue: [| s | s := PBObjectSpace storage: (PBFileStorage path: d). s newDatabase: 'db'.
      { s. [:n | s openDatabase: n]. [s close] }]
    ifFalse: [aName = 'group'
      ifTrue: [| s | s := InstallGroupSpace storage: (PBFileStorage path: d). s newDatabase: 'filler'. s newDatabase: 'db'.
        { s. [:n | s openDatabase: n]. [s close] }]
      ifFalse: [| k s |
        k := CommitKit ids: #('n0' 'n1' 'n2') dir: d asFileReference
          options: CommitKit heldClockOptions.
        k openAll.
        s := k space: 'n0'.
        s newDatabase: 'db'.
        { s. [:n | k db: n on: 'n1']. [k shutdown] }]]].
  modes := aModes.
  modes do: [:m |
    "=== test_concurrent_installs_both_land, test_reserved_roots_keep_their_merge (R37) ==="
    mode := newMode value: m. space := mode first. db := space openDatabase: 'db'. peer := (mode at: 2) value: 'db'.
    first := db newTransaction. second := peer newTransaction.
    first installModule: 'reg7_a'.
    second installModule: 'reg7_b'.
    answers := { textOf value: [second commit]. textOf value: [first commit] }.
    c that: 'test_concurrent_installs_both_land [' , m , ']'
      is: { answers. installed value: db.
        look value: db value: [:t | #('reg7.Only_a' 'reg7.Only_b' 'reg7.Shared') collect: [:n | (t catalogObject: n) class]] }
      equals: { #('no error' 'no error'). #('base' 'reg7_b' 'reg7_a'). { PBObject. PBObject. PBObject } }.
    c that: 'test_reserved_roots_keep_their_merge [' , m , ']: R37, the registry roots merge add-if-absent, outside the read set'
      is: (look value: db value: [:t | (t getRootObject: '__currentModules') entries]) equals: { 'base' -> #(). 'reg7_b' -> #(). 'reg7_a' -> #() }.
    (mode at: 3) value.
    "=== test_concurrent_installs_of_one_module_land_once ==="
    mode := newMode value: m. space := mode first. db := space openDatabase: 'db'. peer := (mode at: 2) value: 'db'.
    first := db newTransaction. second := peer newTransaction.
    first installModule: 'reg7_contacts'.
    second installModule: 'reg7_crm'.
    answers := { textOf value: [second commit]. textOf value: [first commit] }.
    c that: 'test_concurrent_installs_of_one_module_land_once [' , m , ']'
      is: { answers. installed value: db } equals: { #('no error' 'no error'). #('base' 'reg7_base' 'reg7_contacts' 'reg7_crm') }.
    (mode at: 3) value.
    "=== test_reading_a_registry_root_through_get_root_object_enters_the_read_set (both roots) ==="
    #('__currentModules' '__catalog') do: [:root |
      mode := newMode value: m. space := mode first. db := space openDatabase: 'db'. peer := (mode at: 2) value: 'db'.
      db run: [:t | t installModule: 'reg7_base'].
      reader := db newTransaction.
      first := (reader getRootObject: root) notNil.
      reader setRootObject: 'x' value: 1.
      peer run: [:t | t installModule: 'reg7_crm'].
      c that: 'test_reading_a_registry_root_through_get_root_object_enters_the_read_set [' , m , ']'
        is: { first. textOf value: [reader commit] }
        equals: { true. 'PBConflictError: Root ' , (PBCodec repr: root) , ' of database ''db'' was changed by a concurrent commit (unit ROOT)' }.
      (mode at: 3) value].
    "=== test_reading_modules_does_not_conflict_with_ordinary_writes ==="
    mode := newMode value: m. space := mode first. db := space openDatabase: 'db'. peer := (mode at: 2) value: 'db'.
    db run: [:t | t installModule: 'reg7_base'].
    reader := db newTransaction.
    first := { reader installedModules. (reader catalogObject: 'reg7.Partner') notNil. reader catalogObject: 'reg7.Contact' }.
    reader setRootObject: 'x' value: 1.
    installer := peer newTransaction.
    installer installModule: 'reg7_crm'.
    answers := { textOf value: [installer commit]. textOf value: [reader commit] }.
    second := look value: db value: [:t | { t getRootObject: 'x'. t installedModules }].
    installer := db newTransaction.
    installer installModule: 'reg7_a'.
    peer run: [:t | t setRootObject: 'x' value: (t getRootObject: 'x') + 1].
    c that: 'test_reading_modules_does_not_conflict_with_ordinary_writes [' , m , ']'
      is: { first. answers. second. textOf value: [installer commit]. (installed value: db) last }
      equals: { { #('base' 'reg7_base'). true. nil }. #('no error' 'no error'). { 1. #('base' 'reg7_base' 'reg7_contacts' 'reg7_crm') }.
        'no error'. 'reg7_a' }.
    (mode at: 3) value.
    "=== test_wrong_typed_registry_root_written_concurrently_fails_the_install_commit ==="
    mode := newMode value: m. space := mode first. db := space openDatabase: 'db'. peer := (mode at: 2) value: 'db'.
    installer := db newTransaction.
    installer installModule: 'reg7_base'.
    writer := InstallRawWriter _on: peer.
    writer rawWrite: '__currentModules' value: 'a list?'.
    writer commit.
    c that: 'test_wrong_typed_registry_root_written_concurrently_fails_the_install_commit [' , m , ']'
      is: (textOf value: [installer commit])
      equals: 'PBCorruptionError: Registry root ''__currentModules'': its value is a str, not a proto_db.registry.ModuleList: it is not registry state'.
    (mode at: 3) value.
    "=== test_union_that_cannot_be_built_is_refused_at_commit ==="
    mode := newMode value: m. space := mode first. db := space openDatabase: 'db'. peer := (mode at: 2) value: 'db'.
    first := peer newTransaction. second := db newTransaction.
    first installModule: 'reg7_cyc_x'.
    second installModule: 'reg7_cyc_y'.
    first commit.
    answers := { textOf value: [second commit]. installed value: db.
      textOf value: [db run: [:t | t installModule: 'reg7_cyc_y']].
      look value: db value: [:t | textOf value: [t installModule: 'reg7_cyc_y']] }.
    c that: 'test_union_that_cannot_be_built_is_refused_at_commit [' , m , ']'
      is: { (answers at: 1) beginsWith: 'PBConflictError: The union of this transaction''s modules with the concurrently installed ''reg7_cyc_x'' cannot be built: '.
        ((answers at: 1) includesSubstring: 'cycle'). answers at: 2.
        ((answers at: 3) beginsWith: 'PBValidationError:') & ((answers at: 3) includesSubstring: 'cycle').
        ((answers at: 4) beginsWith: 'PBValidationError:') & ((answers at: 4) includesSubstring: 'cycle') }
      equals: { true. true. #('base' 'reg7_cyc_x'). true. true }.
    (mode at: 3) value.
    "=== test_a_handed_out_catalog_object_never_silently_loses ==="
    mode := newMode value: m. space := mode first. db := space openDatabase: 'db'. peer := (mode at: 2) value: 'db'.
    first := peer newTransaction. second := db newTransaction.
    first installModule: 'reg7_a'.
    second installModule: 'reg7_a'.
    second catalogObject: 'reg7.Only_a'.
    first commit.
    answers := { textOf value: [second commit] }.
    first := peer newTransaction. second := db newTransaction.
    first installModule: 'reg7_b'.
    second installModule: 'reg7_b'.
    first commit.
    kept := look value: peer value: [:t | (t catalogObject: 'reg7.Only_b') _oid].
    answers := answers , { textOf value: [second commit] }.
    c that: 'test_a_handed_out_catalog_object_never_silently_loses [' , m , ']'
      is: { answers. look value: db value: [:t | { (t catalogObject: 'reg7.Only_b') _oid = kept. t installedModules }] }
      equals: { { 'PBConflictError: The catalog object of ''reg7.Only_a'' was created by a concurrent install, and this transaction used its own'.
        'no error' }. { true. #('base' 'reg7_a' 'reg7_b') } }.
    (mode at: 3) value.
    "=== test_a_catalog_update_of_a_name_a_concurrent_install_adds_first_conflicts ==="
    mode := newMode value: m. space := mode first. db := space openDatabase: 'db'. peer := (mode at: 2) value: 'db'.
    t1 := db newTransaction. t2 := peer newTransaction.
    t1 installModule: 'reg7_base'.
    t1 setCatalogObject: 'reg7.Partner' to: (PBObject withAll: { 'note' -> 't1-config' } parents: #('reg7.Partner')).
    t2 installModule: 'reg7_base'.
    t2 commit.
    answers := { textOf value: [t1 commit] }.
    db run: [:t | t installModule: 'reg7_base'.
      t setCatalogObject: 'reg7.Partner' to: (PBObject withAll: { 'note' -> 't1-config' } parents: #('reg7.Partner'))].
    c that: 'test_a_catalog_update_of_a_name_a_concurrent_install_adds_first_conflicts [' , m , ']'
      is: { answers first. look value: db value: [:t | (t catalogObject: 'reg7.Partner') at: 'note'] }
      equals: { 'PBConflictError: The catalog object of ''reg7.Partner'' was created by a concurrent install, and this transaction used its own'. 't1-config' }.
    (mode at: 3) value.
    "=== test_concurrent_updates_of_one_catalog_entry_conflict_once ==="
    mode := newMode value: m. space := mode first. db := space openDatabase: 'db'. peer := (mode at: 2) value: 'db'.
    db run: [:t | t installModule: 'reg7_base'].
    m = 'cluster' ifTrue: [peer run: [:t | t setRootObject: 'sync' value: 1]].
    first := peer newTransaction. second := db newTransaction.
    { first -> 'first'. second -> 'second' } do: [:a |
      a key setCatalogObject: 'reg7.Partner' to: ((a key catalogObject: 'reg7.Partner') withAll: { 'note' -> a value })].
    first commit.
    answers := { textOf value: [second commit]. look value: db value: [:t | (t catalogObject: 'reg7.Partner') at: 'note'] }.
    db run: [:t | t setCatalogObject: 'reg7.Partner' to: ((t catalogObject: 'reg7.Partner') withAll: { 'note' -> 'second' })].
    c that: 'test_concurrent_updates_of_one_catalog_entry_conflict_once [' , m , ']'
      is: { answers. look value: db value: [:t | (t catalogObject: 'reg7.Partner') at: 'note'] }
      equals: { { 'PBConflictError: The catalog object of ''reg7.Partner'' was changed by a concurrent commit'. 'first' }. 'second' }.
    (mode at: 3) value.
    "=== test_a_catalog_update_and_a_concurrent_install_of_another_name_both_land ==="
    mode := newMode value: m. space := mode first. db := space openDatabase: 'db'. peer := (mode at: 2) value: 'db'.
    db run: [:t | t installModule: 'reg7_base'].
    m = 'cluster' ifTrue: [peer run: [:t | t setRootObject: 'sync' value: 1]].
    updater := db newTransaction. installer := peer newTransaction.
    updater setCatalogObject: 'reg7.Partner' to: ((updater catalogObject: 'reg7.Partner') withAll: { 'note' -> 'v2' }).
    installer installModule: 'reg7_a'.
    answers := { textOf value: [installer commit]. textOf value: [updater commit] }.
    first := look value: db value: [:t | { (t catalogObject: 'reg7.Partner') at: 'note'. (t catalogObject: 'reg7.Only_a') notNil }].
    updater := db newTransaction. installer := peer newTransaction.
    updater setCatalogObject: 'reg7.Partner' to: ((updater catalogObject: 'reg7.Partner') withAll: { 'note' -> 'v3' }).
    installer installModule: 'reg7_b'.
    answers := answers , { textOf value: [updater commit]. textOf value: [installer commit] }.
    c that: 'test_a_catalog_update_and_a_concurrent_install_of_another_name_both_land [' , m , ']'
      is: { answers. first. look value: db value: [:t | { (t catalogObject: 'reg7.Partner') at: 'note'. (t catalogObject: 'reg7.Only_b') notNil }] }
      equals: { #('no error' 'no error' 'no error' 'no error'). { 'v2'. true }. { 'v3'. true } }.
    (mode at: 3) value.
    "=== a concurrent install between the pre-pass and the lock step (rc6 _commit_registry under the lock with
     imports=False, then _import_for_commit outside it and the lock step again, review I-1): the merge under the root
     needs a declaration the commit never compiled; it is compiled outside the root and the commit lands ==="
    mode := newMode value: m. space := mode first. db := space openDatabase: 'db'. peer := (mode at: 2) value: 'db'.
    t1 := InstallRacedTransaction _on: db.
    t1 after: [peer run: [:t | t installModule: 'reg7_b']].
    t1 installModule: 'reg7_a'.
    answers := { textOf value: [t1 commit]. t1 rounds }.
    c that: 'a concurrent install between the pre-pass and the lock step: its declarations are compiled outside the root, then the commit lands ['
        , m , ']'
      is: { answers. installed value: db } equals: { { 'no error'. 1 }. #('base' 'reg7_b' 'reg7_a') }.
    (mode at: 3) value.
    "=== the semantic catalog merged at publication (rc6 _merged_semantic_catalog at commit, transactions.py:4136-4185;
     phase 5, Task 8, which replaced Task 7's conflict): a concurrent commit installs erp_crm, writing __semanticCatalog,
     between this commit's pre-pass and its lock step; installModule: composed over the snapshot's catalog (none), and
     the build merges the catalog current where it runs, add-if-absent, for the committed list: the commit lands with
     the union, and the catalog covers it (st_install_to_py.sh runs the same race with rc6 writing the catalog). The
     item of reg7_a was computed at the call for the list base, reg7_a; the committed list is another, so the merge
     asks for the items of that list, the commit computes them outside the root and runs its lock step a second time
     (fix round 1, decision P5-30: the item of a module depends on the registry it is read from) ==="
    mode := newMode value: m. space := mode first. db := space openDatabase: 'db'. peer := (mode at: 2) value: 'db'.
    t1 := InstallRacedTransaction _on: db.
    t1 after: [peer run: [:t | t installModule: 'erp_crm']].
    t1 installModule: 'reg7_a'.
    answers := { textOf value: [t1 commit]. t1 rounds }.
    c that: 'a semantic catalog written between the pre-pass and the lock step: the union lands, the catalog merged under the root covers it ['
        , m , ']'
      is: { answers. installed value: db.
        look value: db value: [:t | ((t getRootObject: '__semanticCatalog') at: 'module_set') asArray].
        look value: db value: [:t | (t semanticSession catalog at: 'module_set') asArray] }
      equals: { { 'no error'. 2 }. #('base' 'erp_model' 'erp_labels' 'erp_crm' 'reg7_a').
        #('base' 'erp_crm' 'erp_labels' 'erp_model' 'reg7_a'). #('base' 'erp_crm' 'erp_labels' 'erp_model' 'reg7_a') }.
    (mode at: 3) value.
    "=== a value of __semanticCatalog that is not a catalog, written between the pre-pass and the lock step (what a raw
     writer of another language may write): the merge under the root reads it as rc6's semantic_catalog_root does, a
     PBCorruptionError, and nothing of the install lands ==="
    mode := newMode value: m. space := mode first. db := space openDatabase: 'db'. peer := (mode at: 2) value: 'db'.
    t1 := InstallRacedTransaction _on: db.
    t1 after: [writer := InstallRawWriter _on: peer.
      writer rawWrite: '__semanticCatalog' value: (PBObject withAll: { 'kind' -> 'a catalog' }).
      writer commit].
    t1 installModule: 'reg7_a'.
    answers := { textOf value: [t1 commit]. t1 rounds }.
    c that: 'a raw __semanticCatalog written between the pre-pass and the lock step: rc6''s corruption error, nothing lands ['
        , m , ']'
      is: { answers. installed value: db. look value: db value: [:t | t getRootObject: '__catalog'] }
      equals: { { 'PBCorruptionError: Semantic root ''__semanticCatalog'': its value is a DBObject, not a proto_db.catalog.SemanticCatalog'. 0 }.
        #(). nil }.
    (mode at: 3) value.
    "=== test_concurrent_installs_land_without_conflicts (8 actors, two per module, one base) ==="
    mode := newMode value: m. space := mode first. db := space openDatabase: 'db'.
    modules := #('reg7_a' 'reg7_b' 'reg7_c' 'reg7_d').
    txs := (0 to: 7) collect: [:i | db newTransaction].
    results := ((0 to: 7) collect: [:i |
      Installer new asActor commit: (txs at: i + 1) installing: (modules at: i \\ 4 + 1) root: 'thread' , i printString value: i])
      collect: [:f | [f waitWithin: 120000] on: Error do: [:e | e return: { #hung. e class name }]].
    finalOf := [:aDb :aPrefix | look value: aDb value: [:t | | list |
      list := t installedModules.
      { list first. (list allButFirst asArray sort: [:a :b | a <= b]).
        (#('reg7.Only_a' 'reg7.Only_b' 'reg7.Only_c' 'reg7.Only_d' 'reg7.Shared' 'base') collect: [:n | ((t catalogObject: n) ifNil: [n , ' missing'] ifNotNil: [:o | { o _persistedParents asArray = { n }. o _oid }])]) asArray.
        ((0 to: 7) collect: [:i | t getRootObject: aPrefix , i printString]) asArray }]].
  "finalOf's catalog part is { parents are the name. oid } per name (rc6 _check_final compares the oids across
     storage instances); shapeOf keeps the parents flags only, to compare with the expected shape."
    shapeOf := [:aFinal | { aFinal first. aFinal at: 2.
      ((aFinal at: 3) collect: [:each | each isArray ifTrue: [each first] ifFalse: [each]]) asArray. aFinal at: 4 }].
    c that: 'test_concurrent_installs_land_without_conflicts [' , m , ']'
      is: { results asArray. shapeOf value: (finalOf value: db value: 'thread').
        "rc6: THREADS + 1 versions. In the cluster mode each read through look first commits the root 'sync' (its value
         counts those commits), so they are counted from that root and taken off (ledger line 88), not written in."
        db history size - ([:t | | n | [n := (t getRootObject: 'sync') ifNil: [0]] ensure: [t abort]. n] value: db newTransaction) }
      equals: { Array new: 8 withAll: 'ok'. { 'base'. modules. Array new: 6 withAll: true. (0 to: 7) asArray }. 8 + 1 }.
    (mode at: 3) value.
    "=== a semantic install raced by a plain install of a module the catalog lacks (phase 5, Task 8 fix round 1): the
     transaction installs acme_sales (it writes the catalog) into a database without one; before it commits, the peer
     installs reg7_a, which writes none. The committed list holds reg7_a, whose Module item the transaction never
     computed: the merge asks for it, the commit computes it outside the root from reg7_a's declarations and runs its
     lock step again (rc6 _commit_registry imports and reruns), and the catalog published covers the whole list ==="
    mode := newMode value: m. space := mode first. db := space openDatabase: 'db'. peer := (mode at: 2) value: 'db'.
    first := db newTransaction.
    first installModule: 'acme_sales'.
    peer run: [:t | t installModule: 'reg7_a'].
    c that: 'a semantic install raced by a plain install of a module the catalog lacks commits, its item computed outside the root ['
        , m , ']'
      is: { textOf value: [first commit]. look value: db value: [:t | | stored union |
        stored := PBCatalogModel fromAtoms: t.
        union := PBSemanticStore mergedModel: nil registry: (PBRegistry _build: (PBRegistry _checkList: t installedModules asArray)
          declarations: (PBRegistry declarationsOf: t installedModules asArray in: space moduleDirectory)) statements: nil.
        stored isNil ifTrue: [#('no catalog')] ifFalse: [
        { (t installedModules asArray sort: [:a :b | a <= b]). (stored at: 'module_set') asArray.
          (PBCatalogModel canonicalBytes: stored) = (PBCatalogModel canonicalBytes: union) }]] }
      equals: { 'no error'. { #('acme_sales' 'base' 'reg7_a'). #('acme_sales' 'base' 'reg7_a'). true } }.
    (mode at: 3) value.
    "=== the recomposition under the root never adds an unaudited rule to a stored type (phase 5, Task 8 fix round 1;
     decision P5-31: stricter than rc6). The transaction installs gate_lower (with gate_base) into a database without a
     catalog: its call audits nothing, as there is no stored type. Before it commits, the peer installs gate_base, so
     gate.Item becomes a stored type. The merge under the root recomposes over that catalog, and the end peers of
     cardinality 1..* would land on a stored type whose records no audit read: the commit is a retryable
     PBConflictError naming it, and the retry's call audits it (no gate.Item is stored before Task 9 writes entities,
     so the retry installs; semantic_install.st shows the same audit refusing over rc6's stored items) ==="
    mode := newMode value: m. space := mode first. db := space openDatabase: 'db'. peer := (mode at: 2) value: 'db'.
    first := db newTransaction.
    first installModule: 'gate_lower'.
    peer run: [:t | t installModule: 'gate_base'].
    c that: 'a recomposition under the root that adds a requirement to a stored type no audit read is a retryable conflict ['
        , m , ']'
      is: { textOf value: [first commit].
        textOf value: [db run: [:t | t installModule: 'gate_lower']].
        installed value: db }
      equals: { 'PBConflictError: The semantic catalog a concurrent commit changed makes this install add to the stored types what its audit at the installModule: call did not read (the requirement the end ''peers'' of cardinality ''1..*'' on gate.Item); the retry audits it'.
        'no error'.
        #('base' 'gate_base' 'gate_lower') }.
    (mode at: 3) value.
    "=== test_concurrent_semantic_installs_compose_the_union (test_semantic_install_concurrency.py; phase 5, Task 8):
     from one base with acme_sales installed (a semantic catalog), 2 and then 8 actors, 3 rounds each, each install semc_0<i> in a transaction
     started before any commits, committing directly (never retried): every install lands, and the stored catalog is
     the composition of the union, each module composed once. In the cluster mode a commit may also meet the
     permission's send reserve (a retryable PBConflictError of the cluster's lease, never of the installs), so there
     each actor runs its install with db run: (retried); the installs still start from one base ==="
    "rc6 runs it for 2 and for 8 actors (parametrize count), ROUNDS = 3 rounds each over a new space (ledger line 84)."
    #(2 8) do: [:count | 1 to: 3 do: [:round |
    mode := newMode value: m. space := mode first. db := space openDatabase: 'db'.
    db run: [:t | t installModule: 'acme_sales'].
    modules := (1 to: count) collect: [:i | 'semc_0' , i printString].
    txs := (1 to: count) collect: [:i | db newTransaction].
    "The retries of the cluster mode, traced (ledger line 95): each must be one the cluster's permission asked for (its
     text 'Node <id>: ...'), never one the installs caused (rc6's test: 0 conflicts)."
    space _traceCommits: true.
    results := ((1 to: count) collect: [:i |
      m = 'cluster'
        ifTrue: [(txs at: i) abort. Installer new asActor run: db installing: (modules at: i) root: 'semc' , i printString value: i]
        ifFalse: [Installer new asActor commit: (txs at: i) installing: (modules at: i) root: 'semc' , i printString value: i]])
      collect: [:f | [f waitWithin: 120000] on: Error do: [:e | e return: { #hung. e class name }]].
    c that: 'test_concurrent_semantic_installs_compose_the_union [' , m , ', ' , count printString , ' actors, round '
        , round printString , ']'
      is: { results asArray. look value: db value: [:t | | stored union |
        stored := PBCatalogModel fromAtoms: t.
        union := PBSemanticStore mergedModel: nil registry: t registry statements: nil.
        { (t installedModules asArray sort: [:a :b | a <= b]).
          ((1 to: count) collect: [:i | t getRootObject: 'semc' , i printString]) asArray.
          (PBCatalogModel canonicalBytes: stored) = (PBCatalogModel canonicalBytes: union).
          (PBCatalogModel canonicalBytes: t semanticSession catalog) = (PBCatalogModel canonicalBytes: union).
          ((space _commitTrace select: [:ev | ev first == #attempt]) reject: [:ev | (ev at: 6) beginsWith: 'Node ']) size.
          (modules collect: [:name | [((((stored at: 'entities') at: (((((stored at: 'modules') at: name) at: 'extensions') first) at: 'extends'))
            at: 'attributes') select: [:a | (a at: 'name') = (name , '_note')]) size]
            on: Error do: [:e | e return: name , ' missing from ' , (PBItemMap keysOf: (stored at: 'modules')) printString]]) asArray }] }
      equals: { Array new: count withAll: 'ok'.
        { (#('base' 'acme_sales') , modules asArray) sort: [:a :b | a <= b]. (1 to: count) asArray. true. true. 0. Array new: count withAll: 1 } }.
    (mode at: 3) value]]].
  "=== two storage instances over one directory (standalone and group) ==="
  (aModes reject: [:x | x = 'cluster']) do: [:m | | d open |
    d := fresh value.
    open := [m = 'standalone' ifTrue: [PBObjectSpace storage: (PBFileStorage path: d)]
      ifFalse: [InstallGroupSpace storage: (PBFileStorage path: d)]].
    s1 := open value.
    m = 'group' ifTrue: [s1 newDatabase: 'filler'].
    s1 newDatabase: 'db'.
    s2 := open value.
    first := (s1 openDatabase: 'db') newTransaction.
    second := (s2 openDatabase: 'db') newTransaction.
    first installModule: 'reg7_a'.
    second installModule: 'reg7_b'.
    answers := { textOf value: [first commit]. textOf value: [second commit] }.
    c that: 'test_installs_from_two_file_storage_instances_over_one_directory_both_land [' , m , ']'
      is: { answers. installed value: (s1 openDatabase: 'db'). installed value: (s2 openDatabase: 'db') }
      equals: { #('no error' 'no error'). #('base' 'reg7_a' 'reg7_b'). #('base' 'reg7_a' 'reg7_b') }.
    s1 close. s2 close.
    "test_installs_from_two_storage_instances_all_land: 8 actors over two instances, run: retrying a lost race. The
     standalone mode only: two group-mode spaces over one directory would make their filler commits conflict with
     each other (_group_mode.st writes one filler root), which is the helper's limit, not the installs'."
    m = 'standalone' ifTrue: [
    d := fresh value.
    s1 := open value.
    m = 'group' ifTrue: [s1 newDatabase: 'filler'].
    s1 newDatabase: 'db'.
    s2 := open value.
    db1 := s1 openDatabase: 'db'. db2 := s2 openDatabase: 'db'.
    modules := #('reg7_a' 'reg7_b' 'reg7_c' 'reg7_d').
    results := ((0 to: 7) collect: [:i |
      Installer new asActor run: (i even ifTrue: [db1] ifFalse: [db2]) installing: (modules at: i \\ 4 + 1) root: 't' , i printString value: i])
      collect: [:f | [f waitWithin: 120000] on: Error do: [:e | e return: { #hung. e class name }]].
    c that: 'test_installs_from_two_storage_instances_all_land [' , m , ']'
      is: { results asArray. (finalOf value: db1 value: 't') = (finalOf value: db2 value: 't'). shapeOf value: (finalOf value: db1 value: 't') }
      equals: { Array new: 8 withAll: 'ok'. true. { 'base'. modules. Array new: 6 withAll: true. (0 to: 7) asArray } }.
    s1 close. s2 close].
    "test_a_union_unbuildable_because_of_a_concurrent_install_is_a_conflict: the concurrently installed module has no
     Smalltalk version in this space's directory (another process, another module set installed it)."
    d := fresh value.
    s1 := open value.
    m = 'group' ifTrue: [s1 newDatabase: 'filler'].
    s1 newDatabase: 'db'.
    s2 := m = 'standalone'
      ifTrue: [PBObjectSpace storage: (PBFileStorage path: d) directory: (PBModuleDirectory modules: { PBBaseModule. Reg7YModule })]
      ifFalse: [InstallGroupSpace storage: (PBFileStorage path: d) directory: (PBModuleDirectory modules: { PBBaseModule. Reg7YModule })].
    late := (s2 openDatabase: 'db') newTransaction.
    late installModule: 'reg7_y'.
    (s1 openDatabase: 'db') run: [:t | t installModule: 'reg7_a'].
    c that: 'test_a_union_unbuildable_because_of_a_concurrent_install_is_a_conflict [' , m , ']'
      is: { textOf value: [late commit]. installed value: (s1 openDatabase: 'db') }
      equals: { 'PBConflictError: The union of this transaction''s modules with the concurrently installed ''reg7_a'' cannot be built: Module ''reg7_a'' has no Smalltalk version in this image: no PBModule subclass declares it (load its file with Import from:)'.
        #('base' 'reg7_a') }.
    s1 close. s2 close.
    "test_the_commit_builds_the_registry_before_its_lock_step: every declaration a commit compiles, the merged list's
     included after a concurrent install, is compiled outside the root."
    d := fresh value.
    trace := Atom on: #().
    dir := InstallTracingDirectory on: trace.
    s1 := m = 'standalone' ifTrue: [PBObjectSpace storage: (PBFileStorage path: d) directory: dir]
      ifFalse: [InstallGroupSpace storage: (PBFileStorage path: d) directory: dir].
    m = 'group' ifTrue: [s1 newDatabase: 'filler'].
    db := s1 newDatabase: 'db'.
    first := db newTransaction. second := db newTransaction.
    first installModule: 'reg7_a'.
    second installModule: 'reg7_crm'.
    first commit.
    answers := { textOf value: [second commit] }.
    c that: 'test_the_commit_builds_the_registry_before_its_lock_step [' , m , ']'
      is: { answers. installed value: db. (trace value collect: [:a | a key]) asSet asArray asSortedCollection asArray.
        trace value anySatisfy: [:a | a value] }
      equals: { #('no error'). #('base' 'reg7_a' 'reg7_base' 'reg7_contacts' 'reg7_crm').
        #('base' 'reg7_a' 'reg7_base' 'reg7_contacts' 'reg7_crm'). false }.
    s1 close].
  "=== the cluster mode: two nodes, and records with parents on a cluster node ==="
  (aModes includes: 'cluster') ifTrue: [
  mode := newMode value: 'cluster'. space := mode first. db := space openDatabase: 'db'. peer := (mode at: 2) value: 'db'.
  first := db newTransaction. second := peer newTransaction.
  first installModule: 'reg7_a'.
  second installModule: 'reg7_b'.
  answers := { textOf value: [first commit]. textOf value: [second commit] }.
  c that: 'test_concurrent_installs_on_two_cluster_nodes_both_land [cluster]'
    is: { answers. installed value: peer }
    equals: { #('no error' 'no error'). #('base' 'reg7_a' 'reg7_b') }.
  db run: [:t | | p |
    p := PBObject withAll: { 'kind' -> 'parent' }.
    t setRootObject: 'child' value: (PBObject withAll: { 'n' -> 1 } parents: { p. 'acme.Base' })].
  c that: 'test_parents_round_trip_through_a_tiered_cluster_node [cluster]'
    is: ({ db. peer } collect: [:aDb | aDb run: [:t | t setRootObject: 'sync' value: 1]. aDb run: [:t | | ch |
      ch := t getRootObject: 'child'.
      ch isNil ifTrue: [nil] ifFalse: [{ ch at: 'n'. (ch _persistedParents asArray first) at: 'kind'. ch _persistedParents asArray last }]]]) asArray
    equals: #(#(1 'parent' 'acme.Base') #(1 'parent' 'acme.Base')).
  (mode at: 3) value.
  ].
