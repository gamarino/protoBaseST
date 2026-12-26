# 6. Writing without reading

<!-- example: examples/tutorial/06_blind_writes.st -->
Program: [examples/tutorial/06_blind_writes.st](../../examples/tutorial/06_blind_writes.st).
Previous: [5. Transactions and conflicts](05-transactions-and-conflicts.md). Next: [7. Mutable objects and history](07-mutables-and-history.md).

> This chapter describes protoBaseST 0.6.0; its program runs on it. 0.5.0 does not compare a write the transaction did not read: a
> concurrent change of a mutable cell, or of a root holding a plain value or a list, is silently
> replaced or removed, and two dictionaries or two sets built from new are merged (in a dictionary
> the later value of a key wins). The model is explained on one page, [Preconditions](../concepts/08-preconditions.md). To
> run the program, see [Running the programs](README.md#running-the-programs).

## The problem

A discount is kept in a mutable cell (chapter 7 shows cells; here, a named place that holds a
value). Ann sets it to 5. Bob, who started before Ann committed, sets it to 10. Neither looked at
the old value. If the database simply stores whatever arrives last, Ann's decision disappears, and
nobody is told. That is a **lost update**. A write made without reading is called a **blind write**.

## The idea

A write that **sets** a value is compared with the writer's base, read or not. Bob's precondition is
"the cell still holds what it held when I started". Ann changed it, so Bob's commit is refused. No
write is accepted merely because it arrived last. Writes that only **add** (to a set, a counted set,
the end of a list) are different, and are shown below.

## The starting point

The program opens a database as chapter 5 does, uses the same `outcome` block (commit, and answer
what happened), and commits this data:

```smalltalk
db newTransactionDo: [:s |
    s newMutable: 'discount' value: 0.
    s setRootObject: 'phones' value: (s newDictionary setAt: 'c1' value: '100').
    s setRootObject: 'visits' value: s newCountedSet.
    s setRootObject: 'tagged' value: s newSet.
    s setRootObject: 'queue' value: (s newList appendLast: 'q1')].
```

## Simple: a blind write is refused

```smalltalk
ann := db newTransaction.
bob := db newTransaction.
ann setMutable: 'discount' value: 5.
bob setMutable: 'discount' value: 10.
ann commit.
lesson check: 'the second blind write is refused' is: (outcome value: bob) equals: 'conflict on cell'.
```

Now be exact about what this protects. With `run:`, Bob's block runs again on a new base that
already holds Ann's value, and the same blind write succeeds:

```smalltalk
attempts := 0.
db run: [:s |
    attempts := attempts + 1.
    attempts = 1 ifTrue: [db newTransactionDo: [:rival | rival setMutable: 'discount' value: 15]].
    s setMutable: 'discount' value: 10].
lesson check: 'two attempts' is: attempts equals: 2.
lesson check: 'the retried write came after the rival' is: (db newTransaction getMutable: 'discount') equals: 10.
```

That is a correct order: first the rival, then this write. The database told the program that
someone got there first. If the new value depends on the old one, **read it inside the block**;
then the second run computes from the new value.

## Changed and changed back

The precondition is about the value, not about whether somebody wrote in between. Ann's key is
changed by others and then restored, and Ann commits:

```smalltalk
long := ''.
1 to: 256 do: [:i | long := long , 'x'].
db newTransactionDo: [:s | s setRootObject: 'notes' value: ((s newDictionary setAt: 'short' value: 'ok') setAt: 'long' value: long)].
ann := db newTransaction.
ann setRootObject: 'notes' value: ((ann getRootObject: 'notes') setAt: 'short' value: 'mine').
db newTransactionDo: [:s | s setRootObject: 'notes' value: ((s getRootObject: 'notes') setAt: 'short' value: 'no')].
db newTransactionDo: [:s | s setRootObject: 'notes' value: ((s getRootObject: 'notes') setAt: 'short' value: 'ok')].
lesson check: 'a short value changed back: the precondition holds' is: (outcome value: ann) equals: 'committed'.
```

A string of 256 characters or more under a `PBDictionary` key is different. The database stores it
apart, as its own atom, and compares which atom it is, so the restored, equal string is a change:

```smalltalk
ann := db newTransaction.
ann setRootObject: 'notes' value: ((ann getRootObject: 'notes') setAt: 'long' value: 'mine').
db newTransactionDo: [:s | s setRootObject: 'notes' value: ((s getRootObject: 'notes') setAt: 'long' value: 'no')].
db newTransactionDo: [:s | s setRootObject: 'notes' value: ((s getRootObject: 'notes') setAt: 'long' value: long)].
lesson check: 'a long string changed back: a conflict' is: (outcome value: ann) equals: 'conflict on key'.
```

One character shorter, the string is stored in place and compared by value, so the precondition
holds:

```smalltalk
db newTransactionDo: [:s | s setRootObject: 'notes' value: ((s getRootObject: 'notes') setAt: 'edge' value: (long copyFrom: 1 to: 255))].
ann := db newTransaction.
ann setRootObject: 'notes' value: ((ann getRootObject: 'notes') setAt: 'edge' value: 'mine').
db newTransactionDo: [:s | s setRootObject: 'notes' value: ((s getRootObject: 'notes') setAt: 'edge' value: 'no')].
db newTransactionDo: [:s | s setRootObject: 'notes' value: ((s getRootObject: 'notes') setAt: 'edge' value: (long copyFrom: 1 to: 255))].
lesson check: 'a string of 255 characters changed back: stored in place, the precondition holds' is: (outcome value: ann) equals: 'committed'.
```

The same holds for a byte array of 256 bytes or more there, and for a record or a collection
anywhere. The error is always on the safe side: a conflict you might not expect, never a lost write.

## Replacing a collection is a blind write of a root

A collection you build yourself (`newDictionary`) is not linked to any root. Assigning it replaces
the root, and the replacement is compared with the root's base value:

```smalltalk
ann setRootObject: 'phones' value: (ann newDictionary setAt: 'c2' value: '200').
bob setRootObject: 'phones' value: (bob newDictionary setAt: 'c3' value: '300').
ann commit.
lesson check: 'two replacements conflict, whatever their keys' is: (outcome value: bob) equals: 'conflict on root'.
```

To change one key, derive from the collection that was read from the root:

```smalltalk
ann setRootObject: 'phones' value: ((ann getRootObject: 'phones') setAt: 'c4' value: '400').
bob setRootObject: 'phones' value: ((bob getRootObject: 'phones') setAt: 'c5' value: '500').
ann commit.
lesson check: 'two keys compose' is: (outcome value: bob) equals: 'committed'.
```

`setAt:value:` is also a declaration: it notes what the key held in the base, so two writers of one
key conflict even though neither asked for its value.

## Realistic: what to use instead of "the last writer wins"

Sometimes many writers really must write often. There are two replacements.

**A cell per writer.** Each writer owns a cell, and different cells never conflict. A reader
combines them.

```smalltalk
ann setMutable: 'seen-by-ann' value: 1.
bob setMutable: 'seen-by-bob' value: 2.
ann commit.
lesson check: 'each writer has its own cell' is: (outcome value: bob) equals: 'committed'.
```

**A counter, through a counted set.** `add:` on a linked counted set needs no precondition, because
every order of the increments gives the same total.

```smalltalk
ann setRootObject: 'visits' value: ((ann getRootObject: 'visits') add: 'c1').
bob setRootObject: 'visits' value: ((bob getRootObject: 'visits') add: 'c1').
ann commit.
lesson check: 'two increments compose' is: (outcome value: bob) equals: 'committed'.
visits := db newTransaction getRootObject: 'visits'.
lesson check: 'and both are counted' is: (visits countOf: 'c1') equals: 2.
```

Once a program **reads** the counter, the value it read must still be right:

```smalltalk
ann setRootObject: 'bonus' value: ((ann getRootObject: 'visits') countOf: 'c1').
db newTransactionDo: [:s | s setRootObject: 'visits' value: ((s getRootObject: 'visits') add: 'c1')].
lesson check: 'a counter that was read is checked' is: (outcome value: ann) equals: 'conflict on count'.
```

The same reason lets two transactions add one element to a set:

```smalltalk
ann setRootObject: 'tagged' value: ((ann getRootObject: 'tagged') add: 'urgent').
bob setRootObject: 'tagged' value: ((bob getRootObject: 'tagged') add: 'urgent').
ann commit.
lesson check: 'two adds of one element' is: (outcome value: bob) equals: 'committed'.
```

And it lets two transactions append to a list:

```smalltalk
ann setRootObject: 'queue' value: ((ann getRootObject: 'queue') appendLast: 'from ann').
bob setRootObject: 'queue' value: ((bob getRootObject: 'queue') appendLast: 'from bob').
bob commit.
lesson check: 'two appends' is: (outcome value: ann) equals: 'committed'.
queue := db newTransaction getRootObject: 'queue'.
lesson check: 'in commit order' is: (queue getAt: 1) equals: 'from bob'.
```

The queue already held `'q1'`, and `PBList` positions start at 0, so position 1 is the first entry
appended after it.

## Edge: a lock made of a cell

The model has no locks built in. When a job must be done by one worker at a time, make the lock a
cell with an agreed name. Taking it is `newMutable:value:`, which requires that the cell does not
exist yet, so of two concurrent takers only one commits:

```smalltalk
ann newMutable: 'lock-invoicing' value: ((ann newDictionary setAt: 'owner' value: 'ann') setAt: 'expiry' value: 1000).
bob newMutable: 'lock-invoicing' value: ((bob newDictionary setAt: 'owner' value: 'bob') setAt: 'expiry' value: 1000).
ann commit.
lesson check: 'only one takes the lock' is: (outcome value: bob) equals: 'conflict on cell'.
```

The cell carries an **owner**, so anyone can see who holds it, and an **expiry**, because a worker
that crashed never removes its lock. (The program uses plain numbers for the times.) The expiry
only decides when another worker may try to take over. It is not what keeps the work safe, since
clocks differ and a slow worker may still be running. Safety comes from this: the holder reads the
lock **in the transaction that publishes its work**.

In the next program, "now" is 1500: Ann's lock, which expires at 1000, is out of date, so Bob takes it
over while Ann's transaction is still open. (In `'Ann''s'`, two quotes stand for one quote inside a
string.)

```smalltalk
ann := db newTransaction.
lock := ann getMutable: 'lock-invoicing'.
lesson check: 'Ann still holds it' is: (lock getAt: 'owner') equals: 'ann'.
ann setRootObject: 'invoice' value: 'INV-1'.
"Later (the time is 1500 here) Bob finds the lock expired and takes it over."
db newTransactionDo: [:s |
    ((s getMutable: 'lock-invoicing') getAt: 'expiry') < 1500 ifTrue: [
        s setMutable: 'lock-invoicing' value: ((s newDictionary setAt: 'owner' value: 'bob') setAt: 'expiry' value: 2500)]].
lesson check: 'the takeover makes Ann''s commit fail' is: (outcome value: ann) equals: 'conflict on cell'.
```

A takeover in between changes the cell Ann read, so her work is not published.

## Ask the database

The kind of the failed unit says which kind of write collided: `'cell'` for a mutable cell, `'root'`
for a replaced root, `'key'` for a dictionary key, `'count'` for a counter that was read, `'whole'` for
a whole collection. `unit` on the `PBConflictError` also answers the root and the key.

## The copy that drifts

The tempting design is a "latest value" that everyone overwrites, plus a log or a report that says
what happened. The two disagree as soon as one write silently replaces another. With a cell per
writer the values themselves keep every writer's fact; with a counted set the total is the sum of
the increments, not a number each writer computed for itself.

## The pitfall for Smalltalkers

In an image, assigning an instance variable always works: the last assignment wins, and that is
what you expect from an assignment. A database shared by many processes is not an image.
`setMutable:value:` here means "change it, provided nobody else did since I started".

## Where Python sees the same thing

`proto_db` 2.0.0rc6 applies the same rules to `set_mutable`, `set_root_object`, `append_last` and
the counted set's `add()`. It removed "the last writer wins" for the same reason, and a Python and a
Smalltalk writer of one cell conflict with each other.

## Exercises

1. Two clerks add the same new key with the same value. Do both commit?
2. Bob appends to the queue while Ann inserts at its head. Bob commits first. Does Ann commit?

Solutions. **1.** No. Each relied on the key being absent, and the second one finds it present,
whatever the value.

```smalltalk
ann setRootObject: 'phones' value: ((ann getRootObject: 'phones') setAt: 'c9' value: '900').
bob setRootObject: 'phones' value: ((bob getRootObject: 'phones') setAt: 'c9' value: '900').
ann commit.
lesson check: 'exercise 1: the same value still conflicts' is: (outcome value: bob) equals: 'conflict on key'.
```

**2.** No. `appendFirst:` moves every position, so it takes the whole list.

```smalltalk
ann setRootObject: 'queue' value: ((ann getRootObject: 'queue') appendFirst: 'first of all').
bob setRootObject: 'queue' value: ((bob getRootObject: 'queue') appendLast: 'at the end').
bob commit.
lesson check: 'exercise 2: an insertion takes the whole list' is: (outcome value: ann) equals: 'conflict on whole'.
```

## What this does not do

- An index can make a unit coarser: an indexed counted set also notes the count of an element it
  removes, a unique index makes two writers of one index key conflict, and a collection with an
  IVF-Flat vector index takes the whole collection for every write.
- A cell per writer moves the work to the reader, who must combine the cells.
- A counted set's count never goes below zero: a removal that finds nothing left is absorbed
  without a message. So it cannot enforce a rule such as "never take more than there is". That
  needs a read of the count, and so a conflict.
- The lock cell is a convention between programs that follow it. The database does not stop a
  program that never reads it.

The full list of operations and limits is on the
[concept page](../concepts/08-preconditions.md); what protoBaseST does not do at all is in
[not-done.md](../not-done.md).
