# Preconditions: what a commit checks

[Concept guide](README.md) · previous: [Modules and extension](07-modules-and-extension.md)

> **Status:** protoBaseST 0.6.0 works as this page says, and the programs of storage chapters 5
> and 6 show it running. 0.5.0 does not have this model. The model is the one of `proto_db` 2.0.0rc6.

Unlike the other pages of this guide, this one is about storage, not about the business model, and
it names messages: its table is the reference for which message protects what.

## The words this page assumes

- A **space** is a directory of files. It holds named **databases**; each commit adds one version to a
  database ([chapter 1](../tutorial/01-first-commit.md)).
- A **transaction** is a unit of work on one database. **Commit** publishes all of it or none of it; a
  commit that is refused is a **conflict**.
- A **root** is a named entry point of a database: a name and the value stored under it, which may be
  a collection (a dictionary, a set, a list) or a single value (a number, a string, a record).
- A **record** is a stored object with named attributes ([chapter 3](../tutorial/03-records.md)).
- A **mutable cell** is a second kind of named place, kept apart from the roots: it is created,
  set and removed by name ([chapter 7](../tutorial/07-mutables-and-history.md)).
- A **collection root** is a root whose value is one of the collections; an **object root** is a root
  holding anything else.
- A **tuple** (`PBTuple`) is a fixed sequence of values, stored as one value.
- To **publish** a commit is to make its new version the current one. The database does it holding a
  **lock**, so that one commit (or one group) is published at a time.
- A `PBDictionary` iterates its keys in order and a `PBHashDictionary` in the order of their hashes;
  for conflicts they behave alike.
- A **mutator** is a message that answers a changed version of a collection, such as `add:` or
  `setAt:value:`.
- A **counted set** (`PBCountedSet`) is a set that keeps, for each element, how many times it was
  added; `countOf:` asks for that number.
- An **index** lets a collection be searched by something computed from each element, its key. The
  **extractor** is what computes it ([chapter 17](../tutorial/17-indexes.md)).
- A **message** is what other languages call a method call: `all setAt: 'c1' value: 'Acme'` sends
  `setAt:value:` to `all`. [Reading the Smalltalk](../tutorial/model/reading-smalltalk.md) covers the
  syntax.

## Three situations in the ERP

The examples come from an ERP, the system in which a company keeps its customers, orders and stock.

**Two clerks, two keys.** The customers are a dictionary from code to name. Ann corrects customer
`c1` and Bob corrects customer `c2`, at the same time. If the database treats the dictionary as one
thing, one of them is refused and must redo the work, although nothing they did was related. On a
busy dictionary, every writer waits for every other.

**A counter.** The screen of a customer counts visits. Two clerks record a visit at once, each
reading 7 and writing 8. If both are stored, one visit is gone, so one of the two must be refused:
each wrote a number computed from the 7 it read. Yet what each clerk meant was "one more", and two
of those can be applied in any order, with the same result.

**A blind write.** Ann blocks a customer's credit by setting a mutable cell. Bob, whose transaction
started before Ann's commit, sets the same cell to "30 days". He never read it. If the database
stores what arrives last, the block disappears and nobody is told. That is a **lost update**.

A rule about "the whole root that was read", as in protoBaseST 0.5.0, is too coarse for the first
two, and checks nothing in the third, where nothing was read.

## The idea in plain words

**Every operation writes down what it relied on.** A transaction starts from one version of the
database and reads only that one. Each thing it does leaves a note: "customer `c1` was `'Acme'`",
"the credit cell held `'ok'`", "there was no customer `c3`". It also leaves the change it wants:
"`c1` becomes `'Acme SA'`", "one more visit".

At commit, the notes are checked against the version that is current then. If every note is still
true, the changes are applied to the current version. If one is false, nothing is published and the
program is told which one.

So the two clerks both commit: their notes are about different keys. A write made without reading
is called a **blind write**. A blind write that **sets** a value still leaves a note, so Bob's is
refused: setting the cell noted what it held when he started, and that note is false. A blind write
that only **adds** something (`add:` on a set or a counted set, `appendLast:` on a list) needs no
note, because every order gives the same result.

The counter depends on what the clerks ask. Reading 7 and writing 8 is still refused for the second
one, and so is reading the count and then adding one: a count that was read is a note, "it was 7".
The two visits both count only when the counter is a counted set (here one with no index) and each
clerk says `add:` **without reading the count**. That message needs no note.

## Their names

- The version a transaction started from is its **base**. It never changes.
- The version the commit is applied to is the **current** one: the last one published or, inside a
  group of commits published together (the database may publish several waiting commits at once), the
  one the previous commit of the group produced.
- A note is a **precondition**, mostly of the form "this unit holds, at commit, what it held in the
  base" (some are weaker, such as "this element is still present"; the tables below give each).
- A change is an **intention**: "this unit becomes this value", or an adjustment such as "one more".
- The portion of state a precondition protects is a **unit**: a dictionary key, a set element, a
  counted element, a list position, a mutable cell, a root, a whole collection, the entries that an
  index keeps under one key (a **group** of the index), a range of keys. **Absent** is a value too: creating is going from absent to a value.
- A collection that a transaction read from a root is a **linked collection**: it records the reads
  made through it, and each version derived from it carries its intentions.

```text
  base version                    transaction                      current version
  ------------                    -----------                      ---------------
  c1 = 'Acme'    --- read --->    precondition: c1 = 'Acme'  --- checked ---> c1 still 'Acme'?
  c2 = 'Globex'                   intention:    c1 := 'Acme SA'              c2 changed by Bob: not our unit
                                                             --- all true ---> apply the intentions
                                                             --- one false --> PBConflictError, nothing written
```

Three rules make this exact:

- Values are compared by their **exact form**, the bytes they are stored as, not by `=`: `10`
  replaced by `10.0` is a change, although `10 = 10.0` answers true.
- Values, not version numbers: a value the database stores in place (a number, a short string) is
  compared by value, so one that changed and changed back holds the precondition. A value it stores
  **apart, as its own atom**, is compared by identity, so writing an equal one again is still a change.
  That is a record or a collection, wherever it is, and, as the value of a `PBDictionary` key, a
  string of 256 characters or more or a byte array of 256 bytes or more
  ([chapter 6](../tutorial/06-blind-writes.md#changed-and-changed-back) runs it).
- The expected value is always the base's, and the first operation that observes a unit records it.

The result of the committed transactions is the one you would get by running them one at a time, in
the order they committed (**serializable**). Where an operation has no smaller unit that is known to be safe,
the database takes a bigger one: an extra conflict is acceptable, a wrong state is not.

## Reading is declaring

Whatever a transaction read is taken as necessary for its logic, and must be unchanged at commit,
even if the transaction writes something else: **your reads count, not only your writes**. A count
of the customers declares that no customer was added or removed. Do not read what your logic does
not need.

## How a collection is changed

```text
read it from the root      all := t getRootObject: 'customers'.
derive a new version       all setAt: 'c1' value: 'Acme SA'
assign it to the same root t setRootObject: 'customers' value: ...
```

Only the version assigned back to **the same root of the same transaction** publishes its changes.
The assignment itself adds no precondition on the root's content: the commit checks what you did to
the collection and applies those changes to the current one. Each version carries the changes of the
versions it was derived from, so derive the second change from the first change's answer; two
versions derived from the same one do not add up, and only the one you assign is published.

A collection built with `newDictionary` (a new, empty dictionary, asked of the transaction), taken from another root, another transaction (an ended one
included) or a snapshot, is not linked: assigning it **replaces** the root, compared with the root's
base value. If you store a linked collection anywhere else (under another root, in a cell, a record
or a tuple), the commit also requires that the root you read it from is unchanged as a whole. Fine
units exist only for the collection that is the direct value of a root, so a collection nested in a
record or in another collection is part of that unit. They exist only for the collection classes
themselves: a root holding an instance of your own subclass that overrides a listed message is one
unit.

## The closed list

Only the messages below have units smaller than the whole. **Any message not listed takes the
whole collection**, both for reads and for writes. "-" means no precondition: every order gives the
same result.

### Writes

| Message | Precondition | Intention |
| --- | --- | --- |
| `setRootObject:value:` with a version derived from the collection this transaction read from that root (linked) | none of its own: reading the root already recorded that it is still there, of the same class | the changes made in that version, applied to the current collection |
| `setRootObject:value:` with a value that is not linked | the root holds its base value, absent included | the root holds the value |
| `removeRootObject:` | the root holds its base value | the root is absent |
| `newMutable:value:` | the cell is absent | the cell holds the value |
| `setMutable:value:`, `removeMutable:` | the cell holds its base value | the value, or absent |
| `setAt:value:`, `removeAt:` (`PBDictionary`, `PBHashDictionary`) | the key holds its base value, absent included | the value, or absent |
| `add:` (`PBSet`) | - | the element is present |
| `remove:` (`PBSet`) | the element is present if the base had it, absent if it did not | the element is absent |
| `union:`, `difference:` (`PBSet`) | as `add:` (`union:`) or `remove:` (`difference:`) of each element | as `add:` or `remove:` of each element |
| `intersection:` (`PBSet`) | the whole set | |
| `add:`, `remove:` (`PBCountedSet`) | - (counts compose) | one adjustment per element |
| `appendLast:`, `extend:` (`PBList`) | - | appended, in commit order |
| `setAt:value:` at a position the list had in the base | that position holds its base value | the value |
| `insertAt:value:`, `removeAt:`, `appendFirst:`, `sliceFrom:to:`, `head:`, `tail:`, `setAt:value:` at a position the transaction appended, a negative position or one outside the list (`PBList`) | the whole list | |
| `addIndex:`, `removeIndex:` | the whole collection; a catch-up applies only if the transaction does nothing else with it (below) | |
| any other mutator | the whole collection | |

An index can make a removal stricter. On an **indexed** counted set, a removal also records the
element's count, so it conflicts with any concurrent change of that count, an `add:` included. On a
set, two removals of one element conflict with or without an index; with an index, a removal of an
element the same transaction had already written also requires that the element is as it was in the
base.

(`PBRepeatedKeysDictionary`, a dictionary with several records per key, can be read but not written
in protoBaseST, so it appears only in the next table.)

### Reads

The queries, pagers, windows and indexes named in this table are the subject of chapters
[17](../tutorial/17-indexes.md) to [20](../tutorial/20-vector-search.md); you do not need them for
chapters 5 and 6.

| Message | Precondition recorded |
| --- | --- |
| `getRootObject:` of an absent root | it is still absent |
| `getRootObject:` of an object root | it holds its base value |
| `getRootObject:` of a collection root | it is still present and of the same class; not its content |
| `rootNames`, `mutableNames` | the set of names is unchanged |
| `getMutable:` | the cell holds its base value, absent included |
| `getAt:`, `has:` (`PBDictionary`, `PBHashDictionary`) | that key |
| `has:` (`PBSet`) | presence or absence of that element |
| `has:`, `countOf:` (`PBCountedSet`) | the count of that element |
| `getAt:`, `has:` (`PBRepeatedKeysDictionary`) | the records of that key |
| `getAt:` at a position of the base (`PBList`) | that position |
| `indexNames` | the set of index definitions |
| `getIndex:` | the whole collection and the index definitions |
| a query answered by an equality-index lookup | the group of that key |
| a query answered by a range-index scan; `keysAfter:`, `keysAfter:do:`; a window of dictionary keys | a range: no key inside it changed |
| `size`, `count`, `do:`, `keys`, `isEmpty`, `keyAtPosition:`, `positionOf:`, `getAt:` of a list at a position the transaction appended, a negative position or one outside the list, a query without an index, a vector search, a pager | the whole collection |

A value you reached from a recorded read needs no further record, because values do not change.
The exception is a mutable cell: a value can name a cell, and reading what the cell holds is a
`getMutable:`, with its own precondition.

A range covers what the answer depended on: `keysAfter:do:` left early covers only up to the last
key it gave, and a window that skips rows covers from the first key. `keysAfter:` also covers the
key it starts from, so a change of that key conflicts although it was not returned (stricter than
needed, and safe). One transaction records at most 1024 fine preconditions and ranges for one
collection root. When it would record one more, they are all replaced by a single precondition on the
whole collection.

## The snapshot is the escape

A snapshot (`snapshotAt:`) reads a committed version and records **nothing**. A summary computed
from it may be stale, and the commit accepts it. It is the analogue of the relational isolation
level READ COMMITTED, and using it is how you say "old is fine here".

## Patterns

**A block given to `run:` may run several times.** `run:` retries on a conflict with a new base.
Send messages and call other systems after it returns.

**Verify and add.** "Add only if absent" reads first, and how it reads decides what collides:

| How existence is checked | Unit |
| --- | --- |
| `getAt:` or `has:` of the key or element | that key or element |
| a lookup in an equality index | the group of that index key |
| a unique index (`PBEqualityIndex name:keySpec:unique:`) | enforced by the database, even if the program did not look |
| walking the collection, or a query with no equality index | the whole collection |

**Verify a reference.** A record that names another is right only while the target exists. The
transaction that writes the reference reads the target (`has:`, `getMutable:`), so a concurrent
removal is a conflict.

**Identifiers without a shared counter.** A counter that every writer reads and increments is one
unit that everyone wants. Make identifiers in the transaction instead: a UUID (`UUID new`, from
protoST's `uuid` library), or one that starts with the time if creation order matters.

**Instead of "the last writer wins"**, use a cell per writer, or a counter kept as a
`PBCountedSet` and changed with `add:` and `remove:`.

**Lock cells.** There are no locks in the core. A lock is a cell with an agreed name: taking it is
`newMutable:value:`, releasing it is `removeMutable:`. It must carry an **owner** and an
**expiry**, because a crashed owner never removes it. The expiry only lets another worker take
over; safety comes from the holder reading the lock cell in the transaction that publishes its
results.

**No compaction may take a base away.** A transaction keeps its base, the committed version it
started from, until it commits or aborts: its preconditions are checked against it, and its reads
and its snapshot read it. protoBaseST never compacts a storage (segments are only appended), and any
future storage compaction must keep the base of every open transaction readable.

## Indexes

No code of yours runs while the database is publishing. An index needs its extractor, which may be
your code, so the database runs it before the publication, for the elements the transaction changed;
while publishing, under a lock, it uses only the keys computed then. So an extractor must be pure: it
computes the key from the element alone, and one that reads through a transaction fails. A write to an indexed collection also declares that its set of indexes is
unchanged. An IVF-Flat vector index cannot be kept from single keys, so writes to a collection that
has one take the whole collection.

`addIndex:` takes the whole collection, so on a busy one it would rarely commit. There is one help,
with a condition: when the transaction does **nothing else** with that collection (no other read and
no other write of it; asking for `indexNames` is allowed) and others change the collection while the index
is being built, the database adds the changed elements to the index and looks again. It does this at
most three times; if the collection has changed once more, the commit conflicts. A transaction that
adds an index and also reads or writes the collection conflicts on the whole collection if anyone
changed it. So add an index in a transaction of its own.

## The commit, step by step

1. A transaction that wrote nothing ends there. It never conflicts. (Writing the value something
   already had is still a write.)
2. **Preparation**, without the lock: index keys, and the new values are written to storage.
3. **Pre-pass**, without the lock: every precondition is checked against the last published
   version and the intentions are applied to it. A conflict is found before taking the lock.
4. **Publication**, with the lock: if nothing was published since the pre-pass, its result is used;
   otherwise the preconditions are checked again against what was published between the pre-pass and
   now, and the intentions are applied again.

## The pitfall: not one object, one unit

A Smalltalker who knows an object database may expect conflicts per object, with special classes
for busy collections. The comparison, which we hold loosely and ask to be corrected on:
protoBaseST stands in the tradition GemStone opened, optimistic transactions over a persistent
object graph with conflicts found at commit. As we understand it, GemStone detects conflicts per
object, offers reduced-conflict classes (such as `RcCounter` and `RcKeyValueDictionary`) for hot
shared collections, and offers explicit object locks. Here there is no special class to choose: the
unit follows from the **message** you sent, and a message the database cannot prove safe falls back
to the whole collection. Three habits to check:

- **Your reads count.** Iterating a collection and writing elsewhere fails if the collection changed.
  Whether GemStone's default configuration would refuse the same is not verified here
  ([Coming from GemStone/S](../tutorial/gemstone.md)).
- **There is no unit below a root's collection.** A dictionary inside a record is one unit with the
  record; it does not conflict on its own.
- **Do not carry a collection into another transaction.** Read it again from the root. A collection
  kept from an ended transaction, assigned in a new one, replaces the whole root with old content,
  and commits if nothing changed the root during the new transaction.

## Why it matters

Unrelated writers stop colliding, additions compose, and a concurrent write is never silently
overwritten. The same rules,
with the same unit names, are applied by Python and by Smalltalk on one database, so neither can
break what the other relied on. Older software would not apply these rules, so a database
directory (a space) that was written under this model is marked with a format version, 7, and the
upgrade is one-way: `proto_db` software older than the model can neither read nor write it, and
protoBaseST 0.5.0 reads it but refuses to write it, with `PBNotSupportedError`. protoBaseST 0.6.0
sets the mark at every commit and never lowers it.

## What the model leaves to you

None of these can produce a state that no one-at-a-time order produces. Each costs conflicts or
throughput.

- **Hot keys.** Of many transactions on one unit, one commits per attempt.
- **Traversals.** A transaction that walks a collection and then writes collides with any change in
  it.
- **No fairness.** A long transaction can use up its retries; nothing orders competing retries.
- **One ordering point.** A space publishes one commit at a time (or one group), so write
  throughput does not grow with cores.
- **Plans decide units.** The same query declares a group or the whole collection, depending on
  whether the planner used the index.
- **Two transactions are two.** Reading in one and writing in another is not detected.
- **A catch-all sees only real errors.** A handler that catches everything (`on: Exception do:`) around a
  read, a mutation or a commit changes nothing: the database's own checks signal nothing, so the handler
  runs only for an error (decision P4-100).

## Where it runs

Chapters [5 (Transactions and conflicts)](../tutorial/05-transactions-and-conflicts.md) and
[6 (Writing without reading)](../tutorial/06-blind-writes.md) of the storage tutorial run these
situations; their programs check every outcome themselves and run with the tests. See
[From idea to chapter](README.md#from-idea-to-chapter).

The claim that the result is serializable is tested two ways. A **serial history** runs the transactions that
committed one at a time, in commit order. Each committed transaction must read and do what it read and did in the
concurrent history, and the final state must be the same. A **history verifier** reads every committed version and
recomputes from the stored records what a rule depends on, such as a customer's committed amount against its
credit limit. It trusts none of the database's own computations. In the tests, the serial history checks seeded
concurrent histories of every family of semantic write, and it reports an error when a defect is planted in the
engine. The history verifier checks one workload, order entry under a credit rule. It reports the violations
and mismatches that raw writes plant in the stored data, but it is not run against a defect planted in the
engine (decision P5-45).
