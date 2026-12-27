"EXPECT: concurrency actors: 31 cases, passing 31, pending 0"
"The concurrency table with two protoST actors in one process (design spec 10.4, last line;
 plan Task 21), against proto_db v2.0.0rc6's outcomes (phase 4, Task 3; decisions P4-9 and P4-11).
 For every case of tests/interop/concurrency_cases.json, on a new space set up
 by protoST: the actor A starts its transaction and runs its steps, then the actor B does,
 then B commits, then A commits (plan call C12's order). Each step is a send whose Future the
 driver waits on before the next one, so the interleaving is fixed and nothing depends on
 timing; the driver is the script itself and never waits inside an actor, and an actor waits
 only on its commit's Future, settled by the space's round runner (open question K23, ruling
 R19, CC10). A case passes when the outcomes, the final contents and a new space's reading of
 them are rc6's, as the JSON records them (CaseTable expectedFor: refuses a recorded difference).
 The table holds 31 cases: the 13 rows, the swapped row 7, 13 counted set cases, two concurrent
 addIndex: cases and two blind writes onto a vector-indexed root. The same steps and dump as the
 cross-language runs (_case_ops.st).

 tests/interop/concurrency_pending.tsv lists every case that does not pass yet: '<id> <TAB> <task>
 <TAB> <reason>', the task that makes it pass. The list is exact (P4-11): a listed case that
 passes fails the run, and so does a failing case that is not listed. A case whose run signals an
 error fails; it does not stop the run. Usage: protost concurrency_actors.st [--pending <file>]
 (the runner gives no argument). The last line is 'concurrency actors: 31 cases, passing N,
 pending P', or 'failed'."
Import from: 'protobase'.
Import from: '../tests/interop/_case_ops'.

| args pendingPath pending problems base cases passing failing |
args := Smalltalk arguments asArray.
pendingPath := (CaseTable repo / 'tests' / 'interop' / 'concurrency_pending.tsv') pathString.
(args size = 2 and: [(args at: 1) = '--pending'])
  ifTrue: [pendingPath := args at: 2]
  ifFalse: [args isEmpty ifFalse: [Error signal: 'concurrency_actors: unknown arguments ' , args printString]].
problems := OrderedCollection new.
base := FileSystem temp / ('pbst-concurrency-actors-' , Smalltalk pid printString).
cases := CaseTable load.
cases size = 31 ifFalse: [problems add: 'the table holds ' , cases size printString , ' cases, not 31'].

pending := Dictionary new.
((pendingPath asFileReference contents lines reject: [:l | l isEmpty or: [l beginsWith: '#']])
    collect: [:l | l subStrings: (String with: Character tab)]) do: [:row |
  row size = 3
    ifFalse: [problems add: 'a pending row without three columns: ' , (Character space join: row)]
    ifTrue: [
      (cases anySatisfy: [:c | (c at: 'id') = (row at: 1)]) ifFalse: [problems add: 'a pending row names no case: ' , (row at: 1)].
      (pending includesKey: (row at: 1)) ifTrue: [problems add: 'two pending rows for ' , (row at: 1)].
      ((row at: 2) allSatisfy: [:c | c isDigit]) ifFalse: [problems add: (row at: 1) , ': the task is not a task number: ' , (row at: 2)].
      (row at: 3) size < 10 ifTrue: [problems add: (row at: 1) , ': a reason of at least ten characters'].
      pending at: (row at: 1) put: row]].

passing := OrderedCollection new.
failing := OrderedCollection new.
[base deleteAll.
 cases do: [:case | | id reason |
   id := case at: 'id'.
   reason := [ | dir space db a b outcomeA outcomeB recorded got verdict |
     dir := base / id.
     CaseTable setup: case in: dir pathString.
     space := PBObjectSpace storage: (PBFileStorage path: dir pathString).
     [verdict := nil.
      db := space openDatabase: (CaseTable databaseOf: case).
      a := CaseSide new asActor.
      b := CaseSide new asActor.
      (a start: (case at: 'a') in: db) wait.
      (b start: (case at: 'b') in: db) wait.
      outcomeB := b commit wait.
      outcomeA := a commit wait.
      recorded := CaseTable expectedFor: case.
      got := 'A=' , outcomeA , ' B=' , outcomeB.
      verdict := got = (recorded at: 'outcome')
        ifFalse: ['the outcomes are ' , got , ', rc6 records ' , (recorded at: 'outcome')]
        ifTrue: [
          (CaseTable dump: case in: db) = (recorded at: 'dump') asArray
            ifFalse: ['the final contents are ' , (CaseTable dump: case in: db) printString]
            ifTrue: [ | other again |
              other := PBObjectSpace storage: (PBFileStorage path: dir pathString).
              [again := CaseTable dump: case in: (other openDatabase: (CaseTable databaseOf: case))] ensure: [other close].
              again = (recorded at: 'dump') asArray
                ifTrue: [nil]
                ifFalse: ['a new space reads ' , again printString]]]] ensure: [space close].
     verdict]
     on: Error do: [:e | e return: e class name , ': ' , e messageText printString].
   reason isNil
     ifTrue: [
       passing add: id.
       (pending includesKey: id) ifTrue: [problems add: id , ' passes but is listed as pending (remove its row)']]
     ifFalse: [
       failing add: id.
       (pending includesKey: id) ifFalse: [problems add: 'not listed as pending, fails: ' , id , ': ' , reason]]]]
  ensure: [base deleteAll].
problems isEmpty
  ifTrue: [('concurrency actors: ' , cases size printString , ' cases, passing ' , passing size printString
    , ', pending ' , failing size printString) displayNl]
  ifFalse: [
    problems do: [:p | ('FAIL ' , p) displayNl].
    'failed' displayNl.
    Smalltalk exit: 1].
