"EXPECT: ok 25"
"The load order of a registry is a function of the module set (plan phase 2, Task 4; proto_db
 v2.0.0rc6 registry.py:805-821, rulings R253-R257; rc6 tests tests/unit/test_registry_load_order.py
 and test_registry_modules.py::test_topological_order_with_name_order_ties, whose rows in
 registry_checklist.tsv name the checks below).

 The modules are those of the rc6 fixtures (tests/unit/registry_modules/regtb_*.py, Regtb_upper.py,
 aaa_regtb.py, reg_*.py at the tag), declared as data: the same names, dependencies, registry names,
 parents and data defaults, each method a placeholder block. Catches: a load order that follows the
 list's order, a name order that is not code-point order, base placed by its name instead of first,
 a dependency overridden by the name order, and two orders of one set building registries that
 differ in any answer (Review Focus 2). protoBaseST keeps no registry cache (spec 4): equal sets
 build equal registries (=), never one shared object."
Import from: 'protobase'.
Import from: '_check'.

| c src method ext mod base dir build composition forward backward a b |
c := Check new.
src := 'tests/unit/registry_load_order.st'.
method := [:marker | PBDefinition method: [:receiver :call | marker]].
ext := [:name :parents :defs | PBExtensionDeclaration registryName: name parents: parents definitions: defs qualname: name].
mod := [:name :deps :exts | PBModuleDeclaration name: name depends: deps extensions: exts dataDirectory: nil source: src].
base := mod value: 'base' value: #() value: {
  ext value: 'base' value: #() value: { 'read_data_file' -> (method value: 'base') } }.
dir := PBModuleDirectory withAll: {
  base.
  mod value: 'regtb_alpha' value: #() value: {
    ext value: 'regtb.Item' value: #('regtb.FromAlpha') value: {
      'tag' -> (PBDefinition data: 'alpha'). 'who' -> (method value: 'alpha') }.
    ext value: 'regtb.FromAlpha' value: #() value: { 'alpha_only' -> (PBDefinition data: true) } }.
  mod value: 'regtb_omega' value: #() value: {
    ext value: 'regtb.Item' value: #('regtb.FromOmega') value: {
      'tag' -> (PBDefinition data: 'omega'). 'who' -> (method value: 'omega') }.
    ext value: 'regtb.FromOmega' value: #() value: { 'omega_only' -> (PBDefinition data: true) } }.
  mod value: 'regtb_first' value: #('regtb_zeta') value: {
    ext value: 'regtb.Item' value: #() value: { 'tag' -> (PBDefinition data: 'first'). 'who' -> (method value: 'first') } }.
  mod value: 'regtb_zeta' value: #() value: {
    ext value: 'regtb.Item' value: #() value: { 'tag' -> (PBDefinition data: 'zeta'). 'who' -> (method value: 'zeta') } }.
  mod value: 'Regtb_upper' value: #() value: {
    ext value: 'regtb.Item' value: #() value: { 'tag' -> (PBDefinition data: 'upper'). 'who' -> (method value: 'upper') } }.
  mod value: 'aaa_regtb' value: #() value: {
    ext value: 'regtb.Item' value: #() value: { 'tag' -> (PBDefinition data: 'aaa'). 'who' -> (method value: 'aaa') } }.
  mod value: 'reg_base' value: #() value: {
    ext value: 'reg.Partner' value: #() value: { 'kind' -> (PBDefinition data: 'partner'). 'label' -> (method value: 'base') }.
    ext value: 'mail.Thread' value: #() value: { 'post' -> (method value: 'post') } }.
  mod value: 'reg_contacts' value: #('reg_base') value: {
    ext value: 'reg.Partner' value: #('mail.Thread') value: { 'label' -> (method value: 'contacts') }.
    ext value: 'reg.Contact' value: #('reg.Partner') value: { 'kind' -> (PBDefinition data: 'contact') } }.
  mod value: 'reg_notes' value: #('reg_base') value: {
    ext value: 'reg.Partner' value: #('mail.Activity' 'mail.Thread') value: { 'note' -> (PBDefinition data: nil) } }.
  mod value: 'reg_crm' value: #('reg_base' 'reg_contacts') value: {
    ext value: 'reg.Partner' value: #() value: { 'stage' -> (PBDefinition data: 'new'). 'label' -> (method value: 'crm') } } }.
"The rc6 tests build ((BASE,) + names)."
build := [:names | PBRegistry build: #('base') , names from: dir].
"Everything the load order decides, in comparable form (the rc6 test's _composition)."
composition := [:r | | names |
  names := #('regtb.Item' 'regtb.FromAlpha' 'regtb.FromOmega').
  { r key.
    r extensions collect: [:e | { e registryName. e module. e position }].
    names collect: [:n | (r chainOf: n) collect: [:e | e module]].
    names collect: [:n | r parentsOf: n] }].

"=== test_registry_load_order.py =================================================================="

forward := build value: #('regtb_alpha' 'regtb_omega').
backward := build value: #('regtb_omega' 'regtb_alpha').
c that: 'independent modules load in name order whatever the list order'
  is: { forward key. backward key } equals: { #('base' 'regtb_alpha' 'regtb_omega'). #('base' 'regtb_alpha' 'regtb_omega') }.
c that: 'the composition of two list orders is the same' is: (composition value: forward) equals: (composition value: backward).
c that: 'the chain of regtb.Item is newest first' is: ((backward chainOf: 'regtb.Item') collect: [:e | e module])
  equals: #('regtb_omega' 'regtb_alpha').
c that: 'the parents union follows the load order, then base'
  is: (backward parentsOf: 'regtb.Item') equals: #('regtb.FromAlpha' 'regtb.FromOmega' 'base').

a := build value: #('regtb_first' 'regtb_zeta').
b := build value: #('regtb_zeta' 'regtb_first').
c that: 'a dependency wins over the name order' is: { a key. b key }
  equals: { #('base' 'regtb_zeta' 'regtb_first'). #('base' 'regtb_zeta' 'regtb_first') }.
c that: 'a dependency wins over the name order: chain' is: ((a chainOf: 'regtb.Item') collect: [:e | e module])
  equals: #('regtb_first' 'regtb_zeta').
c that: 'a dependency wins over the name order: equal registries' isTrue: a = b.

c that: 'the name order is code-point order, Regtb_upper before regtb_alpha'
  is: { (build value: #('regtb_alpha' 'Regtb_upper')) key. (build value: #('Regtb_upper' 'regtb_alpha')) key }
  equals: { #('base' 'Regtb_upper' 'regtb_alpha'). #('base' 'Regtb_upper' 'regtb_alpha') }.

c that: 'base loads first though aaa_regtb sorts before it'
  is: { (build value: #('aaa_regtb')) key. (build value: #('regtb_omega' 'aaa_regtb' 'regtb_alpha')) key }
  equals: { #('base' 'aaa_regtb'). #('base' 'aaa_regtb' 'regtb_alpha' 'regtb_omega') }.

"The rc6 test's process cache: one registry per set. protoBaseST keeps no cache, so the set
 builds equal registries from either list, and the list is still checked on every build."
forward := build value: #('regtb_alpha' 'regtb_omega' 'Regtb_upper').
backward := build value: #('Regtb_upper' 'regtb_omega' 'regtb_alpha').
c that: 'two orders of one set build equal registries' isTrue: forward = backward.
c that: 'two orders of one set build equal registries: hash' isTrue: forward hash = backward hash.
c that: 'two orders of one set build two objects, no process cache' isTrue: forward ~~ backward.
c that: 'two orders of one set: every extension is equal'
  is: forward extensions equals: backward extensions.
c that: 'the list is checked on every build: base first, each name once'
  signals: PBValidationError containing: 'must start with the module ''base'''
  during: [PBRegistry build: #('regtb_alpha' 'base' 'regtb_omega' 'Regtb_upper') from: dir].
c that: 'the list is checked on every build: a name twice'
  signals: PBValidationError containing: 'more than once'
  during: [build value: #('regtb_alpha' 'regtb_omega' 'Regtb_upper' 'regtb_alpha')].
c that: 'a different set builds a different registry' isTrue: forward ~= (build value: #('regtb_alpha' 'regtb_omega')).

"=== Review Focus 2: every permutation of one set ================================================"

"All 24 orders of four modules (two of them tied by name, one dependency) build registries equal
 to the first, with equal answers for every registry name."
a := #('regtb_first' 'regtb_zeta' 'regtb_alpha' 'regtb_omega').
forward := build value: a.
b := OrderedCollection new.
1 to: 4 do: [:i | 1 to: 4 do: [:j | 1 to: 4 do: [:k | 1 to: 4 do: [:l |
  ({ i. j. k. l } asSet size = 4) ifTrue: [b add: { a at: i. a at: j. a at: k. a at: l }]]]]].
c that: 'there are 24 permutations of four modules' is: b size equals: 24.
c that: 'every permutation of one set builds an equal registry'
  isTrue: (b allSatisfy: [:names | (build value: names) = forward]).
c that: 'every permutation of one set has the same load order'
  isTrue: (b allSatisfy: [:names | (build value: names) key = #('base' 'regtb_alpha' 'regtb_omega' 'regtb_zeta' 'regtb_first')]).
c that: 'every permutation of one set has the same composition'
  isTrue: (b allSatisfy: [:names | (composition value: (build value: names)) = (composition value: forward)]).
c that: 'the chain of the permuted set is newest first'
  is: ((forward chainOf: 'regtb.Item') collect: [:e | { e module. e position }])
  equals: { { 'regtb_first'. 0 }. { 'regtb_zeta'. 1 }. { 'regtb_omega'. 2 }. { 'regtb_alpha'. 3 } }.

"=== test_registry_modules.py::test_topological_order_with_name_order_ties ======================="

c that: 'dependencies first and name order among ready modules'
  is: { (build value: #('reg_crm' 'reg_contacts' 'reg_base')) key.
        (build value: #('reg_notes' 'reg_contacts' 'reg_base')) key.
        (build value: #('reg_contacts' 'reg_notes' 'reg_base')) key.
        (build value: #('reg_base' 'reg_crm' 'reg_contacts' 'reg_notes')) key }
  equals: { #('base' 'reg_base' 'reg_contacts' 'reg_crm').
            #('base' 'reg_base' 'reg_contacts' 'reg_notes').
            #('base' 'reg_base' 'reg_contacts' 'reg_notes').
            #('base' 'reg_base' 'reg_contacts' 'reg_crm' 'reg_notes') }.
c that: 'two orders of reg_* with a tie build equal registries'
  isTrue: (build value: #('reg_notes' 'reg_contacts' 'reg_base')) = (build value: #('reg_contacts' 'reg_notes' 'reg_base')).
c that: 'two orders of reg_* with a tie: the parents union'
  is: ((build value: #('reg_notes' 'reg_contacts' 'reg_base')) parentsOf: 'reg.Partner')
  equals: #('mail.Thread' 'mail.Activity' 'base').
c that: 'a registry with another declaration of a module is not equal'
  isTrue: (build value: #('reg_base')) ~= (PBRegistry build: #('base' 'reg_base') from: (PBModuleDirectory withAll: {
    base. mod value: 'reg_base' value: #() value: { ext value: 'reg.Partner' value: #() value: { 'kind' -> (PBDefinition data: 'other') } } })).
c report displayNl.
