"EXPECT: concurrency scenarios standalone: ran 91, pending 0, n/a 5 of 96"
"proto_db v2.0.0rc6's concurrency scenarios run in protoBaseST (phase 4, Task 3; rc6 spec R60 and R62; the
 plan's P4-11). The scenarios are rc6's data, vendored by fetch_concurrency_scenarios.sh into
 vectors-concurrency/ and pinned there (96 scenarios over 37 rows, SHA256SUMS); the interpreter is
 _scenario_ops.st, a port of rc6's tests/conformance/test_concurrency_scenarios.py.

 Usage: protost concurrency_scenarios.st [--mode standalone|group|cluster] [--pending <file>] [--verbose]
 The runner runs it with no arguments: the standalone mode and concurrency_scenarios_pending.tsv;
 concurrency_scenarios_group.sh runs the group mode (GroupModeSpace, _scenario_ops.st: every commit of a
 scenario is the second entry of its round, validated by the diff R0 -> R1), and concurrency_scenarios_cluster.sh
 the cluster mode (phase 4, Task 20; ScenarioCluster, _scenario_ops.st: three in-process nodes over one
 directory, on a frozen clock, the scenario on n0; after the scenario, n0's coordinator must have run no
 recovery round since the base was seeded, rc6 test_concurrency_scenarios.py:262-284).

 Before any scenario runs:
   - the vendored files match their SHA256SUMS, and the counts are the pinned ones;
   - every table row has a scenario and every scenario a known row, and the names are unique (rc6
     test_every_table_row_has_a_scenario :237);
   - the port of rc6's _text gives rc6's own text of every expected state, and of every probe
     (vectors-concurrency/state_texts.tsv, pre-flight F11).

 Each scenario runs on a new space with the database 'db' (rc6 new_database_once): its base is seeded in one
 transaction; A and B are opened on it; A's operations run, then B's; the two commit in the scenario's order.
 When a conflict is expected, the second commit must signal PBConflictError, whose unit (PBConflictError >>
 unit asDictionary) holds the expected fields (compared as exact JSON text, stricter than rc6's ==: 10 is not 10.0, P4-93), whose
 database is 'db', and the state after it must be the first commit's, as exact text. When a state is
 expected, the final state must be it, as exact text. An operation or a selector protoBaseST does not
 understand yet (keyAtPosition:, positionOf:, ...), and any error, makes the scenario
 fail; it never stops the run (pre-flight F12).

 concurrency_scenarios_pending.tsv lists, per mode, every scenario that does not pass: '<mode> <TAB> <name>
 <TAB> <task> <TAB> <reason>' (pre-flight F13); the task 'n/a' marks the five scenarios that need a
 RepeatedKeysDictionary written, which protoBaseST keeps read only (P4-10, R58): they do not run, and they are
 exactly the scenarios whose base holds one. The list is exact: a listed scenario that passes fails the run,
 and so does a failing scenario that is not listed. The last line is 'concurrency scenarios <mode>: ran N,
 pending P, n/a A of 96', or 'failed'.

 The spaces are made under the system's temporary directory, one directory per run, and are not removed
 (the phase's rule: no deletions; the end-of-phase cleanup lists them)."
Import from: 'protobase'.
Import from: '_scenario_ops'.

| check args mode pendingPath verbose here dir sums scenarios rows names problems texts json pending notApplicable
  ran failing passingListed failingUnlisted base n |
json := (Import from: 'json') JSON.
problems := OrderedCollection new.
args := Smalltalk arguments asArray.
mode := 'standalone'.
pendingPath := nil.
verbose := false.
n := 1.
[n <= args size] whileTrue: [ | a |
  a := args at: n.
  a = '--mode'
    ifTrue: [mode := args at: n + 1. n := n + 2]
    ifFalse: [
      a = '--pending'
        ifTrue: [pendingPath := args at: n + 1. n := n + 2]
        ifFalse: [
          a = '--verbose'
            ifTrue: [verbose := true. n := n + 1]
            ifFalse: [Error signal: 'concurrency_scenarios: unknown argument ' , a printString]]]].
(#('standalone' 'group' 'cluster') includes: mode) ifFalse: [
  Error signal: 'concurrency_scenarios: unknown mode ' , mode printString].

"The files are found from this file's directory (the runner's working directory) or from $STPATH's repo."
here := ScenarioOps repo / 'tests' / 'conformance'.
dir := here / 'vectors-concurrency'.
pendingPath isNil ifTrue: [pendingPath := (here / 'concurrency_scenarios_pending.tsv') pathString].

"--- the vendored files, their digests and counts ---"
"The scenarios are vendored twice, on purpose (final review M18): rc6/concurrency_scenarios.json is a file of the
 rc6 manifest's whole vendoring (pinned with the manifest), vectors-concurrency/scenarios.json the copy pinned with
 rc6's state texts (SHA256SUMS). They must stay byte-identical."
(here / 'rc6' / 'concurrency_scenarios.json') exists ifTrue: [
  (here / 'rc6' / 'concurrency_scenarios.json') binaryContents = (dir / 'scenarios.json') binaryContents ifFalse: [
    problems add: 'vectors-concurrency/scenarios.json differs from the rc6 manifest''s rc6/concurrency_scenarios.json']].
sums := (dir / 'SHA256SUMS') contents lines reject: [:l | l isEmpty].
sums size = 2 ifFalse: [problems add: 'SHA256SUMS lists ' , sums size printString , ' files, not 2'].
sums do: [:line | | digest file |
  digest := line copyFrom: 1 to: 64.
  file := line copyFrom: 67 to: line size.
  (dir / file) binaryContents sha256 hex asLowercase = digest ifFalse: [
    problems add: file , ' does not match its SHA-256 in SHA256SUMS']].
(sums anySatisfy: [:l | l = '62cf5a12776ff5ed0ee024a84f4f725cdb84b0e97f1c81cb50d3725ba6dacd33  scenarios.json'])
  ifFalse: [problems add: 'scenarios.json is not pinned at the digest fetch_concurrency_scenarios.sh pins'].
(sums anySatisfy: [:l | l = '4b8f86df2ae32843319f93073eff8288706556bfad4a5759c39a7bab0dbd26e7  state_texts.tsv'])
  ifFalse: [problems add: 'state_texts.tsv is not pinned at the digest fetch_concurrency_scenarios.sh pins'].
scenarios := json parse: (dir / 'scenarios.json') contents.
rows := scenarios at: 'rows'.
scenarios := scenarios at: 'scenarios'.
scenarios size = 96 ifFalse: [problems add: scenarios size printString , ' scenarios, not 96'].
rows size = 37 ifFalse: [problems add: rows size printString , ' rows, not 37'].

"--- every table row has a scenario (rc6 :237) ---"
(scenarios reject: [:s | rows includes: (s at: 'row')]) do: [:s |
  problems add: (s at: 'name') , ': a row the table does not hold, ' , (s at: 'row')].
(rows reject: [:r | scenarios anySatisfy: [:s | (s at: 'row') = r]]) do: [:r |
  problems add: 'the row ' , r , ' has no scenario'].
names := scenarios collect: [:s | s at: 'name'].
names asSet size = names size ifFalse: [problems add: 'two scenarios share a name'].
"The label of the ported check (tests/unit/preconditions_checklist.tsv): a problem above fails the run below."
check := [:label | verbose ifTrue: [(label , (problems isEmpty ifTrue: [': ok'] ifFalse: [': failed'])) displayNl]].
check value: 'rc6 test_every_table_row_has_a_scenario: every row has a scenario, every scenario a row of the table, the names unique'.

"--- the port of _text against rc6's texts (pre-flight F11) ---"
texts := ((dir / 'state_texts.tsv') contents lines reject: [:l | l isEmpty]) collect: [:l | l subStrings: (String with: Character tab)].
(texts select: [:t | (t at: 1) = 'state']) size = 40 ifFalse: [problems add: 'state_texts.tsv: not 40 state texts'].
(texts select: [:t | (t at: 1) = 'probe']) size = 10 ifFalse: [problems add: 'state_texts.tsv: not 10 probes'].
(scenarios select: [:s | (s at: 'expect') includesKey: 'state']) do: [:s |
  (texts anySatisfy: [:t | (t at: 1) = 'state' and: [(t at: 2) = (s at: 'name')]]) ifFalse: [
    problems add: (s at: 'name') , ': no rc6 text of its state']].
texts do: [:t | | value wanted got |
  wanted := t at: 3.
  value := (t at: 1) = 'state'
    ifTrue: [((scenarios detect: [:s | (s at: 'name') = (t at: 2)]) at: 'expect') at: 'state']
    ifFalse: [json parse: wanted].
  got := [ScenarioOps text: value] on: Error do: [:e | e return: 'an error: ' , e messageText].
  got = wanted ifFalse: [problems add: 'the text of ' , (t at: 1) , ' ' , (t at: 2) , ' is ' , got , ', rc6 writes ' , wanted]].
problems isEmpty ifFalse: [
  problems do: [:p | ('FAIL ' , p) displayNl].
  'failed' displayNl.
  Smalltalk exit: 1].

"--- the pending list of this mode ---"
pending := Dictionary new.
((pendingPath asFileReference contents lines reject: [:l | l isEmpty or: [l beginsWith: '#']])
    collect: [:l | l subStrings: (String with: Character tab)]) do: [:row |
  row size = 4 ifFalse: [problems add: 'a pending row without four columns: ' , (Character space join: row)].
  (row size = 4 and: [(#('standalone' 'group' 'cluster') includes: (row at: 1)) not]) ifTrue: [
    problems add: 'a pending row of an unknown mode: ' , (row at: 1)].
  (row size = 4 and: [(row at: 1) = mode]) ifTrue: [
    (names includes: (row at: 2)) ifFalse: [problems add: 'a pending row names no scenario: ' , (row at: 2)].
    (pending includesKey: (row at: 2)) ifTrue: [problems add: 'two pending rows for ' , (row at: 2)].
    (((row at: 3) = 'n/a') or: [(row at: 3) allSatisfy: [:c | c isDigit]]) ifFalse: [
      problems add: (row at: 2) , ': the task is a task number or n/a, not ' , (row at: 3)].
    (row at: 4) size < 10 ifTrue: [problems add: (row at: 2) , ': a reason of at least ten characters'].
    pending at: (row at: 2) put: row]].
notApplicable := (scenarios select: [:s | ((pending at: (s at: 'name') ifAbsent: [#('' '' '' '')]) at: 3) = 'n/a'])
  collect: [:s | s at: 'name'].
"P4-10, pinned by count: the n/a rows are exactly the five scenarios that need a RepeatedKeysDictionary written."
((scenarios select: [:s | ScenarioOps writesRepeatedKeys: s]) collect: [:s | s at: 'name']) asSet = notApplicable asSet
  ifFalse: [problems add: 'the n/a rows are not the scenarios that write a RepeatedKeysDictionary'].
notApplicable size = 5 ifFalse: [problems add: notApplicable size printString , ' n/a rows, not the 5 of P4-10'].

"--- the scenarios ---"
"The scenario spaces go under $WORK/scratch when WORK is set (the phase workspace), else under tests/conformance/out
 (the scratch convention of tests/interop, applied to this directory: final review M6), in a directory new to this
 run (the mode, the pid and the microsecond clock), refused if it exists. It is kept (the end-of-phase cleanup lists
 the roots)."
base := ((Smalltalk getenv: 'WORK') ifNil: [''] ifNotNil: [:w | w]) isEmpty
  ifTrue: [here / 'out']
  ifFalse: [(Smalltalk getenv: 'WORK') asFileReference / 'scratch'].
base := base / ('concurrency-scenarios-' , mode , '-' , Smalltalk pid printString , '-' , Time microsecondClockValue printString).
base exists ifTrue: [('FAIL the scenario directory ' , base pathString , ' exists already') displayNl. Smalltalk exit: 1].
base ensureCreateDirectory.
ran := 0.
failing := OrderedCollection new.
passingListed := OrderedCollection new.
failingUnlisted := OrderedCollection new.
scenarios do: [:s | | name outcome |
  name := s at: 'name'.
  (notApplicable includes: name) ifFalse: [
    ran := ran + 1.
    "In the cluster mode each name goes to stderr before its scenario runs, so a run its shell bounds names the
     scenario it stopped in (final review M7.2; the frozen clock freezes the request waits too)."
    mode = 'cluster' ifTrue: [[Stdio stderr nextPutAll: 'cluster scenario: ' , name; lf; flush] on: Error do: [:e | nil]].
    outcome := (ScenarioRun new mode: mode; yourself) runScenario: s in: base / name.
    verbose ifTrue: [(name , ': ' , (outcome isNil ifTrue: ['passes'] ifFalse: [outcome])) displayNl].
    outcome isNil
      ifTrue: [(pending includesKey: name) ifTrue: [passingListed add: name]]
      ifFalse: [
        failing add: name.
        (pending includesKey: name) ifFalse: [failingUnlisted add: name , ': ' , outcome]]]].
passingListed do: [:each | problems add: each , ' passes but is listed as pending (remove its row)'].
failingUnlisted do: [:each | problems add: 'not listed as pending, fails: ' , each].
"The label of the ported check of the mode run (tests/unit/preconditions_checklist.tsv names the cluster run's)."
check value: 'rc6 test_concurrency_scenarios: every scenario of the mode this run names (standalone: concurrency_scenarios.st; group: concurrency_scenarios_group.sh; cluster: concurrency_scenarios_cluster.sh)'.
problems isEmpty ifFalse: [
  problems do: [:p | ('FAIL ' , p) displayNl].
  'failed' displayNl.
  Smalltalk exit: 1].
('concurrency scenarios ' , mode , ': ran ' , ran printString , ', pending ' , failing size printString
  , ', n/a ' , notApplicable size printString , ' of ' , scenarios size printString) displayNl.
