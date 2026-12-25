# 11. One directory, two languages

<!-- example: examples/tutorial/_interop_write.st -->
<!-- example: examples/tutorial/11_python_side.py -->
<!-- example: examples/tutorial/_interop_read.st -->
<!-- example: examples/tutorial/_indexed_change.st -->
<!-- example: examples/tutorial/11_indexed_python_side.py -->
Program: [examples/tutorial/11_python_interop.sh](../../examples/tutorial/11_python_interop.sh),
which runs [_interop_write.st](../../examples/tutorial/_interop_write.st),
[11_python_side.py](../../examples/tutorial/11_python_side.py) and
[_interop_read.st](../../examples/tutorial/_interop_read.st) on one directory; and, for the
indexed section, [examples/tutorial/11_indexed_interop.sh](../../examples/tutorial/11_indexed_interop.sh).
Previous: [10. Crashes and reopening](10-crash-recovery.md). Next: [12. What is refused, and why](12-refusals.md).

This is the reason protoBaseST exists. It is not a Smalltalk database with an export format: its
files *are* `proto_db`'s files (records of format 4 under roots of version 7, the format of `proto_db` 2.0.0rc6), so a Python program and a
protoST program open the same directory, read the same versions and commit on top of each other.

## protoST writes

```smalltalk
PBObject subclass: #Book.

Book class >> typeName
  ^ 'tutorial.interop.Book'.

PBObjectSpace registerAtomClass: Book.
```

```smalltalk
db newTransactionDo: [:tr |
    tr newMutable: author name value: 'Adele Goldberg'.
    tr setRootObject: 'books' value: ((tr newDictionary
        setAt: 1 value: (Book withAll: {
            'title' -> 'Smalltalk-80: The Language'.
            'author' -> author.
            'price' -> (Decimal fromString: '54.90').
            'published' -> (CalendarDate year: 1989 month: 1 day: 1).
            'cover' -> #[137 80 78 71] }))
```

## Python reads, and commits

The Python class declares the same type name; the name, not the class, is what the file holds:

```python
class Book(DBObject):
    """A book, the Python class of tutorial.interop.Book."""

    __type_name__ = "tutorial.interop.Book"
    __type_aliases__ = ()
```

```python
    first = books.get_at(1)
    assert isinstance(first, Book), type(first)
    assert first.title == "Smalltalk-80: The Language", first.title
    assert first.price == Decimal("54.90") and str(first.price) == "54.90", first.price
    assert first.published == date(1989, 1, 1), first.published
    assert first.cover == b"\x89PNG", first.cover
    assert first.author.get(tx) == "Adele Goldberg"
```

Each value arrives as the Python value of its kind: a `Decimal` with its scale, a `date`, `bytes`,
a `MutableObject` that reads the same cell. Python then adds a book, renames the author through
the cell and replaces the dictionary of tags with a new one, without reading it (a blind write), in one
commit:

```python
    def work(tx):
        books = tx.get_root_object("books")
        tx.set_root_object("books", books.set_at(3, Book(
            title="Smalltalk-80: The Interactive Programming Environment",
            author=books.get_at(1).author,
            price=Decimal("47.50"),
            published=date(1984, 1, 1),
            cover=b"")))
        tx.set_mutable("author:goldberg", "Adele J. Goldberg")
        tx.set_root_object("tags", tx.new_dictionary().set_at("from", "python"))
```

`proto_db`'s own verifier (`python -m proto_db.tools.verify DIR`) then checks the whole
directory.

## protoST reads Python's commit

```smalltalk
lesson check: 'Python''s book is a Book here' is: third class equals: Book.
lesson check: 'its title' is: (third at: 'title') equals: 'Smalltalk-80: The Interactive Programming Environment'.
lesson check: 'its price, a Decimal with its scale' is: (third at: 'price') printString equals: '47.50'.
lesson check: 'its date' is: (third at: 'published') equals: (CalendarDate year: 1984 month: 1 day: 1).
lesson check: 'its author is the same cell' is: (third at: 'author') name equals: 'author:goldberg'.
lesson check: 'renamed by Python' is: ((third at: 'author') get: tr) equals: 'Adele J. Goldberg'.
```

```smalltalk
db newTransactionDo: [:t | t setRootObject: 'tags' value: ((t getRootObject: 'tags') setAt: 'and' value: 'protoST')].
lesson check: 'both tags' is: (db newTransaction getRootObject: 'tags') keys equals: #('and' 'from').
```

protoST's tag lands beside Python's because protoST reads the dictionary Python committed and
writes the changed version, as two protoST writers do (chapter 6). A blind write (a new dictionary
holding only the tag 'and') would replace the root, in both languages: the rule is the format's
(`proto_db` rc6, R11), not either language's.

## What makes it possible, and what it costs

- The type name is language-neutral, and behaviour lives in each language's class.
- Keys compare by the format's order key (chapter 4), so both languages agree on every key.
- Every value a program stores must have an exact kind in the format, which is why chapter 12 is
  a list of refusals.
- Names are `proto_db`'s, including the ones that surprise Smalltalk programmers (chapter 2).

What was checked, against `proto_db` at `v2.0.0rc2` (README, "Status"): the conformance vectors,
round trips in both directions with identical dumps, tree shapes node by node, 27
concurrent-commit scenarios with both languages in both roles, crash states, and the ERP demo
([examples/erp/](../../examples/erp/README.md)). Nothing outside those scenarios is claimed, and no
other `proto_db` release.

Python's `proto_db` can do things this prototype cannot, on the same directory: maintain and query
indexes, write `RepeatedKeysDictionary`, run a cluster. A directory that uses them is still read by
protoST, which refuses only the changes it cannot make exactly. Index maintenance and queries come
with 0.3.0; the next section shows the interplay.

## Indexes, from both sides

> **protoBaseST 0.3.0** (the
> [indexed-queries spec](../superpowers/specs/2026-11-18-indexed-queries-design.md), chapter 17);
> the vector index, **0.4.0** (chapter 20).
> The code comes from [11_indexed_interop.sh](../../examples/tutorial/11_indexed_interop.sh),
> which runs [11_indexed_python_side.py](../../examples/tutorial/11_indexed_python_side.py)
> and [_indexed_change.st](../../examples/tutorial/_indexed_change.st) on one directory; it runs
> as a test against the pinned `proto_db` (and is skipped, exit 77, without the interop venv).

Python writes forty people and indexes them:

```python
        for i in range(40):
            people = people.set_at(i, tr.new_object(name=f"person{i}", city=CITIES[i % 4], age=18 + i))
        people = people.add_index(EqualityIndex("by_city", "city")).add_index(RangeIndex("by_age", "age"))
        tr.set_root_object("people", people)
```

protoST queries those indexes, changes the collection through its mutators, and adds one more
element in a second commit:

```smalltalk
people := db newTransaction getRootObject: 'people'.
lesson check: 'Python''s indexes are read' is: people indexNames equals: #('by_age' 'by_city').
lesson check: 'and queried here' is: (inOslo value: people) equals: 10.
db run: [:tr | | ps |
    ps := tr getRootObject: 'people'.
    ps := ps setAt: 0 value: ((ps getAt: 0) with: 'city' value: 'Oslo').
    ps := ps removeAt: 1.
    ps := ps setAt: 40 value: (tr newObject: { 'name' -> 'person40'. 'city' -> 'Oslo'. 'age' -> 58 }).
    tr setRootObject: 'people' value: ps].
```

```smalltalk
db run: [:tr | tr setRootObject: 'people' value: ((tr getRootObject: 'people')
    setAt: 41 value: (tr newObject: { 'name' -> 'person41'. 'city' -> 'Oslo'. 'age' -> 59 }))].
```

Python then checks every index against a scan, plans the same query with the same index, and runs
`proto_db`'s verifier on the directory:

```python
    people.validate()
    assert people.index_names() == ["by_age", "by_city"], people.index_names()
    oslo = from_collection(people).where(F.city == "Oslo")
    assert oslo.explain()["plan"] == "IndexLookup", oslo.explain()
    assert oslo.count() == 12, oslo.count()
```

**A vector index, the same way (0.4.0).** Python also writes forty documents with a three-number
embedding each into a dictionary with a vector index:

```python
        docs = tr.new_dictionary().add_index(VectorIndex("by_vec", "vec", dim=3, metric="l2"))
        for i in range(40):
            docs = docs.set_at(i, tr.new_object(title=f"doc{i}", vec=place(i)))
        tr.set_root_object("docs", docs)
```

protoST searches it, changes it through its mutators and adds one more document in a second
commit, as it did with the people:

```smalltalk
docs := db newTransaction getRootObject: 'docs'.
lesson check: 'Python''s vector index is read' is: docs indexNames equals: #('by_vec').
lesson check: 'and searched here' is: (nearest value: docs) equals: #('doc13' 'doc12' 'doc10').
db run: [:tr | | ds |
    ds := tr getRootObject: 'docs'.
    ds := ds setAt: 12 value: ((ds getAt: 12) with: 'vec' value: #(30.0 0.0 0.5)).
    ds := ds removeAt: 13.
    ds := ds setAt: 40 value: (tr newObject: { 'title' -> 'doc40'. 'vec' -> #(12.25 3.0 0.5) }).
    tr setRootObject: 'docs' value: ds].
```

Python validates the vector index too, plans the same near query with it, and checks its answer
against a brute force over the documents:

```python
    nearest = from_collection(docs).where(F.vec.near(QUERY, k=3))
    assert nearest.explain()["plan"] == "VectorSearch", nearest.explain()
    brute = sorted(docs.values(), key=lambda d: math.dist(QUERY, d.vec))[:3]
    assert [d.title for d in nearest.to_list()] == [d.title for d in brute], nearest.to_list()
```

For this to hold, protoBaseST must write the index trees `proto_db` would have written for the same
changes, node for node: the same keys, the same tree shapes, the same order of index updates in
every mutator (spec 5.4; for vector indexes, Addendum V, 2.11). That is checked by the interop tests of spec 6.1, which run the same
seeded operations in both languages and compare the dumps, and by this lesson's last step:
`proto_db` validates every index protoST changed and its verifier accepts the directory.

## Running it

The lesson needs the pinned `proto_db` in a venv; without it, it is skipped (exit 77):

```sh
PYTHON=python3.14 tests/interop/setup_venv_rc6.sh
PROTOST=../protoST/build_release/protost examples/tutorial/11_python_interop.sh
```

## What to take away

- One directory, two languages, the same versions, the same conflict rules in both languages.
- The price is a format discipline on every value, and `proto_db`'s names.
