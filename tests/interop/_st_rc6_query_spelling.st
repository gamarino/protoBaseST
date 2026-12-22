"_st_rc6_query_spelling.st --kinds | SPACE REQUESTS OUT: protoBaseST's answers to the query calls proto_db
 v2.0.0rc6 answered over one space of the rc6 corpus, each asked through the model view's query spelling (the
 Smalltalk half of rc6_query_spelling.sh, run by rc6_semantic_replay.sh --driver; never run as a test; plan phase
 3, Task 19, S3-Q).

 Its input and output are _st_rc6_semantic_replay.st's (read its comment): --kinds prints 'kinds: query'; each
 request {database, ref, call, args} is answered on (space openDatabase: database) snapshotAt: ref, here through
 that snapshot's model (aSnapshot model, or its validAt: the record's session_valid_at). The recorded tree (its
 typed forms read back by Rc6TypedArgs) is spelled with the model view's messages only (Rc6Spelling queryOf:view:):
 its origin by extentOf:, from:via:, fromRoot: or fromRoot:via:; where by PBAttr's eq: ne: lt: le: gt: ge:, + - * /,
 isIn:, isMissing, isUnknown, hasNoValue, & | and not (a constant on the left by PBAttr value:); order_by by
 orderBy:descending: then thenBy:descending: (#aggregate, a Symbol, for ['aggregate', dir]); select by project:;
 group_by by groupBy:; aggregate by PBAggregate; limit by take:; of_type, since, as_of and valid_at by ofType:,
 since:, asOf: and validAt:. Then:
   - the spelling's asTree must equal the recorded tree strictly (Rc6Spelling same:as:: the same keys, the same
     classes, a String never a Symbol, an Integer never a Float, Arrays item by item); a difference is written as
     the refusal 'HARNESS: Error' naming the difference, which no rc6 class maps to, so the comparison fails;
   - the answer is the query's answer asDictionary (written through PBSemanticJson), and its members, for a record
     that asked for them, the query's members (a query with an aggregate answers none, as rc6's);
   - a PBDBError signalled while answering is the refusal, as the replay driver writes one.
 Prints 'st rc6 semantic replay ok'."
Import from: 'protobase'.
Import from: '_rc6_registry_fixture'.
Import from: '_rc6_catalog_fixture'.
Import from: 'protobase/modules/erp_model'.
Import from: 'protobase/modules/erp_sales'.
Import from: 'protobase/modules/erp_unknown'.
Import from: 'protobase/modules/erp_labels'.
Import from: 'protobase/modules/erp_crm'.
Import from: 'protobase/modules/erp_forecast'.
Import from: 'protobase/modules/erp_rules'.
Import from: 'protobase/modules/erp_regions'.
Import from: 'protobase/modules/erp_positive_warned'.
Import from: 'protobase/modules/erp_pricing'.
Import from: 'protobase/modules/acme_sales'.
Import from: 'protobase/modules/acme_delivery'.
Import from: '_erp_python_rule'.
Import from: 'library_model'.
Import from: 'erp_priced'.
Import from: '_rc6_typed_args'.


Object subclass: #Rc6Spelling.

"The PBModelQuery of the recorded tree aTree over aView, spelled with the model view's messages only."
Rc6Spelling class >> queryOf: aTree view: aView
  | q order |
  q := self originOf: (aTree at: 'from') view: aView.
  (aTree includesKey: 'where') ifTrue: [q := q where: (self termOf: (aTree at: 'where'))].
  (aTree includesKey: 'of_type') ifTrue: [q := q ofType: (aTree at: 'of_type')].
  (aTree includesKey: 'select') ifTrue: [q := q project: (aTree at: 'select')].
  (aTree includesKey: 'group_by') ifTrue: [q := q groupBy: ((aTree at: 'group_by') collect: [:each | self termOf: each])].
  (aTree includesKey: 'aggregate') ifTrue: [q := q aggregate: (self aggregateOf: (aTree at: 'aggregate'))].
  order := aTree at: 'order_by' ifAbsent: [#()].
  order doWithIndex: [:item :i |
    | key descending |
    key := (item at: 1) = 'aggregate' ifTrue: [#aggregate] ifFalse: [self termOf: (item at: 1)].
    descending := (item at: 2) = 'desc'.
    q := i = 1 ifTrue: [q orderBy: key descending: descending] ifFalse: [q thenBy: key descending: descending]].
  (aTree includesKey: 'limit') ifTrue: [q := q take: (aTree at: 'limit')].
  (aTree includesKey: 'since') ifTrue: [q := q since: (aTree at: 'since')].
  (aTree includesKey: 'as_of') ifTrue: [q := q asOf: (aTree at: 'as_of')].
  (aTree includesKey: 'valid_at') ifTrue: [q := q validAt: (aTree at: 'valid_at')].
  ^ q.

Rc6Spelling class >> _path: aSteps
  ^ '.' join: aSteps.

Rc6Spelling class >> originOf: aFrom view: aView
  | source steps |
  (aFrom at: 1) = 'extent' ifTrue: [^ aView extentOf: (aFrom at: 2)].
  (aFrom at: 1) = 'root' ifTrue: [^ aView fromRoot: (aFrom at: 2)].
  source := aFrom at: 2.
  steps := (aFrom copyFrom: 3 to: aFrom size) asArray.
  (source at: 1) = 'root' ifTrue: [^ aView fromRoot: (source at: 2) via: (self _path: steps)].
  ^ aView from: (source at: 2) via: (steps size = 1 ifTrue: [steps first] ifFalse: [steps]).

Rc6Spelling class >> aggregateOf: anAggregate
  (anAggregate at: 1) = 'count' ifTrue: [^ PBAggregate count].
  ^ PBAggregate perform: ((anAggregate at: 1) , ':') asSymbol with: (self termOf: (anAggregate at: 2)).

"The PBAttr of an expression node."
Rc6Spelling class >> termOf: aNode
  | op binary |
  op := aNode at: 1.
  op = 'attr' ifTrue: [^ PBAttr named: (self _path: (aNode copyFrom: 2 to: aNode size) asArray)].
  op = 'const' ifTrue: [^ PBAttr value: (aNode at: 2)].
  op = 'not' ifTrue: [^ (self termOf: (aNode at: 2)) not].
  op = 'in' ifTrue: [^ (self termOf: (aNode at: 2)) isIn: ((aNode at: 3) at: 2)].
  op = 'is_missing' ifTrue: [^ (self termOf: (aNode at: 2)) isMissing].
  op = 'is_unknown' ifTrue: [^ (self termOf: (aNode at: 2)) isUnknown].
  op = 'has_no_value' ifTrue: [^ (self termOf: (aNode at: 2)) hasNoValue].
  binary := { '==' -> #eq:. '!=' -> #ne:. '<' -> #lt:. '<=' -> #le:. '>' -> #gt:. '>=' -> #ge:. '+' -> #+.
    '-' -> #-. '*' -> #*. '/' -> #/. 'and' -> #&. 'or' -> #| } detect: [:pair | pair key = op] ifNone: [nil].
  binary isNil ifTrue: [^ Error new signal: '_st_rc6_query_spelling.st: no spelling of the node ' , aNode printString].
  ^ (self termOf: (aNode at: 2)) perform: binary value with: (self termOf: (aNode at: 3)).

"nil when a and b are the same tree strictly, else where they differ."
Rc6Spelling class >> same: a as: b
  ^ self same: a as: b at: '$'.

Rc6Spelling class >> same: a as: b at: aPath
  ((a isKindOf: Dictionary) and: [b isKindOf: Dictionary]) ifTrue: [
    a keys asSet = b keys asSet ifFalse: [^ aPath , ': keys ' , a keys asArray printString , ' vs ' , b keys asArray printString].
    a keys do: [:k | | d | d := self same: (a at: k) as: (b at: k) at: aPath , '.' , k. d isNil ifFalse: [^ d]].
    ^ nil].
  ((a isKindOf: Array) and: [b isKindOf: Array]) ifTrue: [
    a size = b size ifFalse: [^ aPath , ': sizes ' , a size printString , ' vs ' , b size printString].
    a doWithIndex: [:each :i | | d | d := self same: each as: (b at: i) at: aPath , '[' , i printString , ']'. d isNil ifFalse: [^ d]].
    ^ nil].
  (a class == b class and: [a = b]) ifTrue: [^ nil].
  ^ aPath , ': ' , a printString , ' (' , a class name , ') vs ' , b printString , ' (' , b class name , ')'.

| json args kinds space databases views requests out |
json := (Import from: 'json') JSON.
args := Smalltalk arguments.
kinds := #('query').
(args size = 1 and: [(args at: 1) = '--kinds'])
  ifTrue: [('kinds: ' , (',' join: kinds)) displayNl]
  ifFalse: [
    args size = 3 ifFalse: [
      'usage: _st_rc6_query_spelling.st --kinds | <space directory> <requests.jsonl> <out.jsonl>' displayNl.
      Smalltalk exit: 2].
    requests := (((args at: 2) asFileReference contents subStrings: (String with: Character lf)) reject: [:line | line isEmpty])
      collect: [:line | json parse: line].
    requests do: [:request |
      (request at: 'call') = 'query' ifFalse: [
        PBUnexpectedError signal: '_st_rc6_query_spelling.st answers query calls only, not ' , (request at: 'call') printString]].
    out := WriteStream on: String new.
    databases := Dictionary new.
    views := Dictionary new.
    space := PBObjectSpace storage: (PBFileStorage path: (args at: 1)).
    [requests do: [:request |
      | outcome |
      outcome := [
          | db view callArgs recorded spelled difference answer members result |
          db := databases at: (request at: 'database')
            ifAbsent: [databases at: (request at: 'database') put: (space openDatabase: (request at: 'database'))].
          view := views at: (request at: 'database') , ' ' , (request at: 'ref') ifAbsent: [
            views at: (request at: 'database') , ' ' , (request at: 'ref') put: (db snapshotAt: (request at: 'ref')) model].
          callArgs := request at: 'args'.
          (callArgs includesKey: 'session_valid_at') ifTrue: [
            view := view validAt: (Rc6TypedArgs decode: (callArgs at: 'session_valid_at'))].
          recorded := Rc6TypedArgs decode: (callArgs at: 'tree').
          spelled := Rc6Spelling queryOf: recorded view: view.
          difference := Rc6Spelling same: spelled asTree as: recorded.
          difference isNil ifFalse: [
            Error new signal: 'asTree differs from the recorded tree at ' , difference].
          answer := spelled answer asDictionary.
          members := ((callArgs at: 'members' ifAbsent: [false]) == true and: [(recorded includesKey: 'aggregate') not])
            ifTrue: [PBSemanticJson toJson: spelled members]
            ifFalse: [nil].
          result := Dictionary new.
          result at: 'answer' put: (PBSemanticJson toJson: answer).
          result at: 'members' put: members.
          result]
        on: Error do: [:e |
          | refusal |
          refusal := Dictionary new.
          refusal at: 'class' put: ((e isKindOf: PBDBError)
            ifTrue: [e class name asString]
            ifFalse: ['HARNESS: ' , e class name asString]).
          refusal at: 'text' put: e messageText.
          e return: (Dictionary new at: 'refusal' put: refusal; at: 'members' put: nil; yourself)].
      PBSemanticJson writeJson: outcome on: out.
      out nextPutAll: (String with: Character lf)]]
      ensure: [space close].
    (args at: 3) asFileReference contents: out contents.
    'st rc6 semantic replay ok' displayNl].
