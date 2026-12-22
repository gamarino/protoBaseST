"EXPECT: ok 34"
"Entity versions: roles, members, bound references, entry records and maintained aggregates (plan phase 3, Task 12b;
 decision P3-20, which ends P2-15), and the roles and members read at a date (plan Task 13). Four parts.

 In memory (rc6 test_semantic_classes.py, the row of declarations_checklist.tsv routed to Task 12b): an aggregate
 over the members of a many end, whose computed term is missing for one member, skips it (rc6's own assertion:
 total 10, count 3), read under a registry with no session (PBEntityReader read:of:registry:). The members are
 records stored in the end's PBList, so no cell is read.

 Over spaces rc6 built (the rows of semantic_checklist.tsv routed to Task 12b). ../interop/_rc6_entity_reads.sh
 record OUT roles runs rc6's own test functions of those rows with the rc6 venv and records every navigate and
 attribute read they make (py_rc6_entity_reads.py, pinned by count and SHA-256): a version is addressed by its path,
 a cell and then the roles navigated, with the member's position in traversal order for a many end (a Set by its
 elements' hash keys, a List as stored: decision P3-12, the order is compared). Each read is replayed at its own ref
 through PBEntityReader (versionAt:, navigate:from:, attribute:of:; _entityreplay.st) and compared whole with rc6's
 through compare_semantic.py --strict: a version by its row form (its entity's cell, its record's type and every
 stored value, so a bound version and the current one differ), the members of a many end as those forms in order,
 with ordered. The rc6 assertions the recording does not hold are checked here on the same spaces: the one atom
 both ends hold (the same stored atom), the entry records of a maintained-key end and its members, the cell name
 of a subtype's entity, the records' stored aggregates, and which records store a maintained aggregate.

 Over spaces rc6 built for its Task 13 tests (the rows of semantic_checklist.tsv routed to Task 13): _rc6_entity_reads.sh
 record OUT lineage records the reads of rc6's lineage, valid-time and identity tests, sessions opened at a date
 included (the replay opens them with validAt:), with lineage, size, includes, collection_count and valid_at, and
 compares them the same way. The refusal of a lineage with two members at the date is compared whole through
 Rc6Refusal, and a one end bound by lineage is now followed (Task 12b refused it). Horizon: the reads without a
 date read now, and rc6's test_without_a_date_a_lineage_role_reads_now has a member that starts on 2999-01-01, so
 its recorded answers hold until that date; on it rc6's own assertion fails first and the recording stops loudly
 (finding 13 M7).

 On the ERP database of the model track (examples/model/build_erp.py, built by rc6 into a mktemp -d directory), what
 chapters M3 and M4 assume (plan Task 12b, 'Assumed by the M3/M4 drafts'; the values rc6 answers, from the plan):
 the two quotes of deal 4 read their recipient's company as bound ('Northgate Trading', 'Meridian Holdings') while
 Pat Doe read now is at 'Meridian Holdings'; the first quote's recipient is not = to Pat read now, and its cell is
 hers (rc6: quote.recipient == pat is False, quote.recipient.entity == pat.entity is True); an order line, a
 relationship atom without identity, has no cell (D108), a price agreement (identified) has one; PBMembers answers
 size, first, do:, includes:, collect: (whose answer answers asArray and asSortedCollection), allSatisfy: and inject:into:
 (chapter M1, plan Task 20) in traversal order.

 SKIP of the second, third and fourth parts only without the rc6 interop venv."

Import from: 'protobase'.
Import from: '_check'.
Import from: '_acmefixtures'.
Import from: '_entityreplay'.
Import from: '_rc6refusal'.
Import from: 'protobase/modules/acme_sales'.
Import from: 'protobase/modules/erp_model'.
Import from: 'protobase/modules/erp_sales'.
Import from: 'protobase/modules/erp_unknown'.
Import from: 'protobase/modules/erp_pricing'.

| c registry thing holder tree made replay compared requests firstOf reader snap version members lines product recordedFor
  order erpTree erpSpace erp cellsOf deal quotes recipients pat line agreement items seen positions indexOf ends
  lineTree lineReplay expected |
c := Check new.

"--- test_a_sum_over_members_whose_computed_term_is_missing_skips_them (acme_reads, in memory) -------------------"

registry := PBRegistry build: #('base' 'acme_reads') from: (PBModuleDirectory modules: { PBBaseModule. AcmeReadsFixture }).
thing := [:pairs | PBEntityRecord typeName: 'acme.reads.Thing' state: (PBFrozenDict withAssociations: pairs) parents: nil].
holder := PBEntityRecord typeName: 'acme.reads.Holder'
  state: (PBFrozenDict withAssociations: { 'things' -> (((PBList new appendLast: (thing value: { 'a' -> 1 }))
    appendLast: (thing value: #())) appendLast: (thing value: { 'a' -> 4 })) })
  parents: nil.
c that: 'rc6 test_a_sum_over_members_whose_computed_term_is_missing_skips_them'
  is: { PBEntityReader read: 'total' of: holder registry: registry. PBEntityReader read: 'count' of: holder registry: registry }
  equals: #(10 3).

"--- over the spaces rc6's tests built ---------------------------------------------------------------------------"

(OSProcess run: 'bash' arguments: #('../interop/env_rc6.sh')) exitCode = 77 ifTrue: [
  'SKIP: the rc6 interop venv is missing (run tests/interop/setup_venv_rc6.sh)' displayNl.
  c report displayNl.
  Smalltalk exit: 0].
tree := (OSProcess command: 'mktemp -d') trimSeparators.
erpTree := (OSProcess command: 'mktemp -d') trimSeparators.
lineTree := (OSProcess command: 'mktemp -d') trimSeparators.
replay := EntityReadReplay in: tree.
lineReplay := EntityReadReplay in: lineTree.
erpSpace := nil.
[made := OSProcess run: 'bash' arguments: { '../interop/_rc6_entity_reads.sh'. 'record'. tree. 'roles' }.
made output displayNl.
made exitCode = 0 ifFalse: [made errorOutput displayNl].
c that: 'rc6 recorded the role reads of its tests, as pinned' is: made exitCode equals: 0.
c that: 'the recording: reads, tests, pending, unrecorded'
  is: (made output lines detect: [:l | l beginsWith: 'recorded'] ifNone: [''])
  equals: 'recorded 29 reads of 5 tests (0 pending, 0 unrecorded)'.
c that: 'every recorded read is answered here' is: replay writeActual equals: replay requests size.
compared := OSProcess run: 'bash' arguments: { '../interop/_rc6_entity_reads.sh'. 'compare'. tree }.
compared output displayNl.
compared exitCode = 0 ifFalse: [compared errorOutput displayNl].
c that: 'every role read answers as rc6''s (compare_semantic.py --strict)' is: compared exitCode equals: 0.

requests := replay requests.
"Two rc6 tests whose every assertion is a read the strict comparison above checks (finding 12b #3): each has
 recorded reads, and they are among those compared whole."
recordedFor := [:aTest | (FileReference path: tree , '/labels.txt') contents lines
  anySatisfy: [:l | l beginsWith: 'unit/' , aTest]].
c that: 'rc6 test_version_binding_keeps_the_product_as_sold: its recorded reads answer as rc6''s (compare_semantic.py --strict)'
  is: { recordedFor value: 'test_semantic_relations.py::test_version_binding_keeps_the_product_as_sold'.
    compared exitCode }
  equals: #(true 0).
c that: 'rc6 test_a_maintained_aggregate_of_a_new_entity_reads_in_its_kind: its recorded reads answer as rc6''s (compare_semantic.py --strict)'
  is: { recordedFor value: 'test_semantic_empty_aggregates.py::test_a_maintained_aggregate_of_a_new_entity_reads_in_its_kind'.
    compared exitCode }
  equals: #(true 0).
"The first recorded request of the rc6 test aSuffix names whose fn and fifth field match."
firstOf := [:aTest :aFn :aKey :aValue |
  | labels |
  labels := (FileReference path: tree , '/labels.txt') contents lines.
  requests detect: [:r |
      ((labels at: (requests indexOf: r)) beginsWith: 'unit/' , aTest)
        and: [(r at: 'fn') = aFn and: [(r at: aKey ifAbsent: [nil]) = aValue]]]
    ifNone: [nil]].

"test_relationship_atom_is_shared_by_both_collections: the assertions on the stored atom and the stored entries."
order := firstOf value: 'test_semantic_relations.py::test_relationship_atom_is_shared_by_both_collections'
  value: 'navigate' value: 'role' value: 'lines'.
product := firstOf value: 'test_semantic_relations.py::test_relationship_atom_is_shared_by_both_collections'
  value: 'navigate' value: 'role' value: 'order_lines'.
reader := replay readerOf: order.
lines := reader navigate: 'lines' from: (reader versionAt: (order at: 'cell')).
members := reader navigate: 'order_lines' from: (reader versionAt: (product at: 'cell')).
c that: 'rc6 test_relationship_atom_is_shared_by_both_collections: both ends read the one stored atom'
  is: { lines size. members size. lines first record oid = members first record oid.
    lines first _storedAtom pointer = members first _storedAtom pointer. lines first entity }
  equals: { 1. 1. true. true. nil }.
c that: 'rc6 test_relationship_atom_is_shared_by_both_collections: a maintained-key end yields members, never its entries'
  is: { members ordered. lines ordered. members allSatisfy: [:v | v typeName = 'acme.sales.OrderLine'].
    members collection elements asArray collect: [:entry | { entry class name. entry state keys asArray asSortedCollection asArray }] }
  equals: { false. true. true. { { #PBObject. #('key' 'member') } } }.
c that: 'rc6 test_relationship_atom_is_shared_by_both_collections: navigation from the atom reaches the order'
  is: (reader navigate: 'order' from: lines first) entity name equals: (order at: 'cell').

"test_role_typed_by_supertype_accepts_a_subtype: the subtype's cell name and the records' stored aggregates."
order := firstOf value: 'test_semantic_relations.py::test_role_typed_by_supertype_accepts_a_subtype'
  value: 'attribute' value: 'name' value: 'priority'.
reader := replay readerOf: order.
version := reader versionAt: (order at: 'cell').
c that: 'rc6 test_role_typed_by_supertype_accepts_a_subtype: the rush order''s cell and record'
  is: { ((order at: 'cell') copyFrom: 1 to: 21) = 'acme.sales.RushOrder#'. (order at: 'cell') size = (21 + 32).
    ((order at: 'cell') copyFrom: 22 to: (order at: 'cell') size) allSatisfy: [:ch | '0123456789abcdef' includes: ch].
    version typeName.
    (PBResolution resolve: 'total' in: version record registry: nil) value printString }
  equals: { true. true. true. 'acme.sales.RushOrder'. '15' }.
snap := replay snapshotOf: order.
c that: 'rc6 test_role_typed_by_supertype_accepts_a_subtype: the customer''s record stores committed 25'
  is: (((snap mutableNames select: [:n | n beginsWith: 'acme.sales.Customer#']) collect: [:n |
      (PBResolution resolve: 'committed' in: (snap getMutable: n) registry: nil) value printString]) asArray)
  equals: #('25').

"test_a_maintained_aggregate_added_to_existing_entities_is_computed_then_maintained: which records store it."
order := firstOf value: 'test_semantic_relations.py::test_a_maintained_aggregate_added_to_existing_entities_is_computed_then_maintained'
  value: 'attribute' value: 'name' value: 'line_count'.
c that: 'rc6 test_a_maintained_aggregate_added_...: the first order does not store line_count before a write moves it'
  is: (((replay snapshotOf: order) getMutable: (order at: 'cell')) state keys asArray includes: 'line_count')
  equals: false.
items := requests select: [:r | (r at: 'fn') = 'attribute' and: [(r at: 'name') = 'line_count' and: [(r at: 'number') = 4]]].
c that: 'rc6 test_a_maintained_aggregate_added_...: the relate stores line_count, seeded then moved: 3'
  is: (((replay snapshotOf: items first) getMutable: (items first at: 'cell')) stateAt: 'line_count') equals: 3.
items := requests select: [:r | (r at: 'fn') = 'attribute' and: [(r at: 'name') = 'open_orders' and: [(r at: 'number') = 7]]].
c that: 'rc6 test_a_maintained_aggregate_added_...: bob stores open_orders 2 and ann 1'
  is: (items collect: [:r | ((replay snapshotOf: r) getMutable: (r at: 'cell')) stateAt: 'open_orders']) asArray
  equals: #(2 1).

"--- valid time, lineage and relationship identity: the reads of rc6's Task 13 tests (plan Task 13) -------------"

made := OSProcess run: 'bash' arguments: { '../interop/_rc6_entity_reads.sh'. 'record'. lineTree. 'lineage' }.
made output displayNl.
made exitCode = 0 ifFalse: [made errorOutput displayNl].
c that: 'rc6 recorded the lineage, valid-time and identity reads of its tests, as pinned' is: made exitCode equals: 0.
c that: 'the lineage recording: reads, tests, pending, unrecorded'
  is: (made output lines detect: [:l | l beginsWith: 'recorded'] ifNone: [''])
  equals: 'recorded 80 reads of 12 tests (0 pending, 0 unrecorded)'.
c that: 'every recorded lineage, valid-time and identity read is answered here'
  is: lineReplay writeActual equals: lineReplay requests size.
compared := OSProcess run: 'bash' arguments: { '../interop/_rc6_entity_reads.sh'. 'compare'. lineTree }.
compared output displayNl.
compared exitCode = 0 ifFalse: [compared errorOutput displayNl].
c that: 'every lineage, valid-time and identity read answers as rc6''s (compare_semantic.py --strict)'
  is: compared exitCode equals: 0.
"rc6 test_a_lineage_with_two_members_at_the_date_is_refused_naming_them: its refusal, compared whole (Rc6Refusal)."
requests := lineReplay requests.
expected := (lineReplay lines: 'expected.jsonl') asArray.
order := (1 to: requests size) detect: [:i |
    ((expected at: i) includesKey: 'refusal') and: [((requests at: i) at: 'name' ifAbsent: [nil]) = 'standing']]
  ifNone: [nil].
c that: 'rc6 test_a_lineage_with_two_members_at_the_date_is_refused_naming_them: the refusal, rc6''s class and whole text'
  is: (order isNil ifTrue: ['no such recorded refusal'] ifFalse: [
      reader := lineReplay readerOf: (requests at: order).
      Rc6Refusal differenceOf: ([reader attribute: 'standing' of: (reader versionAt: ((requests at: order) at: 'cell')). nil]
          on: PBDBError do: [:e | e return: e])
        from: ((expected at: order) at: 'refusal')])
  equals: nil.
"Task 12b refused a one end bound by lineage (PBNotSupportedError); it is now followed. The navigate taken is one
 whose recorded answer is a version, never nil (finding 13 M6)."
version := (1 to: requests size) detect: [:i | ((requests at: i) at: 'fn') = 'navigate'
    and: [((requests at: i) at: 'role') = 'standing'
    and: [((expected at: i) at: 'answer' ifAbsent: [nil]) notNil]]] ifNone: [nil].
version isNil ifFalse: [version := requests at: version].
c that: 'navigate:from: follows a one end bound by lineage, no longer Task 12b''s PBNotSupportedError'
  is: (version isNil ifTrue: ['no recorded navigate of standing'] ifFalse: [
      reader := lineReplay readerOf: version.
      [(reader navigate: 'standing' from: (reader versionAt: (version at: 'cell'))) isPBEntityVersion]
        on: PBNotSupportedError do: [:e | e return: e messageText]])
  equals: true.

"--- the ERP database of the model track (M3 and M4) -------------------------------------------------------------"

made := OSProcess run: 'bash' arguments: { '-c'.
  'source ../interop/env_rc6.sh && PROTOBASE_REPO=../interop/.venv-rc6/protobase PYTHONPATH= PYTHONDONTWRITEBYTECODE=1 "$PY_RC6" ../../examples/model/build_erp.py "$1"'.
  'build'. erpTree , '/space' }.
c that: 'rc6 built the ERP database' is: made exitCode equals: 0.
made exitCode = 0 ifFalse: [made output displayNl. made errorOutput displayNl].
positions := OSProcess run: 'bash' arguments: { '-c'.
  'source ../interop/env_rc6.sh && PROTOBASE_REPO=../interop/.venv-rc6/protobase PYTHONPATH= PYTHONDONTWRITEBYTECODE=1 "$PY_RC6" ../interop/py_rc6_members_position.py "$1" "$2"'.
  'positions'. erpTree , '/space'. erpTree , '/positions.json' }.
c that: 'rc6 recorded its refusals of a members position' is: positions exitCode equals: 0.
positions exitCode = 0 ifFalse: [positions output displayNl. positions errorOutput displayNl].
c that: 'the members-position recording is pinned: its values and the SHA-256 of its normal form (rc6_pin.py; finding C1)'
  is: (OSProcess run: 'bash' arguments: { '-c'. 'source ../interop/env_rc6.sh && "$PY_RC6" -I ../interop/rc6_pin.py "$1" "$2"'.
    'pin'. erpTree , '/positions.json'. '' }) output trimSeparators
  equals: 'values 31 sha256 0a9bdc78c4bdb37cd63384c2b88fad42ba719ac0a4c81bd674a505f6cc959524'.
erpSpace := PBObjectSpace storage: (PBFileStorage path: erpTree , '/space').
erp := erpSpace openDatabase: 'erp'.
snap := erp snapshotAt: erp history first.
reader := PBEntityReader on: snap semanticSession.
cellsOf := [:aType | (snap mutableNames select: [:n | (PBMigrations typeNameOf: (snap getMutable: n)) = aType]) asArray].
deal := ((cellsOf value: 'erp.Opportunity') collect: [:n | reader versionAt: n])
  detect: [:v | (v attribute: 'number') = 4].
pat := ((cellsOf value: 'erp.Person') collect: [:n | reader versionAt: n]) detect: [:v | (v attribute: 'name') = 'Pat Doe'].
quotes := reader navigate: 'quotes' from: deal.
recipients := (quotes collect: [:q | reader navigate: 'recipient' from: q]) asArray.
c that: 'M3: deal 4''s two quotes read their recipient as bound, Pat read now has moved'
  is: { quotes size. quotes ordered. recipients collect: [:r | r attribute: 'company']. pat attribute: 'company'.
    recipients collect: [:r | r isBound] }
  equals: { 2. true. #('Northgate Trading' 'Meridian Holdings'). 'Meridian Holdings'. #(true true) }.
c that: 'M3 edge: the first quote''s recipient is not Pat read now, yet it is her cell'
  is: { recipients first = pat. recipients first cell = pat cell. recipients first cell isString.
    recipients first entity = pat entity }
  equals: #(false true true true).
order := reader versionAt: (cellsOf value: 'erp.SalesOrder') first.
line := (reader navigate: 'lines' from: order) first.
agreement := reader versionAt: (cellsOf value: 'erp.PriceAgreement') first.
c that: 'M3 edge: an order line has no cell (D108), a price agreement has one'
  is: { line cell. line entity. line typeName. agreement cell notNil. agreement cell = (cellsOf value: 'erp.PriceAgreement') first }
  equals: { nil. nil. 'erp.OrderLine'. true. true }.
members := reader navigate: 'lines' from: order.
seen := OrderedCollection new.
members do: [:each | seen addLast: each].
c that: 'M3/M4: PBMembers answers size, first, do:, includes:, collect: and allSatisfy: in traversal order'
  is: { members size = seen size. members first = seen first. seen asArray = members asArray.
    members includes: seen last. members includes: pat. (members collect: [:v | v typeName]) asArray asSet asArray.
    (members collect: [:v | v attribute: 'quantity']) asSortedCollection asArray = ((seen collect: [:v | v attribute: 'quantity']) asSortedCollection asArray).
    members allSatisfy: [:v | v cell isNil] }
  equals: { true. true. true. true. false. #('erp.OrderLine'). true. true }.
c that: 'M1: PBMembers answers inject:into:, folding the members in traversal order (plan Task 20)'
  is: (members inject: #() into: [:acc :v | acc , {v}]) equals: seen asArray.
c that: 'an unordered end has no positions (rc6 Members.__getitem__)'
  is: ([(reader navigate: 'opportunities' from: ((cellsOf value: 'erp.User') collect: [:n | reader versionAt: n]) first) at: 1. 'no error']
    on: PBDBError do: [:e | e class name asString , ': ' , e messageText])
  equals: 'PBUserError: The members of an unordered end have no positions'.
"Decision P3-21: at: is 1-based and refuses with rc6's class and texts, the index shown as passed; each position rc6
 refuses on deal 4's two quotes is refused here with its whole text (Rc6Refusal). rc6 indexes an end that holds
 nothing with a Python IndexError, which has no counterpart: there protoBaseST answers the refusal a list of 0 gives."
positions := (Import from: 'json') JSON parse: (FileReference path: erpTree , '/positions.json') contents.
indexOf := [:aForm | aForm isNil ifTrue: [nil] ifFalse: [
  (aForm includesKey: 'int') ifTrue: [(aForm at: 'int') asNumber] ifFalse: [
  (aForm includesKey: 'float') ifTrue: [(aForm at: 'float') asNumber] ifFalse: [aForm at: 'str']]]].
ends := Dictionary new.
ends at: 'deal' put: (reader navigate: 'quotes' from: (reader versionAt: (positions at: 'deal'))).
ends at: 'empty' put: (reader navigate: 'quotes' from: (reader versionAt: (positions at: 'empty'))).
c that: 'P3-21: every position rc6 refuses on deal 4''s quotes is refused here with rc6''s class and whole text'
  is: (((positions at: 'refusals') select: [:r | (r at: 'end') = 'deal']) collect: [:r |
      | index got |
      index := indexOf value: (r at: 'index').
      got := [(ends at: 'deal') at: index. nil] on: PBDBError do: [:e | e return: e].
      { index printString. got isNil ifTrue: ['no refusal'] ifFalse: [Rc6Refusal differenceOf: got from: (Dictionary new
        at: 'class' put: ((r at: 'answer') at: 'error'); at: 'text' put: ((r at: 'answer') at: 'text'); yourself)] }]) asArray
  equals: { { '5'. nil }. { '-3'. nil }. { '''1'''. nil }. { '1.5'. nil }. { 'nil'. nil } }.
c that: 'P3-21: an end that holds nothing, where rc6 raises IndexError, refuses as a list of 0'
  is: (((positions at: 'refusals') select: [:r | (r at: 'end') = 'empty']) collect: [:r |
      | index |
      index := indexOf value: (r at: 'index').
      { (r at: 'answer') at: 'error'. (r at: 'answer') at: 'text'.
        ([(ends at: 'empty') at: index. 'no error'] on: PBDBError do: [:e |
          e class name asString , ': ' , e messageText]) }]) asArray
  equals: #(#('IndexError' '0' 'PBValidationError: List position 0 out of range for a list of 0')
            #('IndexError' '1' 'PBValidationError: A list position must be an int, not str')).
c that: 'P3-21: positions are 1-based, the first and the last member of deal 4''s quotes'
  is: { ((ends at: 'deal') at: 1) = (ends at: 'deal') first. ((ends at: 'deal') at: 2) = (ends at: 'deal') asArray last.
    [(ends at: 'deal') at: 0. 'no error'] on: PBDBError do: [:e | e messageText] }
  equals: { true. true. 'List position 0 out of range for a list of 2' }.
c that: 'a name that is not a role of the type is refused, rc6''s text'
  is: ([reader navigate: 'number' from: deal. 'no error'] on: PBDBError do: [:e | e class name asString , ': ' , e messageText])
  equals: 'PBValidationError: ''erp.Opportunity'' has no role ''number'''.
c report displayNl]
  ensure: [
    replay close.
    lineReplay close.
    erpSpace isNil ifFalse: [erpSpace close].
    (FileReference path: tree) deleteAll.
    (FileReference path: lineTree) deleteAll.
    (FileReference path: erpTree) deleteAll].
