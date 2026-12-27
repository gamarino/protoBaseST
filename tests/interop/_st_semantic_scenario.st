"_st_semantic_scenario.st <scenario> <directory> <space>...: the protoBaseST program of a write scenario (plan
 phase 5, Task 2; never run as a test): the Smalltalk half that st_semantic_to_py.sh runs and checks from the
 Python side. Each <space> is the name of a space the scenario writes, as proto_db v2.0.0rc6's recording names it
 (tests/interop/py_rc6_semantic_writes.py: mem-<n>, file-<n>, or space for the kit demo); <directory>/<space> is
 where this program writes it.

 The scenarios are the recorder's (py_rc6_semantic_writes.py --list): one per tutorial chapter whose code writes the
 semantic layer (09 to 13a of examples/tutorial/semantic of proto_db v2.0.0rc6) and the kit demo. For each, this
 program is to make the chapter's writes through protoBaseST's semantic session, in the chapter's order, into a new
 space at <directory>/<space>; the harness then has rc6 verify, dump, answer and recompose what it wrote.

 The program shape the later phase-5 tasks fill: writers maps a scenario name to a block [:aDirectory | ...] that
 writes the scenario's spaces under aDirectory, and with them the answers and refusals channel (phase 5, Task 9):
 <aDirectory>/<space>.own.json, a JSON list of the outcome of each of the scenario's own calls over that space, in the
 recording's order and shape ({database, source, call, args} and answer, refusal or members; the recording's answers
 whose source is not a sweep), and <aDirectory>/own-refusals.json, a JSON list of the scenario's writes protoBaseST
 refused ({write, class, text}: the recording's write label, protoBaseST's class name, the text). Check 2 of
 st_semantic_to_py.sh compares both with the recording's, ids mapped, and fails a written scenario that gives
 neither. No scenario has a writer yet: each scenario also makes writes that Task 9 does not enable (statements,
 rules and reports, migrations, data modules and notes, relationships, identity and valid time, and the features of
 their models), which protoBaseST refuses (PBSemanticWriteGate, decision P5-2) until the task that ports rc6's checks
 behind them enables them. Meanwhile:
   - a <space> directory that already holds a space (space.root), which the harness's --space-from copies there
     (a space rc6 wrote, or one its selftest planted a difference in), is only read: the program opens it through
     PBFileStorage, lists its databases and closes it, writing nothing;
   - a <space> directory without a space, for a scenario with no writer, is refused: the program prints
     'not written: <scenario>: ...' and exits 1, so the harness never checks an absent space.
 Prints 'read <space>: <databases>' per space read, 'wrote <space>' per space written, then 'st semantic scenario
 ok'. Exit 2 on a usage error."
Import from: 'protobase'.

| args scenario directory names writers |
args := Smalltalk arguments.
args size >= 3 ifFalse: [
  'usage: _st_semantic_scenario.st <scenario> <directory> <space>...' displayNl.
  Smalltalk exit: 2].
scenario := args at: 1.
directory := args at: 2.
names := args copyFrom: 3 to: args size.

"The writers: scenario name -> [:aDirectory | write the scenario's spaces under aDirectory]. Filled by the tasks that
 enable the writes each scenario makes."
writers := Dictionary new.

(names allSatisfy: [:name | (directory , '/' , name , '/space.root') asFileReference exists])
  ifTrue: [
    names do: [:name |
      | space |
      space := PBObjectSpace storage: (PBFileStorage path: directory , '/' , name).
      [('read ' , name , ': ' , (' ' join: space listDatabases)) displayNl] ensure: [space close]]]
  ifFalse: [
    (writers includesKey: scenario) ifFalse: [
      ('not written: ' , scenario , ': protoBaseST makes none of this scenario''s writes yet (its semantic writes'
        , ' are refused, decision P5-2); give the harness --space-from to check a space written elsewhere')
        displayNl.
      Smalltalk exit: 1].
    (writers at: scenario) value: directory.
    names do: [:name | ('wrote ' , name) displayNl]].
'st semantic scenario ok' displayNl.
