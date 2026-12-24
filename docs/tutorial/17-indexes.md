# 17. Indexes

<!-- example: examples/tutorial/17_indexes.st -->
Program: [examples/tutorial/17_indexes.st](../../examples/tutorial/17_indexes.st).
Previous: [16. Operating a cluster](16-operating-a-cluster.md). Next: [18. Queries and the planner](18-queries-and-plans.md).

> **protoBaseST 0.3.0** (the
> [indexed-queries spec](../superpowers/specs/2026-11-18-indexed-queries-design.md)). Every block
> below comes from the chapter's program, which runs as a test and checks what it shows.

Chapter 4 answered questions in two ways: a walk over the collection, or a second collection the
program keeps itself. This chapter shows why both stop working as the data and the number of
writers grow, and what `proto_db` does instead: the index becomes part of the collection.

The program builds 600 people: four cities in turn (Lima, Oslo, Paris, Rome), ages 18 to 77, ten
people of each age.

## The obvious solution: walk

```smalltalk
walk := [:ps :city | | found |
    found := 0.
    ps do: [:p | (p at: 'city') = city ifTrue: [found := found + 1]].
    found].
lesson check: 'a walk finds the people in Oslo' is: (walk value: (db newTransaction getRootObject: 'people') value: 'Oslo') equals: 150.
```

It is correct, and it is the right answer for 600 elements read once. Its cost is the size of the
collection, whatever the answer: finding one person among a million reads a million records.
In protoBaseST a stored record that is not in memory is also a lazy load and a decode, so the
cost per element is not small. Measured in the final comparison on records in memory (bench Q1,
RUNS=5 interleaved, the minimum, [deviations.md](../deviations.md#the-final-comparison-plan-task-10)): one
lookup by a walk took 3.9 ms at 10^2 elements, 41 ms at 10^3 and 483 ms at 10^4; by an equality
index, 0.66 to 0.85 ms at every one of those sizes. A stored collection adds a load and a
decode per record the walk reads.

## The next obvious solution: keep the lookup yourself

Chapter 4 kept a second root, a dictionary from a year to the set of books, updated in the same
transaction as the books. The program here builds the same for cities, once:

```smalltalk
db newTransactionDo: [:t |
    | byCity |
    byCity := t newDictionary.
    (t getRootObject: 'people') keysAndValuesDo: [:id :p |
        byCity := byCity setAt: (p at: 'city') value: ((byCity getAt: (p at: 'city') default: PBSet new) add: id)].
    t setRootObject: 'byCity' value: byCity].
```

Then a writer adds a person and does not touch `'byCity'`. It might be a program written a year
later, or the Python side of chapter 11, which has never heard of a root named `'byCity'`:

```smalltalk
db run: [:t |
    t setRootObject: 'people' value: ((t getRootObject: 'people')
        setAt: 600 value: (t newObject: { 'name' -> 'person600'. 'city' -> 'Oslo'. 'age' -> 40 }))].
tr := db newTransaction.
lesson check: 'the walk sees the new person' is: (walk value: (tr getRootObject: 'people') value: 'Oslo') equals: 151.
lesson check: 'the hand-kept index does not, and nothing said so'
    is: ((tr getRootObject: 'byCity') getAt: 'Oslo') count equals: 150.
```

This is how a hand-kept index fails, and none of it is a bug in the program that kept it:

- **Every writer must remember it**, in both languages, forever. The database does not know that
  `'byCity'` describes `'people'`; to the database they are two unrelated roots.
- **Conflict checks do not help.** A writer that changes `'people'` and forgets `'byCity'` commits
  cleanly: its preconditions hold (chapter 6), because nobody else changed what it read. Nothing
  keeps the second root in step with the first.
- **Nothing checks that the two agree.** The stale answer is a valid answer to the database. It
  is found later, by someone else, as a wrong report.

## An index is part of the version

`proto_db`'s answer is to make the index a field of the collection version itself. A collection
carries an index set; `addIndex:` builds the index over the elements held now and answers a new
version of the collection, holding both.

```smalltalk
db run: [:t |
    t setRootObject: 'people' value: (((t getRootObject: 'people')
        addIndex: (PBEqualityIndex name: 'by_city' path: 'city'))
        addIndex: (PBRangeIndex name: 'by_age' path: 'age'))].
people := db newTransaction getRootObject: 'people'.
lesson check: 'two indexes, part of the version' is: people indexNames equals: #('by_age' 'by_city').
oslo := (PBQuery from: people) where: ((PBField path: 'city') eq: 'Oslo').
lesson check: 'the index answers what the walk answered' is: oslo count equals: 151.
lesson check: 'and the planner used it' is: (oslo explain at: 'plan') equals: 'IndexLookup'.
```

(`PBQuery` and `explain` are chapter 18's subject; here they only ask the question.)

The decisive property is where the index is updated: **in every mutator**, in the transaction's
own thread, before the commit. `setAt:value:` computes the new tree of the dictionary and the new
version of each index in one step and answers one new collection holding both
(`proto_db`, `collections/base.py` lines 1-13). There is no code path that answers a collection with a
stale index, so a writer cannot forget: the writer that added person 600 above would have updated
`'by_city'` without knowing it existed.

Why not at commit time, in the publisher, for the roots that changed? Because a transaction reads
back its own uncommitted versions (chapter 5), and those would then disagree with their own
indexes until the commit; and a snapshot could see an index ahead of or behind its data.

The index costs no copy of itself per write. It is an immutable tree beside the data, and each new
version shares every unchanged subtree with the last (path copying, chapter 2): a write copies
about the height of the index's trees.

## Every change, and every snapshot

```smalltalk
inCity := [:ps :city | ((PBQuery from: ps) where: ((PBField path: 'city') eq: city)) count].
before := db newTransaction.
db run: [:t | | ps |
    ps := t getRootObject: 'people'.
    ps := ps setAt: 0 value: ((ps getAt: 0) with: 'city' value: 'Oslo').
    ps := ps removeAt: 1.
    t setRootObject: 'people' value: ps].
after := db newTransaction getRootObject: 'people'.
lesson check: 'person 0 left Lima' is: (inCity value: after value: 'Lima') equals: 149.
lesson check: 'person 0 came to Oslo, person 1 left it' is: (inCity value: after value: 'Oslo') equals: 151.
lesson check: 'the snapshot taken before keeps its own index' is: (inCity value: (before getRootObject: 'people') value: 'Lima') equals: 150.
lesson check: 'validate: every index equals a scan'
    is: ([after validate. 'clean'] on: PBCorruptionError do: [:e | e messageText]) equals: 'clean'.
```

Replacing person 0 by a version living in Oslo moved it from one key group of `'by_city'` to
another; removing person 1 took it out of the Oslo group. The transaction opened before the commit
still reads its own snapshot, and the snapshot's indexes are the snapshot's: an index is never
shared between versions in a way that could leak a later change into an earlier one.

`validate` compares every index of the collection with a scan of its elements and signals
`PBCorruptionError` on any difference. It is how a test, or a suspicious operator, checks the
invariant this whole design rests on: **for every collection, every index configuration and every
query, an index answers the same multiset of elements as a full scan.** `proto_db` property-tests
it (`tests/property/test_index_equals_scan.py`); protoBaseST will port that test (spec 7.2).

## Two writers of an indexed root

```smalltalk
mine setRootObject: 'people' value: ((mine getRootObject: 'people')
    setAt: 700 value: (mine newObject: { 'name' -> 'person700'. 'city' -> 'Oslo'. 'age' -> 30 })).
theirs setRootObject: 'people' value: ((theirs getRootObject: 'people')
    setAt: 701 value: (theirs newObject: { 'name' -> 'person701'. 'city' -> 'Oslo'. 'age' -> 31 })).
mine commit.
lesson check: 'the second writer composes: its intentions are reapplied'
    is: ([theirs commit. 'committed'] on: PBConflictError do: [:e | e unit kindName]) equals: 'committed'.
after := db newTransaction getRootObject: 'people'.
lesson check: 'both writes are there, the index counts them' is: (inCity value: after value: 'Oslo') equals: 153.
lesson check: 'and the new version keeps its indexes' is: after indexNames equals: #('by_age' 'by_city').
```

Each transaction reads `'people'` and writes the changed version; the mutator `setAt:value:`
maintains both indexes in the caller, before the commit. The second commit finds that its base
changed, but the two wrote different keys and changed no index definition, so its intentions (one
`setAt:value:`) are reapplied on the new version: both people are there, and the indexes count
them. The keys the reapplication needs were computed before the commit, in the caller, so the
commit runs no extractor (`proto_db` rc6 R24; the guide:
[Writes onto an indexed root](../queries.md#writes-onto-an-indexed-root)). Two writers of the same
key still conflict, on that key, and so does a write over a concurrent `addIndex:`.

Until protoBaseST's phase 4 both writes here were blind (a new dictionary holding one person) and
the commit merged them, replaying each transaction's intents through the current version's
mutators inside the commit. `proto_db` rc6 retired that merge (R11: a collection assigned to a root
replaces it, compared with its base), and protoBaseST did too; since phase 4's Task 13 the
reapplication of a linked write takes its index keys from the commit's preparation instead.

## What an index costs on every write

Nothing is free. Each index adds, per write, a new version of two trees (the key groups and the
members of one group) on top of the collection's own. protoBaseST's tree operations are 12 to 31
times slower than `proto_db`'s ([deviations.md](../deviations.md#avl-operations)), so this cost
matters here more than in Python:

| Indexes on the collection | Commits per second, one element per commit, 600-element `PBDictionary` (protoBaseST / `proto_db`) |
|---|---|
| 0 | 42 / 147 |
| 1 (a `PBEqualityIndex`) | 14.5 / 114 |
| 3 (an equality, a range and an extractor index) | 6.3 / 79 |

Measured on one quiet machine, five runs each, the minimum (bench M1, the final comparison,
[deviations.md](../deviations.md#the-final-comparison-plan-task-10)). Each index costs about 45 ms per commit here, 2 ms in `proto_db`.

So the question the design left open (risk R1 of the specification: may indexed writes be slow
enough to dominate commits?) has a measured answer: **here they do.** Index work is 65 % of a
commit's time with one index and 85 % with three; in `proto_db` it is 22 % and 46 %. No speed
claim is made; the cost is the tree work, paid by every write to an indexed collection.

The rule that follows is `proto_db`'s: **index what you query**, and nothing else.

## Equality and range indexes

Both kinds store the same structure: a tree of *key groups*, ordered by the format's order key
(chapter 4), each group holding its members with a count. Duplicates are kept, so a `PBList`
holding an element twice is indexed twice, and a plan answers the stored elements themselves, never
an equal representative: `1`, `1.0` and `Decimal 1.00` are one key and three values.

| Kind | Answers | Also |
|---|---|---|
| `PBEqualityIndex` | `eq:`, `in:`, `ne:`, `isNone`, `notNone` | |
| `PBRangeIndex` | the same, and `<`, `<=`, `>`, `>=`, `between:and:` and its three half-open forms | yields its elements in key order, which ordered reads and pages use (chapter 19) |

A `PBVectorIndex` is maintained the same way since 0.4.0: every mutator runs its
hooks, as `proto_db`'s do ([chapter 20](20-vector-search.md)). An index of a kind protoBaseST does
not know is not: a collection holding one keeps refusing every change, naming it, because
maintaining its other indexes and not that one would write a stale index (spec 3.3, ruling IQ5a).

## Keys: paths, MISSING and nil

An index is defined by its *key spec*: a path (`'city'`, or `'address.zip'` to reach into a nested
record or map), the element itself, or a named extractor. A path step through an absent attribute
yields `PBMissing default`, the format's `MISSING`; an explicit `nil` stays `nil`. **Absence is not
a value**, and the two are different keys:

```smalltalk
contacts := db newTransaction getRootObject: 'contacts'.
spec := PBKeySpec path: 'address.zip'.
lesson check: 'an explicit nil stays nil' is: (spec extract: (contacts getAt: 1)) equals: nil.
lesson check: 'an absent zip is MISSING' is: (spec extract: (contacts getAt: 2)) equals: PBMissing default.
lesson check: 'no address at all is MISSING too' is: (spec extract: (contacts getAt: 3)) equals: PBMissing default.
zip := PBField path: 'address.zip'.
count := [:predicate | ((PBQuery from: contacts) where: predicate) count].
lesson check: 'eq: nil finds the explicit nil only' is: (count value: (zip eq: nil)) equals: 1.
lesson check: 'isNone finds nil and MISSING' is: (count value: zip isNone) equals: 3.
lesson check: 'notNone finds the rest' is: (count value: zip notNone) equals: 1.
lesson check: 'ne: matches present keys only' is: (count value: (zip ne: '1010')) equals: 1.
```

The four contacts are Ada (zip `'1010'`), Bob (zip `nil`), Cy (an address without a zip) and Di (no
address). `ne: '1010'` finds Bob only: a `nil` zip is present and different, while Cy's and Di's
zips are absent, and an absent key satisfies no comparison at all. That rule is `proto_db`'s
(decision D28), and it is why chapter 18 shows that `not (x = 5)` and `x ne: 5` are different
questions.

Private and reserved names are never read by a path step, and a `PBObject`'s own attributes are
the only ones a step sees.

## Extractors

A key can also be computed: a block registered under a name, in every process that uses the
index. Only the name is stored in the database, never the block.

```smalltalk
Error subclass: #NamelessPerson.
PBKeySpec registerExtractor: 'name_length' block: [:p | | n |
    n := p at: 'name'.
    n isNil ifTrue: [NamelessPerson signal: 'a person without a name'].
    n size] version: '1'.
db run: [:t |
    t setRootObject: 'people' value: ((t getRootObject: 'people')
        addIndex: (PBRangeIndex name: 'by_name_length' keySpec: (PBKeySpec extractor: 'name_length')))].
people := db newTransaction getRootObject: 'people'.
lesson check: 'names of nine characters, by the extractor index'
    is: ((PBQuery from: people) where: ((PBField extractor: 'name_length') eq: 9)) count equals: 503.
lesson check: 'a name keeps its meaning: rebinding it is refused'
    signals: PBValidationError containing: 'name_length'
    during: [PBKeySpec registerExtractor: 'name_length' block: [:p | (p at: 'name') size + 1] version: '1'].
```

**The purity contract.** An extractor must be a pure function of the element: the same element
always gives the same key, whatever the time, the process or any state outside the element. The
index stores the keys the block computed; an extractor that reads the clock, a counter or a global
gives keys that no later scan can reproduce, and the index then disagrees with its elements
silently. Nothing can check purity, so it is a documented contract, as in `proto_db`
(`keyspec.py` lines 60-83). The block must also be thread-safe: it may run on any actor.

**A name keeps its meaning.** The name and the declared version are the extractor's identity
across processes, never its code. Binding a registered name to another block is refused; changing
what an extractor computes needs a new name or a new version, and a rebuilt index, exactly as
changing an index definition does.

**Another process.** A database written by a process that registered `'name_length'` can be read by
one that did not: a lookup reads only the stored trees. But any change to that collection, or a
`validate`, needs the extractor and signals `PBValidationError` naming it and telling the program to
register it. It is never rebuilt or dropped silently.

## A failing extractor fails at the call

A mutator of an indexed collection runs its extractors in the transaction's own thread, at the
call, so an exception an extractor raises reaches the program there, before anything is committed.
protoBaseST adds no error class of its own and does not wrap it, because `proto_db`'s
`KeySpec.extract` does not either (`keyspec.py`, `KeySpec.extract`).

```smalltalk
lesson check: 'the mutator that runs the failing extractor signals the block''s own error'
    signals: NamelessPerson containing: 'a person without a name'
    during: [(nameless getRootObject: 'people') setAt: 800 value: (nameless newObject: { 'city' -> 'Oslo' })].
nameless abort.
named setRootObject: 'people' value: ((named getRootObject: 'people') setAt: 801 value: (named newObject: { 'name' -> 'person801'. 'city' -> 'Oslo' })).
named commit.
people := db newTransaction getRootObject: 'people'.
lesson check: 'the other commit went through' isTrue: (people has: 801).
lesson check: 'and the failed one left nothing behind' isTrue: (people has: 800) not.
```

The nameless person never reaches the root: `setAt:value:` on the indexed collection ran
`'name_length'`, which failed, and the transaction is aborted with nothing written. *Retired (phase
4, Task 8):* until then a blind write of a new, unindexed dictionary passed every check in its own
transaction and failed only in the commit, when the merge ran the extractor there (ruling IQ1); no
application code runs in a commit any more.

The check names the program's own class, `NamelessPerson` (an `Error` subclass the program
defines), not `Error`: the commit signals exactly the block's exception, neither wrapped in a
protoBaseST error nor replaced by one. Because the exception is the block's own, its class and its
text are all the caller learns. An extractor that can
fail should say in its message what it was extracting, as `'name_length'` does above ("a person
without a name").

## What to take away

- A walk costs the size of the collection; a hand-kept index costs every writer's memory, and fails
  silently.
- An index is part of the collection version: every mutator answers data and indexes computed
  together, and a snapshot keeps its own.
- An index costs a tree update per write: index what you query.
- `MISSING` is not `nil`; an absent key satisfies no comparison.
- An extractor is a named, pure block, registered in every process that changes the collection; if
  it fails, the mutator call signals the block's exception, in the caller.
