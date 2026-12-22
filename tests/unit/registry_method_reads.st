"EXPECT: ok 28"
"Registry reads no rc6 test makes, recorded from rc6 (phase 3, final fix wave). ../interop/_rc6_registry_reads.sh
 builds with the rc6 venv the space of rc6's test_an_expression_over_a_field_a_migration_retyped_is_judged_by_the_
 kind_in_force (a change_type migration moved acme.sales.Customer.surface under a storage key; acme_half_surface's
 computed half is surface / 2) plus the module acme_half_method (../interop/rc6_computed_modules/
 acme_half_method.py, mirrored below), and records rc6's reads of Bob's version, pinned by line count and SHA-256
 (py_rc6_registry_reads.py).

 Finding L275: rc6 reads a name the catalog describes inside Operations.attribute's reading(), where the
 migrated-names hook is installed, so half reads 4.5 and surface 9; it finds a module method there too, but the
 method's body runs after reading() exits, without the hook, so half_of and surface_of read None. A version's
 method runs on a registry view whose read context has no migrated-names hook (PBEntityVersion >> _methodView).

 Finding L214: the space of rc6's test_a_version_bound_before_the_promotion_reads_no_note_on_both_paths, built
 with that test module's helpers (py_rc6_registry_reads.py bound_case): a quote's recipient binds Pat's version
 stored before a promote_note migration, so each read converts it. rc6's session memoizes a conversion, so two
 reads of the bound recipient are == with equal hashes; two recipients bound to two stored versions of Pat
 (before and after a rename) are not ==, and neither is == to Pat's version read now. Here a bound version
 compares by the stored record its binding holds (PBEntityVersion >> _storedRecord).

 SKIP without the rc6 interop venv."

Import from: 'protobase'.
Import from: '_check'.
Import from: '_acmefixtures'.
Import from: 'protobase/modules/acme_sales'.
Import from: 'protobase/modules/erp_model'.

"acme_half_method (../interop/rc6_computed_modules/acme_half_method.py)."
PBModule subclass: #AcmeHalfMethodFixture.
AcmeHalfMethodFixture class >> moduleName ^ 'acme_half_method'.
AcmeHalfMethodFixture class >> depends ^ #('acme_half_surface').
AcmeHalfMethodFixture class >> extensions ^ { AcmeHalfMethodCustomer }.
PBExtension subclass: #AcmeHalfMethodCustomer.
AcmeHalfMethodCustomer class >> extends ^ 'acme.sales.Customer'.
AcmeHalfMethodCustomer class >> half_of ^ [:this | this half].
AcmeHalfMethodCustomer class >> surface_of ^ [:this | this surface].

"acme_vt_holder (../interop/rc6_computed_modules/acme_vt_holder.py)."
PBModule subclass: #AcmeVtHolderFixture.
AcmeVtHolderFixture class >> moduleName ^ 'acme_vt_holder'.
AcmeVtHolderFixture class >> depends ^ #('acme_vt').
AcmeVtHolderFixture class >> extensions ^ { AcmeVtHolder }.
PBExtension subclass: #AcmeVtHolder.
AcmeVtHolder class >> typeName ^ 'acme.vt.Holder'.
AcmeVtHolder class >> descriptors
  ^ { PBFieldDescriptor named: 'name' type: 'str'.
      PBRelationDescriptor named: 'list' target: 'acme.vt.PriceList'
        with: { 'cardinality' -> 'many-to-one'. 'inverse' -> 'holders' }.
      PBComputedDescriptor named: 'list_total' expression: 'list.price_total' }.

"acme_org_reader (../interop/rc6_computed_modules/acme_org_reader.py)."
PBModule subclass: #AcmeOrgReaderFixture.
AcmeOrgReaderFixture class >> moduleName ^ 'acme_org_reader'.
AcmeOrgReaderFixture class >> depends ^ #('erp_model').
AcmeOrgReaderFixture class >> extensions ^ { AcmeOrgReaderPerson }.
PBExtension subclass: #AcmeOrgReaderPerson.
AcmeOrgReaderPerson class >> extends ^ 'erp.Person'.
AcmeOrgReaderPerson class >> descriptors ^ { PBComputedDescriptor named: 'org_label' expression: 'company' }.

| c tree made json answers cells space db session reader bob formOf readOf reprOf bound boundSpace opp recipientOf
  first second quotes recipients pat vt vtSpace rowsRepr vtRows alias aliasSpace aliasCells |
c := Check new.
(OSProcess run: 'bash' arguments: #('../interop/env_rc6.sh')) exitCode = 77 ifTrue: [
  'SKIP: the rc6 interop venv is missing (run tests/interop/setup_venv_rc6.sh)' displayNl.
  c report displayNl.
  Smalltalk exit: 0].
json := (Import from: 'json') JSON.
"Python's repr of a list of booleans, None and texts."
reprOf := [:anArray | '[' , (', ' join: (anArray collect: [:each |
  each == true ifTrue: ['True'] ifFalse: [each == false ifTrue: ['False'] ifFalse: [each isNil
    ifTrue: ['None'] ifFalse: ['''' , each , '''']]]])) , ']'].
"A value in the recorder's form: repr and type name, or the rc6 class and text of a refusal."
formOf := [:aBlock |
  [| v | v := aBlock value.
    v isNil
      ifTrue: [Dictionary new at: 'repr' put: 'None'; at: 'type' put: 'NoneType'; yourself]
      ifFalse: [(v isKindOf: Decimal)
        ifTrue: [Dictionary new at: 'repr' put: 'Decimal(''' , v printString , ''')'; at: 'type' put: 'Decimal'; yourself]
        ifFalse: [(v isKindOf: Array)
          ifTrue: [Dictionary new at: 'repr' put: (reprOf value: v); at: 'type' put: 'list'; yourself]
          ifFalse: [Dictionary new at: 'repr' put: v printString;
            at: 'type' put: ((v isString and: [v isSymbol not]) ifTrue: ['str'] ifFalse: [v class name asString]);
            yourself]]]]
    on: Error do: [:e | e return: (Dictionary new at: 'error' put: (PBAgentRead rc6Kind: e);
      at: 'text' put: e messageText; yourself)]].
tree := (OSProcess command: 'mktemp -d') trimSeparators.
[
made := OSProcess run: 'bash' arguments: { '../interop/_rc6_registry_reads.sh'. tree }.
made output displayNl.
made exitCode = 0 ifFalse: [made errorOutput displayNl].
c that: 'rc6 recorded the registry reads, as pinned' is: made exitCode equals: 0.
answers := ((FileReference path: tree , '/out/answers.jsonl') contents subStrings: (String with: Character lf))
  collect: [:l | json parse: l].
cells := json parse: (FileReference path: tree , '/out/cells.json') contents.
space := PBObjectSpace storage: (PBFileStorage path: tree , '/out/space').
[db := space openDatabase: 'db'.
  session := (db snapshotAt: db history first) semanticSession.
  reader := PBEntityReader on: session.
  bob := reader versionAt: (cells at: 'bob').
  readOf := Dictionary new
    at: 'half' put: [bob half];
    at: 'surface' put: [bob surface];
    at: 'half_of' put: [bob half_of];
    at: 'surface_of' put: [bob surface_of];
    yourself.
  c that: 'the recording holds the four method reads'
    is: ((answers select: [:each | (each at: 'case') = 'method']) collect: [:each | each at: 'read']) asArray
    equals: #('half' 'surface' 'half_of' 'surface_of').
  (answers select: [:each | (each at: 'case') = 'method']) do: [:each |
    c that: 'method case: ' , (each at: 'read') , ' reads as rc6''s'
      is: (formOf value: (readOf at: (each at: 'read'))) equals: (each at: 'answer')].
  "rc6's version[name] takes a str (entities.py __getitem__ :720); a Symbol is Smalltalk's spelling of one
   (finding L216). attribute: checks the name as at: does, so it reads no '_'-prefixed name (finding N5, rc6's
   text), and a version answers no public reader message a field could be named (finding 12a M9)."
  "credit_limit: a Symbol longer than six bytes, so not the identical String (protoST keeps short ones inline)."
  c that: 'at: a Symbol reads as its String' is: (bob at: #credit_limit) equals: (bob at: 'credit_limit').
  c that: 'at: a Symbol reads a value' isTrue: (bob at: #credit_limit) notNil.
  c that: 'attribute: refuses a name that starts with _ as at: does, with rc6''s text'
    is: ([bob attribute: '_x'. nil] on: PBValidationError do: [:e | e return: e messageText])
    equals: '''_x'' is not an attribute name'.
  c that: 'a version answers no public reader message' is: (bob respondsTo: #reader) equals: false]
  ensure: [space close].
bound := answers select: [:each | (each at: 'case') = 'bound'].
c that: 'the recording holds the five bound reads' is: bound size equals: 5.
boundSpace := PBObjectSpace storage: (PBFileStorage path: tree , '/out/bound').
[db := boundSpace openDatabase: 'erp'.
  session := (db snapshotAt: db history first) semanticSession.
  reader := PBEntityReader on: session.
  opp := (json parse: (FileReference path: tree , '/out/bound_cells.json') contents) at: 'opp'.
  recipientOf := [reader navigate: 'recipient' from: (reader navigate: 'quotes' from: (reader versionAt: opp)) first].
  first := recipientOf value.
  second := recipientOf value.
  c that: 'bound case: ' , ((bound at: 1) at: 'read') , ' as rc6''s'
    is: (formOf value: [{ first = second. first hash = second hash. first attribute: 'region'. second attribute: 'region' }])
    equals: ((bound at: 1) at: 'answer').
  c that: 'bound case: ' , ((bound at: 2) at: 'read') , ' as rc6''s'
    is: (formOf value: [{ first = recipientOf value. recipientOf value attribute: 'organisation' }])
    equals: ((bound at: 2) at: 'answer').
  quotes := (reader navigate: 'quotes' from: (reader versionAt: opp)) asArray.
  recipients := quotes collect: [:q | reader navigate: 'recipient' from: q].
  pat := reader versionAt: recipients first cell.
  c that: 'bound case: ' , ((bound at: 3) at: 'read') , ' as rc6''s'
    is: (formOf value: [{ recipients first = recipients last. recipients first attribute: 'name'.
      recipients last attribute: 'name' }])
    equals: ((bound at: 3) at: 'answer').
  c that: 'bound case: ' , ((bound at: 4) at: 'read') , ' as rc6''s'
    is: (formOf value: [recipients collect: [:r | r = pat]])
    equals: ((bound at: 4) at: 'answer').
  c that: 'bound case: ' , ((bound at: 5) at: 'read') , ' as rc6''s'
    is: (formOf value: [{ (reader versionAt: opp) = (reader versionAt: opp).
      (reader versionAt: opp) hash = (reader versionAt: opp) hash }])
    equals: ((bound at: 5) at: 'answer')]
  ensure: [boundSpace close].
"Findings L131 and L150: a session query at a valid_at reaching the registry computed list_total, which reads the
 maintained aggregate price_total rc6 recomputes under the query's periods (through PBQueryReader), and a name
 nothing declares; rows compared by Python's repr of each row, keys sorted."
vt := answers select: [:each | (each at: 'case') = 'vt'].
c that: 'the recording holds the four vt reads' is: vt size equals: 4.
rowsRepr := [:aRows | '[' , (', ' join: (aRows asArray collect: [:row |
  '{' , (', ' join: ((PBItemMap keysOf: row) asArray asSortedCollection asArray collect: [:k |
    '''' , k , ''': ' , (row at: k) printString])) , '}'])) , ']'].
vtRows := [:aSelect :aDateOrNil |
  | tree2 |
  tree2 := Dictionary new at: 'from' put: #('extent' 'acme.vt.Holder'); at: 'select' put: aSelect; yourself.
  aDateOrNil isNil ifFalse: [tree2 at: 'valid_at' put: aDateOrNil].
  [Dictionary new at: 'repr' put: (rowsRepr value: ((session query: tree2) at: 'rows')); at: 'type' put: 'list';
    yourself]
    on: PBDBError do: [:e | e return: (Dictionary new at: 'error' put: (PBAgentRead rc6Kind: e);
      at: 'text' put: e messageText; yourself)]].
vtSpace := PBObjectSpace storage: (PBFileStorage path: tree , '/out/vt').
[db := vtSpace openDatabase: 'db'.
  session := (db snapshotAt: db history first) semanticSession.
  { nil. CalendarDate year: 2026 month: 7 day: 1. CalendarDate year: 2026 month: 10 day: 1 }
    with: (vt first: 3) do: [:date :each |
      c that: 'vt case: ' , (each at: 'read') , ' as rc6''s'
        is: (vtRows value: #('list_total' 'list.price_total') value: date) equals: (each at: 'answer')].
  c that: 'vt case: ' , ((vt at: 4) at: 'read') , ' as rc6''s'
    is: (vtRows value: #('nosuch') value: (CalendarDate year: 2026 month: 7 day: 1)) equals: ((vt at: 4) at: 'answer')]
  ensure: [vtSpace close]] value.
"Finding L274: the alias branch of the migrated-names read (PBResolution _migratedRead:...): a registry computed
 attribute reading a name a rename turned into an alias, on a record that holds nothing under its storage key,
 reads the current name (rc6's getattr(record, current)); and on one that holds it, the stored value."
alias := answers select: [:each | (each at: 'case') = 'alias'].
c that: 'the recording holds the six alias reads' is: alias size equals: 6.
aliasSpace := PBObjectSpace storage: (PBFileStorage path: tree , '/out/alias').
[db := aliasSpace openDatabase: 'erp'.
  reader := PBEntityReader on: (db snapshotAt: db history first) semanticSession.
  aliasCells := json parse: (FileReference path: tree , '/out/alias_cells.json') contents.
  alias do: [:each |
    | parts |
    parts := (each at: 'read') subStrings: ' '.
    c that: 'alias case: ' , (each at: 'read') , ' as rc6''s'
      is: (formOf value: [reader attribute: parts last of: (reader versionAt: (aliasCells at: parts first))])
      equals: (each at: 'answer')]]
  ensure: [aliasSpace close].
"The recording directory, a mktemp -d tree, is left in place (final fix wave: no deletion until the cleanup with
 the maintainer)."

c report displayNl.
