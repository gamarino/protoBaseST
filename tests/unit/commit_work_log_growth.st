"EXPECT: ok 3"
"The storage work of a commit grows with the logarithm of the database, never with its size (phase 5 fix wave,
 final review F1). The commit of the review's probe (probe8.st, the semantic bench's shape without the semantic
 layer): one new cell, and one element added to a set that one record of the database holds, the set growing with
 the database. The cell map and the set are persistent trees, so a commit writes the path from the changed leaf to
 each tree's root, as rc6 writes it (the same format): about one node per level, and a level per doubling.

 The work is counted, not timed: the atoms the commit pushes to the storage (PBFileStorage >> pushAtom:, counted by
 a subclass of this test). At 100, 400, 1600 and 6400 cells, the mean pushes of four commits are printed and
 checked: they grow (the count sees the trees), they grow by a bounded number per fourfold growth (at most 8 atoms:
 two trees, an AVL tree's height at most about 1.44 levels per doubling), the steps do not grow, and the commit at 6400
 cells pushes less than a tenth of what a commit whose work grew with the database's size would (6400 / 100 times
 the pushes at 100). The timing figures of F1 are in the fix-wave report: they move with the process's allocation
 history (a runtime cost, reproduced in pure protoST), which a count does not see."
Import from: 'protobase'.
Import from: '_check'.

PBFileStorage subclass: #CountingStorage instanceVariableNames: 'pushed'.
CountingStorage >> pushed
  ^ pushed ifNil: [0].
CountingStorage >> pushAtom: anEnvelope
  pushed := self pushed + 1.
  ^ super pushAtom: anEnvelope.

| c scratch tree storage space db sizes counts built grow commitOne |
c := Check new.
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/commit-work-log.XXXXXX' }) output trimSeparators.
storage := CountingStorage path: tree , '/space'.
space := PBObjectSpace storage: storage.
"Add the customers from+1 .. to in one transaction (the database's growth, not measured)."
grow := [:from :to | db run: [:t | | set |
  set := (t getMutable: 'company') _state at: 'customers'.
  from + 1 to: to do: [:i | | name |
    name := 'x.Customer#' , i printString.
    t newMutable: name value: (t newObject: { 'name' -> name }).
    set := set add: name].
  t setMutable: 'company' value: (t newObject: { 'name' -> 'ACME'. 'customers' -> set })]].
"One probe commit adding the customer i; the atoms it pushed."
commitOne := [:i | | tr name before set |
  tr := db newTransaction.
  name := 'x.Customer#' , i printString.
  tr newMutable: name value: (tr newObject: { 'name' -> name }).
  set := ((tr getMutable: 'company') _state at: 'customers') add: name.
  tr setMutable: 'company' value: (tr newObject: { 'name' -> 'ACME'. 'customers' -> set }).
  before := storage pushed.
  tr commit.
  storage pushed - before].
sizes := #(100 400 1600 6400).
counts := OrderedCollection new.
[db := space newDatabase: 'acme'.
 db run: [:t | t newMutable: 'company' value: (t newObject: { 'name' -> 'ACME'. 'customers' -> t newSet })].
 built := 0.
 sizes do: [:n | | total |
   [built < n] whileTrue: [| next | next := (built + 400) min: n. grow value: built value: next. built := next].
   total := 0.
   1 to: 4 do: [:k | total := total + (commitOne value: 1000000 + (n * 10) + k)].
   built := built + 4.
   counts add: total / 4.
   ('cells ' , n printString , ': atoms pushed per commit ' , (total / 4) asFloat printString) displayNl]]
  ensure: [space close].
c that: 'the count sees the trees: a commit at 6400 cells pushes more atoms than one at 100'
  is: counts last > counts first equals: true.
c that: 'each fourfold growth of the database adds at most 8 atoms to a commit (logarithmic growth), and the steps do not grow (a size-proportional cost would quadruple each step)'
  is: { ((2 to: counts size) reject: [:i | (counts at: i) - (counts at: i - 1) <= 8]) asArray.
    (counts last - (counts at: counts size - 1)) <= ((counts at: 2) - counts first + 2) }
  equals: #(#() true).
c that: 'at 6400 cells a commit pushes less than a tenth of what work proportional to the database would'
  is: counts last < (counts first * 64 / 10) equals: true.
c report displayNl.
