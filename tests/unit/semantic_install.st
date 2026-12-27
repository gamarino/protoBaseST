"EXPECT: ok 50"
"The semantic catalog an install writes (plan phase 5, Task 8; pre-flight F1, F9, F10, F13, F27; decision P5-30).
 Ported from proto_db v2.0.0rc6 tests/unit/test_semantic_catalog_store.py, test_semantic_expression_kinds.py,
 test_catalog_atoms.py (test_a_catalog_record_lands_in_a_v6_segment, through an install), test_semantic_uml.py,
 test_semantic_unknown.py and test_semantic_valid_time.py, over the kit's modules (acme_sales, acme_delivery), the
 tutorial's ERP modules and rc6's semantic fixture modules (tests/fixtures/modules/semantic_fixtures.st). Each check
 labelled with an rc6 test function's name is the assertion of that function.

 The checks of the install (F10) are each shown refusing with rc6's text: the composition's (R282), the static kind
 check of expressions (D90), stricter_on_stored (D84), check_enforceable, through installs; reused_names,
 concept_names, reused_enumeration_names and stricter_on_stored's enumeration branch at function level, over stored
 models an install of this revision cannot write (a retired element, a defined concept in force: the writes of
 Tasks 13 and 15); check_installed at function level (no entity is written before Task 9). The audit of what an
 install adds to stored types (audit_install) runs over the gate space rc6 writes (tests/interop/_rc6_gate_space.sh:
 an erp database with a user, a person and two opportunities), and rc6 installs the same module over a copy of the
 same space: the two refusals are compared by tests/unit/_rc6refusal.st. Every enabled branch of audit_install and
 check_installed (fix round 1) is pinned the same way over an audit space rc6 writes with the gate modules
 (tests/fixtures/modules/gate_fixtures.st, tests/interop/rc6_gate_fixtures.py, py_rc6_gate_space.py write-audit):
 the period, unstored-aggregate, end lower bound, value-type and (since Task 10, P5-33) identity and key branches
 through installs, the relationship invariant an install adds over stored atoms, evaluated as rc6 evaluates it (Task 11), and the branches no
 install reaches (_audit_identity's no longer identified, _check_key_storage, check_installed's value type) at
 function level. Without the rc6 venv those rows skip.
 The concurrent installs (test_semantic_install_concurrency.py) and the catalog merged under the root against a
 concurrent commit run in the three modes in registry_install_concurrency.st; the canonical bytes against rc6's in
 tests/conformance/rc6_canonical_written.st; the crossings in tests/interop/st_install_to_py.sh.

 The work directory is a new mktemp -d under $WORK/scratch when WORK is set, else under ../interop/out; it is left
 for the caller."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_rc6refusal'.
Import from: '../fixtures/modules/semantic_fixtures'.
Import from: '../fixtures/modules/uml_fixtures'.
Import from: '../fixtures/modules/gate_fixtures'.
Import from: 'protobase/modules/acme_delivery'.
Import from: 'protobase/modules/erp_model'.
Import from: 'protobase/modules/erp_regions'.
Import from: 'protobase/modules/erp_regions_required'.
Import from: 'protobase/modules/erp_positive'.
Import from: 'protobase/modules/erp_positive_warned'.

| c scratch fresh open textOf look versions code canonical attributes space db tr tr2 sess before pointer first second
  stored model added made tree rc6 copy refusal rc6Refusal versionsOf dir errorOf units json |
c := Check new.
json := (Import from: 'json') JSON.
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
fresh := [(OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/semantic-install.XXXXXX' }) output trimSeparators].
open := [:aDir | PBObjectSpace storage: (PBFileStorage path: aDir)].
textOf := [:aBlock | [aBlock value. 'no error'] on: Error do: [:e | e return: e class name asString , ': ' , e messageText]].
errorOf := [:aBlock | [aBlock value. nil] on: Error do: [:e | e return: e]].
look := [:aDb :aBlock | | t r | t := aDb newTransaction. r := aBlock value: t. t abort. r].
versions := [:aDb | aDb history size].
units := [:aTr | aTr _readLog preconditions collect: [:p | p key]].
"rc6 _code(*names): the composition a fresh registry of the modules (and base) writes."
code := [:aSpace :aNames | | names registry |
  names := (aNames includes: 'base') ifTrue: [aNames] ifFalse: [#('base') , aNames].
  registry := PBRegistry _build: (PBRegistry _checkList: names)
    declarations: (PBRegistry declarationsOf: names in: aSpace moduleDirectory).
  PBSemanticStore mergedModel: nil registry: registry statements: nil].
canonical := [:aModel | PBCatalogModel canonicalBytes: aModel].
stored := [:aDb | look value: aDb value: [:t | PBCatalogModel fromAtoms: t]].
attributes := [:aDescription | ((aDescription at: 'attributes') collect: [:a | a at: 'name']) asArray].
versionsOf := [:aDir | (((aDir asFileReference files select: [:f | f basename endsWith: '.seg'])
  collect: [:f | (PBSegmentHeader decode: f binaryContents) version]) asSortedCollection: [:a :b | a <= b]) asArray].

"=== test_install_writes_the_semantic_catalog ==="
dir := fresh value.
space := open value: dir.
db := space newDatabase: 'db'.
db run: [:t | t setRootObject: 'plain' value: 1].
c that: 'test_install_writes_the_semantic_catalog: no catalog before' is: (stored value: db) equals: nil.
db run: [:t | t installModule: 'acme_sales'].
model := stored value: db.
c that: 'test_install_writes_the_semantic_catalog: format 8 (value types enforced), the full module list, base''s item'
  is: { space storage writtenVersion. (model at: 'module_set') asArray. PBCatalogItems plain: ((model at: 'modules') at: 'base') }
  equals: { 8. #('acme_sales' 'base'). PBCatalogItems plain: (PBItemMap new at: 'name' put: 'base'; at: 'version' put: '1'; yourself) }.
c that: 'test_install_writes_the_semantic_catalog: the stored composition is the code''s, the session reads it'
  is: (look value: db value: [:t | { (canonical value: model) = (canonical value: (code value: space value: #('acme_sales'))).
    (canonical value: t semanticSession catalog) = (canonical value: model).
    (attributes value: (t semanticSession describe: 'acme.sales.Order')) includes: 'delivery_date' }])
  equals: #(true true false).
space close.

"=== test_a_catalog_record_lands_in_a_v6_segment (F27: through an install of a module whose catalog needs format 6
 only, st_meaning_only: a type with a meaning, no field) ==="
dir := fresh value.
space := open value: dir.
db := space newDatabase: 'db'.
db run: [:t | t setRootObject: 'plain' value: (PBObject withAll: { 'n' -> 1 })].
first := space storage writtenVersion.
db run: [:t | t installModule: 'st_meaning_only'].
second := space storage writtenVersion.
space close.
c that: 'test_a_catalog_record_lands_in_a_v6_segment (through an install: the registry roots in a version 5 segment and the catalog in a version 6 one, the segments rc6 writes for the same install)'
  is: { first. second. versionsOf value: dir. (stored value: ((open value: dir) openDatabase: 'db')) notNil }
  equals: { 4. 6. #(4 5 6). true }.

"=== test_install_order_does_not_change_the_stored_composition ==="
space := open value: fresh value.
first := space newDatabase: 'first'.
second := space newDatabase: 'second'.
#('acme_sales' 'acme_delivery' 'semc_05') do: [:n | first run: [:t | t installModule: n]].
second run: [:t | t installModule: 'semc_05'. t installModule: 'acme_delivery'].
c that: 'test_install_order_does_not_change_the_stored_composition'
  is: { (look value: first value: [:t | t installedModules]) = (look value: second value: [:t | t installedModules]).
    (canonical value: (stored value: first)) = (canonical value: (stored value: second)).
    (canonical value: (stored value: first)) = (canonical value: (code value: space value: #('acme_sales' 'acme_delivery' 'semc_05'))) }
  equals: #(false true true).
space close.

"=== test_reinstall_adds_nothing ==="
space := open value: fresh value.
db := space newDatabase: 'db'.
db run: [:t | t installModule: 'acme_delivery'].
before := versions value: db.
pointer := look value: db value: [:t | (t getRootObject: '__semanticCatalog') pointer].
tr := db newTransaction.
tr installModule: 'acme_delivery'.
tr installModule: 'acme_sales'.
first := tr _installState isPending.
tr commit.
c that: 'test_reinstall_adds_nothing'
  is: { first. (versions value: db) - before. (look value: db value: [:t | (t getRootObject: '__semanticCatalog') pointer]) = pointer }
  equals: #(false 0 true).

"=== test_an_extending_module_with_a_forbidden_change_fails_the_install (R282; F9: refused at the call, nothing
 pending) ==="
db := space newDatabase: 'r282'.
db run: [:t | t installModule: 'acme_sales'].
before := versions value: db.
tr := db newTransaction.
first := textOf value: [tr installModule: 'r282_value_type'].
c that: 'test_an_extending_module_with_a_forbidden_change_fails_the_install: rc6''s text, nothing pending (F9)'
  is: { first. tr installedModules. tr _installState isPending }
  equals: { 'PBValidationError: Semantic composition: module ''r282_value_type'', type ''acme.r282.TextNumberOrder'', element ''number'', field ''value_type'': a subtype may not change an inherited element''s structure (a role, query, aggregate or invariant typed by the supertype reads and writes the subtype''s instances through the supertype''s declaration); the composed value is ''int'' and the redefinition states ''str'''.
    #('base' 'acme_sales'). false }.
tr commit.
c that: 'test_an_extending_module_with_a_forbidden_change_fails_the_install: nothing written'
  is: { (versions value: db) - before. (canonical value: (stored value: db)) = (canonical value: (code value: space value: #('acme_sales'))) }
  equals: #(0 true).

"=== test_reading_the_catalog_does_not_enter_the_read_set ==="
db := space newDatabase: 'readset'.
db run: [:t | t installModule: 'acme_sales'].
tr := db newTransaction.
first := tr semanticSession listEntities notEmpty.
tr setRootObject: 'mine' value: 1.
db run: [:t | t installModule: 'acme_delivery'].
second := (units value: tr) anySatisfy: [:u | u kind == #root and: [u root = '__semanticCatalog']].
c that: 'test_reading_the_catalog_does_not_enter_the_read_set'
  is: { first. second. textOf value: [tr commit]. look value: db value: [:t | t getRootObject: 'mine'] }
  equals: #(true false 'no error' 1).

"=== test_a_transaction_sees_its_own_pending_install, test_a_session_kept_across_an_install_sees_the_new_catalog ==="
db := space newDatabase: 'pending'.
db run: [:t | t installModule: 'acme_sales'].
tr := db newTransaction.
sess := tr semanticSession.
first := (attributes value: (sess describe: 'acme.sales.Order')) includes: 'delivery_date'.
tr installModule: 'acme_delivery'.
c that: 'test_a_session_kept_across_an_install_sees_the_new_catalog'
  is: { first. (attributes value: (sess describe: 'acme.sales.Order')) includes: 'delivery_date' } equals: #(false true).
c that: 'test_a_transaction_sees_its_own_pending_install'
  is: { (attributes value: (tr semanticSession describe: 'acme.sales.Order')) includes: 'delivery_date'.
    [tr abort. look value: db value: [:t | (attributes value: (t semanticSession describe: 'acme.sales.Order')) includes: 'delivery_date']] value }
  equals: #(true false).

"=== test_semantic_expression_kinds.py ==="
#( #('acme_float_ratio' 'The computed attribute acme.sales.Customer.density cannot be evaluated over the kinds the model declares: operator ''/'' takes int and decimal operands only, and ''area'' is a float.  Instead, the expression language computes over int and decimal values only (a float has no exact arithmetic): declare the fields it computes with as decimal (a Decimal field) or int, or compute the value in Python where a float is wanted')
   #('acme_text_total' 'The computed attribute acme.sales.Customer.states cannot be evaluated over the kinds the model declares: operator ''sum'' takes int and decimal operands only, and ''state'' is a str.  Instead, the expression language computes over int and decimal values only (a float has no exact arithmetic): declare the fields it computes with as decimal (a Decimal field) or int, or compute the value in Python where a float is wanted')
   #('acme_not_boolean' 'The rule acme.sales.Customer.odd_limit cannot be evaluated over the kinds the model declares: operator ''and'' takes booleans, and ''credit_limit'' is a decimal.  Instead, make a boolean of the value first, with a comparison (for instance ''x != 0'' or ''x == "yes"'')') )
  do: [:case |
    db := space newDatabase: 'kinds_' , case first.
    db run: [:t | t installModule: 'acme_sales'].
    c that: 'test_an_expression_over_a_kind_its_operator_does_not_take_is_refused_at_install[' , case first , ']'
      is: { textOf value: [db run: [:t | t installModule: case first]].
        (look value: db value: [:t | t installedModules]) includes: case first }
      equals: { 'PBValidationError: ' , case last. false }].
db := space newDatabase: 'kinds'.
db run: [:t | t installModule: 'acme_sales'].
c that: 'test_the_float_refusal_says_what_to_write_instead'
  is: ((textOf value: [db run: [:t | t installModule: 'acme_float_ratio']]) includesSubstring: 'declare the fields it computes with as decimal')
  equals: true.
c that: 'test_a_float_field_nothing_computes_with_installs, test_a_comparison_of_two_kinds_keeps_its_d28_meaning_and_installs (and the decimal ratio)'
  is: (#('acme_float_field' 'acme_date_text' 'acme_decimal_ratio') collect: [:n | textOf value: [db run: [:t | t installModule: n]]])
  equals: #('no error' 'no error' 'no error').
c that: 'test_the_same_expression_over_the_float_field_is_still_refused'
  is: (textOf value: [db run: [:t | t installModule: 'acme_half_surface']])
  equals: 'PBValidationError: The computed attribute acme.sales.Customer.half cannot be evaluated over the kinds the model declares: operator ''/'' takes int and decimal operands only, and ''surface'' is a float.  Instead, the expression language computes over int and decimal values only (a float has no exact arithmetic): declare the fields it computes with as decimal (a Decimal field) or int, or compute the value in Python where a float is wanted'.

"=== F10 through installs: stricter_on_stored (D84) and check_enforceable ==="
db := space newDatabase: 'stricter'.
db run: [:t | t installModule: 'acme_sales'].
before := versions value: db.
tr := db newTransaction.
c that: 'stricter_on_stored: an install that makes a stored type abstract is refused at the call with rc6''s text'
  is: { textOf value: [tr installModule: 'st_abstract_company']. tr _installState isPending }
  equals: { 'PBValidationError: Invalid migration: the install makes the stored type ''acme.core.Company'' abstract: it is stricter on the data the stored type may hold, so it is a ''tighten'' promotion (SemanticSession.promote(subject, reason=..., to=...)), audited over the stored data, never an install'. false }.
c that: 'check_enforceable: an enforced invariant this revision cannot enforce is refused at the call with rc6''s text'
  is: { textOf value: [tr installModule: 'st_unenforceable']. tr _installState isPending }
  equals: { 'PBNotSupportedError: type ''acme.sales.Order'', constraint ''customer_has_credit'': an enforced invariant reads only its entity''s own attributes in this revision, and it reads the path ''customer.credit_limit'', through a role, into another entity, whose change would not check it again; declare it enforced=False to publish it for agents only'. false }.
tr commit.
c that: 'the refused installs wrote nothing' is: (versions value: db) - before equals: 0.
space close.

"=== F10 at function level: the stored models an install of this revision cannot write ==="
model := code value: (open value: fresh value) value: #('acme_sales').
added := PBItemMap new.
added at: 'm' put: (PBItemMap new at: 'name' put: 'm'; at: 'version' put: '1';
  at: 'extensions' put: { PBItemMap new at: 'module' put: 'm'; at: 'extends' put: 'acme.sales.Order';
    at: 'elements' put: { PBItemMap new at: 'name' put: 'old_number'; at: 'kind' put: 'field'; yourself.
      PBItemMap new at: 'name' put: 'gone'; at: 'kind' put: 'field'; yourself }; yourself }; yourself).
stored := PBCatalogItems copy: (model at: 'entities').
(((stored at: 'acme.sales.Order') at: 'attributes') detect: [:a | (a at: 'name') = 'number']) at: 'aliases' put: #('old_number').
c that: 'reused_names: an element named like an alias of a stored element is refused with rc6''s text'
  is: (textOf value: [PBMigrations reusedNames: stored modules: added model: model])
  equals: 'PBValidationError: Invalid migration: the module ''m'' extends ''acme.sales.Order'' with an element ''old_number'': the name is perennial, an alias of acme.sales.Order.number (renamed); a name in the model is never reused'.
stored := PBCatalogItems copy: (model at: 'entities').
(stored at: 'acme.sales.Order') at: 'retired' put: true.
c that: 'reused_names: an extension of a retired stored type is refused with rc6''s text'
  is: (textOf value: [PBMigrations reusedNames: stored modules: added model: model])
  equals: 'PBValidationError: Invalid migration: the module ''m'' extends ''acme.sales.Order'', which is retired; its name is perennial'.
stored := PBCatalogItems copy: (model at: 'entities').
(stored at: 'acme.sales.Order') at: 'attributes' put: ((stored at: 'acme.sales.Order') at: 'attributes') asArray , { (PBItemMap new at: 'name' put: 'gone'; at: 'kind' put: 'computed';
  at: 'expression' put: (PBItemMap new at: 'ast' put: #('attr' 'number'); at: 'text' put: 'number'; yourself);
  at: 'provenance' put: #('stmt#0123456789abcdef0123456789abcdef'); yourself) }.
c that: 'concept_names: an element named like a defined concept in force is refused with rc6''s text (D103)'
  is: (textOf value: [PBMigrations conceptNames: stored modules: added model: model])
  equals: 'PBValidationError: The module ''m'' extends ''acme.sales.Order'' with an element ''gone'', the name of the defined concept acme.sales.Order.gone in force (statement stmt#0123456789abcdef0123456789abcdef): the module''s element would silently replace the accepted definition for every consumer.  Retract the defined concept (retract(''stmt#0123456789abcdef0123456789abcdef'', reason=...); propose it again under another name if it is still wanted), or give the module''s element another name.'.
stored := PBCatalogItems copy: (model at: 'entities').
first := PBCatalogItems copy: model.
(first includesKey: 'enumerations') ifFalse: [first at: 'enumerations' put: PBItemMap new].
(first at: 'enumerations') at: 'acme.retired.Kind' put: (PBItemMap new at: 'name' put: 'acme.retired.Kind'; yourself).
stored at: 'acme.retired.Kind' put: (PBItemMap new at: 'type_name' put: 'acme.retired.Kind'; at: 'retired' put: true; yourself).
c that: 'reused_enumeration_names: an enumeration named like a stored type is refused with rc6''s text'
  is: (textOf value: [PBMigrations reusedEnumerationNames: stored model: first])
  equals: 'PBValidationError: Invalid migration: the enumeration ''acme.retired.Kind'' is named like a type of the stored catalog (retired); a name in the model is never reused'.
first := PBCatalogItems copy: model.
(((first at: 'entities') at: 'acme.sales.Order') at: 'attributes') do: [:a | (a at: 'name') = 'state' ifTrue: [a at: 'enumeration' put: 'acme.State']].
(first includesKey: 'enumerations') ifFalse: [first at: 'enumerations' put: PBItemMap new].
(first at: 'enumerations') at: 'acme.State'
  put: (PBItemMap new at: 'name' put: 'acme.State'; at: 'values' put: #('open' 'confirmed' 'cancelled'); at: 'enforced' put: true; yourself).
c that: 'stricter_on_stored: an enforced enumeration on a stored field is refused with rc6''s text'
  is: (textOf value: [PBMigrations stricterOnStored: model model: first])
  equals: 'PBValidationError: Invalid migration: the install gives the stored field acme.sales.Order.state the enforced enumeration ''acme.State'': it is stricter on the data the stored type may hold, so it is a ''tighten'' promotion (SemanticSession.promote(subject, reason=..., to=...)), audited over the stored data, never an install'.

"=== the audit of what an install adds to stored types (audit_install, D84), over the gate space rc6 writes; rc6 installs
 the same module over a copy of the same space ==="
(OSProcess run: 'bash' arguments: #('../interop/env_rc6.sh')) exitCode = 77
  ifTrue: [#(1 2 3 4) do: [:i | 'SKIP: the rc6 venv is missing: the audit rows over rc6''s gate space' displayNl]]
  ifFalse: [
    tree := fresh value.
    made := OSProcess run: 'bash' arguments: { '../interop/_rc6_gate_space.sh'. 'write'. tree , '/space' }.
    c that: 'rc6 wrote the gate space' is: made exitCode equals: 0.
    rc6Refusal := [:aModule | | target out text |
      target := tree , '/rc6-' , aModule.
      OSProcess run: 'cp' arguments: { '-R'. tree , '/space'. target }.
      out := OSProcess run: 'bash' arguments: { '../interop/_rc6_gate_space.sh'. 'install'. target. aModule }.
      text := ((json parse: out output trimSeparators) at: 'refusal').
      text isNil ifTrue: [nil] ifFalse: [| i |
        i := text findString: ': '.
        Dictionary new at: 'class' put: (text copyFrom: 1 to: i - 1); at: 'text' put: (text copyFrom: i + 2 to: text size); yourself]].
    space := open value: tree , '/space'.
    db := space openDatabase: 'erp'.
    before := versions value: db.
    tr := db newTransaction.
    refusal := errorOf value: [tr installModule: 'erp_regions_required'].
    first := rc6Refusal value: 'erp_regions_required'.
    c that: 'audit_install: a required field added to a stored type its stored entities lack is refused at the call, as rc6 refuses it'
      is: { refusal notNil and: [first notNil]. (refusal isNil or: [first isNil]) ifTrue: [nil] ifFalse: [Rc6Refusal differenceOf: refusal from: first].
        tr _installState isPending }
      equals: #(true nil false).
    tr abort.
    c that: 'audit_install: an optional field installs on both sides'
      is: { textOf value: [db run: [:t | t installModule: 'erp_regions']]. rc6Refusal value: 'erp_regions' }
      equals: #('no error' nil).
    tr := db newTransaction.
    refusal := errorOf value: [tr installModule: 'erp_positive'].
    first := rc6Refusal value: 'erp_positive'.
    c that: 'audit_install: a structural invariant added over stored entities is audited over them as rc6 audits it (_audit_invariants, Task 11, decision P5-38)'
      is: { refusal isNil = first isNil.
        (refusal isNil or: [first isNil]) ifTrue: [nil] ifFalse: [Rc6Refusal differenceOf: refusal from: first] }
      equals: #(true nil).
    tr abort.
    c that: 'audit_install: an operational rule adds nothing to audit and installs'
      is: (textOf value: [db run: [:t | t installModule: 'erp_positive_warned']]) equals: 'no error'.
    space close].

"=== check_installed (F1), at function level: what the transaction's installs add binds its own entities ==="
dir := fresh value.
space := open value: dir.
db := space newDatabase: 'db'.
db run: [:t | t installModule: 'erp_model'].
tr := db newTransaction.
tr installModule: 'erp_regions_required'.
model := tr semanticSession catalog.
c that: 'check_installed: a touched entity of the type that lacks the required field the install adds is refused with rc6''s class (PBConstraintError since Task 9) and text'
  is: (textOf value: [PBSemanticCommit checkInstalled: tr model: model touched:
    { { 'erp.Opportunity#1'. PBEntityRecord typeName: 'erp.Opportunity' state: (PBFrozenDict withAssociations: { 'title' -> 'x' }) parents: nil } }
    reader: nil])
  equals: 'PBConstraintError: The erp.Opportunity erp.Opportunity#1 does not satisfy the required field ''region'', which this transaction''s install adds to ''erp.Opportunity'''.
c that: 'check_installed: one that has it passes, and so does an entity of another type'
  is: (textOf value: [PBSemanticCommit checkInstalled: tr model: model touched:
    { { 'erp.Opportunity#1'. PBEntityRecord typeName: 'erp.Opportunity' state: (PBFrozenDict withAssociations: { 'region' -> 'north' }) parents: nil }.
      { 'erp.Person#1'. PBEntityRecord typeName: 'erp.Person' state: (PBFrozenDict withAssociations: { 'name' -> 'x' }) parents: nil } }
    reader: nil])
  equals: 'no error'.
tr abort.
space close.

"test_the_valid_at_operator_in_a_rule_reads_the_record_own_period (test_semantic_valid_time.py): a rule testing the
 record's own period reads only its own fields, so it is enforceable and its operands are both bounds; over a type
 with no period the static kind check refuses it."
[| entity rule tree plain |
  entity := PBItemMap new
    at: 'type_name' put: 'x.Contract';
    at: 'validity' put: (PBItemMap new at: 'start' put: 'valid_from'; at: 'end' put: 'valid_to'; at: 'kind' put: 'date'; yourself);
    at: 'attributes' put: { PBItemMap new at: 'name' put: 'valid_from'; at: 'kind' put: 'field'; at: 'value_type' put: 'date'; yourself.
      PBItemMap new at: 'name' put: 'valid_to'; at: 'kind' put: 'field'; at: 'value_type' put: 'date'; yourself };
    yourself.
  tree := { 'valid_at'. { 'const'. CalendarDate year: 2026 month: 1 day: 1 } }.
  rule := PBItemMap new at: 'name' put: 'started';
    at: 'expression' put: (PBItemMap new at: 'ast' put: tree; yourself); yourself.
  plain := PBItemMap new at: 'x.Plain' put: (PBItemMap new at: 'type_name' put: 'x.Plain'; yourself); yourself.
  c that: 'test_the_valid_at_operator_in_a_rule_reads_the_record_own_period'
    is: { PBComposition unenforcedReason: entity of: rule.
      ((PBMigrations operandsOf: entity tree: tree) includes: 'valid_from')
        and: [(PBMigrations operandsOf: entity tree: tree) includes: 'valid_to'].
      (textOf value: [PBConstraints checkExpression: plain type: 'x.Plain' name: 'started' ast: tree rule: true])
        includesSubstring: 'no period' }
    equals: #(nil true true)] value.

"test_semantic_takes_a_transaction_or_a_snapshot (test_semantic_catalog_store.py): over an installed database, a
 session is made over a transaction or a snapshot, not a database; a session over a snapshot refuses what a write
 goes through (read-only, F24); one over a transaction answers that transaction; over an ended one it refuses."
[| sp d snap t outcome |
  sp := open value: fresh value.
  d := sp newDatabase: 'db'.
  d run: [:x | x installModule: 'acme_sales'].
  snap := d snapshotAt: (d run: [:x | x snapshotRef]).
  t := d newTransaction.
  outcome := { (errorOf value: [PBSemanticSession on: d]) isKindOf: PBUserError.
    (textOf value: [snap semanticSession _writingTransaction]) includesSubstring: 'is read-only'.
    t semanticSession _writingTransaction == t }.
  t abort.
  c that: 'test_semantic_takes_a_transaction_or_a_snapshot'
    is: outcome , { (errorOf value: [t semanticSession catalog]) isKindOf: PBUserError }
    equals: #(true true true true).
  sp close] value.

"=== every branch of the install audit and of check_installed, over the audit space rc6 writes (fix round 1) ===
 tests/interop/_rc6_gate_space.sh write-audit: gate_base installed, two gate.Item entities, an identified gate.Link
 atom (a cell) and a gate.Bond atom (in the ends) between them, the raw label 5 on the item 'two'. Each branch module
 of tests/fixtures/modules/gate_fixtures.st (rc6_gate_fixtures.py on rc6's side) is installed over a copy of it by
 protoBaseST and by rc6; the two refusals are compared by _rc6refusal.st. The branches a later task evaluates refuse
 under their feature here (P5-30 (5)); rc6's outcome is checked beside it. Two branches no install of either
 implementation reaches (a relationship made no longer identified: an extension's identified false is no statement;
 a key over fields a change of type moved: migrations are Task 15's) are compared at function level."
(OSProcess run: 'bash' arguments: #('../interop/env_rc6.sh')) exitCode = 77
  ifTrue: [#(1 2 3 4 5 6 7 8 9 10 11 12) do: [:i | 'SKIP: the rc6 venv is missing: the audit-branch rows' displayNl]]
  ifFalse: [| auditTree cells copyOf rc6Of oursOf rc6Text gateText run |
    auditTree := fresh value.
    made := OSProcess run: 'bash' arguments: { '../interop/_rc6_gate_space.sh'. 'write-audit'. auditTree , '/space' }.
    cells := json parse: made output trimSeparators.
    c that: 'rc6 wrote the audit space' is: made exitCode equals: 0.
    copyOf := [:aName | | target |
      target := auditTree , '/' , aName.
      OSProcess run: 'cp' arguments: { '-R'. auditTree , '/space'. target }.
      target].
    rc6Text := [:anOutput | | text |
      text := (json parse: anOutput output trimSeparators) at: 'refusal'.
      text isNil ifTrue: [nil] ifFalse: [| i |
        i := text findString: ': '.
        Dictionary new at: 'class' put: (text copyFrom: 1 to: i - 1); at: 'text' put: (text copyFrom: i + 2 to: text size); yourself]].
    rc6Of := [:aModule | rc6Text value: (OSProcess run: 'bash'
      arguments: { '../interop/_rc6_gate_space.sh'. 'install'. copyOf value: 'rc6-' , aModule. aModule })].
    oursOf := [:aModule | | sp d t err |
      sp := open value: (copyOf value: 'st-' , aModule).
      d := sp openDatabase: 'erp'.
      t := d newTransaction.
      err := errorOf value: [t installModule: aModule].
      t abort.
      sp close.
      err].
    gateText := [:aFeature | PBSemanticWriteGate textOf: { aFeature }].
    "gate_identified is ported since Task 10 (_audit_identity, the in-ends count, decision P5-33)."
    #('gate_period' 'gate_counted' 'gate_lower' 'gate_typed' 'gate_identified') do: [:aModule | | ours theirs |
      ours := oursOf value: aModule.
      theirs := rc6Of value: aModule.
      c that: 'audit_install branch ' , aModule , ': refused at the call with rc6''s class and text'
        is: { ours notNil and: [theirs notNil].
          (ours isNil or: [theirs isNil]) ifTrue: [nil] ifFalse: [Rc6Refusal differenceOf: ours from: theirs] }
        equals: #(true nil)].
    "gate_keyed is ported since Task 10 (_audit_keys over the stored atoms, decision P5-33): no two stored atoms share
     the key, so it lands on both sides."
    c that: 'audit_install branch gate_keyed: the key audit over the stored atoms finds no violation on both sides'
      is: { oursOf value: 'gate_keyed'. rc6Of value: 'gate_keyed' } equals: #(nil nil).
    "gate_bond_rule is ported since Task 11 (_audit_atoms evaluates the structural invariant over the stored atoms,
     decision P5-38): rc6 lands it, and so does protoBaseST."
    c that: 'audit_install branch gate_bond_rule: the stored atoms meet the relationship invariant on both sides'
      is: { (oursOf value: 'gate_bond_rule') ifNotNil: [:e | e class name , ': ' , e messageText].
        (rc6Of value: 'gate_bond_rule') ifNotNil: [:e | e at: 'class'] }
      equals: #(nil nil).
    c that: 'an extension''s identified false is no statement: gate_unidentified installs on both sides'
      is: { oursOf value: 'gate_unidentified'. rc6Of value: 'gate_unidentified' } equals: #(nil nil).
    "_audit_identity, atoms in cells: gate.Link made no longer identified, at function level over the stored catalog."
    run := [| sp d t stored model err |
      sp := open value: (copyOf value: 'st-identity').
      d := sp openDatabase: 'erp'.
      t := d newTransaction.
      stored := PBCatalogModel fromAtoms: t.
      model := PBCatalogItems copy: stored.
      ((model at: 'entities') at: 'gate.Link') removeKey: 'identified'.
      err := errorOf value: [PBMigrations auditInstall: t stored: stored model: model].
      t abort. sp close. err] value.
    first := rc6Text value: (OSProcess run: 'bash'
      arguments: { '../interop/_rc6_gate_space.sh'. 'audit-identity'. copyOf value: 'rc6-identity' }).
    c that: 'audit_install branch _audit_identity (no longer identified, one atom in a cell): rc6''s class and text'
      is: { run notNil and: [first notNil]. (run isNil or: [first isNil]) ifTrue: [nil] ifFalse: [Rc6Refusal differenceOf: run from: first] }
      equals: #(true nil).
    "_check_key_storage at function level: the key (a, code) of gate.Bond, whose code a change of type moved."
    model := PBItemMap new at: 'entities' put: (PBItemMap new at: 'gate.Bond' put: (PBItemMap new
      at: 'type_name' put: 'gate.Bond';
      at: 'attributes' put: { PBItemMap new at: 'name' put: 'code'; at: 'kind' put: 'field'; at: 'value_type' put: 'str';
        at: 'storage' put: 'code~str'; yourself }; yourself); yourself); yourself.
    run := errorOf value: [PBMigrations checkKeyStorage: model relationship: 'gate.Bond' key: #('a' 'code')
      what: 'The install gives the stored relationship'].
    first := rc6Text value: (OSProcess run: 'bash' arguments: #('../interop/_rc6_gate_space.sh' 'key-storage')).
    c that: 'audit_install branch _check_key_storage: rc6''s class and text'
      is: { run notNil and: [first notNil]. (run isNil or: [first isNil]) ifTrue: [nil] ifFalse: [Rc6Refusal differenceOf: run from: first] }
      equals: #(true nil).
    "check_installed's value-type branch: over a copy whose stored labels are all text (relabel), the transaction
     that installs gate_typed touches the item 'one' with the label 7. rc6 raises ProtoConstraintError, whose
     protoBaseST counterpart is Task 9's (the first entity write): the text is compared, the class recorded."
    run := [| target sp d t model2 err |
      target := copyOf value: 'st-installed'.
      OSProcess run: 'bash' arguments: { '../interop/_rc6_gate_space.sh'. 'relabel'. target. cells at: 'two'. 'ok' }.
      sp := open value: target.
      d := sp openDatabase: 'erp'.
      t := d newTransaction.
      t installModule: 'gate_typed'.
      model2 := t semanticSession catalog.
      err := errorOf value: [PBSemanticCommit checkInstalled: t model: model2 touched:
        { { cells at: 'one'. PBEntityRecord typeName: 'gate.Item'
            state: (PBFrozenDict withAssociations: { 'name' -> 'one'. 'label' -> 7 }) parents: nil } }
          reader: nil].
      t abort. sp close. err] value.
    first := [| target |
      target := copyOf value: 'rc6-installed'.
      OSProcess run: 'bash' arguments: { '../interop/_rc6_gate_space.sh'. 'relabel'. target. cells at: 'two'. 'ok' }.
      rc6Text value: (OSProcess run: 'bash'
        arguments: { '../interop/_rc6_gate_space.sh'. 'check-installed'. target. cells at: 'one'. 'gate_typed' })] value.
    c that: 'check_installed value-type branch: rc6''s text (rc6''s class ProtoConstraintError, Task 9''s counterpart)'
      is: { run isNil ifTrue: [nil] ifFalse: [run messageText]. first isNil ifTrue: [nil] ifFalse: [first at: 'class'] }
      equals: { first isNil ifTrue: ['rc6 did not refuse'] ifFalse: [first at: 'text']. 'ProtoConstraintError' }].

"=== test_semantic_uml.py and test_semantic_unknown.py rows whose install audit and markers are Task 8's (fix round 1) ==="
dir := fresh value.
space := open value: dir.
db := space newDatabase: 'uml'.
db run: [:t | t installModule: 'acme_uml'].
c that: 'test_an_install_adding_a_lower_bound_to_a_type_without_entities_is_accepted'
  is: { textOf value: [db run: [:t | t installModule: 'acme_uml_bound']].
    look value: db value: [:t | ((((t semanticSession describe: 'acme.uml.Vehicle') at: 'attributes')
      detect: [:a | (a at: 'name') = 'wheels']) at: 'cardinality')] }
  equals: #('no error' '2..*').
c that: 'test_an_invariant_over_an_aggregate_the_same_install_adds_installs_over_a_type_without_entities'
  is: (textOf value: [db run: [:t | t installModule: 'acme_uml_counted']]) equals: 'no error'.
db := space newDatabase: 'lc'.
db run: [:t | t installModule: 'acme_lc'].
db run: [:t | t installModule: 'acme_lc_key'].
c that: 'test_an_install_of_this_revision_marks_its_module_and_enforces_its_keys'
  is: (look value: db value: [:t | | catalog stored |
    catalog := t getRootObject: '__semanticCatalog'.
    stored := PBCatalogModel fromAtoms: t.
    { ((stored at: 'modules') at: 'acme_lc_key') at: 'keys_enforced' ifAbsent: [nil].
      (PBFormat featuresOf: ((catalog at: 'modules') getAt: 'acme_lc_key')) asArray asSortedCollection asArray.
      ((stored at: 'modules') at: 'acme_lc') at: 'keys_enforced' ifAbsent: [nil].
      (t semanticSession describe: 'acme.lc.Item') at: 'key_level' }])
  equals: { true. #('catalog' 'semantic_evolution'). true. 'structural' }.
db := space newDatabase: 'unknown'.
db run: [:t | t installModule: 'acme_sales'].
db run: [:t | t installModule: 'acme_unknown'].
c that: 'test_the_catalog_record_of_an_opted_in_attribute_is_version_8'
  is: (look value: db value: [:t | | customer found |
    customer := ((t getRootObject: '__semanticCatalog') at: 'entities') getAt: 'acme.sales.Customer'.
    found := Dictionary new.
    (customer at: 'attributes') do: [:a | found at: (a at: 'name') put: a].
    { (found at: 'tax_id') at: 'unknown_allowed'.
      PBFormat versionOfFeatures: (PBFormat featuresOf: (found at: 'tax_id')).
      ((found at: 'credit_limit') hasField: 'unknown_allowed') and: [((found at: 'credit_limit') at: 'unknown_allowed') notNil].
      PBFormat versionOfFeatures: (PBFormat featuresOf: (found at: 'credit_limit')) }])
  equals: #(true 8 false 6).
space close.

c report displayNl.
