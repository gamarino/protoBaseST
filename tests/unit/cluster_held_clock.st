"EXPECT: ok 5"
"The held node clock of the entity-case suites of the cluster mode (CommitKit heldClockOptions, _cluster_commit.st;
 phase 5, Task 12 fix round 1). Those suites compare each step's outcome with rc6's, so a commit refused because
 the real clock left its permission short of sendReserve (R121) under machine load would change their verdict.
 (1) On the held clock a lease far shorter than any build (leaseDuration 60 ms, driftMargin 40 ms: a belief of
 20 ms and a sendReserve of 5 ms), with each transaction held open 50 ms (longer than the whole lease) before its
 commit and writing a list of 2000 elements, commits every time: the node clock does not advance, so no permission runs short whatever the load.
 (2) R121 is still checked on that clock: a core that evaluates the send 1 ms before its permission ends (a test
 core over PBCoordinatorCore's own mayReplicate:now:) refuses it with R121's retryable PBConflictError naming
 sendReserve, and nothing is committed. (3) After it, the same kit commits again."
Import from: 'protobase'.
Import from: '_check'.
Import from: '_cluster_commit'.

"A core that judges the send 1 ms before the end of the round's permission, through the core's own R121 check,
 while its kit's flag (an Atom) is set; else at the held instant, as PBCoordinatorCore does."
PBCoordinatorCore subclass: #ShortSendCore instanceVariableNames: 'flag'.
ShortSendCore >> setFlag: anAtom
  flag := anAtom.
  ^ self.
ShortSendCore >> mayReplicate: s now: t
  ^ flag value
    ifTrue: [super mayReplicate: s now: t + ((s permission remainingAt: t) - 1000)]
    ifFalse: [super mayReplicate: s now: t].

"A kit whose nodes run ShortSendCore over the kit's one flag."
CommitKit subclass: #ShortSendKit instanceVariableNames: 'short'.
ShortSendKit >> short
  short isNil ifTrue: [short := Atom on: false].
  ^ short.
ShortSendKit >> rules
  ^ ShortSendCore new setFlag: self short.

| c scratch tree options kit db versions refusal tr |
c := Check new.
scratch := (Smalltalk getenv: 'WORK') ifNil: [''].
scratch := scratch isEmpty ifTrue: ['../interop/out'] ifFalse: [scratch , '/scratch'].
scratch asFileReference ensureCreateDirectory.
tree := (OSProcess run: 'mktemp' arguments: { '-d'. scratch , '/held-clock.XXXXXX' }) output trimSeparators.

"(1) A lease of 60 ms on the held clock; each transaction is held open 50 ms before it commits."
options := CommitKit heldClockOptions.
options at: #leaseDuration put: 60; at: #driftMargin put: 40; at: #requestTimeout put: 10.
kit := CommitKit ids: #('n0' 'n1' 'n2') dir: (tree , '/short') asFileReference options: options.
kit openAll.
[db := (kit space: 'n0') newDatabase: 'db'.
 versions := (1 to: 5) collect: [:i | | t |
   t := db newTransaction.
   t setRootObject: 'counter' value: i.
   t setRootObject: 'bulk' value: ((1 to: 2000) inject: t newList into: [:l :k | l appendLast: k * i]).
   (Future after: 50) wait.
   [t commit. t committedVersion] on: PBConflictError do: [:e | e messageText]].
 c that: 'a 60 ms lease on the held clock: five commits held open 50 ms each all commit'
   is: versions asArray equals: #(1 2 3 4 5).
 c that: 'and the last one is read back'
   is: (db newTransaction getRootObject: 'counter') equals: 5]
  ensure: [kit shutdown].

"(2) R121 still refuses on the held clock when the send is judged 1 ms before the permission ends."
kit := ShortSendKit ids: #('n0' 'n1' 'n2') dir: (tree , '/refused') asFileReference options: CommitKit heldClockOptions.
kit openAll.
[db := (kit space: 'n0') newDatabase: 'db'.
 kit short swap: [:x | true].
 tr := db newTransaction.
 tr setRootObject: 'counter' value: 1.
 refusal := [tr commit. nil] on: PBConflictError do: [:e | e messageText].
 kit short swap: [:x | false].
 c that: 'R121 on the held clock: the send 1 ms before the permission ends is a PBConflictError naming sendReserve'
   is: { refusal notNil. refusal notNil and: [refusal includesSubstring: 'less than the 250 ms a replication needs (sendReserve)'] }
   equals: #(true true).
 c that: 'nothing of the refused commit is stored'
   is: (db newTransaction getRootObject: 'counter') equals: nil.
 "(3) The same kit, the send judged at the held instant again, commits."
 c that: 'the next commit, judged on the held clock, commits'
   is: [db run: [:t | t setRootObject: 'counter' value: 2]. db newTransaction getRootObject: 'counter'] value equals: 2]
  ensure: [kit shutdown].
c report displayNl.
