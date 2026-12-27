"protoBaseST's side of st_install_to_py.sh (phase 5, Task 7): installs of rc6's plain fixture modules (the reg7_*
 modules of tests/fixtures/modules/reg_fixtures.st), into a new space or on top of a space rc6 wrote, and the reads
 of a space rc6 installed into.

 Usage: protost _st_install_space.st write <space> <order>     a new space: reg7_contacts, then reg7_crm and reg7_a in
                                                               the order 'crm-a' or 'a-crm' (two transactions), then
                                                               a record 'lead' whose parents are { the catalog object
                                                               of reg7.Lead }
        protost _st_install_space.st over <space>              on rc6's space (reg7_crm installed, 'lead' written):
                                                               checks it, then installs reg7_a
        protost _st_install_space.st check <space> <names...>  the installed list is <names...>, every reg7 catalog
                                                               object is a record whose parents are its own name, and
                                                               'lead' reads stage 'new' and kind 'partner'
        protost _st_install_space.st raced <space> <command...>
                                                               a new space: a transaction installs reg7_a; between
                                                               its pre-pass and its lock step <command...> runs (rc6
                                                               installs erp_model, writing the semantic catalog); the
                                                               commit lands, its list the union and the catalog
                                                               merged under the root covering it (phase 5, Task 8)
        protost _st_install_space.st semantic <space> <names...>
                                                               a new space: each of <names...> (modules with semantic
                                                               contributions) installed in a transaction of its own,
                                                               in order; the catalog covers the list (Task 8)
        protost _st_install_space.st semantic-over <space> <names...>
                                                               on a space rc6 wrote: each of <names...> installed on
                                                               top, in order; the catalog covers the list
        protost _st_install_space.st semantic-check <space> <names...>
                                                               the installed list is <names...>, and the semantic
                                                               session reads a catalog whose module_set is that list

 Prints 'st install ok' when every check holds; each failed check is printed as 'FAIL: <label>: <detail>'."
Import from: 'protobase'.
Import from: 'reg_fixtures'.
Import from: 'protobase/modules/erp_crm'.
Import from: 'protobase/modules/acme_sales'.
Import from: 'protobase/modules/acme_delivery'.
Import from: 'protobase/modules/erp_rules'.

"A transaction that runs a block once, after its pre-pass (a concurrent commit before its lock step)."
PBTransaction subclass: #RacedInstall instanceVariableNames: 'after'.
RacedInstall >> after: aBlock
  after := Atom on: aBlock.
RacedInstall >> _prepass: aCatchUps
  | candidate block |
  candidate := super _prepass: aCatchUps.
  block := after value.
  after swap: [:old | nil].
  block isNil ifFalse: [block value].
  ^ candidate.

| args mode dir failures check look space db lead names textOf |
args := Smalltalk arguments.
mode := args at: 1.
dir := args at: 2.
failures := OrderedCollection new.
check := [:label :actual :expected |
  actual = expected ifFalse: [failures add: 'FAIL: ' , label , ': expected ' , expected printString , ', got ' , actual printString]].
look := [:aDb :aBlock | | t r | t := aDb newTransaction. r := aBlock value: t. t abort. r].

mode = 'write' ifTrue: [
  space := PBObjectSpace storage: (PBFileStorage path: dir).
  db := space newDatabase: 'db'.
  db run: [:t | t installModule: 'reg7_contacts'].
  ((args at: 3) = 'crm-a' ifTrue: [#('reg7_crm' 'reg7_a')] ifFalse: [#('reg7_a' 'reg7_crm')])
    do: [:name | db run: [:t | t installModule: name]].
  db run: [:t | t setRootObject: 'lead' value: (PBObject withAll: { 'name' -> 'ada' } parents: { t catalogObject: 'reg7.Lead' })].
  space close].

mode = 'over' ifTrue: [
  space := PBObjectSpace storage: (PBFileStorage path: dir).
  db := space openDatabase: 'db'.
  check value: 'rc6''s installed list' value: (look value: db value: [:t | t installedModules])
    value: #('base' 'reg7_base' 'reg7_contacts' 'reg7_crm').
  db run: [:t | t installModule: 'reg7_a'].
  space close].

mode = 'check' ifTrue: [
  names := (args copyFrom: 3 to: args size) asArray.
  space := PBObjectSpace storage: (PBFileStorage path: dir).
  db := space openDatabase: 'db'.
  look value: db value: [:t | | catalog |
    check value: 'the installed list' value: t installedModules value: names.
    catalog := t getRootObject: '__catalog'.
    (catalog names asArray reject: [:n | n = 'base']) do: [:n | | o |
      o := t catalogObject: n.
      check value: 'the catalog object of ' , n value: { o class. o _persistedParents asArray } value: { PBObject. { n } }].
    lead := t view: (t getRootObject: 'lead').
    check value: 'the lead record' value: { lead name. lead stage. lead role. lead kind } value: #('ada' 'new' 'contact' 'partner')].
  space close].

textOf := [:aBlock | [aBlock value. 'no error'] on: Error do: [:e | e return: e class name asString , ': ' , e messageText]].
mode = 'raced' ifTrue: [| t command ran |
  space := PBObjectSpace storage: (PBFileStorage path: dir).
  db := space newDatabase: 'db'.
  command := args copyFrom: 3 to: args size.
  t := RacedInstall _on: db.
  t installModule: 'reg7_a'.
  t after: [ran := OSProcess run: command first arguments: (command allButFirst) asArray].
  check value: 'the commit after rc6''s install of erp_model' value: (textOf value: [t commit]) value: 'no error'.
  check value: 'rc6''s install ran' value: ran exitCode value: 0.
  look value: db value: [:x |
    check value: 'the published list' value: x installedModules value: #('base' 'erp_model' 'reg7_a').
    check value: 'the catalog merged under the root covers it'
      value: ((x getRootObject: '__semanticCatalog') at: 'module_set') asArray
      value: #('base' 'erp_model' 'reg7_a')].
  space close].

(#('semantic' 'semantic-over') includes: mode) ifTrue: [
  space := PBObjectSpace storage: (PBFileStorage path: dir).
  db := mode = 'semantic' ifTrue: [space newDatabase: 'db'] ifFalse: [space openDatabase: 'db'].
  (args copyFrom: 3 to: args size) do: [:name |
    check value: 'the install of ' , name value: (textOf value: [db run: [:t | t installModule: name]]) value: 'no error'].
  space close].

mode = 'semantic-check' ifTrue: [
  names := (args copyFrom: 3 to: args size) asArray.
  space := PBObjectSpace storage: (PBFileStorage path: dir).
  db := space openDatabase: 'db'.
  look value: db value: [:t |
    check value: 'the installed list' value: t installedModules value: names.
    check value: 'the semantic catalog''s module_set'
      value: ([((t semanticSession catalog at: 'module_set') asArray asSortedCollection: [:a :b | a <= b]) asArray]
        on: Error do: [:e | e return: e class name asString , ': ' , e messageText])
      value: (names asSortedCollection: [:a :b | a <= b]) asArray].
  space close].

failures do: [:f | f displayNl].
failures isEmpty ifTrue: ['st install ok' displayNl].
