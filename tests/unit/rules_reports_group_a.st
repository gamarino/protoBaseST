"EXPECT: ok 3"
"Task 12's rule, audit and report cases (tests/fixtures/rule_report_cases.json, groups task12_rules task12_required task12_values) in the group mode, each
 step compared with rc6's (phase 5, Task 12; the standalone mode is rules_reports.st). See _task12modes.st."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_task12modes'.

| c scratch tree result |
c := Check new.
(OSProcess run: 'bash' arguments: #('../interop/env_rc6.sh')) exitCode = 77 ifTrue: [
  'SKIP: the rc6 interop venv is missing (run tests/interop/setup_venv_rc6.sh); 3 checks not run' displayNl.
  Smalltalk exit: 0].
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/rules-group-a.XXXXXX' }) output trimSeparators.
result := Task12Modes compare: StampGroupCases group: 'task12_rules' in: tree where: [:case | true].
c that: 'every step of every task12_rules case answers or refuses as rc6''s does [group]'
  is: ((result at: 2) > 0 ifTrue: [result first] ifFalse: [#('no case ran')]) equals: #().
result := Task12Modes compare: StampGroupCases group: 'task12_required' in: tree where: [:case | true].
c that: 'every step of every task12_required case answers or refuses as rc6''s does [group]'
  is: ((result at: 2) > 0 ifTrue: [result first] ifFalse: [#('no case ran')]) equals: #().
result := Task12Modes compare: StampGroupCases group: 'task12_values' in: tree where: [:case | true].
c that: 'every step of every task12_values case answers or refuses as rc6''s does [group]'
  is: ((result at: 2) > 0 ifTrue: [result first] ifFalse: [#('no case ran')]) equals: #().
c report displayNl.
