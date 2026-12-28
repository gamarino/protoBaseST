"_st_history_spaces.st <directory>: the protoBaseST half of semantic_history_crossed.sh (phase 5, Task 18; a helper,
 never run as a test). Writes into <directory> the five fixture histories of tests/unit/semantic_history_verifier.st
 (CreditHistorySpaces writeHistoriesInto:, each space with its <name>.st-report.json), then runs the credit
 experiment (tests/unit/_semantic_serial_model.st) once per commit path, standalone, group and cluster (2 actors,
 12 orders, 2 customers, 2 products, seed 3), each into <directory>/exp-<path> with its result <directory>/exp-<path>.json
 and its space's dump <directory>/exp-<path>.st-dump.json.
 Prints one line per experiment, '<path> <exit status>', then 'st history spaces ok'. Run with tests/unit on STPATH."
Import from: 'protobase'.
Import from: '_semantic_serial_model'.

| dir |
dir := Smalltalk arguments first.
(CreditHistorySpaces writeHistoriesInto: dir) do: [:name | ('history ' , name) displayNl].
#('standalone' 'group' 'cluster') do: [:kind | | status |
  status := CreditExperiment new main: { '--mode'. 'direct'. '--threads'. '2'. '--orders'. '12'. '--customers'. '2'.
    '--products'. '2'. '--seed'. '3'. '--space'. kind. '--dump'. dir , '/exp-' , kind , '.st-dump.json'. '--workdir'. dir , '/exp-' , kind. '--out'. dir , '/exp-' , kind , '.json' }
    printingOn: (WriteStream on: String new).
  (kind , ' ' , status printString) displayNl].
'st history spaces ok' displayNl.
