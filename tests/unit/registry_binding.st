"EXPECT: ok 82"
"The space binding, read side (plan phase 2, Task 9a; proto_db v2.0.0rc6 transactions.py:1088-1470 and
 :3136-3146, :3820-3858; decisions P2-2, P2-12, P2-13, P2-14; rc6 tests tests/unit/test_registry_database.py
 and test_registry_load_order.py, whose rows in registry_checklist.tsv name the checks below).

 The spaces are written by hand (_spaces.st, SpaceBuilder): each database root lists a hand-built
 ModuleList payload (alias 22, as registry_roots.st builds them) and holds the roots plain (a record with
 x = 1), thing (label 't', the registry-name parent acme.sales.Order), partner (the parent acme.Partner) and
 the mutable cell m (thing). Another writer is simulated by writing a new segment and rewriting space.root
 while the space is open (Step 1 of the task: a PBFileStorage opened before reads them at the next
 transaction start). The modules are those of the rc6 registry vector, as module classes
 (tests/conformance/_rc6_registry_fixture.st): L1 = base, conformance.base (acme.Partner kind = 'partner');
 L2 = L1 and conformance.sales (acme.sales.Order, parent acme.Partner, status = 'draft').

 The binding is taken when a transaction starts and builds nothing; its registry is built at the first
 lookup that needs it. A list the space never adopted is the mismatch, never rebuilt automatically;
 reloadRegistry: rebuilds and rebinds. An older version of an adopted list gets a binding of its own and
 never moves the database's binding. As-of reads never bind. A view the space makes (PBObjectSpace >>
 view:, which names no database) uses the fallback: the one bound module set. The cluster rule is driven
 through PBSpaceRegistries >> _committedOrigin:, a test hook."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_spaces'.
Import from: '../conformance/_rc6_registry_fixture'.

"PBSpaceRegistries whose read of a database's current list runs aBlock once, right after its first read:
 the moment between reload:'s read and its rebind, made deterministic."
PBSpaceRegistries subclass: #BindingHookRegistries instanceVariableNames: 'hook reads'.
BindingHookRegistries >> afterFirstRead: aBlock
  hook := aBlock.
  reads := 0.
BindingHookRegistries >> reads
  ^ reads.
BindingHookRegistries >> _currentListOf: aName
  | answer |
  answer := super _currentListOf: aName.
  hook isNil ifTrue: [^ answer].
  reads := reads + 1.
  reads = 1 ifTrue: [hook value].
  ^ answer.

"PBSpaceRegistries whose next read of a roots dictionary's list (_readListed:) runs aBlock with the
 dictionary instead, once, and that counts its reads: a failed read and a race, made deterministic."
PBSpaceRegistries subclass: #ListedHookRegistries instanceVariableNames: 'readHook reads'.
ListedHookRegistries >> onRead: aBlock
  readHook := aBlock.
  reads := 0.
ListedHookRegistries >> reads
  ^ reads.
ListedHookRegistries >> _readListed: aRootsDictionary
  | hook |
  reads := (reads ifNil: [0]) + 1.
  hook := readHook.
  readHook := nil.
  hook isNil ifFalse: [^ hook value: aRootsDictionary].
  ^ super _readListed: aRootsDictionary.

| c t bytes deps l1 l2 l2b textOf write open full tmp dirA dirB dirC dirD dirE refs space db tr tr0 tr1 tr2 tr3
  tr4 tr5 tr6 trc ta tb td te r2 r3 ra rb ro rOther before binding mismatchL1L2 snap entry value pager err
  spaceB spaceD reg answer thing a b cdb d e plain other noModules |
c := Check new.
t := [:items | PBTuple withAll: items].
bytes := [:n | ByteArray withAll: ((1 to: 16) asArray collect: [:i | n])].
deps := [:name | name = 'conformance.sales' ifTrue: [#('conformance.base')] ifFalse: [#()]].
l1 := #('base' 'conformance.base').
l2 := #('base' 'conformance.base' 'conformance.sales').
l2b := #('base' 'conformance.sales' 'conformance.base').
full := Rc6RegistryFixture moduleClasses.
"'<error class>: <text>' of what aBlock signals, or 'no error'."
textOf := [:aBlock | [aBlock value. 'no error'] on: PBDBError do: [:e | e class name asString , ': ' , e messageText]].
mismatchL1L2 := [:name | 'PBValidationError: Database ''' , name , ''': registry built for modules [''base'', ''conformance.base''] but the database lists [''base'', ''conformance.base'', ''conformance.sales'']; there is no automatic rebuild: call PBObjectSpace >> reloadRegistry: ''' , name , ''' to rebuild it'].
"Writes a segment (16 bytes of aSeg) and space.root into aDir: a SpaceRoot of the databases aSpecs, each
 { name. its module list, nil for no __currentModules, or #corrupt. version. previous DatabaseRoot ref or
 nil }, or { name. #keep. a DatabaseRoot ref } for a database another segment holds; oids from aFrom on.
 Answers name -> the DatabaseRoot ref."
write := [:aDir :aSeg :aFrom :aSpecs |
  | builder counter next out root |
  builder := SpaceBuilder segment: (bytes value: aSeg).
  counter := aFrom - 1.
  next := [counter := counter + 1. counter].
  out := Dictionary new.
  aSpecs do: [:spec |
    (spec at: 2) == #keep
      ifTrue: [out at: (spec at: 1) put: (spec at: 3)]
      ifFalse: [| roots thingRef |
        thingRef := builder add: 19 oidBytes: (bytes value: next value) state: { 'label' -> 't' } parents: { 'acme.sales.Order' }.
        roots := OrderedCollection new.
        roots add: 'plain' -> (builder add: 19 oid: next value state: { 'x' -> 1 }).
        roots add: 'thing' -> thingRef.
        roots add: 'partner' -> (builder add: 19 oidBytes: (bytes value: next value) state: { 'label' -> 'p' } parents: { 'acme.Partner' }).
        (spec at: 2) isNil ifFalse: [
          "A ModuleList (format 5): its payload is written raw, as rc6 writes it (PBModuleList modules: writes the same since phase 5, Task 5)."
          roots add: '__currentModules' -> (builder addPayload: (builder payloadOf: 22 oidBytes: (bytes value: next value)
            state: { 'modules' ->
              ((spec at: 2) == #corrupt
                ifTrue: ['x']
                ifFalse: [t value: ((spec at: 2) collect: [:n | t value: { n. t value: (deps value: n) }])]) }
            parents: #()) tag: 22)].
        out at: (spec at: 1) put: (builder databaseRoot: roots asArray mutables: { 'm' -> thingRef }
          version: (spec at: 3) previous: (spec at: 4) oids: next)]].
  root := builder spaceRoot: (aSpecs collect: [:spec | (spec at: 1) -> (out at: (spec at: 1))]) oids: next.
  builder writeTo: aDir root: root.
  out].
open := [:aDir :classes | PBObjectSpace storage: (PBFileStorage path: aDir pathString) modules: classes].
tmp := FileSystem temp / ('pbst-registry-binding-' , Smalltalk pid printString).
tmp deleteAll.
dirA := tmp / 'a'. dirB := tmp / 'b'. dirC := tmp / 'c'. dirD := tmp / 'd'. dirE := tmp / 'e'.

"=== (1) the first transaction binds without building (P2-2) ==="
write value: dirA value: 1 value: 10 value: { { 'db'. l2. 1. nil }. { 'bad'. #corrupt. 1. nil } }.
space := open value: dirA value: (Rc6RegistryFixture moduleClassesWithout: #('conformance.sales')).
db := space openDatabase: 'db'.
c that: 'opening the space binds nothing' is: (space registries bindingOf: 'db') equals: nil.
tr := db newTransaction.
c that: 'a transaction starts on a list whose module the directory lacks, and binds it'
  is: (space registries bindingOf: 'db') names equals: l2.
c that: 'the binding builds nothing' is: (space registries bindingOf: 'db') registry equals: nil.
c that: 'plain roots read without a registry' is: ((tr getRootObject: 'plain') at: 'x') equals: 1.
c that: 'an own attribute reads without a registry' is: (tr view: (tr getRootObject: 'thing')) label equals: 't'.
c that: 'test_unimportable_listed_module_raises_at_first_resolution'
  is: { textOf value: [tr registry]. textOf value: [(tr view: (tr getRootObject: 'thing')) status].
    textOf value: [(tr view: (tr getRootObject: 'thing')) at: 'kind']. textOf value: [(tr view: (tr getRootObject: 'thing')) includes: 'kind'] }
  equals: (Array new: 4 withAll: 'PBNotSupportedError: Database ''db'' lists modules this process cannot load: Module ''conformance.sales'' has no Smalltalk version in this image: no PBModule subclass declares it (load its file with Import from:)').
err := [tr registry. nil] on: PBNotSupportedError do: [:e | e return: e listedModules].
c that: 'the refusal answers listedModules, the list it cannot load' is: err equals: l2.
c that: 'a failed build is not published in the binding' is: (space registries bindingOf: 'db') registry equals: nil.
c that: 'views of two readers of one list are equal without building'
  is: (tr view: (tr getRootObject: 'thing')) = ((db snapshotAt: db history first) view: (tr getRootObject: 'thing')) equals: true.
c that: 'a transaction answers _registryKey as a snapshot does'
  is: tr _registryKey equals: (db snapshotAt: db history first) _registryKey.
tr := (space openDatabase: 'bad') newTransaction.
c that: 'a __currentModules that is not registry state starts a transaction, and binds nothing'
  is: { (tr getRootObject: 'plain') at: 'x'. space registries bindingOf: 'bad' } equals: { 1. nil }.
c that: 'and is PBCorruptionError at its first resolution'
  is: (textOf value: [tr registry])
  equals: 'PBCorruptionError: Registry root ''__currentModules'': modules is a str, not a tuple'.
c that: 'a malformed list keys no registry' is: tr _registryKey last equals: nil.
space close.

"=== (2) to (6): a foreign install, reloadRegistry:, adopted lists, as-of reads ==="
before := write value: dirB value: 2 value: 10 value: { { 'db'. l1. 1. nil }. { 'other'. l1. 1. nil } }.
space := open value: dirB value: full.
db := space openDatabase: 'db'.
tr0 := db newTransaction.
c that: 'the binding is the first transaction''s list' is: (space registries bindingOf: 'db') names equals: l1.
c that: 'test_registry_built_from_the_database_list'
  is: { tr0 registry key. (tr0 view: (tr0 getRootObject: 'partner')) kind. (tr0 view: (tr0 getRootObject: 'partner')) linearization last }
  equals: { l1. 'partner'. 'base' }.
tr := db newTransaction.
c that: 'transactions on one binding share one registry' is: tr registry == tr0 registry equals: true.
c that: 'the binding holds the registry built' is: (space registries bindingOf: 'db') registry == tr0 registry equals: true.
c that: 'test_resolution_never_runs_without_the_database_registry'
  is: { (tr view: (tr getRootObject: 'partner')) registry == tr registry. (tr view: (PBObject withAll: #() parents: { 'acme.Partner' })) kind }
  equals: { true. 'partner' }.
"Another process installs conformance.sales: a new segment and space.root."
write value: dirB value: 3 value: 70 value: { { 'db'. l2. 2. before at: 'db' }. { 'other'. #keep. before at: 'other' } }.
tr1 := db newTransaction.
c that: 'a transaction on a list the space never adopted starts and reads plain roots'
  is: { (tr1 getRootObject: 'plain') at: 'x'. (tr1 view: (tr1 getRootObject: 'thing')) label } equals: { 1. 't' }.
c that: 'test_mismatch_raises_after_a_foreign_install'
  is: { textOf value: [tr1 registry]. textOf value: [(tr1 view: (tr1 getRootObject: 'thing')) status] }
  equals: { mismatchL1L2 value: 'db'. mismatchL1L2 value: 'db' }.
err := [tr1 registry. nil] on: PBValidationError do: [:e | e return: e listedModules].
c that: 'the mismatch answers listedModules, the list the database lists' is: err equals: l2.
c that: 'a second transaction mismatches too' is: (textOf value: [db newTransaction registry]) equals: (mismatchL1L2 value: 'db').
c that: 'the first transaction keeps its binding' is: tr0 registry key equals: l1.
c that: 'the mismatch is not an automatic rebuild' is: (space registries bindingOf: 'db') names equals: l1.
c that: 'a stale database bound to another list: the fallback is the mismatch first'
  is: (textOf value: [space fallbackRegistry]) equals: (mismatchL1L2 value: 'db').
"proto_db's pager builds a Snapshot of the stale root (transactions.py Transaction.pager); protoBaseST's
 PBPager makes none (pager tokens are deferred, IQ7), so the row is ported adapted: the as-of read of the stale
 version is a snapshot taken while tr1 is stale, which builds L2's registry and must neither bind nor clear the
 mismatch. A PBPager over the stale transaction's data changes nothing either."
binding := space registries bindingOf: 'db'.
snap := db snapshotAt: db history first.
pager := PBPager on: (PBQuery from: (tr1 newList appendLast: 1)) pageSize: 1.
c that: 'test_a_pager_on_a_stale_list_keeps_the_mismatch'
  is: { snap version. snap registry key. (snap view: (snap getRootObject: 'thing')) status. pager page: 0.
    textOf value: [tr1 registry]. textOf value: [(tr1 view: (tr1 getRootObject: 'thing')) status].
    textOf value: [space fallbackRegistry]. (space registries bindingOf: 'db') == binding.
    (space registries bindingOf: 'db') names. space registries table staleFor: 'db' }
  equals: { 2. l2. 'draft'. #(1). mismatchL1L2 value: 'db'. mismatchL1L2 value: 'db'. mismatchL1L2 value: 'db'.
    true. l1. l2 }.
"--- (3) reloadRegistry: ---"
r2 := space reloadRegistry: 'db'.
tr3 := db newTransaction.
c that: 'test_reload_registry_clears_the_mismatch'
  is: { r2 key. tr3 registry == r2. (tr3 view: (tr3 getRootObject: 'thing')) status. (tr3 view: (tr3 getRootObject: 'thing')) kind }
  equals: { l2. true. 'draft'. 'partner' }.
c that: 'reloadRegistry: of a database that does not exist'
  is: (textOf value: [space reloadRegistry: 'nope']) equals: 'PBValidationError: Database ''nope'' does not exist'.
c that: 'reloadRegistry: of a name that is not a String' is: ((textOf value: [space reloadRegistry: 3]) beginsWith: 'PBValidationError: A database name') equals: true.
c that: 'a transaction that mismatched resolves after the reload adopted its list' is: tr1 registry == r2 equals: true.
c that: 'the reload clears the stale mark: the fallback is the bound registry' is: space fallbackRegistry == r2 equals: true.
c that: 'views of readers of two lists are not equal'
  is: (tr0 view: (tr0 getRootObject: 'thing')) = (tr3 view: (tr0 getRootObject: 'thing')) equals: false.
"--- (4) a transaction keeps the binding it started with ---"
tr4 := db newTransaction.
r3 := space reloadRegistry: 'db'.
tr5 := db newTransaction.
c that: 'test_a_transaction_keeps_the_registry_it_started_with'
  is: { r3 == r2. r3 key = r2 key. tr4 registry == r2. tr5 registry == r3 } equals: { false. true. true. true }.
"--- (6) as-of reads never bind ---"
binding := space registries bindingOf: 'db'.
snap := db snapshotAt: db history last.
c that: 'test_as_of_read_uses_that_version_list'
  is: { snap registry key. (snap view: (snap getRootObject: 'thing')) status. db history size.
    (db snapshotAt: db history first) registry key. (tr5 view: (snap getRootObject: 'thing')) status }
  equals: { l1. nil. 2. l2. 'draft' }.
c that: 'an as-of read changes neither the binding nor the fallback'
  is: { (space registries bindingOf: 'db') == binding. space fallbackRegistry == r3 } equals: { true. true }.
snap := db snapshotAt: db history first.
c that: 'test_as_of_read_of_the_bound_list_needs_no_scope'
  is: { (snap view: (snap getRootObject: 'thing')) status. (space view: (snap getRootObject: 'thing')) status } equals: { 'draft'. 'draft' }.
entry := db history last.
value := entry getMutable: 'm'.
c that: 'test_history_values_are_as_of_reads'
  is: { (space view: value) status. ((db snapshotAt: entry) view: value) status. (space registries bindingOf: 'db') == binding }
  equals: { 'draft'. nil. true }.
"--- (5) an adopted list of an older version: the root rewritten back to L1's version ---"
write value: dirB value: 4 value: 130 value: { { 'db'. #keep. before at: 'db' }. { 'other'. #keep. before at: 'other' } }.
tr6 := db newTransaction.
c that: 'an older version of an adopted list: no mismatch, a binding of its own'
  is: { tr6 registry key. tr6 registry == tr0 registry. (tr6 view: (tr6 getRootObject: 'thing')) status } equals: { l1. false. nil }.
c that: 'an older version does not move the binding'
  is: { (space registries bindingOf: 'db') == binding. space fallbackRegistry == r3 } equals: { true. true }.
c that: 'its registry is kept for the transaction' is: tr6 registry == tr6 registry equals: true.
space close.

"=== (7) the fallback, several databases ==="
write value: dirC value: 5 value: 10 value: {
  { 'a'. l1. 1. nil }. { 'b'. l1. 1. nil }. { 'c'. nil. 1. nil }. { 'd'. l2. 1. nil } }.
space := open value: dirC value: full.
a := space openDatabase: 'a'. b := space openDatabase: 'b'. cdb := space openDatabase: 'c'. d := space openDatabase: 'd'.
"Read through a snapshot: an as-of read binds nothing."
thing := (a snapshotAt: a history first) getRootObject: 'thing'.
c that: 'no bound database: no fallback registry' is: space fallbackRegistry equals: nil.
c that: 'no bound database: a lookup reaching a registry name needs a registry'
  is: ((textOf value: [(space view: thing) status]) beginsWith: 'PBNotSupportedError: registry name ''acme.sales.Order'' needs a registry')
  equals: true.
c that: 'a view of the space reads own attributes without a registry' is: (space view: thing) label equals: 't'.
trc := cdb newTransaction.
c that: 'test_plain_objects_in_a_database_without_modules_are_unchanged'
  is: { trc registry. (trc getRootObject: 'plain') at: 'x'. (trc view: (trc getRootObject: 'plain')) missing.
    ((textOf value: [(trc view: (trc getRootObject: 'thing')) status]) includesSubstring: 'needs a registry') }
  equals: { nil. 1. nil. true }.
c that: 'a database listing no modules is bound to the empty list and ignored by the fallback'
  is: { (space registries bindingOf: 'c') names. space fallbackRegistry } equals: { #(). nil }.
ta := a newTransaction.
ra := ta registry.
c that: 'test_an_undetermined_database_uses_the_one_bound_list'
  is: { space fallbackRegistry == ra. (space view: (ta getRootObject: 'partner')) kind } equals: { true. 'partner' }.
c that: 'test_a_database_without_modules_never_resolves_through_another_databases_registry'
  is: { cdb newTransaction registry. (textOf value: [(cdb newTransaction view: thing) kind]) includesSubstring: 'needs a registry'.
    ((cdb snapshotAt: cdb history first) registry) }
  equals: { nil. true. nil }.
tb := b newTransaction.
rb := tb registry.
c that: 'two databases of one list: two builds, equal, the fallback the most recent binding''s'
  is: { rb == ra. rb = ra. space fallbackRegistry == rb } equals: { false. true. true }.
ro := space reloadRegistry: 'a'.
c that: 'test_reload_of_one_database_leaves_the_others'
  is: { ro == ra. b newTransaction registry == rb. a newTransaction registry == ro. ta registry == ra.
    space fallbackRegistry == ro. (space view: (ta getRootObject: 'partner')) kind }
  equals: { false. true. true. true. true. 'partner' }.
c that: 'test_a_plain_database_changes_nothing'
  is: { (ta view: thing) linearization last. (ta view: (ta getRootObject: 'partner')) kind. a newTransaction registry key }
  equals: { 'base'. 'partner'. l1 }.
td := d newTransaction.
c that: 'test_an_undetermined_database_in_a_space_of_several_lists_raises'
  is: { textOf value: [space fallbackRegistry]. textOf value: [(space view: thing) status] }
  equals: (Array new: 2 withAll: 'PBUserError: A record viewed through the space (PBObjectSpace >> view:, which names no database) needs a registry, and the databases of this space list different modules (''a'', ''b'', ''d''): view it through a transaction or a snapshot of the intended database (PBTransaction >> view:, PBSnapshot >> view:)').
c that: 'test_a_shared_record_resolves_by_the_reader_whatever_the_load_order'
  is: { (ta view: thing) status. (td view: thing) status. (td view: thing) kind. (ta view: thing) status }
  equals: { nil. 'draft'. 'partner'. nil }.
space close.

"--- two orders of one set are one list (R257, Review Focus 7) ---"
write value: dirD value: 6 value: 10 value: { { 'd'. l2. 1. nil }. { 'e'. l2b. 1. nil } }.
space := open value: dirD value: full.
td := (space openDatabase: 'd') newTransaction.
te := (space openDatabase: 'e') newTransaction.
c that: 'test_the_space_fallback_treats_two_orders_of_one_set_as_one_list'
  is: { td registry key. te registry key. space fallbackRegistry == te registry.
    (space view: (td getRootObject: 'thing')) status }
  equals: { l2. l2. true. 'draft' }.
space close.

"=== (8) the cluster rule, through the committed-origin hook ==="
refs := write value: dirE value: 7 value: 10 value: { { 'db'. l1. 1. nil } }.
space := open value: dirE value: full.
reg := space registries.
c that: 'a space without a coordinator has no committed origin' is: reg committedOrigin equals: nil.
reg _committedOrigin: [#(1 15)].
c that: 'the hook is set once'
  is: (textOf value: [reg _committedOrigin: [nil]]) equals: 'PBUserError: PBSpaceRegistries: the committed-origin hook is set once'.
c that: 'the hook answers the committed origin' is: reg committedOrigin equals: #(1 15).
answer := reg started: 'db' names: l1 key: #(1 1) origin: #(1 10).
c that: 'the first start binds, origin kept' is: { answer names. answer origin. answer seq } equals: { l1. #(1 10). 1 }.
write value: dirE value: 8 value: 70 value: { { 'db'. l2. 2. refs at: 'db' } }.
r2 := space reloadRegistry: 'db'.
c that: 'a reload binds L2 (a version without a coordinator: label 0, no origin)'
  is: { (reg bindingOf: 'db') names. (reg bindingOf: 'db') key. (reg bindingOf: 'db') origin. (reg bindingOf: 'db') registry == r2 }
  equals: { l2. #(0 2). nil. true }.
answer := reg started: 'db' names: l1 key: #(2 5) origin: #(2 20).
c that: 'an adopted list of a later version moves the binding'
  is: { answer == (reg bindingOf: 'db'). answer names. answer origin } equals: { true. l1. #(2 20) }.
answer := reg started: 'db' names: l2 key: #(1 2) origin: #(1 12).
c that: 'a binding above the committed origin: another transaction marks it stale and keeps a binding of its own'
  is: { answer names. answer seq. (reg bindingOf: 'db') names. reg table staleFor: 'db' } equals: { l2. 0. l1. l2 }.
c that: 'the stale mark is the fallback''s mismatch'
  is: (textOf value: [space fallbackRegistry])
  equals: 'PBValidationError: Database ''db'': registry built for modules [''base'', ''conformance.base''] but the database lists [''base'', ''conformance.base'', ''conformance.sales'']; there is no automatic rebuild: call PBObjectSpace >> reloadRegistry: ''db'' to rebuild it'.
answer := reg started: 'db' names: l2 key: #(1 2) origin: #(1 15).
c that: 'a transaction whose origin is the committed one replaces the binding'
  is: { answer == (reg bindingOf: 'db'). answer names. answer origin. reg table staleFor: 'db'. space fallbackRegistry key }
  equals: { true. l2. #(1 15). nil. l2 }.
c that: 'a list never adopted answers no binding'
  is: (reg started: 'db' names: #('base') key: #(9 9) origin: #(9 9)) equals: nil.
c that: 'and the mismatch through boundFor:'
  is: (textOf value: [reg boundFor: 'db' names: #('base') key: #(9 9) origin: #(9 9)])
  equals: 'PBValidationError: Database ''db'': registry built for modules [''base'', ''conformance.base'', ''conformance.sales''] but the database lists [''base'']; there is no automatic rebuild: call PBObjectSpace >> reloadRegistry: ''db'' to rebuild it'.
c that: 'the adopted lists are never pruned' is: (reg table adoptedFor: 'db') equals: { l1. l2 }.
space close.

"=== (9) reload: finds a newer binding, and the newer version is current by its re-read ===
 (proto_db reload, transactions.py:1307-1312: observed, read again, observed := None.) The registries bound
 L1 at version 1, then a first reload bound L2 at version 2 (both lists adopted). Between a second reload's
 read (L2, version 2) and its rebind, another writer publishes version 3 listing L1 and a transaction on it
 binds L1 at { 0. 3 } (adopted, later). The rebind finds that binding ordering after what it read, reads
 again (version 3 now current), and reloads the newer version: L1 at { 0. 3 }, a new binding."
dirE := tmp / 'f'.
refs := write value: dirE value: 9 value: 10 value: { { 'db'. l1. 1. nil } }.
space := open value: dirE value: full.
reg := BindingHookRegistries space: space.
reg started: 'db' names: l1 key: #(0 1) origin: nil.
refs := write value: dirE value: 10 value: 60 value: { { 'db'. l2. 2. refs at: 'db' } }.
reg reload: 'db'.
reg afterFirstRead: [
  write value: dirE value: 11 value: 120 value: { { 'db'. l1. 3. refs at: 'db' } }.
  answer := reg started: 'db' names: l1 key: #(0 3) origin: nil].
r2 := reg reload: 'db'.
c that: 'a binding newer than reload:''s read: the reload reads again and reloads the newer version'
  is: { reg reads. answer key. r2 key. (reg bindingOf: 'db') key. (reg bindingOf: 'db') names.
    (reg bindingOf: 'db') == answer. (reg bindingOf: 'db') registry == r2 }
  equals: { 2. #(0 3). l1. #(0 3). l1. false. true }.
space close.

"=== (10) a version's module list is read once (decision P2-25) ===
 A start reads the list of its version's roots dictionary through the space's registries
 (PBSpaceRegistries >> _listedIn:database:), keyed by the pointer of that dictionary. A stored record never
 changes, so a start on a version whose list was read reads nothing, and a start on any other version reads
 that version's list: a foreign install is seen at the next start, as before. Only a list is kept: a read
 that answers nil is read again at the next start. The kept Array never reaches a caller: every public edge
 answers a copy."
dirE := tmp / 'g'.
refs := write value: dirE value: 12 value: 10 value: { { 'db'. l1. 1. nil }. { 'c'. nil. 1. nil }. { 'bad'. #corrupt. 1. nil } }.
space := open value: dirE value: full.
reg := space registries.
db := space openDatabase: 'db'.
tr0 := db newTransaction.
plain := space _databaseRootNamed: 'db' in: space _currentSpaceRoot.
answer := reg _listedIn: plain database: 'db'.
c that: 'a start on a version whose list was read reads nothing: the roots dictionary stays unloaded'
  is: { answer. plain objects isLoaded.
    answer == (reg _listedIn: (space _databaseRootNamed: 'db' in: space _currentSpaceRoot) database: 'db') }
  equals: { l1. false. true }.
c that: 'starts on one version share the list read, which the binding holds'
  is: (reg bindingOf: 'db') _names == answer equals: true.
c that: 'the public edges answer copies: listedIn:database: and PBBinding >> names'
  is: { reg listedIn: plain database: 'db'. (reg listedIn: plain database: 'db') == answer.
    (reg bindingOf: 'db') names. (reg bindingOf: 'db') names == answer }
  equals: { l1. false. l1. false }.
other := (reg bindingOf: 'db') names.
other at: 2 put: 'changed'.
c that: 'changing a copy changes nothing kept'
  is: { reg _listedIn: plain database: 'db'. (reg bindingOf: 'db') names. db newTransaction registry key }
  equals: { l1. l1. l1 }.
c that: 'a database listing no modules: the empty list, bound, no registry'
  is: { reg listedIn: (space _databaseRootNamed: 'c' in: space _currentSpaceRoot) database: 'c'.
    (space openDatabase: 'c') newTransaction registry. (reg bindingOf: 'c') names }
  equals: { #(). nil. #() }.
c that: 'a list that is not registry state: nil at every start, nothing kept, never bound, PBCorruptionError at each first resolution'
  is: { reg listedIn: (space _databaseRootNamed: 'bad' in: space _currentSpaceRoot) database: 'bad'.
    textOf value: [(space openDatabase: 'bad') newTransaction registry].
    textOf value: [(space openDatabase: 'bad') newTransaction registry]. reg bindingOf: 'bad'. reg _listedEntryOf: 'bad' }
  equals: { nil. 'PBCorruptionError: Registry root ''__currentModules'': modules is a str, not a tuple'.
    'PBCorruptionError: Registry root ''__currentModules'': modules is a str, not a tuple'. nil. nil }.
"A failed read (ListedHookRegistries: the first read answers nil, as PBRegistryRoots
 listedModulesOrNilIn: answers for a PBCorruptionError, such as a segment that could not be opened at that
 moment): nothing is kept, and the next read reads the list."
reg := ListedHookRegistries space: space.
reg onRead: [:objects | [PBCorruptionError signal: 'the segment is missing'] on: PBCorruptionError do: [:e | e return: nil]].
plain := space _databaseRootNamed: 'db' in: space _currentSpaceRoot.
c that: 'a failed read answers nil and keeps nothing'
  is: { reg _listedIn: plain database: 'db'. reg _listedEntryOf: 'db'. reg reads } equals: { nil. nil. 1 }.
c that: 'the next start on that version reads again, and keeps the list'
  is: { reg _listedIn: plain database: 'db'. (reg _listedEntryOf: 'db') last. reg reads. reg _listedIn: plain database: 'db'. reg reads }
  equals: { l1. l1. 2. l1. 2 }.
c that: 'a start on that version after the failed read binds the list, as rc6 reading at every start does'
  is: { (reg started: 'db' names: (reg _listedIn: plain database: 'db') key: #(0 1) origin: nil) names. (reg bindingOf: 'db') names }
  equals: { l1. l1 }.
"A lost compare-and-swap: while one read runs, another start keeps the list of database c; the first read's
 compare-and-swap loses, keeps nothing, and answers the list it read."
reg := ListedHookRegistries space: space.
reg onRead: [:objects |
  reg _listedIn: (space _databaseRootNamed: 'c' in: space _currentSpaceRoot) database: 'c'.
  PBRegistryRoots listedModulesOrNilIn: objects].
c that: 'the loser of the race keeps nothing and answers the list it read; the winner''s entry stays'
  is: { reg _listedIn: plain database: 'db'. reg _listedEntryOf: 'db'. (reg _listedEntryOf: 'c') last. reg reads }
  equals: { l1. nil. #(). 2 }.
c that: 'the next start reads again and keeps the list'
  is: { reg _listedIn: plain database: 'db'. (reg _listedEntryOf: 'db') last. reg reads } equals: { l1. l1. 3 }.
reg := space registries.
"Another process installs conformance.sales in db, and a first module list in c: a new segment and space.root."
write value: dirE value: 13 value: 70 value: { { 'db'. l2. 2. refs at: 'db' }. { 'c'. l1. 2. refs at: 'c' }. { 'bad'. #keep. refs at: 'bad' } }.
tr1 := db newTransaction.
tr2 := (space openDatabase: 'c') newTransaction.
c that: 'a database bound to the empty list, then a foreign install: the mismatch, as in rc6 (bound at the start; tests/interop/rc6_binding_mismatch.sh records rc6''s text)'
  is: { (tr2 getRootObject: 'plain') at: 'x'. textOf value: [tr2 registry] }
  equals: { 1. 'PBValidationError: Database ''c'': registry built for modules [] but the database lists [''base'', ''conformance.base'']; there is no automatic rebuild: call PBObjectSpace >> reloadRegistry: ''c'' to rebuild it' }.
err := [tr2 registry. nil] on: PBValidationError do: [:e | e return: e listedModules].
c that: 'the error''s listedModules is a copy' is: { err. err == (reg _listedIn: tr2 _root database: 'c') } equals: { l1. false }.
c that: 'a start on a new version reads that version''s list: the mismatch after a foreign install'
  is: { reg listedIn: tr1 _root database: 'db'. textOf value: [tr1 registry]. tr0 registry key }
  equals: { l2. mismatchL1L2 value: 'db'. l1 }.
"The root rewritten back to the first version, whose list was read before."
write value: dirE value: 14 value: 130 value: { { 'db'. #keep. refs at: 'db' }. { 'c'. #keep. refs at: 'c' }. { 'bad'. #keep. refs at: 'bad' } }.
tr := db newTransaction.
c that: 'a start on the first version again reads L1 and keeps the binding'
  is: { reg listedIn: tr _root database: 'db'. tr registry == tr0 registry } equals: { l1. true }.
"One entry per database: the first version's list is kept now, so a fresh stub of the second version misses
 (its roots dictionary is loaded), and another fresh stub of it then hits (its roots dictionary stays unloaded)."
thing := tr1 _root unloadedCopy.
a := tr1 _root unloadedCopy.
b := tr _root unloadedCopy.
c that: 'one entry per database: the last version read'
  is: { reg _listedIn: thing database: 'db'. thing objects isLoaded. reg _listedIn: a database: 'db'. a objects isLoaded.
    reg _listedIn: b database: 'db'. b objects isLoaded }
  equals: { l2. true. l2. false. l1. true }.
space close.
tmp deleteAll.

c report displayNl.
