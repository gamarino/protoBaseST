"EXPECT: rc6 canonical written ok (24 checks)"
"The canonical form of the semantic catalog protoBaseST's installs write (plan phase 5, Task 8; Review Focus 2;
 proto_db v2.0.0rc6 catalog/model.py canonical_form :687-746, semantic/store.py merged_model :107, model.py to_atoms
 :468). For each install sequence below, protoBaseST installs the modules into a new space, one transaction per
 name, and four canonical forms are compared byte for byte:

   written     PBCatalogModel canonicalBytes: of the __semanticCatalog protoBaseST wrote, read back
               (PBCatalogModel fromAtoms:)
   stored      rc6's canonical_form of the same record, read by rc6 (catalog.model.from_atoms)
   recomposed  rc6's canonical_form of the catalog recomposed from its stored Module items and statements (the
               composition tests/interop/py_recompose_catalog.py checks)
   rc6         rc6's canonical_form of the catalog rc6 itself writes for the same install sequence, into a space of
               its own (rc6's install_module and modules)

 The sequences: the kit's modules (docs/kit/semantic acme_sales, acme_delivery) and the ERP modules of the tutorial
 (erp_model, erp_crm) with the kit's, each set installed in two orders; and the gate modules
 (tests/fixtures/modules/gate_fixtures.st, rc6_gate_fixtures.py on rc6's side; fix round 1), whose catalog holds a
 relationship key a module of this revision states (keys_enforced), structural invariants (invariants_enforced) on an
 entity and on a relationship, an identified relationship and a period, in two orders. The rc6 side is
 tests/interop/py_rc6_canonical_written.py, run with the rc6 venv (tests/interop/env_rc6.sh): without it the test
 skips. The spaces are written under a new mktemp -d under $WORK/scratch when WORK is set, else under
 ../interop/out; they are kept."
Import from: 'protobase'.
Import from: 'protobase/modules/erp_crm'.
Import from: 'protobase/modules/acme_sales'.
Import from: 'protobase/modules/acme_delivery'.
Import from: '../fixtures/modules/gate_fixtures'.

| checks failures scratch work sequences python hexOf compare |
(OSProcess run: 'bash' arguments: #('../interop/env_rc6.sh')) exitCode = 77 ifTrue: [
  'SKIP: the rc6 venv is missing (run tests/interop/setup_venv_rc6.sh)' displayNl.
  ^ nil].
checks := 0.
failures := OrderedCollection new.
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
work := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/canonical-written.XXXXXX' }) output trimSeparators.

"The lines rc6's side prints (py_rc6_canonical_written.py anArguments), label -> hex; a failure when it fails."
python := [:anArguments | | run out |
  run := OSProcess run: 'bash' arguments: { '-c'.
    'source ../interop/env_rc6.sh && cd ../interop && PYTHONPATH="$PYTHONPATH_RC6:$PWD/.venv-rc6/protobase:$PWD/.venv-rc6/protobase/examples/tutorial" "$PY_RC6" py_rc6_canonical_written.py "$@"'.
    'rc6' } , anArguments.
  out := Dictionary new.
  run exitCode = 0
    ifTrue: [(run output lines reject: [:l | l trimSeparators isEmpty]) do: [:line | | i |
      i := line indexOf: $ .
      out at: (line copyFrom: 1 to: i - 1) put: (line copyFrom: i + 1 to: line size) trimSeparators]]
    ifFalse: [failures add: 'rc6 ' , anArguments first , ' failed: ' , run output , run errorOutput].
  out].
hexOf := [:aBytes | aBytes hex asLowercase].
compare := [:what :expected :actual |
  checks := checks + 1.
  expected = actual ifFalse: [
    failures add: what , ': ' , (actual ifNil: ['nothing']) size printString , ' hex digits, expected '
      , (expected ifNil: ['nothing']) size printString]].

sequences := {
  'kit-sales-first' -> #('acme_sales' 'acme_delivery').
  'kit-delivery-only' -> #('acme_delivery').
  'erp-model-first' -> #('erp_model' 'erp_crm' 'acme_sales' 'acme_delivery').
  'erp-kit-first' -> #('acme_delivery' 'erp_crm' 'erp_model').
  'gate-key-first' -> #('gate_base' 'gate_keyed' 'gate_bond_rule' 'gate_counted' 'gate_period').
  'gate-rules-first' -> #('gate_period' 'gate_counted' 'gate_bond_rule' 'gate_keyed') }.

sequences do: [:sequence | | dir space db written answer rc6 |
  dir := work , '/' , sequence key.
  space := PBObjectSpace storage: (PBFileStorage path: dir).
  [db := space newDatabase: 'db'.
   sequence value do: [:name | db run: [:tr | tr installModule: name]].
   written := [hexOf value: (PBCatalogModel canonicalBytes: (PBCatalogModel fromAtoms: (db snapshotAt: db history first)))]
     on: Error do: [:e | failures add: sequence key , ': protoBaseST refused: ' , e messageText. e return: nil]]
    ensure: [space close].
  answer := python value: { 'read'. dir }.
  rc6 := python value: { 'install'. work , '/' , sequence key , '-rc6' } , sequence value.
  compare value: sequence key , ': rc6 reads the catalog protoBaseST wrote as written' value: written value: (answer at: 'stored' ifAbsent: [nil]).
  compare value: sequence key , ': the catalog is rc6''s recomposition of its modules' value: written value: (answer at: 'recomposed' ifAbsent: [nil]).
  compare value: sequence key , ': the catalog is the one rc6 writes for the same installs' value: written value: (rc6 at: 'rc6' ifAbsent: [nil]).
  checks := checks + 1.
  (written notNil and: [written size > 2]) ifFalse: [failures add: sequence key , ': no catalog written']].

failures isEmpty
  ifTrue: [('rc6 canonical written ok (' , checks printString , ' checks)') displayNl]
  ifFalse: [failures do: [:each | ('FAIL: ' , each) displayNl].
    ('rc6 canonical written FAILED (' , failures size printString , ' of ' , checks printString , ')') displayNl].
