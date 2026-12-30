"EXPECT: ok 4"
"One data type name declared by two databases of one space with different supertypes (phase 5 fix wave, closing
 round, re-review R7; ledger line 244, decision P5-41 (5)). In database 'a' acme.sales.WebOrder is a subtype of
 acme.sales.Order (whose field state defaults to 'open'), in 'b' a subtype of acme.catalog.Product (no field state);
 each database holds one WebOrder record. The record of each database is then read with no session: here through
 the space's view (PBObjectSpace >> view:, which names no database), in rc6 as the record rc6's snapshot decodes,
 an instance of the process's class of the type name.

 The two answer by different rules, and this test pins both. protoBaseST's view takes the first catalog that
 describes the type in the fallback's order (PBSpaceRegistries >> fallbackDatabaseNames: the database of the most
 recent binding first, then the others by code point): both records read the state that database's type gives.
 rc6's process keeps one class per type name, the one built last (proto_db/semantic/classes.py:508-543 data_class,
 a new class whenever the bases differ, registered under the name; :546-551 data_classes; catalog_data_classes, run
 when a transaction or snapshot starts): both records read the state of the class of the database whose snapshot was
 taken last (tests/interop/py_rc6_same_name_data_types.py, run with each order). The scenario runs with both orders
 ('ab' and 'ba': the order of the writes, and in rc6 of the closing snapshots), so each rule is seen choosing each
 database. In these two orders the rules agree (the database written last is both the most recent binding and the
 one rc6 builds last); they part when a process reads the databases in another order than it last bound them. The
 record's own database decides in neither: a parity gap between databases, documented in
 docs/deviations.md (Semantic writes) and decision P5-41, and the reason a record of a data type is read through a
 transaction or a snapshot of its database (which reads that database's catalog, here as in rc6)."
Import from: 'protobase'.
Import from: '_check'.
Import from: 'protobase/modules/acme_sales'.

| c scratch supertypes runOrder mine theirs |
c := Check new.
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
supertypes := Dictionary new at: 'a' put: #('acme.sales.Order'); at: 'b' put: #('acme.catalog.Product'); yourself.
"The scenario in this revision over the databases in anOrder: { the fallback's first database. a's state. b's state.
 a's state through a snapshot of a. b's state through a snapshot of b }."
runOrder := [:anOrder | | tree space answer |
  tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/same-name.XXXXXX' }) output trimSeparators.
  space := PBObjectSpace storage: (PBFileStorage path: tree , '/space').
  [| snaps |
   anOrder do: [:ch | | name db tr s company fields web |
     name := ch asString.
     db := space newDatabase: name.
     db run: [:t | t installModule: 'acme_sales'].
     tr := db newTransactionAttributedTo: { 'agent' -> 'ann' }.
     s := tr semanticSession.
     s accept: (s proposeType: 'acme.sales.WebOrder' supertypes: (supertypes at: name) elements: #() entity: nil) reason: nil.
     tr commit.
     tr := db newTransactionAttributedTo: { 'agent' -> 'ann' }.
     s := tr semanticSession.
     company := (s create: 'acme.core.Company' with: { 'name' -> 'ACME' }) entity.
     fields := name = 'a'
       ifTrue: [| bob |
         bob := (s create: 'acme.sales.Customer' with: { 'name' -> 'Bob'. 'credit_limit' -> (Decimal fromString: '1000').
           'company' -> company }) entity.
         { 'number' -> 2. 'date' -> (PBSemanticJson fromJson: (Dictionary new at: 'date' put: '2026-01-01'; yourself) kind: 'record').
           'company' -> company. 'customer' -> bob }]
       ifFalse: [{ 'name' -> 'bolt'. 'company' -> company }].
     web := s create: 'acme.sales.WebOrder' with: fields.
     tr setRootObject: 'web' value: web entity name.
     tr commit].
   snaps := Dictionary new.
   anOrder do: [:ch | | db | db := space openDatabase: ch asString. snaps at: ch asString put: (db snapshotAt: db history first)].
   answer := { space registries fallbackDatabaseNames first } ,
     (#('a' 'b') collect: [:name | | snap |
       snap := snaps at: name.
       (space view: (snap getMutable: (snap getRootObject: 'web'))) at: 'state']) ,
     (#('a' 'b') collect: [:name | | snap |
       snap := snaps at: name.
       (snap view: (snap getMutable: (snap getRootObject: 'web'))) at: 'state'])]
    ensure: [space close].
  ('order ' , anOrder , ': ' , answer printString) displayNl.
  answer].
mine := #('ab' 'ba') collect: [:order | runOrder value: order].
c that: 'through the space, both records read the state of the type the fallback''s first database declares, in either order'
  is: (mine collect: [:answer | | expected |
    expected := answer first = 'a' ifTrue: ['open'] ifFalse: [nil].
    { (answer at: 2) = expected. (answer at: 3) = expected }]) asArray
  equals: #(#(true true) #(true true)).
c that: 'through a snapshot of its own database, each record reads the state its database''s type gives, in either order'
  is: (mine collect: [:answer | { answer at: 4. answer at: 5 }]) asArray
  equals: #(#('open' nil) #('open' nil)).
(OSProcess run: 'bash' arguments: #('../interop/env_rc6.sh')) exitCode = 77 ifTrue: [
  c report = 'ok 2' ifFalse: [c report displayNl. Smalltalk exit: 1].
  c report displayNl.
  'SKIP: the rc6 interop venv is missing (run tests/interop/setup_venv_rc6.sh); 2 checks not run' displayNl.
  Smalltalk exit: 0].
theirs := #('ab' 'ba') collect: [:order | | tree done |
  tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/same-name-rc6.XXXXXX' }) output trimSeparators.
  done := OSProcess run: 'bash' arguments: { '-c'.
    'source ../interop/env_rc6.sh && PYTHONPATH="$PYTHONPATH_RC6" PYTHONDONTWRITEBYTECODE=1 "$PY_RC6" ../interop/py_rc6_same_name_data_types.py '
      , tree , ' ' , order }.
  ('rc6 order ' , order , ': ' , done output printString) displayNl.
  { done exitCode } , ((done output lines select: [:line | line size > 3 and: [(line at: 2) = $:]]) collect: [:line | (line subStrings: ' ') last])].
c that: 'rc6 gives both records the class of the database read last: Product''s parents after ab (state None), Order''s after ba (state open)'
  is: theirs asArray equals: #(#(0 'None' 'None') #(0 'open' 'open')).
c that: 'so the record''s own database decides in neither: protoBaseST follows the fallback''s order, rc6 the order of the process''s reads'
  is: (mine collect: [:answer | (answer at: 2) = (answer at: 3)]) asArray , (theirs collect: [:x | (x at: 2) = (x at: 3)]) asArray
  equals: #(true true true true).
c report displayNl.
