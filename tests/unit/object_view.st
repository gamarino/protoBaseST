"EXPECT: ok 65"
"The object view (plan phase 2, Task 9; the spelling section S1, decision P2-1; rc6 tests
 tests/unit/test_registry_resolution.py and test_resolution.py, whose rows in registry_checklist.tsv name
 the checks below). A record is read through a reader: aSnapshot view: aRecord answers a PBObjectView, the
 record seen through the snapshot's registry. A unary send resolves the name from the start of the
 linearization every time (open recursion), a keyword send calls a method with the argument rule, at: is
 the item form, inherited continues after the running extension. A miss is nil (decision P2-18).

 Three modules: base (the library's PBBaseModule, whose one definition is read_data_file), view_model and
 view_crm (which depends on view_model and overrides some of its definitions). The space is restricted to them (storage:modules:). Nothing in
 phase 2 writes __currentModules (installing is phase 5), so the snapshot whose version lists the three
 modules is built by its private initialiser over an in-memory PBDatabaseRoot, as registry_roots.st does;
 view: and registry are the public methods under test. Records with parents are built in memory."
Import from: 'protobase'.
Import from: '_check'.

PBModule subclass: #ViewModelModule.
ViewModelModule class >> moduleName ^ 'view_model'.
ViewModelModule class >> extensions ^ { ViewModelThing }.
PBExtension subclass: #ViewModelThing.
ViewModelThing class >> extends ^ 'view.Thing'.
ViewModelThing class >> currency ^ 'ARS'.
ViewModelThing class >> label ^ [:this | 'label of ' , this number printString , ' in ' , this currency].
ViewModelThing class >> shout ^ [:this | this label , '!'].
ViewModelThing class >> scaled ^ [:this :factor | this number * factor].
ViewModelThing class >> formatted
  ^ [:this :width :keywords | { width. (keywords keys asArray sort: [:a :b | a <= b]) collect: [:k | k -> (keywords at: k)] }].
ViewModelThing class >> me ^ [:this | this].
ViewModelThing class >> value ^ 'a definition named value'.
ViewModelThing class >> record ^ 'a definition named record'.
ViewModelThing class >> tag ^ 'model tag'.
ViewModelThing class >> state ^ 'model state'.
ViewModelThing class >> keep ^ [:this | PBObject withAll: { 'kept' -> this inherited }].

PBModule subclass: #ViewCrmModule.
ViewCrmModule class >> moduleName ^ 'view_crm'.
ViewCrmModule class >> depends ^ #('view_model').
ViewCrmModule class >> extensions ^ { ViewCrmThing }.
PBExtension subclass: #ViewCrmThing.
ViewCrmThing class >> extends ^ 'view.Thing'.
ViewCrmThing class >> currency ^ 'USD'.
ViewCrmThing class >> label ^ [:this | this inherited label , ' (crm)'].
ViewCrmThing class >> deep ^ [:this | this inherited deep].
ViewCrmThing class >> deepWith ^ [:this :x | this inherited deep: x].
ViewCrmThing class >> deepItem ^ [:this | this inherited at: 'deep'].
ViewCrmThing class >> greet ^ [:this | this inherited read_data_file: 'data/greeting.txt'].
ViewCrmThing class >> olderCurrency ^ [:this | this inherited currency].
ViewCrmThing class >> scaledTwice ^ [:this :factor | (this inherited at: 'scaled') value: factor * 2].
ViewCrmThing class >> olderHas ^ [:this :name | this inherited includes: name].
ViewCrmThing class >> compareInherited ^ [:this | this inherited = this inherited].
ViewCrmThing class >> hashInherited ^ [:this | this inherited hash].

| c errorOf t modules roots tmp space db snap rec view own plain other otherSnap noModules missingSnap missingDir
  snapIn sameSpace fewerSpace sameView fewerView |
c := Check new.
errorOf := [:aBlock | [aBlock value. 'no error'] on: PBDBError do: [:e | e class name asString , ': ' , e messageText]].
t := [:items | PBTuple withAll: items].
modules := [:pairs | PBModuleList _unsavedWithState: (PBFrozenDict withAssociations: { 'modules' -> (t value: pairs) })].
roots := [:list | PBDictionary new setAt: '__currentModules' value: (modules value: list)].

tmp := FileSystem temp / ('pbst-object-view-' , Smalltalk pid printString).
tmp deleteAll.
tmp ensureCreateDirectory.
space := PBObjectSpace storage: (PBFileStorage path: tmp pathString)
  modules: { PBBaseModule. ViewModelModule. ViewCrmModule }.
db := space newDatabase: 'db'.
"A version listing the three modules, built in memory (see the header)."
snap := PBSnapshot basicNew
  _setRoot: (PBDatabaseRoot objects: (roots value: { t value: { 'base'. t value: #() }.
      t value: { 'view_model'. t value: #() }. t value: { 'view_crm'. t value: #('view_model') } })
    mutables: PBDictionary new version: 1 committedAt: db history first committedAt origin: nil previous: nil)
  database: db.

c that: 'the image''s directory holds every loaded PBModule subclass'
  is: PBModuleDirectory image names equals: #('base' 'view_crm' 'view_model').
c that: 'aSnapshot registry: the version''s modules in load order, from the space''s directory'
  is: snap registry key equals: #('base' 'view_model' 'view_crm').
c that: 'aSnapshot registry is kept' is: snap registry == snap registry equals: true.
c that: 'a version that lists no module has no registry' is: (db snapshotAt: db history first) registry equals: nil.

rec := PBObject withAll: { 'number' -> 7 } parents: { 'view.Thing' }.
view := snap view: rec.

"--- the view, its record and its registry ---"
c that: 'the view''s record' is: view record == rec equals: true.
c that: 'the view''s registry is the snapshot''s' is: view registry == snap registry equals: true.
c that: 'the linearization' is: view linearization equals: { rec. 'view.Thing'. 'base' }.
c that: 'resolve: answers where a definition is' is: { (view resolve: 'currency') module. (view resolve: 'currency') position }
  equals: { 'view_crm'. #(1 0) }.

"--- unary sends: data, methods, misses ---"
c that: 'a data default of the later module' is: view currency equals: 'USD'.
c that: 'open recursion: an earlier module''s method sees a later override' is: view shout equals: 'label of 7 in USD (crm)!'.
c that: 'a miss is nil' is: view nothing equals: nil.
c that: 'at: and the unary send agree'
  is: (#('number' 'currency' 'nothing') collect: [:name | (view at: name) = (view perform: name asSymbol)])
  equals: #(true true true).
c that: 'an own attribute shadows a method'
  is: (snap view: (PBObject withAll: { 'number' -> 1. 'label' -> 'mine' } parents: { 'view.Thing' })) shout
  equals: 'mine!'.
c that: 'a method''s receiver is a view of the record' is: { view me record == rec. (view at: 'me') value record == rec }
  equals: { true. true }.

"--- inherited ---"
c that: 'inherited continues after the running extension' is: view label equals: 'label of 7 in USD (crm)'.
c that: 'inherited reaches the older data default' is: view olderCurrency equals: 'ARS'.
c that: 'inherited crosses into the parent registry name base'
  is: (errorOf value: [view greet])
  equals: 'PBNotSupportedError: read_data_file(): module ''view_crm'' has no directory (its module class declares no dataDirectory)'.
c that: 'inherited past the end is nil' is: view deep equals: nil.
c that: 'inherited at: past the end is nil' is: view deepItem equals: nil.
c that: 'inherited past the end with an argument is refused'
  is: ((errorOf value: [view deepWith: 1]) beginsWith: 'PBValidationError: ''deep:'' cannot be called with arguments: nothing defines it')
  equals: true.
c that: 'inherited at: answers a bound method' is: (view scaledTwice: 3) equals: 42.
c that: 'inherited outside a method frame is PBUserError'
  is: (errorOf value: [view inherited])
  equals: 'PBUserError: inherited outside a registry method: ' , view printString
    , ' was made by a reader (aSnapshot view:), not passed to a method by its registry, so it has no running extension'.
c that: 'the inherited lookup is not a value'
  is: ((errorOf value: [view keep]) includesSubstring: 'PBCodec: a PBInheritedView cannot be stored') equals: true.
c that: 'inherited includes: an older definition (name in self._super())'
  is: { view olderHas: 'currency'. view olderHas: 'label'. view olderHas: 'read_data_file' }
  equals: { true. true. true }.
c that: 'inherited includes: a miss past the running extension, and the own attribute it skips'
  is: { view olderHas: 'deep'. view includes: 'deep'. view olderHas: 'number'. view includes: 'number'.
    view olderHas: 'nothing' }
  equals: { false. true. false. true. false }.
c that: 'inherited includes: is false for anything that is not an attribute name'
  is: { view olderHas: '_x'. view olderHas: 3. view olderHas: 'oid'. view olderHas: ''. view olderHas: #currency }
  equals: { false. false. false. false. false }.
c that: 'inherited includes: walks a DBObject API name that is not reserved, as SuperProxy._find does'
  is: { view olderHas: 'with_'. view includes: 'with_' } equals: { false. false }.
c that: 'the inherited lookup is never compared nor hashed'
  is: { errorOf value: [view compareInherited]. errorOf value: [view hashInherited] }
  equals: { 'PBUserError: A PBInheritedView is a transient lookup, not a value; it is never compared'.
    'PBUserError: A PBInheritedView is a transient lookup, not a value; it is never hashed' }.

"--- the argument rule ---"
c that: 'one keyword: the argument' is: (view scaled: 3) equals: 21.
c that: 'one keyword to a three-argument block: an empty Dictionary' is: (view formatted: 5) equals: { 5. #() }.
c that: 'several keywords: the first argument, then a Dictionary keyed by keyword'
  is: (view formatted: 5 pad: '*' sep: '-') equals: { 5. { 'pad' -> '*'. 'sep' -> '-' } }.
c that: 'a unary send to a block of one argument is refused, the definition named'
  is: (errorOf value: [view scaled])
  equals: 'PBValidationError: Module ''view_model'', extension of ''view.Thing'': definition ''scaled'': the block answers a message of one keyword, not the message #scaled'.
c that: 'a keyword send to a unary block is refused'
  is: (errorOf value: [view label: 3])
  equals: 'PBValidationError: Module ''view_crm'', extension of ''view.Thing'': definition ''label'': the block answers a unary message, not the message #label:'.
c that: 'two keywords to a block of one argument are refused'
  is: (errorOf value: [view scaled: 3 by: 4])
  equals: 'PBValidationError: Module ''view_model'', extension of ''view.Thing'': definition ''scaled'': the block answers a message of one keyword, not the message #scaled:by:'.
c that: 'a unary send to a block of keywords is refused'
  is: (errorOf value: [view formatted])
  equals: 'PBValidationError: Module ''view_model'', extension of ''view.Thing'': definition ''formatted'': the block answers a message of one or more keywords, not the message #formatted'.
c that: 'a keyword given twice is refused'
  is: (errorOf value: [view formatted: 1 pad: 2 pad: 3])
  equals: 'PBValidationError: Module ''view_model'', extension of ''view.Thing'': definition ''formatted'': the keyword ''pad'' is given twice in #formatted:pad:pad:'.
c that: 'a data default called with an argument is refused'
  is: ((errorOf value: [view currency: 1]) beginsWith: 'PBValidationError: ''currency:'' is not a method') equals: true.
c that: 'a miss called with an argument is refused'
  is: ((errorOf value: [view nothing: 1]) beginsWith: 'PBValidationError: ''nothing:'' cannot be called with arguments') equals: true.

"--- bound methods ---"
c that: 'value' is: (view at: 'label') value equals: 'label of 7 in USD (crm)'.
c that: 'value:' is: ((view at: 'scaled') value: 2) equals: 14.
c that: 'value:keywords:'
  is: ((view at: 'formatted') value: 1 keywords: (Dictionary new at: 'sep' put: ','; at: 'pad' put: '.'; yourself))
  equals: { 1. { 'pad' -> '.'. 'sep' -> ',' } }.
c that: 'value:keywords: refuses a keyword that is not a String'
  is: (errorOf value: [(view at: 'formatted') value: 1 keywords: (Dictionary new at: 3 put: 4; yourself)])
  equals: 'PBValidationError: A keyword of value:keywords: is a non-empty String without a colon, not 3'.
c that: 'a bound method of a data default does not exist: at: answers the value' is: (view at: 'currency') equals: 'USD'.

"--- the view's own selectors; shadowedNames ---"
c that: 'a definition the view understands is reached through at:'
  is: { view at: 'value'. view at: 'record'. view at: 'tag'. view at: 'state' }
  equals: { 'a definition named value'. 'a definition named record'. 'model tag'. 'model state' }.
c that: 'the view''s own selectors answer before resolution'
  is: { view value == view. view record == rec } equals: { true. true }.
c that: 'a definition the view understands is listed by shadowedNames'
  is: snap registry shadowedNames equals: #('record' 'value').
c that: 'shadowedNames does not list PBAtom''s selectors: the view is not an atom'
  is: { snap registry shadowedNames includes: 'tag'. snap registry shadowedNames includes: 'state' } equals: { false. false }.
c that: 'tag and state are definitions to the view' is: { view tag. view state } equals: { 'model tag'. 'model state' }.
c that: 'includes:' is: { view includes: 'label'. view includes: 'number'. view includes: 'nothing'. view includes: '_x'.
    view includes: 3. view includes: 'oid' }
  equals: { true. true. false. false. false. false }.
c that: 'at: refuses a name that is not an attribute name'
  is: { errorOf value: [view at: '_x']. errorOf value: [view at: 'oid'] }
  equals: { 'PBValidationError: ''_x'' is not an attribute name'.
    'PBValidationError: ''oid'' is part of the DBObject API, not an attribute name: read it as o.oid' }.
c that: 'a send of a name starting with _ is not a definition'
  is: ([view _secret. 'no error'] on: MessageNotUnderstood do: [:e | 'not understood']) equals: 'not understood'.

"--- views are made by readers only; equality ---"
c that: 'views are made by readers only' is: (errorOf value: [PBObjectView new])
  equals: 'PBUserError: A PBObjectView is made by a reader: aSnapshot view: aRecord'.
c that: 'a view is of an atom' is: (errorOf value: [snap view: 3])
  equals: 'PBValidationError: aSnapshot view: reads a record (a PBAtom), not 3'.
c that: 'two views of one record through one snapshot are equal'
  is: { (snap view: rec) = view. (snap view: rec) hash = view hash } equals: { true. true }.
other := PBObject withAll: { 'number' -> 8 } parents: { 'view.Thing' }.
c that: 'views of two records differ' is: (snap view: other) = view equals: false.
otherSnap := PBSnapshot basicNew
  _setRoot: (PBDatabaseRoot objects: (roots value: { t value: { 'base'. t value: #() } })
    mutables: PBDictionary new version: 1 committedAt: db history first committedAt origin: nil previous: nil)
  database: db.
c that: 'views under two registries differ' is: (otherSnap view: rec) = view equals: false.
"Two more spaces: one given the same module classes in another order, one given fewer; the version is the
 same in-memory list. A space's directory decides its registries with the list (R257)."
snapIn := [:aSpace | | aDb |
  aDb := aSpace newDatabase: 'db'.
  PBSnapshot basicNew
    _setRoot: (PBDatabaseRoot objects: (roots value: { t value: { 'base'. t value: #() }.
        t value: { 'view_model'. t value: #() }. t value: { 'view_crm'. t value: #('view_model') } })
      mutables: PBDictionary new version: 1 committedAt: aDb history first committedAt origin: nil previous: nil)
    database: aDb].
(tmp / 'same') ensureCreateDirectory.
(tmp / 'fewer') ensureCreateDirectory.
sameSpace := PBObjectSpace storage: (PBFileStorage path: (tmp / 'same') pathString)
  modules: { ViewCrmModule. PBBaseModule. ViewModelModule }.
fewerSpace := PBObjectSpace storage: (PBFileStorage path: (tmp / 'fewer') pathString)
  modules: { PBBaseModule. ViewModelModule }.
sameView := (snapIn value: sameSpace) view: rec.
fewerView := (snapIn value: fewerSpace) view: rec.
c that: 'views of one record through two spaces of equal module sets are equal'
  is: { sameView = view. sameView hash = view hash. view = sameView. sameView label }
  equals: { true. true. true. 'label of 7 in USD (crm)' }.
c that: 'views of one record through spaces of different module sets differ'
  is: { fewerView = view. view = fewerView } equals: { false. false }.
c that: 'module class directories: equal sets in any order, two image directories; never an image and a set'
  is: { space moduleDirectory = sameSpace moduleDirectory. space moduleDirectory hash = sameSpace moduleDirectory hash.
    space moduleDirectory = fewerSpace moduleDirectory. PBModuleDirectory image = PBModuleDirectory image.
    PBModuleDirectory image hash = PBModuleDirectory image hash. PBModuleDirectory image = space moduleDirectory.
    space moduleDirectory = PBModuleDirectory image. space moduleDirectory = 3 }
  equals: { true. true. false. true. true. false. false. false }.
sameSpace close.
fewerSpace close.
c that: 'printString names the record' is: view printString equals: 'PBObjectView(' , rec printString , ')'.

"--- the registry is asked for only when a lookup needs it (decision P2-2) ---"
missingSnap := PBSnapshot basicNew
  _setRoot: (PBDatabaseRoot objects: (roots value: { t value: { 'base'. t value: #() }. t value: { 'view_absent'. t value: #() } })
    mutables: PBDictionary new version: 1 committedAt: db history first committedAt origin: nil previous: nil)
  database: db.
plain := PBObject withAll: { 'n' -> 1 } parents: { PBObject withAll: { 'shared' -> 2 } }.
c that: 'a record whose linearization holds no registry name reads with no registry'
  is: { (missingSnap view: plain) n. (missingSnap view: plain) shared. (missingSnap view: plain) nothing } equals: { 1. 2. nil }.
c that: 'an own attribute needs no registry' is: (missingSnap view: rec) number equals: 7.
c that: 'a lookup that reaches a registry name refuses the missing module'
  is: (errorOf value: [(missingSnap view: rec) currency])
  equals: 'PBNotSupportedError: Database ''db'' lists modules this process cannot load: Module ''view_absent'' has no Smalltalk version in this image: no PBModule subclass declares it (load its file with Import from:)'.
c that: 'equality never builds a registry: two readers of one module list and directory'
  is: ([(missingSnap view: rec) = ((PBSnapshot basicNew
      _setRoot: (PBDatabaseRoot objects: (roots value: { t value: { 'view_absent'. t value: #() }. t value: { 'base'. t value: #() } })
        mutables: PBDictionary new version: 1 committedAt: db history first committedAt origin: nil previous: nil)
      database: db) view: rec)] on: PBDBError do: [:e | e messageText]) equals: true.
noModules := db snapshotAt: db history first.
c that: 'a version listing no module: a registry name needs a registry'
  is: (errorOf value: [(noModules view: rec) currency])
  equals: 'PBNotSupportedError: registry name ''view.Thing'' needs a registry: the database of the resolving transaction or reader lists no modules, or none is current'.

space close.
tmp deleteAll.
c report displayNl.
