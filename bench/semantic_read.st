"semantic_read.st: the hot paths of the semantic read layer (plan phase 3, Task 22 Step 4), measured by
 bench/run_semantic_read.sh under perf stat over the database bench/py_semantic_read_data.py writes with proto_db.

 Usage: STPATH=<repository>/src protost semantic_read.st <data directory> <workload> <n>
   <data directory>  what py_semantic_read_data.py wrote: space/ (the database 'acme', module acme_sales),
                     cells.txt (the company's cell, the widget's cell, then the customers' cells) and expected.json
   <workload>        a  n entity reads through the model view: entityAt: of the customers in turn (the i-th read
                        reads customer i mod C of cells.txt), then three attribute reads of each version: name,
                        credit_limit and committed (a maintained aggregate)
                     b  n runs of QUESTIONS['widget_units_in_june'] (docs/kit/semantic/queries.py): the tree of
                        expected.json read back with PBSemanticJson fromJson: (rc6's operations.from_json), asked
                        through the view (query: then answer) each time
                     c  n describe: calls through the view, over the five types of acme_sales in turn
                     d  n runs of two group_by queries over the orders, by state: a count and the sum of total
                        (expected.json 'grouped', read back with PBSemanticJson fromJson:)
   <n>               the number of calls; 0 measures the fixed cost (start-up, loading, opening the snapshot and
                     its model view), which the runner subtracts

 One model view (aSnapshot model) of the database's last version serves every call, as a program reads one
 version. Each run prints its WORK line, then 'semantic_read ok <workload> <n>':
   a  WORK a n=<n> entities=<entities read> names=<sum of the names' lengths> total=<the exact Decimal sum of
      credit_limit + committed over every read>
   b  WORK b n=<n> rows=<rows answered, over every run> total=<the exact Decimal sum of the rows' sums>
   c  WORK c n=<n> described=<n> attributes=<sum of the descriptions' attributes> constraints=<sum of their
      constraints> names=<the first 16 hex digits of the SHA-256 of their names, sorted, one description a line>
   d  WORK d n=<n> counts=<state:count ...> sums=<state:the exact Decimal sum of total ...>, over every run
 The runner checks every WORK line against expected.json, which holds proto_db's answers for the same version,
 multiplied out: a run that did not do the work is never reported. Decimals are added with PBDecimalMath exactAdd:to:
 and printed as rc6's agent JSON writes them (PBAgentRead toJson:, Python's str)."
Import from: 'protobase'.
Import from: 'protobase/modules/acme_sales'.
| args dir workload n json expected lines customers widget space db view total names rows attributes constraints
  types c v answer d shown |
args := Smalltalk arguments.
"The exact Decimal total as Python's str writes it; 0 (no call made) is the Integer 0, written 0."
shown := [:aNumber | | text | text := PBAgentRead toJson: aNumber. text isString ifTrue: [text] ifFalse: [text printString]].
args size = 3 ifFalse: [Error signal: 'usage: protost semantic_read.st <data directory> <a|b|c|d> <n>'].
dir := args first.
workload := args at: 2.
n := (args at: 3) asNumber.
(#('a' 'b' 'c' 'd') includes: workload) ifFalse: [Error signal: 'the workload is a, b, c or d, not ' , workload].
json := (Import from: 'json') JSON.
expected := json parse: (dir , '/expected.json') asFileReference contents.
lines := ((dir , '/cells.txt') asFileReference contents subStrings: (String with: Character lf))
  reject: [:each | each isEmpty].
widget := lines at: 2.
customers := (lines copyFrom: 3 to: lines size) asArray.
customers = (expected at: 'customers') asArray ifFalse: [Error signal: 'cells.txt and expected.json name other customers'].
c := customers size.
types := #('acme.core.Company' 'acme.sales.Customer' 'acme.catalog.Product' 'acme.sales.Order' 'acme.sales.OrderLine').
space := PBObjectSpace storage: (PBFileStorage path: dir , '/space').
[db := space openDatabase: 'acme'.
view := (db snapshotAt: db history first) model.
total := 0.
workload = 'a' ifTrue: [
  names := 0.
  1 to: n do: [:i |
    v := view entityAt: (customers at: i - 1 \\ c + 1).
    names := names + (v at: 'name') size.
    total := PBDecimalMath exactAdd: total to: (v at: 'credit_limit').
    total := PBDecimalMath exactAdd: total to: (v at: 'committed')].
  ('WORK a n=' , n printString , ' entities=' , n printString , ' names=' , names printString , ' total='
    , (shown value: total)) displayNl].
workload = 'b' ifTrue: [
  | tree |
  tree := PBSemanticJson fromJson: ((expected at: 'query') at: 'tree') kind: 'query'.
  rows := 0.
  1 to: n do: [:i |
    answer := (view query: tree) answer.
    rows := rows + answer rows size.
    answer rows do: [:row | total := PBDecimalMath exactAdd: total to: (row at: 'sum')]].
  ('WORK b n=' , n printString , ' rows=' , rows printString , ' total=' , (shown value: total)) displayNl].
workload = 'c' ifTrue: [
  | named |
  attributes := 0.
  constraints := 0.
  named := WriteStream on: String new.
  1 to: n do: [:i |
    d := view describe: (types at: i - 1 \\ types size + 1).
    attributes := attributes + d attributes size.
    constraints := constraints + d constraints size.
    named nextPutAll: (',' join: ((d attributes collect: [:e | e name]) , (d constraints collect: [:e | e name]))
        asSortedCollection asArray); nextPut: Character lf].
  ('WORK c n=' , n printString , ' described=' , n printString , ' attributes=' , attributes printString
    , ' constraints=' , constraints printString , ' names='
    , (named contents utf8Encoded sha256 hex asLowercase copyFrom: 1 to: 16)) displayNl].
workload = 'd' ifTrue: [
  | countTree sumTree counts sums text |
  countTree := PBSemanticJson fromJson: ((expected at: 'grouped') at: 'tree') kind: 'query'.
  sumTree := PBSemanticJson fromJson: ((expected at: 'grouped') at: 'sum_tree') kind: 'query'.
  counts := Dictionary new.
  sums := Dictionary new.
  1 to: n do: [:i |
    (view query: countTree) answer rows do: [:row |
      counts at: (row at: 'group') first put: (counts at: (row at: 'group') first ifAbsent: [0]) + (row at: 'count')].
    (view query: sumTree) answer rows do: [:row |
      sums at: (row at: 'group') first
        put: (PBDecimalMath exactAdd: (sums at: (row at: 'group') first ifAbsent: [0]) to: (row at: 'sum'))]].
  text := [:aDict :aShow | aDict isEmpty ifTrue: ['-'] ifFalse: [' ' join: (aDict keys asSortedCollection asArray
    collect: [:k | k , ':' , (aShow value: (aDict at: k))])]].
  ('WORK d n=' , n printString , ' counts=' , (text value: counts value: [:x | x printString])
    , ' sums=' , (text value: sums value: shown)) displayNl].
('semantic_read ok ' , workload , ' ' , n printString) displayNl]
  ensure: [space close].
