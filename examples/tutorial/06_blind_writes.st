"EXPECT: 06 writing without reading ok (21 checks)"
"Lesson 06: writing without reading is compared against the base.
 Tutorial chapter: docs/tutorial/06-blind-writes.md

 What it teaches:
 - a write of a cell, a root or a dictionary key that the program did not read is still
   compared with the base: a concurrent change is a conflict, never a lost update;
 - some operations need no precondition, because every order gives the same answer: adding
   to a set, appending to a list, counting in a counted set;
 - the two ways to write often without conflicts: a cell per writer, and a counter kept in
   a counted set;
 - a lock built from a cell, with an owner and an expiry.

 Run it: STPATH=<repository>/src protost 06_blind_writes.st"
Import from: 'protobase'.
Import from: '_lesson'.

| lesson dir space db outcome ann bob attempts visits queue lock long |
lesson := Lesson named: '06 writing without reading'.
dir := FileSystem temp / ('pbst-tutorial-06-' , Smalltalk pid printString).
dir deleteAll.
space := PBObjectSpace storage: (PBFileStorage path: dir pathString).
db := space newDatabase: 'erp'.
outcome := [:aTransaction |
    [aTransaction commit. 'committed']
        on: PBConflictError do: [:e | 'conflict on ' , e unit kindName]].
db newTransactionDo: [:s |
    s newMutable: 'discount' value: 0.
    s setRootObject: 'phones' value: (s newDictionary setAt: 'c1' value: '100').
    s setRootObject: 'visits' value: s newCountedSet.
    s setRootObject: 'tagged' value: s newSet.
    s setRootObject: 'queue' value: (s newList appendLast: 'q1')].

"Simple: two clerks set the discount without looking at it."
ann := db newTransaction.
bob := db newTransaction.
ann setMutable: 'discount' value: 5.
bob setMutable: 'discount' value: 10.
ann commit.
lesson check: 'the second blind write is refused' is: (outcome value: bob) equals: 'conflict on cell'.
lesson check: 'the first one stands' is: (db newTransaction getMutable: 'discount') equals: 5.

"run: repeats the block on a new base, where the same blind write succeeds."
attempts := 0.
db run: [:s |
    attempts := attempts + 1.
    attempts = 1 ifTrue: [db newTransactionDo: [:rival | rival setMutable: 'discount' value: 15]].
    s setMutable: 'discount' value: 10].
lesson check: 'two attempts' is: attempts equals: 2.
lesson check: 'the retried write came after the rival' is: (db newTransaction getMutable: 'discount') equals: 10.

"Changed and changed back: a short value compares by value; a long String under a PBDictionary key
 is stored as a record of its own, and is compared by identity."
long := ''.
1 to: 256 do: [:i | long := long , 'x'].
db newTransactionDo: [:s | s setRootObject: 'notes' value: ((s newDictionary setAt: 'short' value: 'ok') setAt: 'long' value: long)].
ann := db newTransaction.
ann setRootObject: 'notes' value: ((ann getRootObject: 'notes') setAt: 'short' value: 'mine').
db newTransactionDo: [:s | s setRootObject: 'notes' value: ((s getRootObject: 'notes') setAt: 'short' value: 'no')].
db newTransactionDo: [:s | s setRootObject: 'notes' value: ((s getRootObject: 'notes') setAt: 'short' value: 'ok')].
lesson check: 'a short value changed back: the precondition holds' is: (outcome value: ann) equals: 'committed'.
ann := db newTransaction.
ann setRootObject: 'notes' value: ((ann getRootObject: 'notes') setAt: 'long' value: 'mine').
db newTransactionDo: [:s | s setRootObject: 'notes' value: ((s getRootObject: 'notes') setAt: 'long' value: 'no')].
db newTransactionDo: [:s | s setRootObject: 'notes' value: ((s getRootObject: 'notes') setAt: 'long' value: long)].
lesson check: 'a long string changed back: a conflict' is: (outcome value: ann) equals: 'conflict on key'.

"One character shorter, 255, the string is stored in place and compared by value."
db newTransactionDo: [:s | s setRootObject: 'notes' value: ((s getRootObject: 'notes') setAt: 'edge' value: (long copyFrom: 1 to: 255))].
ann := db newTransaction.
ann setRootObject: 'notes' value: ((ann getRootObject: 'notes') setAt: 'edge' value: 'mine').
db newTransactionDo: [:s | s setRootObject: 'notes' value: ((s getRootObject: 'notes') setAt: 'edge' value: 'no')].
db newTransactionDo: [:s | s setRootObject: 'notes' value: ((s getRootObject: 'notes') setAt: 'edge' value: (long copyFrom: 1 to: 255))].
lesson check: 'a string of 255 characters changed back: stored in place, the precondition holds' is: (outcome value: ann) equals: 'committed'.

"A collection built from new replaces the root, and is compared with the base."
ann := db newTransaction.
bob := db newTransaction.
ann setRootObject: 'phones' value: (ann newDictionary setAt: 'c2' value: '200').
bob setRootObject: 'phones' value: (bob newDictionary setAt: 'c3' value: '300').
ann commit.
lesson check: 'two replacements conflict, whatever their keys' is: (outcome value: bob) equals: 'conflict on root'.

"To change one key, change the collection that was read from the root."
ann := db newTransaction.
bob := db newTransaction.
ann setRootObject: 'phones' value: ((ann getRootObject: 'phones') setAt: 'c4' value: '400').
bob setRootObject: 'phones' value: ((bob getRootObject: 'phones') setAt: 'c5' value: '500').
ann commit.
lesson check: 'two keys compose' is: (outcome value: bob) equals: 'committed'.

"Realistic: the first replacement of 'the last writer wins': a cell per writer."
db newTransactionDo: [:s |
    s newMutable: 'seen-by-ann' value: 0.
    s newMutable: 'seen-by-bob' value: 0].
ann := db newTransaction.
bob := db newTransaction.
ann setMutable: 'seen-by-ann' value: 1.
bob setMutable: 'seen-by-bob' value: 2.
ann commit.
lesson check: 'each writer has its own cell' is: (outcome value: bob) equals: 'committed'.

"The second replacement: a counter, through a counted set operation."
ann := db newTransaction.
bob := db newTransaction.
ann setRootObject: 'visits' value: ((ann getRootObject: 'visits') add: 'c1').
bob setRootObject: 'visits' value: ((bob getRootObject: 'visits') add: 'c1').
ann commit.
lesson check: 'two increments compose' is: (outcome value: bob) equals: 'committed'.
visits := db newTransaction getRootObject: 'visits'.
lesson check: 'and both are counted' is: (visits countOf: 'c1') equals: 2.

"Reading the counter turns it into a value that must not change."
ann := db newTransaction.
ann setRootObject: 'bonus' value: ((ann getRootObject: 'visits') countOf: 'c1').
db newTransactionDo: [:s | s setRootObject: 'visits' value: ((s getRootObject: 'visits') add: 'c1')].
lesson check: 'a counter that was read is checked' is: (outcome value: ann) equals: 'conflict on count'.

"Adding to a set and appending to a list need no precondition."
ann := db newTransaction.
bob := db newTransaction.
ann setRootObject: 'tagged' value: ((ann getRootObject: 'tagged') add: 'urgent').
bob setRootObject: 'tagged' value: ((bob getRootObject: 'tagged') add: 'urgent').
ann commit.
lesson check: 'two adds of one element' is: (outcome value: bob) equals: 'committed'.
ann := db newTransaction.
bob := db newTransaction.
ann setRootObject: 'queue' value: ((ann getRootObject: 'queue') appendLast: 'from ann').
bob setRootObject: 'queue' value: ((bob getRootObject: 'queue') appendLast: 'from bob').
bob commit.
lesson check: 'two appends' is: (outcome value: ann) equals: 'committed'.
queue := db newTransaction getRootObject: 'queue'.
lesson check: 'in commit order' is: (queue getAt: 1) equals: 'from bob'.

"Edge: a lock is a cell with an owner and an expiry."
ann := db newTransaction.
bob := db newTransaction.
ann newMutable: 'lock-invoicing' value: ((ann newDictionary setAt: 'owner' value: 'ann') setAt: 'expiry' value: 1000).
bob newMutable: 'lock-invoicing' value: ((bob newDictionary setAt: 'owner' value: 'bob') setAt: 'expiry' value: 1000).
ann commit.
lesson check: 'only one takes the lock' is: (outcome value: bob) equals: 'conflict on cell'.

"Ann reads the lock in the transaction that publishes her work."
ann := db newTransaction.
lock := ann getMutable: 'lock-invoicing'.
lesson check: 'Ann still holds it' is: (lock getAt: 'owner') equals: 'ann'.
ann setRootObject: 'invoice' value: 'INV-1'.
"Later (the time is 1500 here) Bob finds the lock expired and takes it over."
db newTransactionDo: [:s |
    ((s getMutable: 'lock-invoicing') getAt: 'expiry') < 1500 ifTrue: [
        s setMutable: 'lock-invoicing' value: ((s newDictionary setAt: 'owner' value: 'bob') setAt: 'expiry' value: 2500)]].
lesson check: 'the takeover makes Ann''s commit fail' is: (outcome value: ann) equals: 'conflict on cell'.

"Exercise 1: two clerks write the same new key with the same value."
ann := db newTransaction.
bob := db newTransaction.
ann setRootObject: 'phones' value: ((ann getRootObject: 'phones') setAt: 'c9' value: '900').
bob setRootObject: 'phones' value: ((bob getRootObject: 'phones') setAt: 'c9' value: '900').
ann commit.
lesson check: 'exercise 1: the same value still conflicts' is: (outcome value: bob) equals: 'conflict on key'.

"Exercise 2: Ann inserts at the head of the queue while Bob appends."
ann := db newTransaction.
bob := db newTransaction.
ann setRootObject: 'queue' value: ((ann getRootObject: 'queue') appendFirst: 'first of all').
bob setRootObject: 'queue' value: ((bob getRootObject: 'queue') appendLast: 'at the end').
bob commit.
lesson check: 'exercise 2: an insertion takes the whole list' is: (outcome value: ann) equals: 'conflict on whole'.
space close.
dir deleteAll.
lesson finish.
