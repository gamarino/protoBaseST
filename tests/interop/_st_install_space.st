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
        protost _st_install_space.st semantic <space>          the installs of erp_crm, acme_sales and acme_delivery
                                                               into a new space are refused naming Task 8, nothing
                                                               written

 Prints 'st install ok' when every check holds; each failed check is printed as 'FAIL: <label>: <detail>'."
Import from: 'protobase'.
Import from: 'reg_fixtures'.
Import from: 'protobase/modules/erp_crm'.
Import from: 'protobase/modules/acme_sales'.
Import from: 'protobase/modules/acme_delivery'.

| args mode dir failures check look space db lead names |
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

mode = 'semantic' ifTrue: [
  space := PBObjectSpace storage: (PBFileStorage path: dir).
  db := space newDatabase: 'db'.
  #('erp_crm' 'acme_sales' 'acme_delivery') do: [:name | | t answer |
    t := db newTransaction.
    answer := [t installModule: name. 'no error'] on: Error do: [:e | e return: e class name asString , ': ' , e messageText].
    check value: 'the install of ' , name value: { answer. t installsPending }
      value: { 'PBNotSupportedError: ' , PBSemanticWriteGate semanticInstallText. false }.
    t commit].
  check value: 'nothing written' value: db history size value: 1.
  space close].

failures do: [:f | f displayNl].
failures isEmpty ifTrue: ['st install ok' displayNl].
