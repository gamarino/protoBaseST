"_st_refusals.st <recorded set> <part> <directory>: protoBaseST's half of the crossed refusal run of phase 5, Task 19
 (Review Focus 1; a helper of semantic_refusals_crossed.sh, never run as a test). Run from tests/unit (the case
 interpreter's paths are relative to it), STPATH the repository's src and tests/unit.

 <recorded set> is tests/fixtures/refusal_cases.json (tests/interop/py_rc6_refusal_cases.py records it under rc6:
 every step of the phase's write cases that proto_db v2.0.0rc6 refuses, with its class and text). <part> is 'i/n'
 (the cases whose 0-based index k in the set's order has k mod n = i - 1) or a comma-separated list of case files
 (entity_write_cases.json, ...) or file:group pairs; every case of the part that holds a recorded refusal runs, its steps through the case interpreter (tests/unit/_entitycases.st, unchanged), in
 a new file space under <directory>. At each recorded step, protoBaseST must
   1. refuse, with the counterpart class of rc6's (Rc6Refusal counterpartOf:) and rc6's text as protoBaseST gives
      it (Rc6Refusal expectedText:, through tests/interop/rc6_refusal_texts.tsv);
   2. write nothing: the dump of the space (PBNotation dumpSpace:to:, every database at its current version, the
      root record included) is the same text after the step as before it; when another writer of the space
      committed during the step (Task 19 fix round 1, other-writer-install), the root file holds the very bytes its
      last commit left (the dump is a function of the root), and the transaction the step ran in
      holds the same writes (its root and cell writes, the field versions it bound, the cells its semantic
      operations touched, its installs, statements and reports: each the identical value, or a map of identical
      values) as before it, but for the statements rc6 itself left pending before it refused (the recorded
      'statements_kept': a promote proposes, then its acceptance is refused), by which protoBaseST's statements
      grow too; a transaction the step began holds none.
 Prints one line per recorded step, 'ok: <file> <case> #<step>' or 'FAIL: <file> <case> #<step>: <what differs>',
 then 'refusal points: <n> checked, <m> failed, <c> cases'. Exit 0 when none failed, 1 otherwise, 2 on bad use."
Import from: 'protobase'.
Import from: '_entitycases'.
Import from: '_keytokenpatch'.

EntityCases subclass: #RefusalProbe instanceVariableNames: 'points results dumpPath otherRoot'.

"The step indexes (0-based, as the recorded set counts them) to probe, and where the dumps are written."
RefusalProbe >> points: aDictionary dump: aPath
  points := aDictionary.
  dumpPath := aPath.
  results := OrderedCollection new.

RefusalProbe >> results
  ^ results asArray.

"Another writer's install, then the bytes of the root file it left: what a step during which it committed is
 compared with (the step's own writes come after it)."
RefusalProbe >> _otherWriterInstall: aModuleName
  super _otherWriterInstall: aModuleName.
  otherRoot := self _rootBytes.

RefusalProbe >> _rootBytes
  ^ (path , '/' , PBFileStorage rootFileName) asFileReference binaryContents.

RefusalProbe >> _dump
  PBNotation dumpSpace: space to: dumpPath.
  ^ dumpPath asFileReference contents.

"The write state of aTransaction: { name. value } per component, a map's entries kept as { key. value } pairs in
 key order; read reflectively (a test probe; nothing is assigned)."
RefusalProbe >> _writesOf: aTransaction
  | at book |
  at := [:name | aTransaction instVarAt: (PBTransaction allInstVarNames indexOf: name)].
  book := (at value: 'bookkeeping') value.
  ^ {
    { 'roots'. self _entries: book writes }.
    { 'cells'. self _entries: book mwrites }.
    { 'state'. book state }.
    { 'field versions'. self _entries: (at value: 'semanticVersions') value }.
    { 'touched'. (at value: 'semanticTouched') value }.
    { 'installs'. (at value: 'installs') value }.
    { 'statements'. (at value: 'statements') value }.
    { 'reports'. (at value: 'reports') value } }.

RefusalProbe >> _entries: aMap
  | out |
  out := OrderedCollection new.
  aMap isNil ifTrue: [^ #()].
  aMap keysAndValuesDo: [:k :v | out add: { k. v }].
  ^ (out asArray sorted: [:x :y | x first <= y first]).

"What differs between two write states (nil: nothing): a component whose value is not the identical one, or a map
 whose keys or values are not."
RefusalProbe >> _difference: aBefore from: anAfter keeping: aCount items: anItems
  aBefore with: anAfter do: [:b :a | | x y |
    x := b last. y := a last.
    "rc6 itself left aCount statements pending before it refused (statements_kept): the statements grow by as
     many, each of rc6's kind, status and subject (statements_kept_items; fix wave, ledger line 319), the rest is
     identical."
    (b first = 'statements' and: [aCount > 0]) ifTrue: [
      (x items size + aCount = y items size and: [x notes == y notes and: [(1 to: x items size) allSatisfy: [:i |
          (x items at: i) == (y items at: i)]]])
        ifFalse: [^ 'the transaction''s statements grew by other than rc6''s ' , aCount printString].
      (anItems isNil or: [((x items size + 1 to: y items size) collect: [:i | | item |
          item := y items at: i.
          { item at: 'kind'. item at: 'status'. item at: 'subject' }]) asArray
            = (anItems collect: [:each | each asArray]) asArray])
        ifFalse: [^ 'the statements kept are not rc6''s ' , anItems printString]]
    ifFalse: [
    (x isKindOf: Array)
      ifTrue: [
        ((y isKindOf: Array) and: [x size = y size and: [(1 to: x size) allSatisfy: [:i |
            (((x at: i) isKindOf: Array) and: [((y at: i) isKindOf: Array)])
              ifTrue: [(x at: i) first = (y at: i) first and: [(x at: i) last == (y at: i) last]]
              ifFalse: [(x at: i) = (y at: i)]]]])
          ifFalse: [^ 'the transaction''s ' , b first , ' changed']]
      ifFalse: [x == y ifFalse: [^ 'the transaction''s ' , b first , ' changed']]]].
  ^ nil.

RefusalProbe >> run: aSteps
  | index |
  index := -1.
  ^ (aSteps collect: [:aStep | | name before old outcome after tr expected difference |
    index := index + 1.
    expected := points at: index ifAbsent: [nil].
    expected isNil
      ifTrue: [[self _outcomeOf: aStep] on: Error do: [:e | (e isKindOf: PBDBError) ifTrue: [e pass].
        e return: (Dictionary new at: 'error' put: e class name , ': ' , e messageText printString; yourself)]]
      ifFalse: [
        name := aStep at: 'tx' ifAbsent: ['main'].
        old := txs at: name ifAbsent: [nil].
        (old notNil and: [old isActive not]) ifTrue: [old := nil].
        before := { self _dump. old isNil ifTrue: [nil] ifFalse: [self _writesOf: old] }.
        otherRoot := nil.
        outcome := [self _outcomeOf: aStep] on: Error do: [:e | (e isKindOf: PBDBError) ifTrue: [e pass].
          e return: (Dictionary new at: 'error' put: e class name , ': ' , e messageText printString; yourself)].
        tr := txs at: name ifAbsent: [nil].
        after := self _dump.
        difference := nil.
        (outcome includesKey: 'refusal')
          ifFalse: [difference := 'not refused: ' , (EntityCases canonical: outcome)]
          ifTrue: [| refusal |
            refusal := outcome at: 'refusal'.
            (refusal at: 'class') = (expected at: 'class') ifFalse: [
              difference := 'class ' , (refusal at: 'class') printString , ', rc6 ' , (expected at: 'class')].
            (difference isNil and: [(EntityCases _unordered: (refusal at: 'text'))
                ~= (EntityCases _unordered: (Rc6Refusal expectedText: (expected at: 'text')))]) ifTrue: [
              difference := 'text ' , (refusal at: 'text') printString , ', rc6 '
                , (Rc6Refusal expectedText: (expected at: 'text')) printString]].
        (difference isNil and: [otherRoot isNil and: [after ~= before first]]) ifTrue: [
          difference := 'the space''s dump changed'].
        (difference isNil and: [otherRoot notNil and: [self _rootBytes ~= otherRoot]]) ifTrue: [
          difference := 'the root changed after the other writer''s last commit'].
        (difference isNil and: [(aStep at: 'op') ~= 'commit' and: [tr notNil and: [tr isActive]]]) ifTrue: [
          old == tr
            ifTrue: [difference := self _difference: before last from: (self _writesOf: tr)
              keeping: (expected at: 'statements_kept' ifAbsent: [0])
              items: (expected at: 'statements_kept_items' ifAbsent: [nil])]
            ifFalse: [((tr instVarAt: (PBTransaction allInstVarNames indexOf: 'bookkeeping')) value hasNoWrites
                and: [tr semanticTouched isEmpty])
              ifFalse: [difference := 'the transaction the step began holds writes']]].
        results add: { index. difference }.
        outcome]]) asArray.

| args recorded part dir byCase lines failed checked casesRun |
args := Smalltalk arguments.
args size = 3 ifFalse: [
  'usage: _st_refusals.st <recorded set> <part> <directory>' displayNl.
  Smalltalk exit: 2].
recorded := (EntityCases json parse: (args at: 1) asFileReference contents) at: 'refusals'.
part := ((args at: 2) subStrings: ',') asArray.
dir := args at: 3.
"The recorded steps of each case, in the recorded set's order: { 'file case'. its first refusal. step -> refusal }."
byCase := OrderedCollection new.
recorded do: [:r | | key entry |
  key := (r at: 'file') , ' ' , (r at: 'case').
  entry := byCase detect: [:e | e first = key] ifNone: [| e | e := { key. r. Dictionary new }. byCase add: e. e].
  (entry at: 3) at: (r at: 'step') put: r].
"The part: 'i/n' keeps the cases whose 0-based index k in that order has k mod n = i - 1 (a partition by
 construction); otherwise a list of case files or file:group pairs."
((part size = 1) and: [(part first includes: $/)])
  ifTrue: [| i n kept |
    i := ((part first subStrings: '/') at: 1) asNumber. n := ((part first subStrings: '/') at: 2) asNumber.
    kept := OrderedCollection new.
    byCase doWithIndex: [:e :k | (k - 1) \\ n = (i - 1) ifTrue: [kept add: e]].
    byCase := kept]
  ifFalse: [byCase := byCase select: [:e | | r |
    r := e at: 2.
    part anySatisfy: [:p | p = (r at: 'file') or: [p = ((r at: 'file') , ':' , (r at: 'group'))]]]].
lines := OrderedCollection new.
failed := 0. checked := 0. casesRun := 0.
byCase do: [:entry | | r path case runner file |
  r := entry at: 2.
  file := '../fixtures/' , (r at: 'file').
  case := (EntityCases casesOf: file group: (r at: 'group')) detect: [:c | (c at: 'name') = (r at: 'case')].
  path := dir , '/' , casesRun printString.
  casesRun := casesRun + 1.
  runner := ((case includesKey: 'earlier') or: [(case includesKey: 'seed_steps') or: [(case at: 'erp' ifAbsent: [false]) == true]])
    ifTrue: [RefusalProbe new _seed: file case: (case at: 'name') directory: path database: (case at: 'database' ifAbsent: ['ew'])]
    ifFalse: [(((RefusalProbe new _policy: (case at: 'policy' ifAbsent: [nil])) _source: (case at: 'source' ifAbsent: [nil]))
      _directory: (case at: 'directory' ifAbsent: [nil]))
      _setDirectory: path database: (case at: 'database' ifAbsent: ['ew']) module: (case at: 'module' ifAbsent: ['ew_base'])].
  runner points: (entry at: 3) dump: path , '.dump.json'.
  [[runner run: (case at: 'steps')] ensure: [runner close]]
    on: Error do: [:e | runner results size < (entry at: 3) size ifTrue: [
      lines add: 'FAIL: ' , (entry first) , ': the case stopped: ' , e class name , ': ' , e messageText printString.
      failed := failed + 1]. e return: nil].
  ((entry at: 3) keys asArray sorted: [:a :b | a <= b]) do: [:step | | found |
    found := runner results detect: [:each | each first = step] ifNone: [nil].
    checked := checked + 1.
    found isNil
      ifTrue: [failed := failed + 1. lines add: 'FAIL: ' , entry first , ' #' , step printString , ': not reached']
      ifFalse: [found last isNil
        ifTrue: [lines add: 'ok: ' , entry first , ' #' , step printString]
        ifFalse: [failed := failed + 1. lines add: 'FAIL: ' , entry first , ' #' , step printString , ': ' , found last]]]].
lines do: [:line | line displayNl].
('refusal points: ' , checked printString , ' checked, ' , failed printString , ' failed, ' , casesRun printString , ' cases') displayNl.
Smalltalk exit: (failed = 0 ifTrue: [0] ifFalse: [1]).
