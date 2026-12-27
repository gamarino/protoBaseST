"EXPECT: ok 10"
"The space binding under concurrency, with protoST actors (plan phase 2, Task 9a; proto_db v2.0.0rc6
 tests/concurrency/test_registry_database_concurrency.py and tests/unit/test_registry_modules.py, whose rows in
 registry_checklist.tsv name the checks below). No native thread: each worker is an actor (asActor), and each
 answer a Future waited by the program.

 The space is written by hand (_spaces.st): the database db lists L2 = base, conformance.base,
 conformance.sales (the rc6 registry vector's modules, tests/conformance/_rc6_registry_fixture.st) and holds
 thing, a record whose registry-name parent is acme.sales.Order.

   - Eight actors start transactions on the unbound database and ask their registry at once: the binding is
     made once (compare-and-swap on the binding table), the registry built by more than one actor is
     published once in the binding, so every answer is one registry (==), and every lookup answers 'draft'.
   - Seven resolving actors (40 rounds each) race with reloads of the registry, as proto_db's reloader runs
     until its stop event. The program fixes the overlap the checks rely on, with Futures only (nothing waits
     on time): each resolver runs its first 20 rounds; once one resolver's first half is done, the reloader
     reloads once (so a reload runs after resolutions have started and before any resolver is done); once
     that reload is done, each resolver runs its last 20 rounds (so those start after a reload and answer a
     reload's registry) while the reloader reloads over and over until the resolvers are done (at most 160
     reloads). The other first halves and the later reloads race freely. The list never changes (as in
     proto_db's test), so no answer is an error, not even the mismatch; each answer is the registry of the
     first binding or of one of the reloads (all of key L2); when all are done the database's binding is the
     last reload's.
   - Eight actors read the chains and parents of one built registry, and eight build the same set listed in
     two orders: the reads agree, the builds answer one key.

 Every check's value is computed under safe, which answers an error as a String, so a broken binding fails
 checks and the report is printed, instead of the program stopping at the first error."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_spaces'.
Import from: '../conformance/_rc6_registry_fixture'.

"An actor that starts a transaction of aDatabase and answers { its registry. the status of thing seen
 through it }, or the error's class and text."
Object subclass: #BindingResolver.
BindingResolver >> resolve: aDatabase
  ^ [| tr | tr := aDatabase newTransaction. { tr registry. (tr view: (tr getRootObject: 'thing')) status }]
    on: Error do: [:e | e class name , ': ' , e messageText].
"Adds 1 to the Integer anAtom holds, by compare-and-set."
BindingResolver class >> bump: anAtom
  | v |
  [v := anAtom value. anAtom value: v + 1 ifCurrent: v] whileFalse.
"aCount resolutions, each as resolve: answers it; each one bumps aResolved, and the end bumps aFinished
 (unless nil)."
BindingResolver >> resolve: aDatabase times: aCount resolved: aResolved finished: aFinished
  | answers |
  [answers := (1 to: aCount) collect: [:i | | answer |
      answer := self resolve: aDatabase.
      BindingResolver bump: aResolved.
      answer]]
    ensure: [aFinished isNil ifFalse: [BindingResolver bump: aFinished]].
  ^ answers.

"An actor that reloads the registry of aName in aSpace once, and answers { the registry. resolutions done
 before. resolutions done after. resolvers done after }, or the error's class and text."
Object subclass: #BindingReloader.
BindingReloader >> reloadOnce: aName in: aSpace resolved: aResolved finished: aFinished
  ^ [| before registry |
     before := aResolved value.
     registry := aSpace reloadRegistry: aName.
     { registry. before. aResolved value. aFinished value }]
    on: Error do: [:e | e class name , ': ' , e messageText].
"It reloads the registry of aName in aSpace until aFinished holds aCount (the resolvers are done),
 at most aMax times, and answers, in order, { the registry. resolutions done before. resolutions done after.
 resolvers done after } for each reload, or the error's class and text."
BindingReloader >> reload: aName in: aSpace until: aFinished reaches: aCount max: aMax resolved: aResolved
  | out |
  out := OrderedCollection new.
  ^ [[aFinished value < aCount and: [out size < aMax]] whileTrue: [| before registry |
       before := aResolved value.
       registry := aSpace reloadRegistry: aName.
       out add: { registry. before. aResolved value. aFinished value }].
     out asArray]
    on: Error do: [:e | e class name , ': ' , e messageText].

"An actor that reads aRegistry's chain and parents of aName aCount times and answers whether every read
 equals anExpected."
Object subclass: #BindingRegistryReader.
BindingRegistryReader >> read: aRegistry name: aName times: aCount expected: anExpected
  ^ (1 to: aCount) allSatisfy: [:i | { aRegistry chainOf: aName. aRegistry parentsOf: aName } = anExpected].
"An actor that builds aList from aDirectory and answers the registry's key."
BindingRegistryReader >> build: aList from: aDirectory
  ^ [(PBRegistry build: aList from: aDirectory) key] on: Error do: [:e | e class name , ': ' , e messageText].

| c t bytes tmp write space db l2 answers first reloads results errors final known registry expected keys
  directory safe resolved finished futures registries resolvers reloader firstHalves firstReload |
c := Check new.
"aBlock's value, or 'error: <class>: <text>' when it signals."
safe := [:aBlock | [aBlock value] on: Error do: [:e | 'error: ' , e class name , ': ' , (e messageText ifNil: [''])]].
t := [:items | PBTuple withAll: items].
bytes := [:n | ByteArray withAll: ((1 to: 16) asArray collect: [:i | n])].
l2 := #('base' 'conformance.base' 'conformance.sales').
tmp := FileSystem temp / ('pbst-registry-binding-concurrency-' , Smalltalk pid printString).
tmp deleteAll.
"A space whose database db lists L2 and holds thing."
write := [:aDir |
  | builder counter next thing list dbRoot |
  builder := SpaceBuilder segment: (bytes value: 9).
  counter := 9.
  next := [counter := counter + 1. counter].
  thing := builder add: 19 oidBytes: (bytes value: next value) state: { 'label' -> 't' } parents: { 'acme.sales.Order' }.
  "A ModuleList (format 5): its payload is written raw, as rc6 writes it (PBModuleList modules: writes the same since phase 5, Task 5)."
  list := builder addPayload: (builder payloadOf: 22 oidBytes: (bytes value: next value)
      state: { 'modules' -> (t value: {
        t value: { 'base'. t value: #() }. t value: { 'conformance.base'. t value: #() }.
        t value: { 'conformance.sales'. t value: #('conformance.base') } }) }
      parents: #())
    tag: 22.
  dbRoot := builder databaseRoot: { 'thing' -> thing. '__currentModules' -> list } mutables: #() version: 1 previous: nil oids: next.
  builder writeTo: aDir root: (builder spaceRoot: { 'db' -> dbRoot } oids: next)].

"--- eight first builds at once ---"
write value: tmp / 'first'.
space := PBObjectSpace storage: (PBFileStorage path: (tmp / 'first') pathString) modules: Rc6RegistryFixture moduleClasses.
db := space openDatabase: 'db'.
answers := ((1 to: 8) collect: [:i | BindingResolver new asActor resolve: db]) collect: [:f | f wait].
c that: 'every first resolution answered, none failed' is: (answers reject: [:each | each isArray]) asArray equals: #().
first := (answers detect: [:each | each isArray] ifNone: [{ nil }]) first.
c that: 'test_concurrent_first_builds_share_one_registry'
  is: (safe value: [{ answers allSatisfy: [:each | each isArray and: [each first == first]].
    (answers collect: [:each | each isArray ifTrue: [each last] ifFalse: [each]]) asSet asArray. first key }])
  equals: { true. #('draft'). l2 }.
c that: 'the binding holds that registry'
  is: (safe value: [first notNil and: [(space registries bindingOf: 'db') registry == first]]) equals: true.
space close.

"--- resolutions racing with reloads ---"
write value: tmp / 'race'.
space := PBObjectSpace storage: (PBFileStorage path: (tmp / 'race') pathString) modules: Rc6RegistryFixture moduleClasses.
db := space openDatabase: 'db'.
first := safe value: [db newTransaction registry].
resolved := Atom on: 0.
finished := Atom on: 0.
resolvers := (1 to: 7) collect: [:i | BindingResolver new asActor].
reloader := BindingReloader new asActor.
"First halves; one reload once a first half is done, before any resolver is done (no second half is sent
 yet); then the second halves, racing with reloads until they are done."
firstHalves := resolvers collect: [:r | r resolve: db times: 20 resolved: resolved finished: nil].
firstHalves first wait.
firstReload := (reloader reloadOnce: 'db' in: space resolved: resolved finished: finished) wait.
futures := resolvers collect: [:r | r resolve: db times: 20 resolved: resolved finished: finished].
reloads := reloader reload: 'db' in: space until: finished reaches: 7 max: 160 resolved: resolved.
results := (firstHalves , futures) inject: #() into: [:all :f | all , f wait].
reloads := reloads wait.
reloads := (firstReload isArray and: [reloads isArray])
  ifTrue: [{ firstReload } , reloads]
  ifFalse: [{ { firstReload isArray ifTrue: [reloads] ifFalse: [firstReload]. 0. 0. 0 } }].
registries := reloads collect: [:each | each first].
c that: 'the reloads answered registries of key L2, and ran while resolutions were in flight'
  is: (safe value: [{ reloads notEmpty. registries allSatisfy: [:each | (each respondsTo: #key) and: [each key = l2]].
    reloads anySatisfy: [:each | (each at: 2) > 0 and: [(each at: 4) < 7]] }])
  equals: { true. true. true }.
errors := results reject: [:each | each isArray].
c that: 'no resolution raised, not even the mismatch' is: errors asArray equals: #().
known := { first } , registries.
c that: 'test_reload_racing_with_resolutions'
  is: (safe value: [{ results size. results allSatisfy: [:each | each isArray and: [each last = 'draft']].
    results allSatisfy: [:each | each isArray and: [known anySatisfy: [:r | r == each first]]] }])
  equals: { 280. true. true }.
c that: 'a resolution answered a reload''s registry'
  is: (safe value: [results anySatisfy: [:each | each isArray and: [registries anySatisfy: [:r | r == each first]]]])
  equals: true.
c that: 'the final binding is the last reload''s'
  is: (safe value: [{ (space registries bindingOf: 'db') registry == registries last. db newTransaction registry == registries last }])
  equals: { true. true }.
space close.
tmp deleteAll.

"--- concurrent reads and builds of a registry (test_registry_modules.py) ---"
directory := Rc6RegistryFixture directory.
registry := PBRegistry build: l2 from: directory.
expected := { registry chainOf: 'acme.sales.Order'. registry parentsOf: 'acme.sales.Order' }.
c that: 'test_concurrent_reads_of_a_built_registry'
  is: (safe value: [(((1 to: 8) collect: [:i | BindingRegistryReader new asActor read: registry name: 'acme.sales.Order' times: 200 expected: expected])
    collect: [:f | f wait]) asSet asArray])
  equals: #(true).
keys := ((1 to: 8) collect: [:i |
    BindingRegistryReader new asActor build: (i odd ifTrue: [l2] ifFalse: [#('base' 'conformance.sales' 'conformance.base')]) from: directory])
  collect: [:f | f wait].
c that: 'test_concurrent_builds_agree' is: (keys collect: [:each | each printString]) asSet asArray equals: { l2 printString }.

c report displayNl.
