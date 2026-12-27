"EXPECT: ok 68"
"The model view (plan phase 3, Task 19; the read API sketch, S3-A, S3-Q, S3-R, S3-L, S3-D; decisions P3-9, P3-27
 and P3-37 to P3-41): aSnapshot model, its entity versions, the query spelling and the description object. Three
 parts.

 In memory: the query spelling's trees (each operator's asTree, the order, the aggregate told from a path by
 isSymbol, take: composed, a second where: ANDed, immutability, PBAttr = not overridden); the class side describe of
 a type declaration (rc6 test_semantic_classes.py::test_describe_class_method_needs_a_snapshot, the declarations
 checklist row Task 8 routed here: its two ProtoUserError raises, recorded in the compose vectors'
 tests/conformance/vectors-compose/cases.json, compared whole through _rc6refusal.st).

 Over the spaces rc6's own tests built (../interop/_rc6_entity_reads.sh record OUT front: the three rows routed
 here, semantic_checklist.tsv's test_absent_still_reads_none_without_the_opt_in (Task 12a) and
 migrations_checklist.tsv's test_rename_reads_old_records_under_the_new_name and
 test_a_snapshot_before_a_migration_reads_the_old_values (Task 10), with the rc6 venv; the recorder pinned by
 count and SHA-256): each recorded read answered through the view, a get by entityAt:, an attribute read by the
 unary message of its name (doesNotUnderstand:, S3-A; an alias of a rename answers, P3-9), rc6's
 version.record.<name> by record at:, compared with rc6's answers through compare_semantic.py --strict. Then, over
 the same spaces, every selector of the view and of an entity version: a miss raising doesNotUnderstand: with its
 selector, a '_' name never answered, respondsTo:, = and hash, the bound intent (P3-37), versionRef read back.

 Over the ERP database of examples/model/build_erp.py, built by rc6 (../interop/py_rc6_model_view.py: rc6's
 statements(), statements(subject=), statements(subject=, kind=), three grouped queries (by an entity, whose group
 value is the cell, and by its name), every price agreement's lineage and three describes, the recording pinned by
 its count and the SHA-256 of its canonical form): the view's statementsAbout:, statementsAbout:kind:, spelled
 queries' answer asDictionary, lineageOf: members' asDictionary, describe:'s and describe:qualifiers:'s
 asDictionary (three qualified describes of erp.SalesOrder, finding L217), compared with rc6's
 through compare_semantic.py --strict; the description and lineage objects read against the same data.

 SKIP of the second and third parts without the rc6 interop venv (checked before a temporary directory is made)."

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

| memorySpace memoryDb c json q t attr refused refusalOf cases raises tree made replay requests lines snap view customer other order
  item description element erp erpSpace erpRequests erpLines answerOf compared lineage routed tmpWrite member bound pinned |
c := Check new.
json := (Import from: 'json') JSON.
t := [:aValue | PBSemanticJson toJson: aValue].
"The error a block signals, or nil."
refused := [:aBlock | [aBlock value. nil] on: Error do: [:e | e return: e]].

"=== the query spelling, in memory ==============================================================================="

"A view needs a session only to answer: the trees are built without reading. The view is of an empty database's
 first version, in a mktemp -d directory left in place (the unattended run deletes nothing)."
memorySpace := PBObjectSpace storage: (PBFileStorage path: (OSProcess command: 'mktemp -d') trimSeparators).
memoryDb := memorySpace newDatabase: 'db'.
view := (memoryDb snapshotAt: memoryDb history first) model.
attr := [:aPath | PBAttr named: aPath].
c that: 'extentOf: gives an extent' is: (t value: (view extentOf: 'erp.User') asTree)
  equals: (t value: (PBItemMap new at: 'from' put: #('extent' 'erp.User'); yourself)).
c that: 'from:via: a cell name, a dotted path; fromRoot:, fromRoot:via:'
  is: { t value: ((view from: 'erp.User#00' via: 'deliveries.packages') asTree at: 'from').
    t value: ((view from: 'erp.User#00' via: #('owner')) asTree at: 'from').
    t value: ((view fromRoot: 'watchlist') asTree at: 'from').
    t value: ((view fromRoot: 'watchlist' via: 'owner') asTree at: 'from') }
  equals: { #('via' #('cell' 'erp.User#00') 'deliveries' 'packages'). #('via' #('cell' 'erp.User#00') 'owner').
    #('root' 'watchlist'). #('via' #('root' 'watchlist') 'owner') }.
q := view extentOf: 'erp.Opportunity'.
c that: 'every comparison, a constant on either side, the arithmetic, isIn: and the absence tests'
  is: ({ (attr value: 'stage') eq: 'won'. (attr value: 'stage') ne: 'won'. (attr value: 'amount') lt: 5.
    (attr value: 'amount') le: 5. (attr value: 'amount') gt: 5. (attr value: 'owner.login') ge: 'a'.
    (PBAttr value: 5000) le: ((attr value: 'amount') * (attr value: 'probability')).
    ((attr value: 'a') + 1) - ((attr value: 'b') / 3).
    (attr value: 'stage') isIn: #('won' 'lost'). (attr value: 'x') isMissing. (attr value: 'x') isUnknown.
    (attr value: 'x') hasNoValue.
    ((attr value: 'a') eq: 1) & ((attr value: 'b') eq: 2) | ((attr value: 'c') eq: 3) not } collect: [:e | e asTree])
  equals: { #('==' #('attr' 'stage') #('const' 'won')). #('!=' #('attr' 'stage') #('const' 'won')).
    #('<' #('attr' 'amount') #('const' 5)). #('<=' #('attr' 'amount') #('const' 5)).
    #('>' #('attr' 'amount') #('const' 5)). #('>=' #('attr' 'owner' 'login') #('const' 'a')).
    #('<=' #('const' 5000) #('*' #('attr' 'amount') #('attr' 'probability'))).
    #('-' #('+' #('attr' 'a') #('const' 1)) #('/' #('attr' 'b') #('const' 3))).
    #('in' #('attr' 'stage') #('const' #('won' 'lost'))). #('is_missing' #('attr' 'x')).
    #('is_unknown' #('attr' 'x')). #('has_no_value' #('attr' 'x')).
    #('or' #('and' #('==' #('attr' 'a') #('const' 1)) #('==' #('attr' 'b') #('const' 2))) #('not' #('==' #('attr' 'c') #('const' 3)))) }.
c that: 'a date constant stays a CalendarDate in the tree'
  is: (((attr value: 'close_date') gt: (CalendarDate year: 2026 month: 11 day: 1)) asTree last last) class name
  equals: #CalendarDate.
c that: 'a second where: is ANDed to the first'
  is: (((q where: ((attr value: 'a') eq: 1)) where: ((attr value: 'b') eq: 2)) asTree at: 'where')
  equals: #('and' #('==' #('attr' 'a') #('const' 1)) #('==' #('attr' 'b') #('const' 2))).
c that: 'orderBy: puts its item first, thenBy: last; descending: gives desc'
  is: ((((q orderBy: 'number') orderBy: 'amount' descending: true) thenBy: (attr value: 'owner.login')) asTree at: 'order_by')
  equals: #(#(#('attr' 'amount') 'desc') #(#('attr' 'number') 'asc') #(#('attr' 'owner' 'login') 'asc')).
c that: '#aggregate (isSymbol) gives [''aggregate'', dir]; the String ''aggregate'' is a path'
  is: { (q orderBy: #aggregate descending: true) asTree at: 'order_by'. (q orderBy: 'aggregate') asTree at: 'order_by' }
  equals: { #(#('aggregate' 'desc')). #(#(#('attr' 'aggregate') 'asc')) }.
c that: 'thenBy: without an order is refused' signals: PBUserError during: [q thenBy: 'number'].
c that: 'take: twice keeps the smaller' is: { ((q take: 5) take: 2) asTree at: 'limit'. ((q take: 2) take: 5) asTree at: 'limit' }
  equals: #(2 2).
c that: 'take: 0 is not refused by the builder (the session refuses it, rc6''s text)' is: ((q take: 0) asTree at: 'limit') equals: 0.
c that: 'project:, ofType:, asOf:, since:, validAt:'
  is: ([:tr | { tr at: 'select'. tr at: 'of_type'. tr at: 'as_of'. tr at: 'since'. (tr at: 'valid_at') printString }]
    value: ((((((q project: #('title' 'owner.login')) ofType: 'erp.KeyContact') asOf: 'ref') since: 10)
      validAt: (CalendarDate year: 2026 month: 3 day: 15)) asTree))
  equals: { #('title' 'owner.login'). 'erp.KeyContact'. 'ref'. 10. (CalendarDate year: 2026 month: 3 day: 15) printString }.
c that: 'one aggregate: count, or sum:, min:, max:, avg: of a PBAttr expression or a path String (P3-6)'
  is: ({ PBAggregate count. PBAggregate sum: 'owner.login'. PBAggregate min: (attr value: 'amount') / 3.
    PBAggregate max: 'x'. PBAggregate avg: 'y' } collect: [:a | (q aggregate: a) asTree at: 'aggregate'])
  equals: #(#('count') #('sum' #('attr' 'owner' 'login')) #('min' #('/' #('attr' 'amount') #('const' 3)))
    #('max' #('attr' 'x')) #('avg' #('attr' 'y'))).
c that: 'groupBy: takes terms, a duplicate kept' is: ((q groupBy: { 'currency'. attr value: 'currency' }) asTree at: 'group_by')
  equals: #(#('attr' 'currency') #('attr' 'currency')).
c that: 'a query is immutable: an operator leaves its receiver unchanged'
  is: [(q where: ((attr value: 'a') eq: 1)) take: 3. (PBItemMap keysOf: q asTree) asArray] value equals: #('from').
c that: 'asTree answers a copy' is: [q asTree at: 'limit' put: 1. q asTree includesKey: 'limit'] value equals: false.
c that: 'PBAttr = is not overridden (IC4)' is: ((attr value: 'stage') = 'won') equals: false.
c that: 'where: refuses a Boolean' signals: PBValidationError containing: 'use eq:' during: [q where: (attr value: 'stage') = 'won'].
memorySpace close.
c that: 'query: takes rc6''s tree as data' is: (t value: (view query: (PBItemMap new at: 'from' put: #('extent' 'erp.User'); yourself)) asTree)
  equals: (t value: (view extentOf: 'erp.User') asTree).

"=== the class side describe (rc6 test_describe_class_method_needs_a_snapshot) ==================================="

cases := (json parse: '../conformance/vectors-compose/cases.json' asFileReference contents) at: 'tests'.
raises := ((cases detect: [:e | (e at: 'id') = 'unit/test_semantic_classes.py::test_describe_class_method_needs_a_snapshot'])
  at: 'raises') asArray.
c that: 'rc6 test_describe_class_method_needs_a_snapshot'
  is: { Rc6Refusal differenceOf: (refused value: [AcmeSalesOrder describe]) from: raises first.
    Rc6Refusal differenceOf: (refused value: [AcmeSalesOrder describe: AcmeSalesOrder]) from: (raises at: 2) }
  equals: #(nil nil).
c that: 'the same test: a record class has no describe (not hasattr(DBObject, ''describe''))'
  is: (PBObject class canUnderstand: #describe) equals: false.

"=== over the spaces of rc6's tests (the front set) ==============================================================="

(OSProcess run: 'bash' arguments: #('../interop/env_rc6.sh')) exitCode = 77 ifTrue: [
  'SKIP: the rc6 interop venv is missing (run tests/interop/setup_venv_rc6.sh)' displayNl.
  c report displayNl.
  Smalltalk exit: 0].
tree := (OSProcess command: 'mktemp -d') trimSeparators.
replay := EntityReadReplay in: tree.
erpSpace := nil.
[made := OSProcess run: 'bash' arguments: { '../interop/_rc6_entity_reads.sh'. 'record'. tree. 'front' }.
made output displayNl.
made exitCode = 0 ifFalse: [made errorOutput displayNl].
c that: 'rc6 recorded the reads of the three rows routed here, as pinned' is: made exitCode equals: 0.
c that: 'the recording: reads, tests, pending, unrecorded'
  is: ((made output subStrings: (String with: Character lf)) detect: [:l | l beginsWith: 'recorded'] ifNone: [''])
  equals: 'recorded 14 reads of 3 tests (0 pending, 0 unrecorded)'.
requests := replay requests.
"Each read through the view: get by entityAt:, an attribute by its unary message, record_attribute by record at:."
lines := requests collect: [:request |
  | one outcome version |
  outcome := [
      version := (replay snapshotOf: request) model entityAt: (request at: 'cell').
      Dictionary new at: 'answer' put: (t value: ((request at: 'fn') = 'get'
        ifTrue: [version]
        ifFalse: [(request at: 'fn') = 'attribute'
          ifTrue: [version perform: (request at: 'name') asSymbol]
          ifFalse: [version record at: (request at: 'name')]])); yourself]
    on: Error do: [:e | e return: (Dictionary new at: 'refusal' put: (Dictionary new
      at: 'class' put: ((e isKindOf: PBDBError) ifTrue: [e class name asString] ifFalse: ['HARNESS: ' , e class name asString]);
      at: 'text' put: e messageText; yourself); yourself)].
  one := WriteStream on: String new.
  PBSemanticJson writeJson: outcome on: one.
  one contents].
(FileReference path: tree , '/actual.jsonl') contents: ((String with: Character lf) join: lines) , (String with: Character lf).
compared := OSProcess run: 'bash' arguments: { '../interop/_rc6_entity_reads.sh'. 'compare'. tree }.
compared output displayNl.
compared exitCode = 0 ifFalse: [compared errorOutput displayNl].
c that: 'every read through the view answers as rc6''s (compare_semantic.py --strict)' is: compared exitCode equals: 0.
"Each routed test by itself: its reads were recorded and none of them differs."
routed := [:aName | { (FileReference path: tree , '/labels.txt') contents includesSubstring: '::' , aName , ' '.
  (compared output subStrings: (String with: Character lf)) anySatisfy: [:l |
    (l beginsWith: 'DIFF') and: [l includesSubstring: '::' , aName , ' ']] }].
c that: 'rc6 test_absent_still_reads_none_without_the_opt_in'
  is: (routed value: 'test_absent_still_reads_none_without_the_opt_in') equals: #(true false).
c that: 'rc6 test_rename_reads_old_records_under_the_new_name'
  is: (routed value: 'test_rename_reads_old_records_under_the_new_name') equals: #(true false).
c that: 'rc6 test_a_snapshot_before_a_migration_reads_the_old_values'
  is: (routed value: 'test_a_snapshot_before_a_migration_reads_the_old_values') equals: #(true false).

"--- the selectors, over the first space: Bob, a customer of acme_sales ---"
snap := replay snapshotOf: requests first.
view := snap model.
customer := view entityAt: (requests first at: 'cell').
c that: 'aSnapshot model answers a PBModelView of that version' is: { view class name. view version. view instant }
  equals: { #PBModelView. snap version. nil }.
c that: 'the model selector of a snapshot is its own: PBSchema >> model and PBAgentWithholding >> model are other classes'''
  is: { PBSnapshot canUnderstand: #model. PBSchema canUnderstand: #model } equals: #(true true).
c that: 'versionRef is the base64 text of the reference; the database''s snapshotAt: takes it back, and reads an equal version'
  is: { view versionRef. ((snap database snapshotAt: view versionRef) model entityAt: customer cell) = customer }
  equals: { snap ref base64Encoded. true }.
c that: 'an attribute, a computed aggregate and a role by their unary messages (S3-A; names verbatim, underscores included)'
  is: { customer name. customer credit_limit printString. customer committed printString. customer company class name.
    customer orders size }
  equals: { 'Bob'. (customer at: 'credit_limit') printString. (customer at: 'committed') printString. #PBEntityVersion. 2 }.
c that: 'a miss raises MessageNotUnderstood naming its selector (not nil, P3-27)'
  signals: MessageNotUnderstood containing: 'custmer' during: [customer custmer].
c that: 'a ''_'' name is never an accessor' signals: MessageNotUnderstood containing: '_name' during: [customer _name].
c that: 'record: the stored record as read, its pointer and oid, an absent field nil (P3-44, rc6 record.<undeclared> is None)'
  is: { customer record class name. customer record pointer = (snap getMutable: customer cell) pointer.
    customer record oid = (snap getMutable: customer cell) oid. customer record at: 'undeclared_name'.
    customer record hasDefinedAttr: 'undeclared_name'. customer record hasDefinedAttr: 'name'. customer record at: 'name' }
  equals: { #PBStoredEntityRecord. true. true. nil. false. true. 'Bob' }.
c that: 'the stored record itself stays an opaque atom, whose absent field is refused (D59)'
  signals: PBNotSupportedError containing: 'undeclared_name' during: [(snap getMutable: customer cell) at: 'undeclared_name'].
c that: 'a keyword message is never an accessor' signals: MessageNotUnderstood containing: 'name:' during: [customer name: 'x'].
c that: 'respondsTo: answers the catalog''s names, and none other'
  is: { customer respondsTo: #name. customer respondsTo: #credit_limit. customer respondsTo: #custmer.
    customer respondsTo: #_name. customer respondsTo: #name:. customer respondsTo: #record }
  equals: #(true true false false false true).
c that: 'at: refuses what is no attribute name (rc6''s text)'
  signals: PBValidationError containing: 'is not an attribute name' during: [customer at: '_name'].
c that: 'cell is the cell name; record answers hasDefinedAttr:'
  is: { customer cell. customer record hasDefinedAttr: 'name'. customer record hasDefinedAttr: 'undeclared_name' }
  equals: { requests first at: 'cell'. true. false }.
other := view entityAt: (requests first at: 'cell').
c that: '= and hash by entity and stored record: two reads, two views, one version'
  is: { customer = other. customer hash = other hash. customer = (snap model entityAt: customer cell).
    customer = customer company. customer company = customer company }
  equals: #(true true true false true).
c that: 'an entity version is immutable' signals: PBUserError containing: 'immutable'
  during: [customer _setReader: nil record: nil entity: nil stored: nil bound: false].
order := customer orders first.
bound := order confirm.
c that: 'an intent''s name answers a PBBoundIntent of the version (P3-37), as rc6''s BoundIntent'
  is: { bound class name. bound name. bound version = order. bound intent name. order respondsTo: #confirm }
  equals: { #PBBoundIntent. 'confirm'. true. 'confirm'. true }.
c that: 'a bound intent binds as rc6 binds: add_line without its quantity'
  signals: PBValidationError containing: 'missing a required argument: ''quantity'''
  during: [order add_line bind: (PBCall selector: #value:price: arguments: { customer. 3 })].
c that: 'invoking a bound intent of a snapshot''s version is rc6''s read-only refusal (BoundIntent goes through session.invoke)'
  signals: PBUserError containing: 'is read-only; write in a transaction (Database.new_transaction)'
  during: [bound invoke: (PBCall selector: #value arguments: #())].
c that: 'entities: rc6''s list_entities rows, with their cells'
  is: (view entities collect: [:e | { e at: 'type_name'. (e at: 'cells') size }])
  equals: ((snap semanticSession listEntities) collect: [:e | { e at: 'type_name'.
    (snap mutableNames select: [:n | (n subStrings: '#') first = (e at: 'type_name')]) size }]).
c that: 'entitiesMatching: folds case, as list_entities'
  is: ((view entitiesMatching: 'CUSTOMER') collect: [:e | e at: 'type_name'])
  equals: ((snap semanticSession listEntities: 'customer') collect: [:e | e at: 'type_name']).
description := view describe: 'acme.sales.Customer'.
c that: 'describe: answers a PBDescription of the session''s describe'
  is: { t value: description asDictionary. description typeName. description meaning. (description attributeNamed: 'credit_limit') unit.
    (description attributeNamed: 'company') at: 'cardinality'. description attributeNamed: 'nothing'. description migrations.
    description roleNamed: 'company'. ((view describe: 'acme.sales.OrderLine') roleNamed: 'order') at: 'ordered' }
  equals: { t value: (snap semanticSession describe: 'acme.sales.Customer'). 'acme.sales.Customer'. 'A customer of the company'.
    'currency:company'. 'one'. nil. #(). nil. true }.
element := description attributeNamed: 'committed'.
c that: 'a described element: name, kind, meaning, provenance, ast (nil without an expression), at: of an absent key'
  is: { element name. element kind. element meaning. element provenance. (description attributeNamed: 'name') ast.
    (description attributeNamed: 'name') meaning. element at: 'nothing' }
  equals: { 'committed'. (((snap semanticSession describe: 'acme.sales.Customer') at: 'attributes') detect: [:e | (e at: 'name') = 'committed']) at: 'kind'.
    'The total of the customer''s orders that are not cancelled'. #('acme_sales'). nil. nil. nil }.
c that: 'intentNamed: reads an intent of the description'
  is: ((view describe: 'acme.sales.Order') intentNamed: 'confirm') name equals: 'confirm'.
c that: 'describe: of a name the catalog does not describe is refused (P3-2)'
  signals: PBValidationError during: [view describe: 'acme.sales.Nothing'].
c that: 'the class side describe: of a snapshot is the view''s'
  is: (t value: (AcmeSalesCustomer describe: snap) asDictionary) equals: (t value: description asDictionary).
c that: 'verifiedQueriesOf: is the session''s' is: (view verifiedQueriesOf: 'acme.sales.Customer')
  equals: (snap semanticSession verifiedQueriesOf: 'acme.sales.Customer').
q := (view extentOf: 'acme.sales.Customer') where: ((PBAttr named: 'name') eq: 'Bob').
c that: 'the spelled query''s members, rows and answer'
  is: { q members first = customer. q first = customer. q firstOrNil = customer. q asArray size. q answer version.
    q answer versionRef. q answer caveats. t value: q answer asDictionary }
  equals: { true. true. true. 1. view version. view versionRef. #().
    t value: (snap semanticSession query: q asTree) }.
c that: 'firstOrNil of an empty query is nil, first refused'
  is: { ((view extentOf: 'acme.sales.Customer') where: ((PBAttr named: 'name') eq: 'Nobody')) firstOrNil.
    (refused value: [((view extentOf: 'acme.sales.Customer') where: ((PBAttr named: 'name') eq: 'Nobody')) first]) class name }
  equals: #(nil #PBUserError).
c that: 'from:via: a version or its cell name: the members of the role'
  is: { ((view from: customer via: 'orders') members collect: [:v | v cell]) asSortedCollection asArray.
    ((view from: customer cell via: 'orders') members collect: [:v | v cell]) asSortedCollection asArray }
  equals: { (customer orders collect: [:v | v cell]) asSortedCollection asArray. (customer orders collect: [:v | v cell]) asSortedCollection asArray }.
c that: 'members of an aggregate query is refused' signals: PBUserError
  during: [((view extentOf: 'acme.sales.Customer') aggregate: PBAggregate count) members].
c that: 'an aggregate row: the operation''s name'
  is: ((((view extentOf: 'acme.sales.Customer') aggregate: PBAggregate count) answer rows) first at: 'count')
  equals: (snap mutableNames select: [:n | (n subStrings: '#') first = 'acme.sales.Customer']) size.
c that: 'statementsAbout: and statementsAbout:kind: over a version without statements' is: { view statementsAbout: 'acme.sales.Customer'.
  view statementsAbout: 'acme.sales.Customer' kind: 'definition' } equals: #(#() #()).
c that: 'lineageOf: a type without a period is refused, as the session refuses it'
  is: (refused value: [view lineageOf: customer]) messageText equals: (refused value: [snap semanticSession lineageOf: customer entity]) messageText.
c that: 'validAt: answers a new view at that instant'
  is: { (view validAt: (CalendarDate year: 2026 month: 1 day: 1)) instant printString. view instant. ((view validAt: (CalendarDate year: 2026 month: 1 day: 1)) entityAt: customer cell) name }
  equals: { (CalendarDate year: 2026 month: 1 day: 1) printString. nil. 'Bob' }.
c that: 'PBMembers detect: (M6 edge)' is: (customer orders detect: [:o | o = order]) equals: order.
"--- a rename's alias (the second space, test_rename_reads_old_records_under_the_new_name) ---"
item := (replay snapshotOf: (requests at: 5)) model entityAt: ((requests at: 5) at: 'cell').
c that: 'an alias a rename left answers, and respondsTo: it (P3-9)'
  is: { item title. item label. item respondsTo: #label } equals: { item at: 'title'. item at: 'title'. true }.

"=== over the ERP database rc6 built =============================================================================="

erp := tree , '/erp'.
made := OSProcess run: 'bash' arguments: { '-c'.
  'source ../interop/env_rc6.sh && export PROTOBASE_REPO=../interop/.venv-rc6/protobase PYTHONPATH= PYTHONDONTWRITEBYTECODE=1 && "$PY_RC6" ../interop/py_rc6_model_view.py "$1/space" "$1/out" && sha256sum "$1/out/pinned.txt"'.
  'record'. erp }.
made exitCode = 0 ifFalse: [made output displayNl. made errorOutput displayNl].
c that: 'rc6 built the ERP database and recorded the reads, as pinned (count, SHA-256 of the canonical form)'
  is: { made exitCode. (made output subStrings: (String with: Character lf)) first.
    ((made output subStrings: (String with: Character lf)) at: 2 ifAbsent: ['']) copyFrom: 1 to: 64 }
  equals: #(0 'recorded 26 reads' 'b6175a923d71957f95a6af3d8a091099e840175f0ec485061b95836b7056a6c7').
erpRequests := ((FileReference path: erp , '/out/requests.jsonl') contents subStrings: (String with: Character lf))
  collect: [:l | json parse: l].
erpSpace := PBObjectSpace storage: (PBFileStorage path: erp , '/space').
view := ((erpSpace openDatabase: 'erp') snapshotAt: (erpRequests first at: 'ref')) model.
"The spelled form of each recorded grouped query, in the recorder's order (py_rc6_model_view.py GROUPED)."
pinned := { ((view extentOf: 'erp.SalesOrder') groupBy: #('customer')) aggregate: PBAggregate count.
  (((view extentOf: 'erp.SalesOrder') groupBy: { PBAttr named: 'customer' }) aggregate: (PBAggregate sum: 'total'))
    orderBy: #aggregate descending: true.
  ((view extentOf: 'erp.SalesOrder') groupBy: #('customer.name')) aggregate: PBAggregate count }.
answerOf := [:request |
  | fn |
  fn := request at: 'fn'.
  fn = 'statements' ifTrue: [(request includesKey: 'kind')
    ifTrue: [view statementsAbout: (request at: 'subject') kind: (request at: 'kind')]
    ifFalse: [(request includesKey: 'subject') ifTrue: [view statementsAbout: (request at: 'subject')] ifFalse: [view statements]]]
  ifFalse: [fn = 'query'
    ifTrue: [| spelled | spelled := pinned detect: [:each | (t value: each asTree) = (request at: 'tree')] ifNone: [nil].
      spelled isNil ifTrue: [PBUnexpectedError signal: 'no spelled query has the tree ' , (request at: 'tree') printString].
      spelled answer asDictionary]
    ifFalse: [fn = 'lineage'
      ifTrue: [(view lineageOf: (request at: 'cell')) collect: [:each | each asDictionary]]
      ifFalse: [(request includesKey: 'qualifiers')
        ifTrue: [(view describe: (request at: 'type_name') qualifiers: (request at: 'qualifiers')) asDictionary]
        ifFalse: [(view describe: (request at: 'type_name')) asDictionary]]]]].
erpLines := erpRequests collect: [:request |
  | one outcome |
  outcome := [Dictionary new at: 'answer' put: (t value: (answerOf value: request)); yourself]
    on: Error do: [:e | e return: (Dictionary new at: 'refusal' put: (Dictionary new
      at: 'class' put: ((e isKindOf: PBDBError) ifTrue: [e class name asString] ifFalse: ['HARNESS: ' , e class name asString]);
      at: 'text' put: e messageText; yourself); yourself)].
  one := WriteStream on: String new.
  PBSemanticJson writeJson: outcome on: one.
  one contents].
(FileReference path: erp , '/out/actual.jsonl') contents: ((String with: Character lf) join: erpLines) , (String with: Character lf).
compared := OSProcess run: 'bash' arguments: { '-c'.
  'source ../interop/env_rc6.sh && "$PY_RC6" -I ../interop/compare_semantic.py "$1/out/expected.jsonl" "$1/out/actual.jsonl" --strict --calls "$1/out/calls.txt"'.
  'compare'. erp }.
compared output displayNl.
c that: 'statementsAbout:(kind:), spelled grouped queries (a cell as a group value), lineageOf: and describe: answer as rc6''s (compare_semantic.py --strict)'
  is: compared exitCode equals: 0.
lineage := (view lineageOf: ((erpRequests select: [:r | (r at: 'fn') = 'lineage']) last at: 'cell')).
member := lineage first.
c that: 'a lineage member: entity a PBEntityVersion of the view (its cell the member''s), start a CalendarDate, its links Arrays of versions'
  is: { member entity class name. member entity cell = ((member asDictionary at: 'entity') at: 'cell').
    member start class name. member predecessors class name. member successors class name.
    ((member successors , member predecessors) allSatisfy: [:v | v class == PBEntityVersion]).
    member successors size = (member asDictionary at: 'successors') size }
  equals: #(#PBEntityVersion true #CalendarDate #Array #Array true true).
description := view describe: 'erp.Product'.
c that: 'a rename''s alias in the description (P3-9): at: ''aliases'' and migrations'
  is: { (description attributeNamed: 'code') at: 'aliases'. description migrations size > 0 }
  equals: #(#('sku') true).
"The view, a description and a described element are immutable (finding L217): a second initialisation refuses."
c that: 'a model view is immutable'
  is: ([view _setSession: view session. nil] on: PBUserError do: [:e | e return: e messageText])
  equals: 'PBModelView is immutable'.
c that: 'a description is immutable'
  is: ([description _setData: Dictionary new. nil] on: PBUserError do: [:e | e return: e messageText])
  equals: 'PBDescription is immutable'.
c that: 'a described element is immutable'
  is: ([(description attributeNamed: 'code') _setData: Dictionary new. nil]
    on: PBUserError do: [:e | e return: e messageText])
  equals: 'PBDescribedElement is immutable'.
c report displayNl]
  ensure: [
    replay close.
    erpSpace isNil ifFalse: [erpSpace close]].
"The mktemp -d directory is left in place: the unattended run deletes nothing (the task report names it)."
