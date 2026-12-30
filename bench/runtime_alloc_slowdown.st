"runtime_alloc_slowdown.st: the pure protoST reproduction of the runtime part of final review F1 (phase 5 fix wave;
 docs/deviations.md, Semantic writes): a fixed allocation loop slows down after a process has written into many freshly
 created Arrays that it dropped at once, with nothing retained and no protoBaseST code loaded.

 Each round first writes PER times into a new two-slot Array that is dropped at once ((Array new: 2) at: 1 put: k),
 then times ten passes of 200 000 `Array new: 4` (dropped too). The loop's work is the same in every round, so a
 growing time is the runtime's, not the loop's. Each round prints one line, tab-separated:
   round <r> <dropped writes so far (0 in the control)> <allocations timed> <ms per 200 000 allocations> <checksum>
 where the checksum is the sum of the values written and of the sizes allocated in the round, checked against its
 closed form (a wrong count signals an Error and the run exits non-zero). Then:
   ratio <last round's ms / first round's ms>
   runtime_alloc_slowdown ok
 Timings are reported, never asserted. On protoST 0.19.3 (2026-12-30, one desktop, this file) 6 rounds of 500 000
 writes gave 93.7 ms per 200 000 allocations after 0.5 M dropped writes and 173.6 ms after 3 M (ratio 1.85); the
 control gave 73.8 and 72.2 ms (ratio 0.98). A perf profile of the same loop put the extra time in protoCore's sweep
 (docs/deviations.md, Semantic writes, has the table). bench/run_runtime_alloc_slowdown.sh runs both.

 With a third argument 'control' the first phase creates the same two-slot Arrays without writing into them, the
 report's control: its times stay flat (f1-runtime-report's table: an Array dropped unwritten costs nothing later).

 Usage: protost runtime_alloc_slowdown.st [ROUNDS [PER [control]]]   (default 6 rounds of 500 000 writes)"
| args rounds per first last ms written control |
args := Smalltalk arguments.
rounds := args size >= 1 ifTrue: [(args at: 1) asNumber] ifFalse: [6].
per := args size >= 2 ifTrue: [(args at: 2) asNumber] ifFalse: [500000].
control := args size >= 3 and: [(args at: 3) = 'control'].
written := 0.
1 to: rounds do: [:r | | sum t0 a |
  sum := 0.
  1 to: per do: [:k | a := Array new: 2. control ifTrue: [sum := sum + k] ifFalse: [a at: 1 put: k. sum := sum + (a at: 1)]].
  control ifFalse: [written := written + per].
  t0 := Time millisecondClockValue.
  1 to: 10 do: [:q | 1 to: 200000 do: [:k | sum := sum + (Array new: 4) size]].
  ms := (Time millisecondClockValue - t0) / 10.
  sum = ((per * (per + 1) / 2) + (10 * 200000 * 4)) ifFalse: [Error signal: 'round ' , r printString , ': checksum ' , sum printString].
  r = 1 ifTrue: [first := ms].
  last := ms.
  ('round	' , r printString , '	' , written printString , '	' , (10 * 200000) printString , '	' , ms asFloat printString
    , '	' , sum printString) displayNl].
('ratio	' , (first = 0 ifTrue: ['n/a'] ifFalse: [(last / first) asFloat printString])) displayNl.
'runtime_alloc_slowdown ok' displayNl.
