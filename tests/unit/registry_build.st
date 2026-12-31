"EXPECT: ok 44"
"Module declarations and the registry built from them (plan phase 2, Task 4; proto_db v2.0.0rc6
 registry.py:297-317, :438-536, :620-729, :805-897, :1190-1239; rc6 tests
 tests/unit/test_registry_modules.py, test_base_module.py and test_registry_resolution.py, whose
 rows in registry_checklist.tsv name the checks below).

 Every refusal keeps proto_db's text, compared whole (the texts were read from rc6 in its venv:
 tests/interop/env_rc6.sh); a module the directory lacks is PBNotSupportedError with decision P2-3's
 text. The modules are the rc6 fixtures (tests/unit/registry_modules/reg_*.py, reg9 of
 test_base_module.py, tests/conformance/registry_fixture.py) declared as data."
Import from: 'protobase'.
Import from: '_check'.

"A record class whose own methods are named as two definitions of reg_base (shadowedNamesFor:)."
PBObject subclass: #ShadowingRecord.
ShadowingRecord >> label
  ^ 'mine'.
ShadowingRecord >> kind
  ^ 'mine'.

| c src method ext mod base dir build errorOf r chain link m defs tags settings planOf |
c := Check new.
src := 'tests/unit/registry_build.st'.
method := [:marker | PBDefinition method: [:receiver :call | marker]].
ext := [:name :parents :defs | PBExtensionDeclaration registryName: name parents: parents definitions: defs qualname: name].
mod := [:name :deps :exts | PBModuleDeclaration name: name depends: deps extensions: exts dataDirectory: nil source: src].
"'<error class>: <text>' of what aBlock signals, or 'no error'."
errorOf := [:aBlock | [aBlock value. 'no error'] on: PBDBError do: [:e | e class name asString , ': ' , e messageText]].
"The module base: the library's own (PBBaseModule, src/protobase/modules/base.st)."
base := PBBaseModule declaration.
dir := PBModuleDirectory withAll: {
  base.
  PBModuleDeclaration name: 'reg_base' depends: #() extensions: {
    ext value: 'reg.Partner' value: #() value: {
      'kind' -> (PBDefinition data: 'partner').
      'tags' -> (PBDefinition data: #('a' #('b'))).
      'settings' -> (PBDefinition data: (PBFrozenDict withAssociations: { 'lang' -> 'en' })).
      'label' -> (method value: 'base') }.
    ext value: 'mail.Thread' value: #() value: { 'post' -> (method value: 'post') } }
    dataDirectory: 'data/reg_base' source: src.
  mod value: 'reg_contacts' value: #('reg_base') value: {
    ext value: 'reg.Partner' value: #('mail.Thread') value: { 'label' -> (method value: 'contacts') }.
    ext value: 'reg.Contact' value: #('reg.Partner') value: { 'kind' -> (PBDefinition data: 'contact') } }.
  mod value: 'reg_notes' value: #('reg_base') value: {
    ext value: 'reg.Partner' value: #('mail.Activity' 'mail.Thread') value: { 'note' -> (PBDefinition data: nil) } }.
  mod value: 'reg_crm' value: #('reg_base' 'reg_contacts') value: {
    ext value: 'reg.Partner' value: #() value: { 'stage' -> (PBDefinition data: 'new'). 'label' -> (method value: 'crm') } }.
  mod value: 'reg_cycle_a' value: #('reg_cycle_b') value: #().
  mod value: 'reg_cycle_b' value: #('reg_cycle_a') value: #().
  mod value: 'reg_name_cycle' value: #() value: {
    ext value: 'cyc.A' value: #('cyc.B') value: #().
    ext value: 'cyc.B' value: #('cyc.A') value: #() }.
  mod value: 'reg9_files' value: #() value: {
    ext value: 'reg9.Thing' value: #('reg9.Named') value: { 'hello' -> (method value: 'hello') }.
    ext value: 'reg9.Named' value: #() value: { 'label' -> (PBDefinition data: 'named') } }.
  mod value: 'conformance.base' value: #() value: {
    ext value: 'acme.Partner' value: #() value: { 'kind' -> (PBDefinition data: 'partner') } }.
  mod value: 'conformance.sales' value: #('conformance.base') value: {
    ext value: 'acme.sales.Order' value: #('acme.Partner') value: { 'status' -> (PBDefinition data: 'draft') } } }.
build := [:names | PBRegistry build: #('base') , names from: dir].
"An install plan in comparable form: { { { name. depends }... }. introduced }."
planOf := [:plan | { (plan at: 1) collect: [:a | { a key. a value }]. plan at: 2 }].

"=== Declarations: test_module_declaration_is_validated ==========================================="

c that: 'PBModuleDeclaration refuses an empty name, a self dependency and a dependency twice'
  is: { errorOf value: [mod value: '' value: #() value: #()].
        errorOf value: [mod value: 5 value: #() value: #()].
        errorOf value: [mod value: 'm' value: #('m') value: #()].
        errorOf value: [mod value: 'm2' value: #('a' 'a') value: #()].
        errorOf value: [mod value: 'm3' value: 'a' value: #()].
        errorOf value: [mod value: 'm4' value: #('') value: #()] }
  equals: { 'PBValidationError: A module name must be a non-empty str, not '''''.
            'PBValidationError: A module name must be a non-empty str, not 5'.
            'PBValidationError: Module ''m'' cannot depend on itself'.
            'PBValidationError: The dependencies of module ''m2'': ''a'' appears more than once'.
            'PBValidationError: The dependencies of module ''m3'' must be a tuple of names, not str'.
            'PBValidationError: Each of The dependencies of module ''m4'' must be a non-empty str, not ''''' }.
m := dir declarationNamed: 'reg_base'.
c that: 'a module declaration answers what it was given'
  is: { m name. m depends. m extensions size. m dataDirectory. m source. (dir declarationNamed: 'reg_crm') depends }
  equals: { 'reg_base'. #(). 2. 'data/reg_base'. src. #('reg_base' 'reg_contacts') }.
c that: 'the directory answers nil for a name it lacks' isTrue: (dir declarationNamed: 'reg_ghost') isNil.

"=== test_one_name_declared_by_two_python_modules_is_refused ======================================="

c that: 'PBModuleDirectory withAll: refuses two declarations of one module name'
  is: (errorOf value: [PBModuleDirectory withAll: { base. PBModuleDeclaration name: 'base' depends: #() extensions: #()
    dataDirectory: nil source: 'other.st' }])
  equals: 'PBValidationError: Module ''base'' is already declared at PBBaseModule; it cannot be declared again at other.st (one registry module name has one declaration in a process)'.

"=== Extensions: test_refused_container_shapes, test_an_extension_of_base_may_not_declare_parents ==="

c that: 'the registry name and parents checks of an extension declaration, with Python''s texts'
  is: ({ ext value: '' value: #() value: #().
         ext value: 7 value: #() value: #().
         ext value: 'reg.R' value: #('a.B' 'a.B') value: #().
         ext value: 'reg.R' value: #('reg.R') value: #().
         ext value: 'reg.R' value: #('') value: #().
         ext value: 'reg.R' value: 'a.B' value: #() } collect: [:e | errorOf value: [mod value: 'm' value: #() value: { e }]])
  equals: { 'PBValidationError: The registry name of an extension in module ''m'' must be a non-empty str, not '''''.
            'PBValidationError: The registry name of an extension in module ''m'' must be a non-empty str, not 7'.
            'PBValidationError: The parents of ''reg.R'' in module ''m'': ''a.B'' appears more than once'.
            'PBValidationError: ''reg.R'' cannot be its own parent'.
            'PBValidationError: Each of The parents of ''reg.R'' in module ''m'' must be a non-empty str, not '''''.
            'PBValidationError: The parents of ''reg.R'' in module ''m'' must be a tuple of names, not str' }.
c that: 'an extension of base declaring parents is refused with Python''s text'
  is: (errorOf value: [mod value: 'reg9_base_parent' value: #('reg9_files') value: { ext value: 'base' value: #('x.Y') value: #() }])
  equals: 'PBValidationError: Module ''reg9_base_parent'': an extension of ''base'' may not declare parents ([''x.Y'']): ''base'' is the implicit last parent of every other registry name'.
c that: 'an extension of base without parents is accepted' isTrue: (errorOf value: [mod value: 'm' value: #() value: { ext value: 'base' value: #() value: #() }]) = 'no error'.
c that: 'an extension declaration answers what it was given'
  is: (ext value: 'reg.R' value: #('a.B') value: { 'x' -> (PBDefinition data: 1) }) parents equals: #('a.B').

"=== Definition names: test_refused_names, test_api_names_are_computed_from_the_class ============="

c that: 'a definition name starting with an underscore, reserved or an API name is refused'
  is: (#('_private' '__init__' 'oid' 'atom_pointer' 'context' 'with_' 'with_parents' 'parents' 'has_defined_attr')
    collect: [:n | { errorOf value: [mod value: 'm' value: #() value: { ext value: 'reg.Refused' value: #() value: { n -> (PBDefinition data: 1) } }].
                     errorOf value: [mod value: 'm' value: #() value: { ext value: 'reg.Refused' value: #() value: { n -> (method value: n) } }] }])
  equals: (#('_private' '__init__' 'oid' 'atom_pointer' 'context' 'with_' 'with_parents' 'parents' 'has_defined_attr')
    collect: [:n | | t |
      t := 'PBValidationError: Module ''m'', extension of ''reg.Refused'': definition ''' , n , ''': '
        , ((n first = $_) ifTrue: ['a name starting with ''_'' is not a definition'] ifFalse: ['the name is part of the DBObject API']).
      { t. t }]).
c that: 'the API names atom_pointer context has_defined_attr oid parents with_ with_parents are refused'
  is: PBRegistry apiNames equals: #('atom_pointer' 'context' 'has_defined_attr' 'oid' 'parents' 'with_' 'with_parents').
c that: 'a definition name that is not a non-empty String is refused (Smalltalk only)'
  is: { errorOf value: [mod value: 'm' value: #() value: { ext value: 'reg.R' value: #() value: { '' -> (PBDefinition data: 1) } }].
        errorOf value: [mod value: 'm' value: #() value: { ext value: 'reg.R' value: #() value: { 'x' -> (PBDefinition data: 1). 'x' -> (PBDefinition data: 2) } }].
        errorOf value: [mod value: 'm' value: #() value: { ext value: 'reg.R' value: #() value: { 'x' -> 1 } }] }
  equals: { 'PBValidationError: Module ''m'', extension of ''reg.R'': a definition name must be a non-empty str, not '''''.
            'PBValidationError: Module ''m'', extension of ''reg.R'': definition ''x'': the name is defined more than once'.
            'PBValidationError: Module ''m'', extension of ''reg.R'': definition ''x'': a definition is a PBDefinition (data: or method:), not 1' }.

"=== Definitions: test_data_defaults_are_canonical, test_atoms_in_defaults_are_refused =============="

link := (build value: #('reg_base')) chainOf: 'reg.Partner'.
tags := (link first definitionNamed: 'tags') value.
settings := (link first definitionNamed: 'settings') value.
c that: 'PBDefinition data: stores the canonical, immutable form of a default value'
  is: { (link first definitionNamed: 'tags') kind. tags class. (tags at: 2) class. tags asArray first. (tags at: 2) asArray.
        settings class. tags respondsTo: #add:. tags respondsTo: #at:put: }
  equals: { #data. PBFrozenList. PBFrozenList. 'a'. #('b'). PBFrozenDict. false. false }.
c that: 'PBDefinition data: refuses a value canonical: refuses'
  is: (errorOf value: [PBDefinition data: Object new])
  equals: 'PBValidationError: PBCodec: a Object cannot be stored (an Object): it is not a canonical value of format 4'.
c that: 'PBDefinition data: refuses an atom at any depth with Python''s text'
  is: ({ [PBObject new].
         [{ 1. PBObject new }].
         [PBFrozenDict withAssociations: { 'a' -> (PBTuple withAll: { 1. PBObject new }) }].
         [PBFrozenDict withAssociations: { 'a' -> (PBFrozenDict withAssociations: { 'b' -> { PBTuple withAll: { PBObject new } } }) }].
         [PBTuple withAll: { PBTuple withAll: { PBTuple withAll: { 'x'. PBObject new } } }] }
    collect: [:make | errorOf value: [PBDefinition data: make value]])
  equals: ((1 to: 5) asArray collect: [:i |
    'PBValidationError: a data default may not hold an atom (found DBObject); a default is shared by every object that inherits it']).
c that: 'PBDefinition data:module:registryName:definition: names the definition, as registry.py _definition'
  is: { errorOf value: [PBDefinition data: { 1. PBObject new } module: 'm' registryName: 'reg.Refused' definition: 'holder'].
        errorOf value: [PBDefinition data: Object new module: 'm' registryName: 'reg.Refused' definition: 'blob'].
        (PBDefinition data: 3 module: 'm' registryName: 'reg.R' definition: 'x') value }
  equals: { 'PBValidationError: Module ''m'', extension of ''reg.Refused'': definition ''holder'': a data default may not hold an atom (found DBObject); a default is shared by every object that inherits it'.
            'PBValidationError: Module ''m'', extension of ''reg.Refused'': definition ''blob'': PBCodec: a Object cannot be stored (an Object): it is not a canonical value of format 4'.
            3 }.
c that: 'PBDefinition method: takes a block of two arguments, the receiver and a PBCall'
  is: { (method value: 'x') kind. ((method value: 'x') value value: nil value: (PBCall selector: #x arguments: #())).
        errorOf value: [PBDefinition method: [:x | x]]. (errorOf value: [PBDefinition method: 3]) }
  equals: { #method. 'x'.
            'PBValidationError: A method definition is a block of two arguments (the receiver and a PBCall), not a BlockClosure'.
            'PBValidationError: A method definition is a block of two arguments (the receiver and a PBCall), not 3' }.
c that: 'a PBCall answers its selector and a copy of its arguments'
  is: { (PBCall selector: #post: arguments: #(1)) selector. (PBCall selector: #post: arguments: #(1)) arguments } equals: { #post:. #(1) }.

"=== Review fixes: an opaque atom, the name before the value, shared extensions, collections ====="

c that: 'the atom refusal names an opaque atom Opaque[<type name>], as core/atom.py:1465'
  is: (errorOf value: [PBDefinition data: { 1. PBOpaqueAtom named: 'acme.Foo'
    unloadedAt: (PBAtomPointer segment: (ByteArray new: 16) offset: 1) storage: Object new }])
  equals: 'PBValidationError: a data default may not hold an atom (found Opaque[acme.Foo]); a default is shared by every object that inherits it'.
c that: 'the definition name is checked before its value, as registry.py does'
  is: { errorOf value: [PBDefinition data: { PBObject new } module: 'm' registryName: 'reg.R' definition: '_x'].
        errorOf value: [PBDefinition data: { PBObject new } module: 'm' registryName: 'reg.R' definition: 'oid'] }
  equals: { 'PBValidationError: Module ''m'', extension of ''reg.R'': definition ''_x'': a name starting with ''_'' is not a definition'.
            'PBValidationError: Module ''m'', extension of ''reg.R'': definition ''oid'': the name is part of the DBObject API' }.
r := ext value: 'reg.Shared' value: #() value: { 'x' -> (PBDefinition data: 1) }.
c that: 'one PBExtensionDeclaration in one module twice, or in two modules, is refused'
  is: { errorOf value: [mod value: 'm' value: #() value: { r. r }].
        errorOf value: [PBModuleDirectory withAll: { mod value: 'm1' value: #() value: { r }. mod value: 'm2' value: #() value: { r } }] }
  equals: { 'PBValidationError: Module ''m'': its extension of ''reg.Shared'' is given twice; a PBExtensionDeclaration belongs to one module, once'.
            'PBValidationError: Module ''m2'': its extension of ''reg.Shared'' is the PBExtensionDeclaration of module ''m1'' too; a PBExtensionDeclaration belongs to one module, once' }.
c that: 'depends and parents may be an OrderedCollection, as Python accepts a list'
  is: { (mod value: 'm' value: (OrderedCollection with: 'a' with: 'b') value: #()) depends.
        (ext value: 'reg.R' value: (OrderedCollection with: 'a.B') value: #()) parents.
        errorOf value: [mod value: 'm' value: (OrderedCollection with: 'a' with: 'a') value: #()].
        errorOf value: [mod value: 'm' value: #() value: { ext value: 'reg.R' value: (OrderedCollection with: 'reg.R') value: #() }].
        errorOf value: [PBRegistry build: (OrderedCollection with: 'base') from: dir] }
  equals: { #('a' 'b'). #('a.B').
            'PBValidationError: The dependencies of module ''m'': ''a'' appears more than once'.
            'PBValidationError: ''reg.R'' cannot be its own parent'.
            'PBValidationError: module_names must be a tuple of module names, not OrderedCollection' }.

"=== The module list: test_module_list_is_validated, test_build_requires_base_first ==============="

c that: 'the module list checks: an Array of names, each once, base first'
  is: { errorOf value: [PBRegistry build: 'reg_base' from: dir].
        errorOf value: [build value: #('reg_base' 'reg_base')].
        errorOf value: [build value: #('')].
        errorOf value: [build value: #(3)] }
  equals: { 'PBValidationError: module_names must be a tuple of module names, not str'.
            'PBValidationError: The module list: ''reg_base'' appears more than once'.
            'PBValidationError: Each of The module list must be a non-empty str, not '''''.
            'PBValidationError: Each of The module list must be a non-empty str, not 3' }.
c that: 'a non-empty list must start with base, Python''s text'
  is: { errorOf value: [PBRegistry build: #('reg9_files') from: dir].
        errorOf value: [PBRegistry build: #('reg9_files' 'base') from: dir].
        (PBRegistry build: #() from: dir) key. (PBRegistry build: #('base') from: dir) key }
  equals: { 'PBValidationError: The module list [''reg9_files''] must start with the module ''base'' (it is installed first in every database that installs a module)'.
            'PBValidationError: The module list [''reg9_files'', ''base''] must start with the module ''base'' (it is installed first in every database that installs a module)'.
            #(). #('base') }.

"=== test_empty_registry ==========================================================================="

r := PBRegistry build: #() from: dir.
c that: 'an empty list builds an empty registry with no chains and no parents'
  is: { r key. r extensions. r chainOf: 'reg.Partner'. r parentsOf: 'reg.Partner'. r parentsOf: 'base' }
  equals: { #(). #(). #(). #(). #() }.

"=== Build refusals ================================================================================"

c that: 'a module with no Smalltalk version is PBNotSupportedError naming it, decision row P2-3'
  is: { errorOf value: [build value: #('reg_ghost')].
        errorOf value: [build value: #('reg_crm' 'reg_ghost' 'reg_other_ghost')] }
  equals: { 'PBNotSupportedError: Module ''reg_ghost'' has no Smalltalk version in this image: no PBModule subclass declares it (load its file with Import from:)'.
            'PBNotSupportedError: Module ''reg_ghost'' has no Smalltalk version in this image: no PBModule subclass declares it (load its file with Import from:)' }.
c that: 'a missing base has no Smalltalk version either'
  is: (errorOf value: [PBRegistry build: #('base') from: (PBModuleDirectory withAll: #())])
  equals: 'PBNotSupportedError: Module ''base'' has no Smalltalk version in this image: no PBModule subclass declares it (load its file with Import from:)'.
c that: 'base with dependencies is refused at build with Python''s text'
  is: (errorOf value: [PBRegistry build: #('base' 'reg9_files') from: (PBModuleDirectory withAll: {
    mod value: 'base' value: #('reg9_files') value: #(). dir declarationNamed: 'reg9_files' })])
  equals: 'PBValidationError: Module ''base'' has no dependencies; the declaration at tests/unit/registry_build.st declares [''reg9_files'']'.
c that: 'a dependency missing from the list is refused naming both modules'
  is: (errorOf value: [build value: #('reg_contacts')])
  equals: 'PBNotSupportedError: Module ''reg_contacts'' depends on ''reg_base'', which is not installed'.
c that: 'a module dependency cycle is refused with Python''s text naming the cycle'
  is: { errorOf value: [build value: #('reg_cycle_a' 'reg_cycle_b')]. errorOf value: [build value: #('reg_cycle_b' 'reg_cycle_a')] }
  equals: { 'PBValidationError: Module dependency cycle: reg_cycle_a -> reg_cycle_b -> reg_cycle_a'.
            'PBValidationError: Module dependency cycle: reg_cycle_a -> reg_cycle_b -> reg_cycle_a' }.
c that: 'a registry-name parent cycle is refused with Python''s text at build'
  is: (errorOf value: [build value: #('reg_name_cycle')])
  equals: 'PBValidationError: Registry-name parent cycle: cyc.A -> cyc.B -> cyc.A'.

"=== Chains and parents: test_chain_is_newest_first, test_registry_name_parents_union =============="

r := build value: #('reg_crm' 'reg_contacts' 'reg_base').
chain := r chainOf: 'reg.Partner'.
c that: 'chains newest first with positions 0, 1, 2'
  is: { chain collect: [:e | e module]. chain collect: [:e | e position]. chain collect: [:e | e registryName].
        (chain first definitionNamed: 'label') kind.
        ((chain first definitionNamed: 'label') value value: nil value: (PBCall selector: #label arguments: #())).
        (chain at: 3) definitionNamed: 'kind'.
        r chainOf: 'reg.Unknown'. (r chainOf: 'mail.Thread') collect: [:e | e module] }
  equals: { #('reg_crm' 'reg_contacts' 'reg_base'). #(0 1 2). #('reg.Partner' 'reg.Partner' 'reg.Partner').
            #method. 'crm'. PBDefinition data: 'partner'. #(). #('reg_base') }.
c that: 'every extension in load order: by module, then by declaration'
  is: (r extensions collect: [:e | { e module. e registryName }])
  equals: { { 'base'. 'base' }. { 'reg_base'. 'reg.Partner' }. { 'reg_base'. 'mail.Thread' }. { 'reg_contacts'. 'reg.Partner' }.
            { 'reg_contacts'. 'reg.Contact' }. { 'reg_crm'. 'reg.Partner' } }.
c that: 'the parents of a name are the union in load order then base'
  is: { (build value: #('reg_notes' 'reg_contacts' 'reg_base')) parentsOf: 'reg.Partner'.
        (build value: #('reg_contacts' 'reg_notes' 'reg_base')) parentsOf: 'reg.Partner'.
        (build value: #('reg_contacts' 'reg_notes' 'reg_base')) parentsOf: 'reg.Contact'.
        (build value: #('reg_contacts' 'reg_notes' 'reg_base')) parentsOf: 'mail.Thread'.
        (build value: #('reg_contacts' 'reg_notes' 'reg_base')) parentsOf: 'reg.Unknown'.
        (build value: #('reg_contacts' 'reg_notes' 'reg_base')) parentsOf: 'base' }
  equals: { #('mail.Thread' 'mail.Activity' 'base'). #('mail.Thread' 'mail.Activity' 'base'). #('reg.Partner' 'base').
            #('base'). #('base'). #() }.
c that: 'parentsOf: of every name ends with base'
  is: { (build value: #('reg9_files')) parentsOf: 'reg9.Thing'. (build value: #('reg9_files')) parentsOf: 'reg9.Named'.
        (build value: #('reg9_files')) parentsOf: 'reg9.Nobody'. (build value: #('reg9_files')) parentsOf: 'base'.
        (PBRegistry build: #() from: dir) parentsOf: 'reg9.Thing' }
  equals: { #('reg9.Named' 'base'). #('base'). #('base'). #(). #() }.

c that: 'base named among an extension''s parents is placed last, R204'
  is: ((PBRegistry build: #('base' 'reg_base_named') from: (PBModuleDirectory withAll: {
    base. mod value: 'reg_base_named' value: #() value: { ext value: 'reg.Named' value: #('base' 'x.Y') value: #() } }))
    parentsOf: 'reg.Named')
  equals: #('x.Y' 'base').

"=== test_extension_is_immutable =================================================================="

r := build value: #('reg_base').
link := (r chainOf: 'reg.Partner') first.
defs := link definitions.
defs at: 1 put: defs first key -> (PBDefinition data: 'changed').
(r key) at: 1 put: 'changed'.
(r chainOf: 'reg.Partner') at: 1 put: nil.
c that: 'PBRegistry and PBChainLink are immutable objects built once by class-side constructors'
  is: { (link definitionNamed: 'kind') value. r key. (r chainOf: 'reg.Partner') first == link.
        link respondsTo: #position:. r respondsTo: #key:.
        errorOf value: [link _setRegistryName: 'x' module: 'x' position: 9 definitions: #() qualname: 'x' semantic: Dictionary new].
        errorOf value: [r _setKey: #() extensions: #() names: #() chains: nil parents: nil modules: nil] }
  equals: { 'partner'. #('base' 'reg_base'). true. false. false.
            'PBUserError: PBChainLink is immutable'. 'PBUserError: PBRegistry is immutable' }.

"=== unknownNames:, dependsOf:, dataDirectoryOf:, shadowedNamesFor: ==============================="

r := build value: #('reg_base' 'reg_contacts').
c that: 'unknownNames: lists the registry names no module extends, in order, each once'
  is: { r unknownNames: #('reg.Partner' 'reg.Nobdy' 'mail.Thread' 'reg.Opq' 'reg.Nobdy' 'base'). r unknownNames: #() }
  equals: { #('reg.Nobdy' 'reg.Opq'). #() }.
c that: 'dependsOf: and dataDirectoryOf: answer the declaration''s'
  is: { r dependsOf: 'reg_contacts'. r dependsOf: 'reg_crm'. r dataDirectoryOf: 'reg_base'. r dataDirectoryOf: 'reg_contacts'.
        r dataDirectoryOf: 'reg_crm' }
  equals: { #('reg_base'). #(). 'data/reg_base'. nil. nil }.
c that: 'shadowedNamesFor: answers the definition names a class understands'
  is: { r shadowedNamesFor: Object. r shadowedNamesFor: PBObject }
  equals: { #(). #() }.
c that: 'shadowedNamesFor: lists the shadowed definitions in load order, each once'
  is: (r shadowedNamesFor: ShadowingRecord) equals: #('kind' 'label').

"=== installPlanFor:over:from: ======================================================================"

c that: 'the install plan of conformance.sales over an empty list'
  is: (planOf value: (PBRegistry installPlanFor: 'conformance.sales' over: #() from: dir))
  equals: { { { 'base'. #() }. { 'conformance.base'. #() }. { 'conformance.sales'. #('conformance.base') } }.
            #('base' 'acme.Partner' 'acme.sales.Order') }.
c that: 'the install plan over a list that has base and a dependency'
  is: (planOf value: (PBRegistry installPlanFor: 'conformance.sales' over: #('base' 'conformance.base') from: dir))
  equals: { { { 'conformance.sales'. #('conformance.base') } }. #('acme.Partner' 'acme.sales.Order') }.
c that: 'the install plan of base alone'
  is: (planOf value: (PBRegistry installPlanFor: 'base' over: #() from: dir))
  equals: { { { 'base'. #() } }. #('base') }.
c that: 'the install plan refuses a cycle, a missing module and a bad name'
  is: { errorOf value: [PBRegistry installPlanFor: 'reg_cycle_a' over: #('base') from: dir].
        errorOf value: [PBRegistry installPlanFor: 'reg_ghost' over: #('base') from: dir].
        errorOf value: [PBRegistry installPlanFor: '' over: #() from: dir] }
  equals: { 'PBValidationError: Module dependency cycle: reg_cycle_a -> reg_cycle_b -> reg_cycle_a'.
            'PBNotSupportedError: Module ''reg_ghost'' has no Smalltalk version in this image: no PBModule subclass declares it (load its file with Import from:)'.
            'PBValidationError: A module name must be a non-empty str, not ''''' }.
c report displayNl.
