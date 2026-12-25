# 5. Transactions and conflicts

<!-- example: examples/tutorial/05_transactions_and_conflicts.st -->
Program: [examples/tutorial/05_transactions_and_conflicts.st](../../examples/tutorial/05_transactions_and_conflicts.st).
Previous: [4. Collections and queries](04-collections-and-queries.md). Next: [6. Writing without reading](06-blind-writes.md).

> This chapter describes protoBaseST 0.6.0, the version in development (not released yet); its
> program runs on it. The released 0.5.0 conflicts on the whole of every root a transaction read.
> The model is explained on one page, [Preconditions](../concepts/08-preconditions.md), which also
> defines the words used here (root, mutable cell, counted set). If Smalltalk is new to you, read
> [Reading the Smalltalk](model/reading-smalltalk.md) first. To run the program, see
> [Running the programs](README.md#running-the-programs).

## The problem

Two clerks work on the customer list of a small company. Ann corrects the name of customer `'c1'`;
at the same moment Bob corrects the name of customer `'c2'`. Their changes have nothing to do with
each other. A database that protects "the customer list" as one thing refuses one of them, and
on a busy list every writer waits for every other. A database that protects nothing lets the
second writer save a list that does not have the first one's correction.

What is needed is a way to say what, exactly, each clerk relied on.

## The idea

A transaction starts from one version of the database, its **base**. It reads that version and no
other. Every operation also notes what it saw there: "customer `'c1'` was `'Acme'`". That note is a
**precondition**. The change itself, "customer `'c1'` becomes `'Acme SA'`", is an **intention**.

At commit, the database checks every precondition against the **current** version, the one that is
current then. If all of them still hold, it applies the intentions to the current version. If one
fails, nothing is published and the commit signals `PBConflictError`.

The portion of state one precondition protects is its **unit**: one key of a dictionary, one
element of a set, a whole collection, one object root. You do not choose the unit. It follows from
the message you sent.

## The starting point

The program opens a space and a database as [chapter 1](01-first-commit.md) does, and commits the
data this chapter works on:

```smalltalk
dir := FileSystem temp / ('pbst-tutorial-05-' , Smalltalk pid printString).
space := PBObjectSpace storage: (PBFileStorage path: dir pathString).
db := space newDatabase: 'erp'.
```

```smalltalk
db newTransactionDo: [:s |
    s setRootObject: 'customers' value: ((s newDictionary setAt: 'c1' value: 'Acme') setAt: 'c2' value: 'Globex').
    s setRootObject: 'orders' value: s newDictionary.
    s setRootObject: 'rate' value: 5].
```

`newTransactionDo:` runs its block with a new transaction and commits when the block ends. It never
retries. In the examples it plays "somebody else commits in between".

To show what each commit answered, the program defines `outcome`, a block that commits the
transaction it is given and answers either `'committed'` or the kind of unit that failed:

```smalltalk
outcome := [:aTransaction |
    [aTransaction commit. 'committed']
        on: PBConflictError do: [:e | 'conflict on ' , e unit kindName]].
```

So `outcome value: ann` **commits** Ann's transaction. `lesson check: ... is: ... equals: ...` is
the program's assertion.

## Simple: two keys, then one key

A collection that is the value of a root is changed in three steps: read it from the root, derive a
new version, and assign that version back to the same root of the same transaction.

```smalltalk
ann := db newTransaction.
bob := db newTransaction.
ann setRootObject: 'customers' value: ((ann getRootObject: 'customers') setAt: 'c1' value: 'Acme SA').
bob setRootObject: 'customers' value: ((bob getRootObject: 'customers') setAt: 'c2' value: 'Globex SRL').
lesson check: 'Ann commits' is: (outcome value: ann) equals: 'committed'.
lesson check: 'Bob commits too: another key' is: (outcome value: bob) equals: 'committed'.
```

Ann's long line reads, inside the parentheses first: get the root, derive a version with 'c1'
changed, then assign it back. In Python, with `proto_db`, the same three steps are:

```text
all = ann.get_root_object('customers')
all = all.set_at('c1', 'Acme SA')
ann.set_root_object('customers', all)
```

The dictionary that `getRootObject:` answers is **linked** to the transaction: it notes which keys
you read, and each new version derived from it remembers what you changed. The assignment adds no
precondition of its own on the content: that is why Ann's and Bob's changes both land, each applied
to the current dictionary. On the same key, the second commit is refused:

```smalltalk
ann setRootObject: 'customers' value: ((ann getRootObject: 'customers') setAt: 'c1' value: 'Acme Ltd').
bob setRootObject: 'customers' value: ((bob getRootObject: 'customers') setAt: 'c1' value: 'Acme Inc').
ann commit.
lesson check: 'the same key conflicts' is: (outcome value: bob) equals: 'conflict on key'.
```

**The assignment is what publishes.** Deriving a version and not assigning it changes nothing, and
nothing fails:

```smalltalk
(t getRootObject: 'customers') setAt: 'c3' value: 'Initech'.
t commit.
lesson check: 'the change was never assigned'
    isTrue: ((db newTransaction getRootObject: 'customers') has: 'c3') not.
```

After the assignment, `getRootObject:` in the same transaction answers the version you assigned.

**Two changes in one transaction** are chained: the second is derived from the answer of the first.

```smalltalk
t := db newTransaction.
customers := t getRootObject: 'customers'.
customers := customers setAt: 'c5' value: 'Stark'.
customers := customers setAt: 'c6' value: 'Wayne'.
t setRootObject: 'customers' value: customers.
lesson check: 'chained: both changes'
    isTrue: (((t getRootObject: 'customers') has: 'c5') and: [(t getRootObject: 'customers') has: 'c6']).
t abort.
```

Two versions derived from the same one do not add up. The last one assigned wins, without any error,
because this is one program changing its own mind, not two transactions:

```smalltalk
t := db newTransaction.
customers := t getRootObject: 'customers'.
t setRootObject: 'customers' value: (customers setAt: 'c5' value: 'Stark').
t setRootObject: 'customers' value: (customers setAt: 'c6' value: 'Wayne').
lesson check: 'both derived from the older version: the first change is gone'
    is: ((t getRootObject: 'customers') has: 'c5') equals: false.
t abort.
```

## Realistic: verify before you write

**Verify and add.** "Add this customer only if the code is free" must read before it writes:

```smalltalk
register := [:aTransaction :code :aName | | all |
    all := aTransaction getRootObject: 'customers'.
    (all has: code) ifFalse: [
        aTransaction setRootObject: 'customers' value: (all setAt: code value: aName)]].
```

The register variable holds a block (a function without a name): the names with a colon in front
are its three parameters, `| all |` declares a local variable, and `ifFalse:` runs the inner block
when the answer is false. `register value: s value: 'c4' value: 'Hooli'` calls it. `has:` notes "that
code was absent". Two clerks that take the same free code cannot both commit.

**Verify a reference.** An order that names a customer is right only while the customer exists. So
the transaction that writes the order reads the customer:

```smalltalk
id := UUID new printString.
((ann getRootObject: 'customers') has: 'c2') ifTrue: [
    orders := ann getRootObject: 'orders'.
    ann setRootObject: 'orders' value: (orders setAt: id value: 'c2')].
bob setRootObject: 'customers' value: ((bob getRootObject: 'customers') removeAt: 'c2').
bob commit.
lesson check: 'the customer was removed meanwhile' is: (outcome value: ann) equals: 'conflict on key'.
```

Without the `has:`, the order would be saved naming a customer that no longer exists.

**Identifiers without a shared counter.** A root `'nextOrderNumber'` that every order reads and
increments is one unit that every writer wants: only one of them commits at a time. The order
above takes a fresh UUID instead (`UUID new printString`, from protoST's `uuid` library), so two
new orders never collide.

## Reading is declaring

Whatever a transaction read is taken as something its logic needed. It must be unchanged at
commit, **even if the transaction did not write it**. The more you read, the more you declare:

```smalltalk
ann setRootObject: 'customerCount' value: (ann getRootObject: 'customers') size.
db newTransactionDo: [:s | register value: s value: 'c4' value: 'Hooli'].
lesson check: 'the count is stale' is: (outcome value: ann) equals: 'conflict on whole'.
```

`size` can only be right if no customer was added or removed, so it declares the whole dictionary.
The same holds for `do:`, `keys`, `isEmpty` and every read that the
[table](../concepts/08-preconditions.md#reads) does not give a smaller unit. A few reads that are not
about one key still declare less than the whole collection: a range of keys, or the group of an index
key.

An object root (a number, a string, a record) is one unit:

```smalltalk
ann setRootObject: 'interest' value: (ann getRootObject: 'rate') * 100.
db newTransactionDo: [:s | s setRootObject: 'rate' value: 7].
lesson check: 'the rate Ann used has changed' is: (outcome value: ann) equals: 'conflict on root'.
```

So do not read what your logic does not need.

## Edge: the snapshot is the escape

Sometimes a slightly old answer is fine: a report, a dashboard. A snapshot is a read-only view of
one committed version, and what you read through it is **not** checked:

```smalltalk
ann := db newTransaction.
latest := db snapshotAt: db history first.
ann setRootObject: 'rateReport' value: (latest getRootObject: 'rate').
db newTransactionDo: [:s | s setRootObject: 'rate' value: 8].
lesson check: 'a snapshot read does not conflict' is: (outcome value: ann) equals: 'committed'.
lesson check: 'so the report holds the older rate'
    is: (db newTransaction getRootObject: 'rateReport') equals: 7.
```

`db history first` is the newest committed version (`history` lists them newest first), and
`snapshotAt:` opens that one. Relational databases offer a similar
escape, the isolation level called READ COMMITTED. It is your decision, and you write it down by
using a snapshot: the guarantee does not cover what you read this way.

## `run:` retries, so the block may run several times

```smalltalk
attempts := 0.
db run: [:s | | value |
    attempts := attempts + 1.
    value := s getRootObject: 'rate'.
    attempts = 1 ifTrue: [db newTransactionDo: [:rival | rival setRootObject: 'rate' value: 20]].
    s setRootObject: 'rate' value: value + 1].
lesson check: 'the block ran twice' is: attempts equals: 2.
lesson check: 'the second run built on the rival' is: (db newTransaction getRootObject: 'rate') equals: 21.
```

Here `=` compares and `:=` assigns: the block makes a rival commit on its first run only. On
`PBConflictError`, `run:` starts a new transaction with a new base and runs the block again,
after a short random wait, up to ten retries (`run:retries:` changes the number). So send the
e-mail, call the other system or print the receipt **after** `run:` returns, never inside the
block. `PBOutcomeUnknownError` (the commit may or may not have happened) is never retried.

## Abort and exceptions

```smalltalk
t := db newTransaction.
t setRootObject: 'rate' value: 0.
t abort.
lesson check: 'abort discarded the write' is: (db newTransaction getRootObject: 'rate') equals: 21.
lesson check: 'the exception goes on'
    signals: ZeroDivide containing: '' during: [
        db newTransactionDo: [:s | s setRootObject: 'rate' value: 0. 1 / 0]].
```

The last check expects the block to signal `ZeroDivide`: `1 / 0` is there only to raise an error
inside `newTransactionDo:`, which then aborts and lets the error through (`containing: ''` accepts any
message text). A transaction is used once. After `commit` or `abort`, every message to it is a
`PBUserError`.

**A catch-all lets resumable signals through.** protoST's `on: Exception do:` catches every signal, the
engine's own resumable notifications included: a transaction read asks, by a notification, whether it runs
inside a key extractor, and a mutation of an indexed collection asks whether the space root is held. A
catch-all that ends one of them (its block falls off the end, returns or retries) abandons the read or the mutation; protoBaseST
then signals `PBInterceptionError` (a `PBUserError`) naming the cause, which the same handler receives; a
handler that retries gets that error from `retry` itself, so even an unconditional `[:e | e retry]` stops at its
first attempt. A transaction whose read or mutation was cut off refuses every later operation, its commit
included (`abort` still ends it), and `newTransactionDo:` and `run:` raise the error to their caller even when
a catch-all inside the block swallowed it. The commit itself is never cut off. Write catch-alls around
`run:`, `newTransactionDo:`, reads, mutations and queries as
`[:e | e isResumable ifTrue: [e pass]. ...]`, or handle `on: Error do:` (decisions P4-73 and P4-74).

## Ask the database

When a commit fails, ask what failed. `unit` on the error answers the unit: its kind (`'key'`,
`'whole'`, `'root'`, ...), the root it belongs to and the key. `database` answers the database's name.
The program above prints only the kind; a real application puts the key in its message: "customer
c1 was changed by someone else".

## The copy that drifts

The tempting way to protect the data is in the application: a version number on each record that
every screen must compare, or a lock held in the program's memory. Each is a copy of the rule "do
not overwrite what you did not see", and the copies drift: the import script forgets the version
number, the second process does not see the lock. Here the rule is applied by the database, to
every transaction, from what the transaction actually did.

## The pitfall for Smalltalkers

In an object database you may be used to conflicts **per object**, sometimes with special
reduced-conflict classes for busy collections. Here there is no class to choose: the unit follows
from the **message**. `has:` on a key declares a key; `size` on the same dictionary declares all of
it. And a message such as `setAt:value:` or `add:` answers a new version: if you do not assign it
back to the root, you changed nothing.

Three more habits to check. **Your reads count**, not only your writes: walking a collection and then
writing elsewhere conflicts if the collection changed. **Only a root's own collection is
fine-grained**: a dictionary inside a record is one unit with the record. And **do not carry a
collection from one transaction into another**. It is not linked to the new one, so assigning it
replaces the whole root with old content, and nothing complains unless the root changes while the new
transaction runs:

```smalltalk
db newTransactionDo: [:s | s setRootObject: 'phones' value: (s newDictionary setAt: 'c1' value: '100')].
t := db newTransaction.
old := t getRootObject: 'phones'.
t abort.
db newTransactionDo: [:s | s setRootObject: 'phones' value: ((s getRootObject: 'phones') setAt: 'c2' value: '200')].
db newTransactionDo: [:s | s setRootObject: 'phones' value: (old setAt: 'c3' value: '300')].
lesson check: 'an old collection replaced the root: c2 is gone'
    is: ((db newTransaction getRootObject: 'phones') has: 'c2') equals: false.
```

Read the collection again from the root, in the transaction that changes it.

## Where Python sees the same thing

`proto_db` 2.0.0rc6 has the same model, over the same files. `get_root_object`, `set_at` and
`set_root_object` are the Python names of the three steps above, and its `ProtoConflictError`
names the same unit. A transaction in Python and one in Smalltalk on one database are checked
against each other by the same rules.

## Exercises

1. Two clerks each remove a different line of the dictionary `'lines'`. Do both commit?
2. Ann adds a line. Bob, at the same time, asks whether there are any lines and writes a note in
   another root. Ann commits first. Does Bob commit?

Solutions. **1.** Yes: two keys are two units.

```smalltalk
ann setRootObject: 'lines' value: ((ann getRootObject: 'lines') removeAt: 'l1').
bob setRootObject: 'lines' value: ((bob getRootObject: 'lines') removeAt: 'l2').
ann commit.
lesson check: 'exercise 1: two keys, no conflict' is: (outcome value: bob) equals: 'committed'.
```

**2.** No: `isEmpty` is not a question about one key, so it declared the whole dictionary.

```smalltalk
ann setRootObject: 'lines' value: ((ann getRootObject: 'lines') setAt: 'l3' value: 1).
(bob getRootObject: 'lines') isEmpty.
bob setRootObject: 'audit' value: 'checked'.
ann commit.
lesson check: 'exercise 2: isEmpty read the whole dictionary' is: (outcome value: bob) equals: 'conflict on whole'.
```

## What this does not do

- The fine units apply only to a collection that is the direct value of a root. A collection inside
  a record or inside another collection is part of the unit that holds it.
- There is no merge of two changes to one record.
- Reading in one transaction and writing in another is not detected: the second transaction's base
  already holds whatever it overwrites.
- Many writers of one unit take turns, and nothing guarantees whose turn comes next.

The full list of operations and limits is on the
[concept page](../concepts/08-preconditions.md); what protoBaseST does not do at all is in
[not-done.md](../not-done.md).
