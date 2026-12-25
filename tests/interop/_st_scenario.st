"_st_scenario.st: protoBaseST's side of the concurrency scenarios across runtimes (phase 4, Task 18; rc6 spec R60
 and R61), run by concurrency_scenarios_crossed.sh and by py_scenario.py.

  protost _st_scenario.st a <scenario> <dir>   transaction A, the side that commits second (every scenario's order
                                                is B then A): opens A and runs its operations; runs proto_db's B to
                                                completion ($PY py_scenario.py b), then rc6's state of the space
                                                after that first commit ($PY py_scenario.py state), then commits A.
                                                Prints what py_scenario.py a prints: 'B=<outcome>', 'A=committed'
                                                or 'A=conflict', 'unit=<the exact JSON text of PBConflictError >>
                                                unit asDictionary>' and 'database=<name>', then 'after_first=<state>'
  protost _st_scenario.st b <scenario> <dir>   transaction B, one shot: opens B, runs its operations, commits;
                                                prints 'B=committed', or signals the error (a non-zero exit)

 The space must exist (py_scenario.py setup: rc6 built it). The scenario is read by name from $SCENARIOS_FILE; its
 operations run through ScenarioOps run:in: (tests/conformance/_scenario_ops.st, the port of rc6's run_op that
 concurrency_scenarios.st runs), imported through $STPATH (<repo>/src), so the script runs from any working
 directory. Checking the outcome is py_scenario.py check's work, with rc6's notation."
Import from: 'protobase'.
Import from: '../tests/conformance/_scenario_ops'.

| json args mode name dir scenario space db t py script first after outcome run |
json := (Import from: 'json') JSON.
args := Smalltalk arguments asArray.
args size = 3 ifFalse: [^ Error signal: '_st_scenario.st: usage: a|b <scenario> <dir>'].
mode := args at: 1.
name := args at: 2.
dir := args at: 3.
(#('a' 'b') includes: mode) ifFalse: [^ Error signal: '_st_scenario.st: unknown mode ' , mode printString].
scenario := ((json parse: (Smalltalk getenv: 'SCENARIOS_FILE') asFileReference contents) at: 'scenarios')
  detect: [:s | (s at: 'name') = name]
  ifNone: [^ Error signal: '_st_scenario.st: no scenario ' , name printString].
space := PBObjectSpace storage: (PBFileStorage path: dir).
db := space openDatabase: 'db'.
t := db newTransaction.
(scenario at: mode) do: [:op | ScenarioOps run: op in: t].
mode = 'b' ifTrue: [
  t commit.
  'B=committed' displayNl].
mode = 'a' ifTrue: [
  py := Smalltalk getenv: 'PY'.
  script := (ScenarioOps repo / 'tests' / 'interop' / 'py_scenario.py') pathString.
  run := OSProcess run: py arguments: { script. 'b'. name. dir }.
  first := run output trimBoth.
  (run exitCode = 0 and: [first = 'B=committed']) ifFalse: [
    ^ Error signal: 'proto_db''s B did not commit (exit ' , run exitCode printString , '): ' , first , ' ' , run errorOutput].
  run := OSProcess run: py arguments: { script. 'state'. dir }.
  after := run output trimBoth.
  run exitCode = 0 ifFalse: [
    ^ Error signal: 'rc6''s state failed (exit ' , run exitCode printString , '): ' , after , ' ' , run errorOutput].
  outcome := [t commit. nil] on: PBConflictError do: [:e | e return: e].
  first displayNl.
  outcome isNil
    ifTrue: ['A=committed' displayNl]
    ifFalse: [
      'A=conflict' displayNl.
      ('unit=' , (ScenarioOps text: outcome unit asDictionary)) displayNl.
      ('database=' , outcome database asString) displayNl].
  ('after_first=' , after) displayNl].
space close.
