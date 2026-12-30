"EXPECT: ok 4"
"Two concurrent semantic writes on one rule, committed in either order, each step compared with rc6's in the
 standalone, group and cluster modes (phase 5 fix wave, closing round, re-review R7; ledger lines 308 and 311;
 tests/fixtures/rule_report_cases.json, group task12_commit_orders; see _task12modes.st).

 Ledger 308: a rule exception accepted (transaction a) while an audit of its rule runs (transaction b), both begun
 over the same version. rc6 commits both in either order, and the audit reports the exceptions of the version it
 read (exempted 0, the widget a violator): the audit reads the exceptions in force at its start, and rc6 records no
 precondition on them (rules.py audit; _add_audit_report writes __semanticReports only). The history is serializable
 with the audit first whatever the commit order, which is why the serial model of the semantic history families
 (which judges commit order) has no case of it (docs/not-done.md).

 Ledger 311: a rule level cannot be structural in rc6 (statements.py:287-290 refuses a rule_level or rule_exception
 on an enforced rule; catalog/model.py:55 RULE_LEVELS is described, warned, audited; the crossed case
 a_structural_rule_admits_no_exception_and_no_level, rules_reports.st). The strictest level a statement can give,
 audited, is accepted (a) while an update (b) raises a customer's credit limit past that rule: when the level commits
 first the update conflicts on __semanticCatalog, as the described level of the rule_level_write family does; when
 the update commits first both commit, and the write report read after both names bob (the commit report of the
 update, version 5)."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_task12modes'.

| c scratch tree group theirs result commits |
c := Check new.
(OSProcess run: 'bash' arguments: #('../interop/env_rc6.sh')) exitCode = 77 ifTrue: [
  'SKIP: the rc6 interop venv is missing (run tests/interop/setup_venv_rc6.sh); 4 checks not run' displayNl.
  Smalltalk exit: 0].
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/rules-commit-orders.XXXXXX' }) output trimSeparators.
group := 'task12_commit_orders'.
"What rc6 answers at the two concurrent commits of each case (steps 17 and 18): 'committed' or the refused root."
theirs := EntityCases rc6: Task12Modes cases group: group.
commits := theirs isNil ifTrue: [#()] ifFalse: [(theirs collect: [:x | (((x at: 2) copyFrom: 17 to: 18) collect: [:text | | outcome |
  outcome := EntityCases json parse: text.
  (outcome includesKey: 'answer') ifTrue: [outcome at: 'answer'] ifFalse: [(outcome at: 'unit') at: 'root']]) asArray]) asArray].
c that: 'rc6 commits the exception accept and the audit of its rule in either order; an audited level committed first conflicts a concurrent update, and commits after it'
  is: commits equals: #(#('committed' 'committed') #('committed' 'committed') #('committed' '__semanticCatalog') #('committed' 'committed')).
result := Task12Modes compare: EntityCases group: group in: tree , '/standalone' where: [:case | true].
c that: 'every step of every task12_commit_orders case answers or refuses as rc6''s does [standalone]'
  is: { result first. result at: 2 } equals: #(#() 4).
result := Task12Modes compare: StampGroupCases group: group in: tree , '/group' where: [:case | true].
c that: 'every step of every task12_commit_orders case answers or refuses as rc6''s does [group]'
  is: { result first. result at: 2 } equals: #(#() 4).
result := Task12Modes compare: StampClusterCases group: group in: tree , '/cluster' where: [:case | true].
c that: 'every step of every task12_commit_orders case answers or refuses as rc6''s does [cluster]'
  is: { result first. result at: 2 } equals: #(#() 4).
c report displayNl.
