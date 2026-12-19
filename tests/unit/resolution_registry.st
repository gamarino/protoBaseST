"EXPECT: ok 57"
"Resolution through registry names (plan phase 2, Task 5; proto_db v2.0.0rc6 resolution.py:104-129,
 :424-474, :512-519, :604-666, :798-801; rc6 tests tests/unit/test_registry_resolution.py and
 test_base_module.py, whose vectors tests/conformance/rc6_resolution.st runs).

 A registry-name node under a registry contributes its chain (PBRegistry chainOf:, newest first): a
 definition found there is at position {k. j}, k the node's index in the linearization (the record
 itself not counted) and j the extension's position in the chain (0 for the newest); its parents are
 PBRegistry parentsOf: (base last). A name no module extends is an empty node: no definition, base
 as its only parent, and the lookup goes on past it. With no registry, a lookup that reaches a name node
 is PBNotSupportedError (resolution.py:516-518), and an own attribute or an earlier hit never is.

 resolve:in:registry:after: is the super-send core: it walks from (k, position + 1) of the running
 extension's registry name. invoke:on:call: runs a method's block, answers a data default or a miss to a
 call without arguments, and refuses a call with arguments to anything but a method.

 The expected answers of the Review Focus cases (3: a misspelt parent name; 4: base before another
 name) were read from rc6 in its venv (tests/interop/env_rc6.sh): resolution.linearize and
 resolution.resolve with Registry.build over the conformance modules."
Import from: 'protobase'.
Import from: '_check'.

| smaller c src method ext mod dir reg build lin res names vdir space snap order mixin baseObj named r o mod1 mod2
  linkOf errorOf call textOf superAt other empty |
c := Check new.
src := 'tests/unit/resolution_registry.st'.
"A method answers its module and definition name, then the call's arguments."
method := [:marker | PBDefinition method: [:receiver :aCall | { marker. receiver. aCall arguments }]].
ext := [:name :parents :defs | PBExtensionDeclaration registryName: name parents: parents definitions: defs qualname: name].
mod := [:name :deps :exts | PBModuleDeclaration name: name depends: deps extensions: exts dataDirectory: nil source: src].
"The conformance modules (tests/conformance/registry_fixture.py at the tag), base, and two modules that
 extend one name (the chain x.Item: item_new newest, item_old oldest)."
dir := PBModuleDirectory withAll: {
  mod value: 'base' value: #() value: {
    ext value: 'base' value: #() value: { 'read_data_file' -> (method value: 'base') } }.
  mod value: 'conformance.base' value: #() value: {
    ext value: 'acme.Partner' value: #() value: { 'kind' -> (PBDefinition data: 'partner') } }.
  mod value: 'conformance.sales' value: #('conformance.base') value: {
    ext value: 'acme.sales.Order' value: #('acme.Partner') value: { 'status' -> (PBDefinition data: 'draft') } }.
  mod value: 'item_old' value: #() value: {
    ext value: 'x.Item' value: #() value: {
      'tag' -> (PBDefinition data: 'old'). 'only_old' -> (PBDefinition data: 'oldest'). 'hello' -> (method value: 'item_old') } }.
  mod value: 'item_new' value: #('item_old') value: {
    ext value: 'x.Item' value: #() value: { 'tag' -> (PBDefinition data: 'new'). 'hello' -> (method value: 'item_new') } } }.
build := [:list | PBRegistry build: list from: dir].
reg := build value: #('base' 'conformance.base' 'conformance.sales' 'item_new' 'item_old').
lin := [:record :registry | PBResolution linearize: record registry: registry].
res := [:record :name :registry | PBResolution resolve: name in: record registry: registry].
"A linearization's registry names, and '*' for each record node."
names := [:nodes | nodes collect: [:n | (n isString and: [n isSymbol not]) ifTrue: [n] ifFalse: ['*']]].
"{ value. position. kind. module. registryName } of a PBResolved."
r := nil.
textOf := [:resolved | { resolved value. resolved position. resolved kind. resolved module. resolved registryName }].
errorOf := [:aBlock | [aBlock value. 'no error'] on: PBDBError do: [:e | e return: e class name asString , ': ' , e messageText]].
linkOf := [:registry :name :module | (registry chainOf: name) detect: [:link | link module = module]].
call := [:args | PBCall selector: #x arguments: args].

"=== The parents_database vector's order, with the conformance modules ============================="

vdir := FileSystem temp / ('pbst-resolution-registry-' , Smalltalk pid printString).
vdir deleteAll.
vdir ensureCreateDirectory.
'../conformance/rc6/vectors/parents' asFileReference files do: [:f | f copyTo: vdir / f basename].
space := PBObjectSpace storage: (PBFileStorage path: vdir).
[snap := (space openDatabase: 'db') snapshotAt: (space openDatabase: 'db') history first.
order := snap getRootObject: 'order'.
named := snap getRootObject: 'named'.
baseObj := order _persistedParents asArray at: 1.
mixin := order _persistedParents asArray at: 2.
c that: 'order linearizes as order, the base object, the mixin, acme.sales.Order, acme.Partner, base'
  is: ((lin value: order value: reg) collect: [:n | (n isString and: [n isSymbol not]) ifTrue: [n] ifFalse: [n oid]])
  equals: { order oid. (snap getRootObject: 'base') oid. mixin oid. 'acme.sales.Order'. 'acme.Partner'. 'base' }.
c that: 'number is own, at 0' is: (textOf value: (res value: order value: 'number' value: reg)) equals: { 7. 0. #own. nil. nil }.
c that: 'kind is the base object''s, at 1: the left parent before the right one and before the registry names'
  is: (textOf value: (res value: order value: 'kind' value: reg)) equals: { 'base'. 1. #own. nil. nil }.
r := res value: order value: 'rate' value: reg.
c that: 'rate is the base object''s, at 1' is: { r value printString. r position. r kind } equals: { (baseObj at: 'rate') printString. 1. #own }.
c that: 'status is conformance.sales''s data default, at {3. 0}'
  is: (textOf value: (res value: order value: 'status' value: reg)) equals: { 'draft'. { 3. 0 }. #data. 'conformance.sales'. 'acme.sales.Order' }.
r := res value: order value: 'read_data_file' value: reg.
c that: 'read_data_file is base''s method, at {5. 0}'
  is: { r kind. r position. r module. r registryName } equals: { #method. { 5. 0 }. 'base'. 'base' }.
c that: 'a miss through the registry names' isTrue: (res value: order value: 'zz_missing' value: reg) isMiss.
c that: 'named answers its own number without a registry' is: (res value: named value: 'number' value: nil) value equals: 8.
c that: 'named linearizes without a registry: a name node has no parents then'
  is: (names value: (lin value: named value: nil)) equals: #('*' 'acme.sales.Order').
c that: 'named without a registry: a lookup that reaches the name is refused with resolution.py''s text'
  is: (errorOf value: [res value: named value: 'status' value: nil])
  equals: 'PBNotSupportedError: registry name ''acme.sales.Order'' needs a registry: the database of the resolving transaction or reader lists no modules, or none is current'.
c that: 'order without a registry: a hit before the name node is answered'
  is: (res value: order value: 'kind' value: nil) position equals: 1.
c that: 'named under the registry' is: (textOf value: (res value: named value: 'status' value: reg))
  equals: { 'draft'. { 1. 0 }. #data. 'conformance.sales'. 'acme.sales.Order' }.

"=== Super sends from the order ==================================================================="

superAt := [:name :regName :module | PBResolution resolve: name in: order registry: reg after: (linkOf value: reg value: regName value: module)].
c that: 'after acme.sales.Order of conformance.sales, kind is acme.Partner''s, at {4. 0}: an own hit before is not revisited'
  is: (textOf value: (superAt value: 'kind' value: 'acme.sales.Order' value: 'conformance.sales'))
  equals: { 'partner'. { 4. 0 }. #data. 'conformance.base'. 'acme.Partner' }.
c that: 'after acme.sales.Order, its own status is a miss' isTrue: (superAt value: 'status' value: 'acme.sales.Order' value: 'conformance.sales') isMiss.
c that: 'after acme.sales.Order, the base object''s rate is a miss' isTrue: (superAt value: 'rate' value: 'acme.sales.Order' value: 'conformance.sales') isMiss.
r := superAt value: 'read_data_file' value: 'acme.Partner' value: 'conformance.base'.
c that: 'after acme.Partner, read_data_file is base''s, at {5. 0}' is: { r position. r module } equals: { { 5. 0 }. 'base' }]
  ensure: [space close. vdir deleteAll].

"=== Review Focus 3: a misspelt parent registry name is an empty node ============================="

o := PBObject withAll: #() parents: #('acme.Partnr' 'acme.sales.Order').
c that: 'a misspelt name is a node of its own; base still comes last'
  is: (names value: (lin value: o value: reg)) equals: #('*' 'acme.Partnr' 'acme.sales.Order' 'acme.Partner' 'base').
c that: 'the lookup goes on past the empty node' is: (textOf value: (res value: o value: 'status' value: reg))
  equals: { 'draft'. { 2. 0 }. #data. 'conformance.sales'. 'acme.sales.Order' }.
c that: 'and on to acme.Partner' is: (res value: o value: 'kind' value: reg) position equals: { 3. 0 }.
c that: 'and to base' is: (res value: o value: 'read_data_file' value: reg) position equals: { 4. 0 }.
c that: 'unknownNames: lists the misspelt name' is: (reg unknownNames: o _persistedParents asArray) equals: #('acme.Partnr').
o := PBObject withAll: #() parents: #('acme.Partnr').
c that: 'a misspelt name alone: base is its only parent' is: (names value: (lin value: o value: reg)) equals: #('*' 'acme.Partnr' 'base').
c that: 'a misspelt name alone: base''s definition is found' is: (res value: o value: 'read_data_file' value: reg) position equals: { 2. 0 }.
c that: 'a misspelt name alone: anything else is a miss, never an error' isTrue: (res value: o value: 'status' value: reg) isMiss.

"=== Review Focus 4: base before another registry name has no C3 order ============================"

o := PBObject withAll: { 'own' -> 1 } parents: #('base' 'acme.Partner').
c that: 'base listed before acme.Partner: PBValidationError with Python''s text'
  is: (errorOf value: [lin value: o value: reg])
  equals: 'PBValidationError: Inconsistent parent hierarchy: no C3 linearization can order registry name ''base'', registry name ''acme.Partner'''.
c that: 'a lookup past the own attributes meets it too'
  is: (errorOf value: [res value: o value: 'kind' value: reg])
  equals: 'PBValidationError: Inconsistent parent hierarchy: no C3 linearization can order registry name ''base'', registry name ''acme.Partner'''.
c that: 'an own attribute is still answered' is: (res value: o value: 'own' value: reg) value equals: 1.
o := PBObject withAll: #() parents: #('acme.Partner' 'base').
c that: 'base listed after acme.Partner is consistent' is: (names value: (lin value: o value: reg)) equals: #('*' 'acme.Partner' 'base').

"=== Empty nodes, base last, base never reached from object parents only ==========================="

empty := build value: #().
o := PBObject withAll: #() parents: #('x.Nobody').
c that: 'in a registry without base, an empty node has no parents' is: (names value: (lin value: o value: empty)) equals: #('*' 'x.Nobody').
c that: 'in a registry without base, a lookup through an empty node is a miss' isTrue: (res value: o value: 'read_data_file' value: empty) isMiss.
c that: 'base comes last from any registry name'
  is: (#('acme.sales.Order' 'acme.Partner' 'x.Item' 'x.Unknown' 'base') collect: [:n | (lin value: (PBObject withAll: #() parents: { n }) value: reg) last])
  equals: #('base' 'base' 'base' 'base' 'base').
c that: 'base itself linearizes alone' is: (names value: (lin value: (PBObject withAll: #() parents: #('base')) value: reg)) equals: #('*' 'base').
other := PBObject withAll: { 'kind' -> 'mine' }.
o := PBObject withAll: #() parents: { other }.
c that: 'an object with object parents only never reaches base' is: { (names value: (lin value: o value: reg)). (res value: o value: 'read_data_file' value: reg) isMiss }
  equals: { #('*' '*'). true }.
o := PBObject withAll: { 'status' -> 'own' } parents: { other. 'acme.sales.Order' }.
c that: 'an own attribute shadows every module definition' is: (res value: o value: 'status' value: reg) position equals: 0.
c that: 'an object parent before a name shadows the name''s chain' is: (textOf value: (res value: o value: 'kind' value: reg))
  equals: { 'mine'. 1. #own. nil. nil }.

"=== Chains: newest first; superAt walks past the end of a chain =================================="

o := PBObject withAll: #() parents: #('x.Item').
c that: 'the newest module''s definition wins, at {1. 0}' is: (textOf value: (res value: o value: 'tag' value: reg))
  equals: { 'new'. { 1. 0 }. #data. 'item_new'. 'x.Item' }.
c that: 'a definition only the oldest module has, at {1. 1}' is: (res value: o value: 'only_old' value: reg) position equals: { 1. 1 }.
superAt := [:name :module | PBResolution resolve: name in: o registry: reg after: (linkOf value: reg value: 'x.Item' value: module)].
c that: 'after item_new, tag is item_old''s, at {1. 1}' is: (textOf value: (superAt value: 'tag' value: 'item_new'))
  equals: { 'old'. { 1. 1 }. #data. 'item_old'. 'x.Item' }.
c that: 'after item_old, the last of its chain: a superAt position past the end of the chain is a miss'
  isTrue: (superAt value: 'tag' value: 'item_old') isMiss.
c that: 'after item_old, the walk goes on to the next node' is: (superAt value: 'read_data_file' value: 'item_old') position equals: { 2. 0 }.

"=== Super refusals ==============================================================================="

c that: 'a name that is not an attribute name: _x'
  is: (errorOf value: [superAt value: '_x' value: 'item_new']) equals: 'PBValidationError: ''_x'' is not an attribute name'.
c that: 'a name that is not an attribute name: oid, atom_pointer, context and the empty name'
  is: (#('oid' 'atom_pointer' 'context' '') collect: [:n | errorOf value: [superAt value: n value: 'item_new']])
  equals: #('PBValidationError: ''oid'' is not an attribute name' 'PBValidationError: ''atom_pointer'' is not an attribute name'
    'PBValidationError: ''context'' is not an attribute name' 'PBValidationError: '''' is not an attribute name').
c that: 'a name that is not a String (Python: TypeError)'
  is: (errorOf value: [superAt value: 3 value: 'item_new']) equals: 'PBValidationError: attribute names are str, not SmallInteger'.
c that: 'a super send with no registry' signals: PBUserError containing: 'with no registry current'
  during: [PBResolution resolve: 'tag' in: o registry: nil after: (linkOf value: reg value: 'x.Item' value: 'item_new')].
c that: 'a super send from an extension of another registry' signals: PBUserError containing: 'bound under another registry'
  during: [PBResolution resolve: 'tag' in: o registry: (build value: #('base' 'item_old')) after: (linkOf value: reg value: 'x.Item' value: 'item_new')].
c that: 'a super send without a chain link' signals: PBValidationError containing: 'needs the PBChainLink of the running extension'
  during: [PBResolution resolve: 'tag' in: o registry: reg after: nil].
"The running extension is found in the current registry by its module, qualname and definitions (Python: by its
 code object, registry.extension_of_code), and the walk starts after its position there: item_old's link from
 reg (position 1 in x.Item's chain) under ('base' 'item_old'), where item_old is at position 0."
smaller := build value: #('base' 'item_old').
r := linkOf value: reg value: 'x.Item' value: 'item_old'.
c that: 'item_old sits at position 1 in reg and at 0 in the smaller registry'
  is: { r position. (linkOf value: smaller value: 'x.Item' value: 'item_old') position } equals: #(1 0).
c that: 'a link from another registry holding the same extension at another position: the walk starts after the current position'
  is: { (PBResolution resolve: 'tag' in: o registry: smaller after: r) isMiss.
    (PBResolution resolve: 'read_data_file' in: o registry: smaller after: r) position }
  equals: { true. { 2. 0 } }.
c that: 'a super send from a registry name the linearization lacks' signals: PBUserError containing: 'does not contain ''acme.Partner'''
  during: [PBResolution resolve: 'tag' in: o registry: reg after: (linkOf value: reg value: 'acme.Partner' value: 'conformance.base')].

"=== invoke:on:call: =============================================================================="

r := res value: o value: 'hello' value: reg.
c that: 'a method hit is kind method, its value the block' is: { r kind. r position. r module } equals: { #method. { 1. 0 }. 'item_new' }.
c that: 'invoke: runs a method''s block with the receiver and the call' is: (PBResolution invoke: r on: o call: (call value: #(1 2)))
  equals: { 'item_new'. o. #(1 2) }.
r := superAt value: 'hello' value: 'item_new'.
c that: 'invoke: of a superAt hit runs the older method' is: (PBResolution invoke: r on: o call: (call value: #())) first equals: 'item_old'.
r := res value: o value: 'tag' value: reg.
c that: 'invoke: of a data hit without arguments answers the default' is: (PBResolution invoke: r on: o call: (call value: #())) equals: 'new'.
c that: 'invoke: of a data hit with arguments is refused' signals: PBValidationError containing: 'not a method'
  during: [PBResolution invoke: r on: o call: (call value: #(1))].
r := res value: o value: 'nothing' value: reg.
c that: 'invoke: of a miss without arguments answers nil (R150)' is: (PBResolution invoke: r on: o call: (call value: #())) equals: nil.
c that: 'invoke: of a miss with arguments is refused' signals: PBValidationError containing: 'nothing defines'
  during: [PBResolution invoke: r on: o call: (call value: #(1))].
c that: 'invoke: of an own hit without arguments answers it' is: (PBResolution invoke: (res value: other value: 'kind' value: reg) on: other call: (call value: #())) equals: 'mine'.
c report displayNl.
