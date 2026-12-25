"EXPECT: 05 transactions and conflicts ok (23 checks)"
"Lesson 05: transactions, preconditions and conflicts.
 Tutorial chapter: docs/tutorial/05-transactions-and-conflicts.md

 What it teaches:
 - a transaction reads one version, its base, however many commits happen meanwhile;
 - every operation records what it saw of the base (a precondition). At commit all of them
   are checked against the current version; if one fails, nothing is published and the
   commit signals PBConflictError, which names the unit that changed;
 - the unit follows from the operation: one key of a dictionary, a whole collection, a
   whole object root;
 - reading is declaring: what was read must be unchanged, even if it was not written;
 - a snapshot is the deliberate escape: what it reads is not checked;
 - run: repeats the block after a conflict.

 Run it: STPATH=<repository>/src protost 05_transactions_and_conflicts.st"
Import from: 'protobase'.
Import from: 'uuid'.
Import from: '_lesson'.

| lesson dir space db outcome ann bob early t customers orders attempts latest register id old |
lesson := Lesson named: '05 transactions and conflicts'.
dir := FileSystem temp / ('pbst-tutorial-05-' , Smalltalk pid printString).
dir deleteAll.
space := PBObjectSpace storage: (PBFileStorage path: dir pathString).
db := space newDatabase: 'erp'.

"Answers 'committed', or the kind of the unit that made the commit fail."
outcome := [:aTransaction |
    [aTransaction commit. 'committed']
        on: PBConflictError do: [:e | 'conflict on ' , e unit kindName]].

db newTransactionDo: [:s |
    s setRootObject: 'customers' value: ((s newDictionary setAt: 'c1' value: 'Acme') setAt: 'c2' value: 'Globex').
    s setRootObject: 'orders' value: s newDictionary.
    s setRootObject: 'rate' value: 5].

"A transaction reads one version, its base."
early := db newTransaction.
db newTransactionDo: [:s | s setRootObject: 'rate' value: 6].
lesson check: 'an older transaction reads its base' is: (early getRootObject: 'rate') equals: 5.
early abort.

"Simple: two clerks change two keys of one dictionary."
ann := db newTransaction.
bob := db newTransaction.
ann setRootObject: 'customers' value: ((ann getRootObject: 'customers') setAt: 'c1' value: 'Acme SA').
bob setRootObject: 'customers' value: ((bob getRootObject: 'customers') setAt: 'c2' value: 'Globex SRL').
lesson check: 'Ann commits' is: (outcome value: ann) equals: 'committed'.
lesson check: 'Bob commits too: another key' is: (outcome value: bob) equals: 'committed'.
customers := db newTransaction getRootObject: 'customers'.
lesson check: 'both changes are there'
    isTrue: (((customers getAt: 'c1') = 'Acme SA') and: [(customers getAt: 'c2') = 'Globex SRL']).

"The same two clerks on the same key: one of them must be refused."
ann := db newTransaction.
bob := db newTransaction.
ann setRootObject: 'customers' value: ((ann getRootObject: 'customers') setAt: 'c1' value: 'Acme Ltd').
bob setRootObject: 'customers' value: ((bob getRootObject: 'customers') setAt: 'c1' value: 'Acme Inc').
ann commit.
lesson check: 'the same key conflicts' is: (outcome value: bob) equals: 'conflict on key'.

"A new version that is not assigned back publishes nothing."
t := db newTransaction.
(t getRootObject: 'customers') setAt: 'c3' value: 'Initech'.
t commit.
lesson check: 'the change was never assigned'
    isTrue: ((db newTransaction getRootObject: 'customers') has: 'c3') not.

"Two changes in one transaction: derive the second from the answer of the first."
t := db newTransaction.
customers := t getRootObject: 'customers'.
customers := customers setAt: 'c5' value: 'Stark'.
customers := customers setAt: 'c6' value: 'Wayne'.
t setRootObject: 'customers' value: customers.
lesson check: 'chained: both changes'
    isTrue: (((t getRootObject: 'customers') has: 'c5') and: [(t getRootObject: 'customers') has: 'c6']).
t abort.
t := db newTransaction.
customers := t getRootObject: 'customers'.
t setRootObject: 'customers' value: (customers setAt: 'c5' value: 'Stark').
t setRootObject: 'customers' value: (customers setAt: 'c6' value: 'Wayne').
lesson check: 'both derived from the older version: the first change is gone'
    is: ((t getRootObject: 'customers') has: 'c5') equals: false.
t abort.

"Realistic: add a customer only if the code is free (verify and add)."
register := [:aTransaction :code :aName | | all |
    all := aTransaction getRootObject: 'customers'.
    (all has: code) ifFalse: [
        aTransaction setRootObject: 'customers' value: (all setAt: code value: aName)]].
ann := db newTransaction.
bob := db newTransaction.
register value: ann value: 'c3' value: 'Initech'.
register value: bob value: 'c3' value: 'Umbrella'.
ann commit.
lesson check: 'two clerks take one code: one is refused' is: (outcome value: bob) equals: 'conflict on key'.

"An order names a customer: read the customer, so that a removal conflicts (verify reference).
 Its identifier is a UUID, not a shared counter."
ann := db newTransaction.
bob := db newTransaction.
id := UUID new printString.
((ann getRootObject: 'customers') has: 'c2') ifTrue: [
    orders := ann getRootObject: 'orders'.
    ann setRootObject: 'orders' value: (orders setAt: id value: 'c2')].
bob setRootObject: 'customers' value: ((bob getRootObject: 'customers') removeAt: 'c2').
bob commit.
lesson check: 'the customer was removed meanwhile' is: (outcome value: ann) equals: 'conflict on key'.

ann := db newTransaction.
bob := db newTransaction.
ann setRootObject: 'orders' value: ((ann getRootObject: 'orders') setAt: UUID new printString value: 'c1').
bob setRootObject: 'orders' value: ((bob getRootObject: 'orders') setAt: UUID new printString value: 'c3').
ann commit.
lesson check: 'fresh identifiers never collide' is: (outcome value: bob) equals: 'committed'.

"Reading is declaring: a count reads the whole collection."
ann := db newTransaction.
ann setRootObject: 'customerCount' value: (ann getRootObject: 'customers') size.
db newTransactionDo: [:s | register value: s value: 'c4' value: 'Hooli'].
lesson check: 'the count is stale' is: (outcome value: ann) equals: 'conflict on whole'.

"An object root is one unit, and a root that was only read is checked too."
ann := db newTransaction.
ann setRootObject: 'interest' value: (ann getRootObject: 'rate') * 100.
db newTransactionDo: [:s | s setRootObject: 'rate' value: 7].
lesson check: 'the rate Ann used has changed' is: (outcome value: ann) equals: 'conflict on root'.

"Edge: a snapshot is the escape. What it reads is not checked."
ann := db newTransaction.
latest := db snapshotAt: db history first.
ann setRootObject: 'rateReport' value: (latest getRootObject: 'rate').
db newTransactionDo: [:s | s setRootObject: 'rate' value: 8].
lesson check: 'a snapshot read does not conflict' is: (outcome value: ann) equals: 'committed'.
lesson check: 'so the report holds the older rate'
    is: (db newTransaction getRootObject: 'rateReport') equals: 7.

"run: repeats the block on a conflict. The first attempt is made to conflict on purpose."
attempts := 0.
db run: [:s | | value |
    attempts := attempts + 1.
    value := s getRootObject: 'rate'.
    attempts = 1 ifTrue: [db newTransactionDo: [:rival | rival setRootObject: 'rate' value: 20]].
    s setRootObject: 'rate' value: value + 1].
lesson check: 'the block ran twice' is: attempts equals: 2.
lesson check: 'the second run built on the rival' is: (db newTransaction getRootObject: 'rate') equals: 21.

"abort discards; an exception that leaves newTransactionDo: does too."
t := db newTransaction.
t setRootObject: 'rate' value: 0.
t abort.
lesson check: 'abort discarded the write' is: (db newTransaction getRootObject: 'rate') equals: 21.
lesson check: 'the exception goes on'
    signals: ZeroDivide containing: '' during: [
        db newTransactionDo: [:s | s setRootObject: 'rate' value: 0. 1 / 0]].
lesson check: 'a used transaction refuses more work'
    signals: PBUserError containing: 'aborted' during: [t getRootObject: 'rate'].

"Exercise 1: two clerks each remove a different order line of one dictionary."
db newTransactionDo: [:s |
    s setRootObject: 'lines' value: ((s newDictionary setAt: 'l1' value: 2) setAt: 'l2' value: 3)].
ann := db newTransaction.
bob := db newTransaction.
ann setRootObject: 'lines' value: ((ann getRootObject: 'lines') removeAt: 'l1').
bob setRootObject: 'lines' value: ((bob getRootObject: 'lines') removeAt: 'l2').
ann commit.
lesson check: 'exercise 1: two keys, no conflict' is: (outcome value: bob) equals: 'committed'.

"Exercise 2: the same, but Bob first asks whether there are any lines."
ann := db newTransaction.
bob := db newTransaction.
ann setRootObject: 'lines' value: ((ann getRootObject: 'lines') setAt: 'l3' value: 1).
(bob getRootObject: 'lines') isEmpty.
bob setRootObject: 'audit' value: 'checked'.
ann commit.
lesson check: 'exercise 2: isEmpty read the whole dictionary' is: (outcome value: bob) equals: 'conflict on whole'.
"The pitfall: a collection kept from an ended transaction is not linked to a new one."
db newTransactionDo: [:s | s setRootObject: 'phones' value: (s newDictionary setAt: 'c1' value: '100')].
t := db newTransaction.
old := t getRootObject: 'phones'.
t abort.
db newTransactionDo: [:s | s setRootObject: 'phones' value: ((s getRootObject: 'phones') setAt: 'c2' value: '200')].
db newTransactionDo: [:s | s setRootObject: 'phones' value: (old setAt: 'c3' value: '300')].
lesson check: 'an old collection replaced the root: c2 is gone'
    is: ((db newTransaction getRootObject: 'phones') has: 'c2') equals: false.
space close.
dir deleteAll.
lesson finish.
