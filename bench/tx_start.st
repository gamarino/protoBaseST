"tx_start.st: the cost of a transaction start (PBDatabase >> newTransaction, which is PBTransaction _on:), the
 path every program takes to read or write. Phase 2 Task 16, Step 3b: the space binding (d33b298) adds to each
 start one read of the version's __currentModules and, for a database that lists modules, the binding table's
 fast path; run_tx_start.sh measures this script at d33b298^ and at the current commit over a space whose
 database lists no modules and one whose database lists modules (build_tx_start_spaces.py writes both).

 Usage: STPATH=<repository>/src protost tx_start.st <space directory> <number of starts> [read]
 Opens the space, opens the database 'erp', starts the given number of transactions, each checked active, and
 prints 'starts <n> <microseconds per start>' and then 'tx_start ok <n>': the runner checks that n is the number
 it asked for. A run of 0 starts measures the fixed cost (start-up, loading, opening), which the runner
 subtracts. It commits nothing and ends no transaction, so the loop times the start alone. With 'read', each
 transaction then reads one root that is absent ('zz_absent', answered nil): since d33b298 the start looks
 __currentModules up in the database's root dictionary, work of the kind a transaction's first root read does
 anyway, so start-and-read shows the cost for a transaction that reads one root."
Import from: 'protobase'.
| args path n read db done t0 us tr |
args := Smalltalk arguments.
(args size = 2 or: [args size = 3 and: [args last = 'read']])
  ifFalse: [Error signal: 'usage: protost tx_start.st <space directory> <number of starts> [read]'].
read := args size = 3.
path := args first.
n := (args at: 2) asNumber.
db := (PBObjectSpace storage: (PBFileStorage path: path)) openDatabase: 'erp'.
done := 0.
t0 := Time microsecondClockValue.
1 to: n do: [:i |
  tr := db newTransaction.
  tr isActive ifFalse: [Error signal: 'a new transaction is not active'].
  (read and: [(tr getRootObject: 'zz_absent') notNil]) ifTrue: [Error signal: 'the root zz_absent is present'].
  done := done + 1].
us := Time microsecondClockValue - t0.
('starts ' , done printString , ' ' , (n = 0 ifTrue: [0] ifFalse: [(us / n) asFloat]) printString) displayNl.
('tx_start ok ' , done printString) displayNl.
