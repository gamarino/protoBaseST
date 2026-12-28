"EXPECT: ok 6"
"A space protoBaseST writes with commit reports, write reports, an audit, rule statements and a verified query, read
 by proto_db v2.0.0rc6 (phase 5, Task 12; the global constraint that every write test's space is verified and read
 back by rc6, as statement_writes_to_py.st does for Task 13).

 protoBaseST writes the database 'erp' (the tutorial's erp_model, then erp_rules, whose amount_cap is warned and
 positive_amount audited; both have a Smalltalk version the replay driver of st_semantic_to_py.sh loads, and rc6
 imports both from the tutorial): a user, a contact and two opportunities; a write that violates both rules (a commit report of
 two rules, two write reports); an audit of positive_amount (its report in __semanticReports, its write report
 cleared); a rule_exception for the first opportunity and a rule_level, proposed then accepted; a verified query whose
 value's keys and parameters are given out of code-point order (the FrozenDict key-order probe); then a write that
 violates amount_cap again (the last version holds a commit report). Then:
   1. st_semantic_to_py.sh --written: rc6's verifier accepts the space and its dump equals protoBaseST's, rc6's
      sweeps of every database are answered alike by protoBaseST, and rc6 recomposes every version's
      __semanticCatalog to the stored bytes;
   2. rc6 reads __commitReport, __semanticReports and __semanticWriteReports of every version
      (py_rc6_report_roots.py: commit_report, reports, write_reports) as protoBaseST reads them;
   3. the key order of the verified query's value: rc6 reads the stored keys in the order protoBaseST reads them,
      and that order is the one rc6's own write of the same value stores (py_rc6_report_roots.py --own-order: rc6's
      FrozenDict keeps insertion order)."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_entitycases'.
Import from: 'protobase/modules/erp_model'.
Import from: 'protobase/modules/erp_rules'.

| c scratch tree space db ann world mine crossed tutorial read rc6 own plain orders history |
c := Check new.
(OSProcess run: 'bash' arguments: #('../interop/env_rc6.sh')) exitCode = 77 ifTrue: [
  'SKIP: the rc6 interop venv is missing (run tests/interop/setup_venv_rc6.sh); 6 checks not run' displayNl.
  Smalltalk exit: 0].
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/rules-reports-to-py.XXXXXX' }) output trimSeparators.
ann := PBAttribution agent: 'ann'.
"The tutorial's modules, imported by rc6 by their bare names (erp_rules imports erp_model)."
tutorial := (FileReference path: '../interop/.venv-rc6/protobase/examples/tutorial') fullName.
"A report or a table of reports as JSON reads it."
plain := nil.
plain := [:v |
  (v isClassObject not and: [(v isKindOf: PBItemMap) or: [(v isKindOf: PBFrozenDict) or: [v isKindOf: Dictionary]]])
    ifTrue: [| d | d := Dictionary new. (PBItemMap keysOf: v) do: [:k | d at: k put: (plain value: (v at: k))]. d]
    ifFalse: [(v isClassObject not and: [v isString not and: [(v isKindOf: _PBSequence) or: [(v isKindOf: Array) or: [v isKindOf: OrderedCollection]]]])
      ifTrue: [v asArray collect: [:e | plain value: e]]
      ifFalse: [v]]].
space := PBObjectSpace storage: (PBFileStorage path: tree , '/written').
[db := space newDatabase: 'erp'.
 db run: [:t | t installModule: 'erp_model'].
 db run: [:t | t installModule: 'erp_rules'].
 world := db run: [:t | | s u p |
   s := t semanticSession.
   u := s create: 'erp.User' with: { 'login' -> 'ann'. 'name' -> 'Ann' }.
   p := s create: 'erp.Person' with: { 'name' -> 'Bob' }.
   { s create: 'erp.Opportunity' with: { 'number' -> 1. 'title' -> 'Big'. 'amount' -> (Decimal fromString: '1000'). 'owner' -> u. 'contact' -> p }.
     s create: 'erp.Opportunity' with: { 'number' -> 2. 'title' -> 'Small'. 'amount' -> (Decimal fromString: '10'). 'owner' -> u. 'contact' -> p } }
   collect: [:v | v entity]] attributedTo: ann.
 db run: [:t | | s |
   s := t semanticSession.
   s update: world first with: { 'amount' -> (Decimal fromString: '90000') }.
   s update: world last with: { 'amount' -> (Decimal fromString: '0') }] attributedTo: ann.
 db run: [:t | t semanticSession audit: 'erp.Opportunity.positive_amount'] attributedTo: ann.
 db run: [:t | | s value |
   s := t semanticSession.
   value := PBItemMap new.
   value at: 'tree' put: (PBItemMap new
       at: 'from' put: #('extent' 'erp.Opportunity');
       at: 'where' put: #('and' #('>' #('attr' 'amount') #('param' 'zeta')) #('==' #('attr' 'title') #('param' 'alpha')));
       at: 'aggregate' put: #('count'); yourself);
     at: 'question' put: 'How many opportunities of a title are above an amount?';
     at: 'parameters' put: (PBItemMap new at: 'zeta' put: 'decimal'; at: 'alpha' put: 'str'; yourself).
   s propose: 'rule_exception' about: 'erp.Opportunity.amount_cap' value: { world first name. 'board approval 2026-11' }.
   s propose: 'rule_level' about: 'erp.Opportunity.positive_amount' value: 'warned'.
   s propose: 'verified_query' about: 'erp.Opportunity' value: value] attributedTo: ann.
 db run: [:t | | s |
   s := t semanticSession.
   ((s statementsAbout: nil kind: nil status: 'proposed') asArray
     select: [:i | #('rule_exception' 'rule_level') includes: (i at: 'kind')]) do: [:i | s accept: (i at: 'id')]] attributedTo: ann.
 db run: [:t | t semanticSession update: world last with: { 'amount' -> (Decimal fromString: '70000') }]
   attributedTo: ann.
 "What protoBaseST reads of its own space: the three report roots of every version, oldest first, and the key orders
  of the stored verified query."
 history := db history asArray reverse.
 mine := history collect: [:entry | | s |
   s := (db snapshotAt: entry) semanticSession.
   Dictionary new
     at: 'version' put: entry version;
     at: 'commit_report' put: (plain value: s commitReport);
     at: 'reports' put: (plain value: s reports);
     at: 'write_reports' put: (plain value: s writeReports); yourself].
 orders := db run: [:t | ((t semanticSession statementsAbout: nil kind: 'verified_query' status: nil) asArray collect: [:i |
   { (PBItemMap keysOf: (i at: 'value')) asArray. (PBItemMap keysOf: ((i at: 'value') at: 'parameters')) asArray }])]]
  ensure: [space close].

c that: 'protoBaseST wrote the reports: the commit that violated two rules reports both, the audit stored, the last commit reports amount_cap for the second opportunity alone'
  is: { ((mine at: 5) at: 'commit_report') collect: [:r | r at: 'rule'].
    ((mine at: 6) at: 'reports') keys asSortedCollection asArray.
    ((mine last) at: 'commit_report') collect: [:r | r at: 'violators'] }
  equals: { #('erp.Opportunity.amount_cap' 'erp.Opportunity.positive_amount'). #('erp.Opportunity.positive_amount').
    { { world last name } } }.

"1. rc6's verifier, the dumps, rc6's sweeps and the recomposition."
crossed := OSProcess run: 'bash' arguments: { '-c'. 'PYTHONPATH="$1" bash ../interop/st_semantic_to_py.sh --written "$2" rules-reports'.
  'crossed'. tutorial. tree , '/written' }.
crossed exitCode = 0 ifFalse: [crossed output displayNl].
c that: 'st_semantic_to_py.sh --written over the space the report writes made: rc6''s verifier, identical dumps, rc6''s sweeps answered alike, every catalog recomposed'
  is: { crossed exitCode. (crossed output lines select: [:l | l beginsWith: 'ok: check']) size } equals: #(0 3).

"2. rc6 reads the report roots of every version."
read := OSProcess run: 'bash' arguments: { '-c'.
  'source ../interop/env_rc6.sh && PYTHONPATH="$PYTHONPATH_RC6:$1" PYTHONDONTWRITEBYTECODE=1 "$PY_RC6" ../interop/py_rc6_report_roots.py "$2"'.
  'roots'. tutorial. tree , '/written' }.
read exitCode = 0 ifFalse: [read errorOutput displayNl].
rc6 := ((read output lines select: [:l | l beginsWith: '{']) collect: [:l | (Import from: 'json') JSON parse: l]) asArray.
rc6 := rc6 detect: [:d | (d at: 'database') = 'erp'] ifNone: [nil].
c that: 'rc6 reads __commitReport (commit_report), __semanticReports (reports) and __semanticWriteReports (write_reports) of every version as protoBaseST reads them'
  is: (EntityCases canonical: (rc6 ifNotNil: [:r | r at: 'history'])) equals: (EntityCases canonical: mine).
c that: 'the last version holds a commit report (amount_cap), the audit report of positive_amount and one write report (the audit cleared positive_amount''s; the last write replaced amount_cap''s), as rc6 reads them'
  is: (rc6 ifNotNil: [:r | | last | last := (r at: 'history') last.
    { (last at: 'commit_report') size. (last at: 'reports') size. (last at: 'write_reports') size }])
  equals: #(1 1 1).

"3. The key order of the verified query's value (rc6's FrozenDict keeps insertion order; protoBaseST's PBFrozenDict)."
own := OSProcess run: 'bash' arguments: { '-c'.
  'source ../interop/env_rc6.sh && PYTHONPATH="$PYTHONPATH_RC6:$1" PYTHONDONTWRITEBYTECODE=1 "$PY_RC6" ../interop/py_rc6_report_roots.py --own-order'.
  'own'. tutorial }.
c that: 'rc6 reads the stored verified query''s keys and parameter names in the order protoBaseST reads them'
  is: (EntityCases canonical: (rc6 ifNotNil: [:r | (r at: 'verified') collect: [:row | row allButFirst]]))
  equals: (EntityCases canonical: orders).
c that: 'that order is the one rc6''s own write of the same value stores (FrozenDict key order, given out of code-point order)'
  is: (EntityCases canonical: orders)
  equals: (EntityCases canonical: (((Import from: 'json') JSON parse: own output trimSeparators) at: 'verified')).
c report displayNl.
