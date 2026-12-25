"EXPECT: ok 17"
"The serializability checker fails when the engine is wrong (phase 4, Task 16; decision P4-89): each defect is
 planted in the run's own space (PBObjectSpace >> _plant:, an Atom of that space: pre-flight F14, never
 process-wide), and the checker must reject the history, naming the seed and the mismatch (rc6
 tests/support/plant_defects.py: a plant that does not fail proves nothing). Each run: four threads of 40
 programs, drawn from a mix that reaches the defect (seed 20261124), overlapped in steps with the stale
 R0 (every transaction of a step starts on the same version, and every commit after the first meets a root
 published after its snapshot, under the space root), the commits of a step in thread order (SerialRun
 ordered:, so each run, and the history it rejects, is the same on every run), with the space's verifyDelta
 off unless said.
   { #unrecorded. kind }   the read log never records a unit of that kind: a lost update or a stale read
                           commits (the cells, an object root, the root and cell names, a dictionary's keys, a
                           Set's elements, a CountedSet's counts, a List's positions, the index groups, the
                           ranges, the presence of a collection root and the whole collection);
   { #lostIntentions }     a linked write reapplied on a newer collection drops its intentions: a write is
                           lost;
   { #deltaBlind. kind }   the delta validation drops a conflict on a key or a range: a lost update commits;
                           with verifyDelta on, the commit fails instead, naming both outcomes (the red run of
                           delta_equivalence.st's own check, PBUnexpectedError 'Delta validation gave ...').
 A control run with no plant passes. The first lines of each rejection are printed."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_serial_model'.
Import from: '_serial_runs'.

| c counter base seed plants run control |
c := Check new.
counter := Atom on: #(0 0).
SerialIndexes register: counter.
base := FileSystem temp / ('pbst-serializability-plants-' , Smalltalk pid printString , '-' , Time microsecondClockValue printString).
seed := 20261124.
run := [:label :mix :plant :verify | | out |
  out := ((SerialRun seed: seed threads: 4 perThread: 40 mix: mix)
    counter: counter; verifyDelta: verify; stale: true; ordered: true; plant: plant; yourself) runIn: base / label.
  out].
"{ label. mix. plant. verifyDelta }"
plants := {
  { 'cells'. #('c_inc' 'c_get' 'c_put'). #(#unrecorded #cell). false }.
  { 'object root'. #('obj_get' 'obj_set' 'root_get'). #(#unrecorded #root). false }.
  { 'root names'. #('root_names' 'root_remove' 'root_reset'). #(#unrecorded #rootNames). false }.
  { 'cell names'. #('c_names' 'c_put' 'c_remove'). #(#unrecorded #cellNames). false }.
  { 'dictionary keys'. #('d_get' 'd_has' 'd_set' 'd_remove'). #(#unrecorded #key). false }.
  { 'set elements'. #('s_has' 's_add' 's_remove'). #(#unrecorded #element). false }.
  { 'counted set counts'. #('cs_count' 'cs_add' 'cs_remove'). #(#unrecorded #count). false }.
  { 'list positions'. #('l_get' 'l_set'). #(#unrecorded #position). false }.
  { 'index groups'. #('x_eq' 'x_in' 'd_set'). #(#unrecorded #indexGroup). false }.
  { 'ranges'. #('w_after' 'w_window' 'x_range' 'd_set' 'd_remove'). #(#unrecorded #range). false }.
  { 'collection presence'. #('root_reset' 'd_get' 'd_set' 's_has' 's_add'). #(#unrecorded #rootPresence). false }.
  { 'whole collections'. #('d_len' 'd_items' 'd_set' 's_len' 's_add' 'l_len' 'l_insert' 'l_remove'). #(#unrecorded #whole). false }.
  { 'lost intentions'. #('d_set' 's_add' 'cs_add' 'l_append' 'd_get' 'cs_count'). #(#lostIntentions). false }.
  { 'delta blind to keys'. #('d_get' 'd_has' 'd_set' 'd_remove'). #(#deltaBlind #key). false }.
  { 'delta blind to ranges'. #('w_after' 'w_window' 'x_range' 'd_set' 'd_remove'). #(#deltaBlind #range). false }.
  { 'delta blind to keys, verified'. #('d_get' 'd_has' 'd_set' 'd_remove'). #(#deltaBlind #key). true } }.
plants do: [:p | | out failure lines |
  out := run value: (p at: 1) value: (p at: 2) value: (p at: 3) value: (p at: 4).
  failure := out at: #failure.
  lines := failure isNil ifTrue: [#()] ifFalse: [(failure lines copyFrom: 1 to: (failure lines size min: 3))].
  ('plant ' , (p at: 3) printString , ' (' , (p at: 1) , '): '
    , (failure isNil ifTrue: ['NOT REJECTED'] ifFalse: [lines inject: '' into: [:acc :l | acc , l , ' | ']])) displayNl.
  c that: 'plant ' , (p at: 3) printString , ' (' , (p at: 1) , '): the checker rejects the history, naming the seed'
    is: { failure notNil. failure notNil and: [failure beginsWith: 'seed 20261124'] } equals: #(true true)].
"The control: the same overlapped run of the cells' mix, no plant."
control := run value: 'control' value: #('c_inc' 'c_get' 'c_put') value: nil value: false.
(SerialReport line: control label: 'control') displayNl.
c that: 'the control run with no plant is serializable' is: (control at: #failure) equals: nil.
c report displayNl.
