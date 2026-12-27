"_st_semantic_scenario.st <scenario> <directory> <space>...: the protoBaseST program of a write scenario (plan
 phase 5, Task 2; never run as a test): the Smalltalk half that st_semantic_to_py.sh runs and checks from the
 Python side. Each <space> is the name of a space the scenario writes, as proto_db v2.0.0rc6's recording names it
 (tests/interop/py_rc6_semantic_writes.py: mem-<n>, file-<n>, or space for the kit demo); <directory>/<space> is
 where this program writes it.

 The scenarios are the recorder's (py_rc6_semantic_writes.py --list, and its task scenarios): one per tutorial chapter whose code writes the
 semantic layer (09 to 13a of examples/tutorial/semantic of proto_db v2.0.0rc6) and the kit demo. For each, this
 program is to make the chapter's writes through protoBaseST's semantic session, in the chapter's order, into a new
 space at <directory>/<space>; the harness then has rc6 verify, dump, answer and recompose what it wrote.

 The program shape the later phase-5 tasks fill: writers maps a scenario name to a block [:aDirectory | ...] that
 writes the scenario's spaces under aDirectory, and with them the answers and refusals channel (phase 5, Task 9):
 <aDirectory>/<space>.own.json, a JSON list of the outcome of each of the scenario's own calls over that space, in the
 recording's order and shape ({database, source, call, args} and answer, refusal or members; the recording's answers
 whose source is not a sweep), and <aDirectory>/own-refusals.json, a JSON list of the scenario's writes protoBaseST
 refused ({write, class, text}: the recording's write label, protoBaseST's class name, the text). Check 2 of
 st_semantic_to_py.sh compares both with the recording's, ids mapped, and fails a written scenario that gives
 neither. The writer of the task scenario task9_entity_writes (Task 9: create, update, link, unlink, five refused
 writes, a late module's maintained aggregates seeded, thirteen reads) is below, and the writer of task10_relationship_writes
 (Task 10: relate, unrelate, supersede and their lineage over er_rel, seven refused writes, sixteen reads), and the
 writer of task11_intents_and_invariants (Task 11: intents run, the credit invariant, a requires and the version
 binding over acme_sales, five refused writes, eight reads); no chapter
 scenario has a writer yet: each also makes writes that Task 9 does not
 enable (statements, rules and reports, migrations, data modules and notes, relationships, identity and valid time,
 and the features of their models), which protoBaseST refuses (PBSemanticWriteGate, decision P5-2) until the task
 that ports rc6's checks behind them enables them. Meanwhile:
   - a <space> directory that already holds a space (space.root), which the harness's --space-from copies there
     (a space rc6 wrote, or one its selftest planted a difference in), is only read: the program opens it through
     PBFileStorage, lists its databases and closes it, writing nothing;
   - a <space> directory without a space, for a scenario with no writer, is refused: the program prints
     'not written: <scenario>: ...' and exits 1, so the harness never checks an absent space.
 Prints 'read <space>: <databases>' per space read, 'wrote <space>' per space written, then 'st semantic scenario
 ok'. Exit 2 on a usage error."
Import from: 'protobase'.
Import from: 'entity_fixtures'.
Import from: 'protobase/modules/acme_sales'.

"The writer of task9_entity_writes (phase 5, Task 9): the writes, refused writes and reads of
 tests/interop/rc6_entity_modules/task9_scenario.py, in its order and its transactions, into <aDirectory>/mem-0, with
 the answers and refusals channel. Each read is recorded as rc6's recorder records it (database, source, call, args,
 then the answer's toJson: form and members null, or the refusal), the source the recorder's label of the script."
Object subclass: #Task9Scenario instanceVariableNames: 'json db own refusals'.
Task9Scenario >> source
  ^ '../../rc6_entity_modules/task9_scenario.py'.
Task9Scenario >> database
  ^ 'ew'.
Task9Scenario >> tree: aText
  ^ json parse: aText.
Task9Scenario >> record: aCall args: anArgs answer: aBlock
  | outcome |
  outcome := Dictionary new.
  outcome at: 'database' put: self database; at: 'source' put: self source; at: 'call' put: aCall; at: 'args' put: anArgs.
  [| answer |
   answer := aBlock value.
   outcome at: 'answer' put: (PBSemanticJson toJson: answer)]
    on: PBDBError do: [:e |
      outcome at: 'refusal' put: (Dictionary new at: 'class' put: e class name asString; at: 'text' put: e messageText;
        yourself).
      e return: nil].
  outcome at: 'members' put: nil.
  own add: outcome.
Task9Scenario >> describe: aTypeName in: aSession
  self record: 'describe' args: (Dictionary new at: 'type_name' put: aTypeName; yourself)
    answer: [aSession describe: aTypeName].
Task9Scenario >> query: aText in: aSession
  | tree |
  tree := self tree: aText.
  self record: 'query' args: (Dictionary new at: 'members' put: false; at: 'tree' put: tree; yourself)
    answer: [aSession query: (self tree: aText) members: false].
Task9Scenario >> read
  | tr s |
  tr := db newTransaction.
  s := tr semanticSession.
  self query: '{"from": ["extent", "ew.Item"], "order_by": [[["attr", "label"], "asc"]]}' in: s.
  self query: '{"from": ["extent", "ew.Shop"], "order_by": [[["attr", "name"], "asc"]]}' in: s.
  self query: '{"from": ["extent", "ew.Region"], "select": ["name", "stock"], "order_by": [[["attr", "name"], "asc"]]}' in: s.
  tr abort.
Task9Scenario >> refused: aWrite as: aBlock
  | refusal |
  refusal := [aBlock value. nil] on: PBDBError do: [:e |
    e return: (Dictionary new at: 'write' put: aWrite; at: 'class' put: e class name asString; at: 'text' put: e messageText;
      yourself)].
  refusal isNil ifTrue: [^ PBUnexpectedError signal: 'a write the scenario expects refused was accepted'].
  refusals add: refusal.
Task9Scenario >> writeInto: aDirectory
  | space tr s north main annex bolt nut acme gear |
  json := (Import from: 'json') JSON.
  own := OrderedCollection new.
  refusals := OrderedCollection new.
  space := PBObjectSpace storage: (PBFileStorage path: aDirectory , '/mem-0').
  [db := space newDatabase: 'ew'.
   db run: [:t | t installModule: 'ew_base'].
   "1. create, linking one ends at creation and a many end after it"
   tr := db newTransaction.
   s := tr semanticSession.
   self describe: 'ew.Shop' in: s.
   north := s create: 'ew.Region' with: { 'name' -> 'North' }.
   main := s create: 'ew.Shop' with: { 'name' -> 'Main'. 'region' -> north }.
   annex := s create: 'ew.Shop' with: { 'name' -> 'Annex'. 'city' -> 'Oslo'. 'region' -> north }.
   bolt := s create: 'ew.Item' with: { 'label' -> 'bolt'. 'qty' -> 2.
     'price' -> (PBSemanticJson fromJson: (Dictionary new at: 'decimal' put: '1.50'; yourself) kind: 'record'). 'shop' -> main }.
   nut := s create: 'ew.Item' with: { 'label' -> 'nut'. 'qty' -> 3. 'shop' -> main }.
   acme := s create: 'ew.Maker' with: { 'name' -> 'Acme' }.
   s link: bolt role: 'maker' to: acme.
   s link: nut role: 'maker' to: acme.
   tr commit.
   self read.
   "2. update (the aggregates move two steps), unlink and link again"
   tr := db newTransaction.
   s := tr semanticSession.
   s update: bolt with: { 'qty' -> 5 }.
   s update: main with: { 'city' -> 'Bergen' }.
   s unlink: nut role: 'shop' from: main.
   s link: nut role: 'shop' to: annex.
   s update: nut with: { 'active' -> false }.
   tr commit.
   self read.
   "3. refused writes, each undone alone; the transaction goes on and commits"
   tr := db newTransaction.
   s := tr semanticSession.
   self refused: 'create' as: [s create: 'ew.Tag' with: { 'code' -> 1 }].
   self refused: 'create' as: [s create: 'ew.Item' with: { 'label' -> 'gear'. 'qty' -> 'many' }].
   self refused: 'create' as: [s create: 'ew.Item' with: { 'label' -> 'gear'. 'colour' -> 'red' }].
   self refused: 'create' as: [s create: 'ew.Nope' with: { 'name' -> 'x' }].
   self refused: 'link' as: [s link: nut role: 'shop' to: main].
   s create: 'ew.Tag' with: { 'name' -> 'kept'. 'code' -> 7 }.
   tr commit.
   self read.
   "4. a late module adds maintained aggregates to types that have entities (rc6 I1): the first write that moves one
    seeds it by one evaluation (create, link), a member's change of contribution seeds it settled (update)"
   db run: [:t | t installModule: 'ew_late'].
   tr := db newTransaction.
   s := tr semanticSession.
   gear := s create: 'ew.Item' with: { 'label' -> 'gear'. 'qty' -> 1. 'shop' -> main }.
   s link: gear role: 'maker' to: acme.
   s update: nut with: { 'active' -> true }.
   tr commit.
   self read]
    ensure: [space close].
  self write: own asArray to: aDirectory , '/mem-0.own.json'.
  self write: refusals asArray to: aDirectory , '/own-refusals.json'.
"The writer of task10_relationship_writes (phase 5, Task 10): the relate, unrelate and supersede writes, refused
 writes and reads of tests/interop/rc6_entity_modules/task10_scenario.py over er_rel, in its order and its
 transactions, into <aDirectory>/mem-0, with the same answers and refusals channel as Task9Scenario's."
Task9Scenario subclass: #Task10Scenario instanceVariableNames: ''.
Task10Scenario >> source
  ^ '../../rc6_entity_modules/task10_scenario.py'.
Task10Scenario >> database
  ^ 'er'.
Task10Scenario >> read
  | tr s |
  tr := db newTransaction.
  s := tr semanticSession.
  self query: '{"from": ["extent", "er.Good"], "select": ["name", "stock"], "order_by": [[["attr", "name"], "asc"]]}' in: s.
  self query: '{"from": ["extent", "er.Depot"], "select": ["name"], "order_by": [[["attr", "name"], "asc"]]}' in: s.
  self query: '{"from": ["extent", "er.Rate"], "select": ["amount", "starts", "ends"], "order_by": [[["attr", "starts"], "asc"], [["attr", "amount"], "asc"]]}' in: s.
  tr abort.
Task10Scenario >> readItems
  | tr |
  tr := db newTransaction.
  self query: '{"from": ["extent", "er.Item"], "select": ["label"], "order_by": [[["attr", "label"], "asc"]]}' in: tr semanticSession.
  tr abort.
Task10Scenario >> writeInto: aDirectory
  | space tr s date north south bolt nut lot rate successor last acme zeta b1 s1 i1 i2 i3 |
  json := (Import from: 'json') JSON.
  own := OrderedCollection new.
  refusals := OrderedCollection new.
  date := [:y :m :d | CalendarDate year: y month: m day: d].
  space := PBObjectSpace storage: (PBFileStorage path: aDirectory , '/mem-0').
  [db := space newDatabase: 'er'.
   db run: [:t | t installModule: 'er_rel'].
   "1. relate atoms without identity (held in both ends) and an identified atom with a period"
   tr := db newTransaction.
   s := tr semanticSession.
   self describe: 'er.Lot' in: s.
   north := s create: 'er.Depot' with: { 'name' -> 'North' }.
   south := s create: 'er.Depot' with: { 'name' -> 'South' }.
   bolt := s create: 'er.Good' with: { 'name' -> 'bolt' }.
   nut := s create: 'er.Good' with: { 'name' -> 'nut' }.
   s relate: 'er.Lot' with: { 'good' -> bolt. 'depot' -> north. 'qty' -> 5 }.
   s relate: 'er.Lot' with: { 'good' -> bolt. 'depot' -> south. 'qty' -> 3 }.
   lot := s relate: 'er.Lot' with: { 'good' -> nut. 'depot' -> north. 'qty' -> 2 }.
   rate := s relate: 'er.Rate' with: { 'good' -> bolt. 'depot' -> north. 'amount' -> 100. 'starts' -> (date value: 2026 value: 1 value: 1) }.
   tr commit.
   self read.
   "2. unrelate by the relationship's roles, and by the version relate gave; supersede the rate"
   tr := db newTransaction.
   s := tr semanticSession.
   s unrelate: 'er.Lot' with: { 'good' -> bolt. 'depot' -> south }.
   s unrelate: lot with: #().
   successor := s supersede: rate at: (date value: 2026 value: 6 value: 1) with: { 'amount' -> 90 }.
   tr commit.
   self read.
   "3. refused writes, each undone alone; the transaction goes on and commits"
   tr := db newTransaction.
   s := tr semanticSession.
   self refused: 'relate' as: [s relate: 'er.Lot' with: { 'good' -> bolt. 'qty' -> 1 }].
   self refused: 'relate' as: [s relate: 'er.Good' with: { 'name' -> 'x' }].
   self refused: 'unrelate' as: [s unrelate: 'er.Lot' with: { 'good' -> nut. 'depot' -> north }].
   self refused: 'unrelate' as: [s unrelate: rate entity with: #()].
   self refused: 'supersede' as: [s supersede: bolt at: (date value: 2026 value: 7 value: 1) with: #()].
   self refused: 'supersede' as: [s supersede: successor at: (date value: 2026 value: 3 value: 1) with: #()].
   self refused: 'supersede' as: [s supersede: successor at: (date value: 2026 value: 9 value: 1) with: { 'good' -> nut }].
   s relate: 'er.Lot' with: { 'good' -> nut. 'depot' -> south. 'qty' -> 4 }.
   tr commit.
   self read.
   "4. a second lineage step, then the last member of the lineage unrelated (the undo of a supersede)"
   tr := db newTransaction.
   s := tr semanticSession.
   last := s supersede: successor at: (date value: 2026 value: 9 value: 1) with: { 'amount' -> 80 }.
   tr commit.
   self read.
   tr := db newTransaction.
   s := tr semanticSession.
   s unrelate: last entity with: #().
   tr commit.
   self read.
   "5. maintained keys (fix round 1): a set end (a bin) and a list end (a shelf) of entry records keyed by maker.name,
    in two orders (the maker before the ends, the ends before the maker), and an item with no maker"
   tr := db newTransaction.
   s := tr semanticSession.
   acme := s create: 'er.Maker' with: { 'name' -> 'acme' }.
   zeta := s create: 'er.Maker' with: { 'name' -> 'zeta' }.
   b1 := s create: 'er.Bin' with: { 'name' -> 'b1' }.
   s1 := s create: 'er.Shelf' with: { 'name' -> 's1' }.
   i1 := s create: 'er.Item' with: { 'label' -> 'i1' }.
   i2 := s create: 'er.Item' with: { 'label' -> 'i2' }.
   i3 := s create: 'er.Item' with: { 'label' -> 'i3' }.
   s link: i1 role: 'maker' to: acme.
   s link: i1 role: 'bin' to: b1.
   s link: i1 role: 'shelf' to: s1.
   s link: i2 role: 'bin' to: b1.
   s link: i2 role: 'shelf' to: s1.
   s link: i2 role: 'maker' to: zeta.
   s link: i3 role: 'shelf' to: s1.
   tr commit.
   self readItems.
   "6. re-keys in a later transaction: a maker renamed, a maker linked to the keyless item, a maker unlinked; a lot
    related and one unrelated (the by_qty index)"
   tr := db newTransaction.
   s := tr semanticSession.
   s update: acme with: { 'name' -> 'Acme' }.
   s link: i3 role: 'maker' to: acme.
   s unlink: i2 role: 'maker' from: zeta.
   s relate: 'er.Lot' with: { 'good' -> bolt. 'depot' -> south. 'qty' -> 7 }.
   s unrelate: 'er.Lot' with: { 'good' -> nut. 'depot' -> south }.
   tr commit.
   self read.
   self readItems]
    ensure: [space close].
  self write: own asArray to: aDirectory , '/mem-0.own.json'.
  self write: refusals asArray to: aDirectory , '/own-refusals.json'.

"The writer of task11_intents_and_invariants (phase 5, Task 11): the intents add_line and confirm run through a
 version and through invoke:on:with:, the credit invariant, the requires of confirm and the version binding of a line's
 product over acme_sales, with five refused writes, as tests/interop/rc6_entity_modules/task11_scenario.py makes them,
 in its order and its transactions, into <aDirectory>/mem-0, with the same answers and refusals channel."
Task9Scenario subclass: #Task11Scenario instanceVariableNames: ''.
Task11Scenario >> source
  ^ '../../rc6_entity_modules/task11_scenario.py'.
Task11Scenario >> database
  ^ 'acme'.
Task11Scenario >> read
  | tr s |
  tr := db newTransaction.
  s := tr semanticSession.
  self query: '{"from": ["extent", "acme.sales.Order"], "select": ["number", "state", "total"], "order_by": [[["attr", "number"], "asc"]]}' in: s.
  self query: '{"from": ["extent", "acme.sales.Customer"], "select": ["name", "committed", "credit_limit"], "order_by": [[["attr", "name"], "asc"]]}' in: s.
  tr abort.
Task11Scenario >> writeInto: aDirectory
  | space tr s dec date company bob widget first second third line |
  json := (Import from: 'json') JSON.
  own := OrderedCollection new.
  refusals := OrderedCollection new.
  dec := [:t | PBSemanticJson fromJson: (Dictionary new at: 'decimal' put: t; yourself) kind: 'record'].
  date := [:y :m :d | CalendarDate year: y month: m day: d].
  line := [:q :p | PBCall selector: #value:quantity:price: arguments: { widget. dec value: q. dec value: p }].
  space := PBObjectSpace storage: (PBFileStorage path: aDirectory , '/mem-0').
  [db := space newDatabase: 'acme'.
   db run: [:t | t installModule: 'acme_sales'].
   "1. the world, an order and its first line through a version (add_line runs, relating an OrderLine)"
   tr := db newTransaction.
   s := tr semanticSession.
   company := s create: 'acme.core.Company' with: { 'name' -> 'ACME' }.
   bob := s create: 'acme.sales.Customer' with: { 'name' -> 'Bob'. 'credit_limit' -> (dec value: '100'). 'company' -> company }.
   widget := s create: 'acme.catalog.Product' with: { 'name' -> 'widget'. 'list_price' -> (dec value: '10'). 'company' -> company }.
   first := s create: 'acme.sales.Order' with: { 'number' -> 1. 'date' -> (date value: 2026 value: 6 value: 10). 'company' -> company. 'customer' -> bob }.
   ((PBEntityReader on: s) versionAt: first entity name) add_line: widget quantity: (dec value: '2') price: (dec value: '10').
   tr commit.
   self read.
   "2. a second order through invoke:on:with:; confirm the first (a new record of its type updates it)"
   tr := db newTransaction.
   s := tr semanticSession.
   second := s create: 'acme.sales.Order' with: { 'number' -> 2. 'date' -> (date value: 2026 value: 6 value: 11). 'company' -> company. 'customer' -> bob }.
   s invoke: 'add_line' on: second with: (line value: '3' value: '10').
   ((PBEntityReader on: s) versionAt: first entity name) confirm value.
   tr commit.
   self read.
   "3. refused writes, each undone alone; the transaction goes on and commits"
   tr := db newTransaction.
   s := tr semanticSession.
   third := s create: 'acme.sales.Order' with: { 'number' -> 3. 'date' -> (date value: 2026 value: 6 value: 12). 'company' -> company. 'customer' -> bob }.
   self refused: 'invoke' as: [((PBEntityReader on: s) versionAt: third entity name) add_line: widget quantity: (dec value: '1') price: (dec value: '60')].
   self refused: 'invoke' as: [((PBEntityReader on: s) versionAt: first entity name) confirm value].
   self refused: 'invoke' as: [s invoke: 'ship' on: third with: (PBCall selector: #value arguments: #())].
   self refused: 'invoke' as: [s invoke: 'add_line' on: third with: (PBCall selector: #value:quantity: arguments: { widget. dec value: '1' })].
   self refused: 'create' as: [s create: 'acme.sales.Customer' with: { 'name' -> 'Carol'. 'company' -> company }].
   ((PBEntityReader on: s) versionAt: third entity name) add_line: widget quantity: (dec value: '1') price: (dec value: '40').
   tr commit.
   self read.
   "4. a cancelled order leaves the customer's aggregate; the version binding: the product's price changes, the next
    line binds the new version"
   tr := db newTransaction.
   s := tr semanticSession.
   s update: third with: { 'state' -> 'cancelled' }.
   s update: widget with: { 'list_price' -> (dec value: '12') }.
   s invoke: 'add_line' on: second with: (line value: '1' value: '12').
   tr commit.
   self read]
    ensure: [space close].
  self write: own asArray to: aDirectory , '/mem-0.own.json'.
  self write: refusals asArray to: aDirectory , '/own-refusals.json'.

Task9Scenario >> write: anArray to: aPath
  | out |
  out := WriteStream on: String new.
  PBSemanticJson writeJson: anArray on: out.
  aPath asFileReference contents: out contents.

| args scenario directory names writers |
args := Smalltalk arguments.
args size >= 3 ifFalse: [
  'usage: _st_semantic_scenario.st <scenario> <directory> <space>...' displayNl.
  Smalltalk exit: 2].
scenario := args at: 1.
directory := args at: 2.
names := args copyFrom: 3 to: args size.

"The writers: scenario name -> [:aDirectory | write the scenario's spaces under aDirectory]. Filled by the tasks that
 enable the writes each scenario makes."
writers := Dictionary new.
writers at: 'task9_entity_writes' put: [:aDirectory | Task9Scenario new writeInto: aDirectory].
writers at: 'task10_relationship_writes' put: [:aDirectory | Task10Scenario new writeInto: aDirectory].
writers at: 'task11_intents_and_invariants' put: [:aDirectory | Task11Scenario new writeInto: aDirectory].

(names allSatisfy: [:name | (directory , '/' , name , '/space.root') asFileReference exists])
  ifTrue: [
    names do: [:name |
      | space |
      space := PBObjectSpace storage: (PBFileStorage path: directory , '/' , name).
      [('read ' , name , ': ' , (' ' join: space listDatabases)) displayNl] ensure: [space close]]]
  ifFalse: [
    (writers includesKey: scenario) ifFalse: [
      ('not written: ' , scenario , ': protoBaseST makes none of this scenario''s writes yet (its semantic writes'
        , ' are refused, decision P5-2); give the harness --space-from to check a space written elsewhere')
        displayNl.
      Smalltalk exit: 1].
    (writers at: scenario) value: directory.
    names do: [:name | ('wrote ' , name) displayNl]].
'st semantic scenario ok' displayNl.
