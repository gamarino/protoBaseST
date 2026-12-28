"_pendingreplay.st MODE CASES REQUESTS OUT DIRECTORY: protoBaseST's answers to the probe records of the rc6 corpus
(plan phase 5, Task 17; decisions P3-31, P5-10 and P5-44; never run as a test: the runner skips files starting with
'_'). Run from tests/unit (the case interpreter reaches rc6 and its fixtures by relative paths).

 A probe record (tests/interop/py_rc6_semantic_record.py, 'probe') is a call that rc6's session made over a
 transaction at the probe step <step> of the case <case> of CASES (tests/fixtures/pending_cases.json), after the
 writes the case staged in that transaction and before any commit. Its transaction exists in no stored version, so
 the record is answered by rebuilding it: each case a request names is run here through the case interpreter
 (_entitycases.st) in MODE, 'standalone' (EntityCases over a file space), 'group' (MigrationGroupCases of
 _task15modes.st: a filler commit first in every round) or 'cluster' (MigrationClusterCases: node n0 of a three-node
 cluster on the held node clock), in a new directory under DIRECTORY, and the probe at <step> is the answer: the
 call asked of the semantic session of the step's transaction, with the writes protoBaseST staged in it.

 REQUESTS holds one JSON object per line, {probe: '<case>#<step>'}, in the corpus's order. OUT gets one line per
 request, in that order: {answer, members} or {refusal: {class, text}, members: null}, as PBSemanticJson writes them
 (the forms of _st_rc6_semantic_replay.st), nothing labelled: rc6_semantic_replay.sh compares them with rc6's records,
 ids mapped (compare_semantic.py --map-ids). A request whose step is no probe of its case, or a case that is not in
 CASES, is an error of the harness. Prints 'st pending replay ok'. Exit 2 on a usage error."
Import from: 'protobase'.
Import from: '_entitycases'.
Import from: '_task15modes'.

| json args runners mode runnerClass cases requests wanted answers out |
json := (Import from: 'json') JSON.
args := Smalltalk arguments.
args size = 5 ifFalse: [
  'usage: _pendingreplay.st standalone|group|cluster <cases.json> <requests.jsonl> <out.jsonl> <directory>' displayNl.
  Smalltalk exit: 2].
runners := Dictionary new.
runners at: 'standalone' put: EntityCases; at: 'group' put: MigrationGroupCases; at: 'cluster' put: MigrationClusterCases.
mode := args at: 1.
runnerClass := runners at: mode ifAbsent: [
  ('_pendingreplay.st: no mode ' , mode printString , ' (standalone, group or cluster)') displayNl.
  Smalltalk exit: 2].
cases := (json parse: (args at: 2) asFileReference contents) at: 'cases'.
requests := ((args at: 3) asFileReference contents lines reject: [:line | line isEmpty])
  collect: [:line | (json parse: line) at: 'probe'].
"The cases the requests name, in the order of their first request."
wanted := OrderedCollection new.
requests do: [:probe | | name |
  name := probe copyFrom: 1 to: (probe indexOf: $#) - 1.
  (wanted includes: name) ifFalse: [wanted add: name]].
"Each case run once: its probes' outcomes by '<case>#<step>'."
answers := Dictionary new.
wanted do: [:name | | case runner indices outcomes |
  case := cases detect: [:each | (each at: 'name') = name]
    ifNone: [PBUnexpectedError signal: '_pendingreplay.st: no case ' , name printString , ' in ' , (args at: 2)].
  runner := ((runnerClass new _policy: (case at: 'policy' ifAbsent: [nil])) _source: (case at: 'source' ifAbsent: [nil]))
    _setDirectory: (args at: 5) , '/' , mode , '-' , name
    database: (case at: 'database' ifAbsent: ['ew']) module: (case at: 'module' ifAbsent: ['ew_base']).
  [runner run: (case at: 'steps').
   outcomes := runner probes] ensure: [runner close].
  indices := OrderedCollection new.
  (case at: 'steps') doWithIndex: [:step :i | (step at: 'op') = 'probe' ifTrue: [indices add: i - 1]].
  indices size = outcomes size ifFalse: [
    PBUnexpectedError signal: '_pendingreplay.st: ' , name , ' answered ' , outcomes size printString , ' probes of '
      , indices size printString].
  indices with: outcomes do: [:i :outcome | answers at: name , '#' , i printString put: outcome]].
out := WriteStream on: String new.
requests do: [:probe |
  PBSemanticJson writeJson: (answers at: probe ifAbsent: [
      PBUnexpectedError signal: '_pendingreplay.st: ' , probe printString , ' is no probe step of its case'])
    on: out.
  out nextPutAll: (String with: Character lf)].
(args at: 4) asFileReference contents: out contents.
'st pending replay ok' displayNl.
