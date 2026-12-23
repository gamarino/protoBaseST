"""proto_db v2.0.0rc6 writes 200 seeded pairs of Dictionaries to the space <directory> and prints, for each
pair, the keys proto_db.collections.diff.changed_keys gives between the two persisted trees
(tests/interop/tree_diff_identical.sh compares them with protoBaseST's PBTreeDiff changedKeysFrom:to:).

Database "db", one commit: root "o<i>" is the old Dictionary of pair i, root "n<i>" the new one. The new
one is the old one edited (puts of new values, of an equal value again, of the other exact form of a
number, of an equal large string, which is a new ValueBox, and removals), so the two share every subtree
the edits did not touch; every tenth pair is instead a Dictionary built anew with the same content, equal
by value with no shared node. The diff runs on the trees read back from the space by a new ObjectSpace,
whose nodes are stubs compared by storage pointer, as delta validation compares them.

One line per pair: "<i> <number of keys> <repr of each key, in key order>"."""
import random
import sys

from proto_db import FileStorage, ObjectSpace
from proto_db.collections import diff
from proto_db.collections.dictionaries import Dictionary

PAIRS = 200
SEED = 20261223


def key(rng):
    return rng.randrange(0, 300) if rng.random() < 0.8 else "k%d" % rng.randrange(0, 60)


def value(rng):
    r = rng.random()
    if r < 0.4:
        return rng.randrange(0, 20)
    if r < 0.6:
        return float(rng.randrange(0, 20))
    if r < 0.8:
        return "s%d" % rng.randrange(0, 20)
    return "x" * 300


def build(rng):
    d, n = Dictionary(), rng.randrange(0, 250)
    for _ in range(n):
        d = d.set_at(key(rng), value(rng))
    return d


def rebuilt(d):
    out = Dictionary()
    for k, v in d.items():
        out = out.set_at(k, v)
    return out


def edit(rng, d):
    for _ in range(rng.randrange(0, 30)):
        k, op = key(rng), rng.random()
        if op < 0.3:
            d = d.remove_at(k)
        elif op < 0.5 and d.has(k):
            d = d.set_at(k, d.get_at(k))          # an equal value again (a large one: a new box)
        elif op < 0.6 and d.has(k) and type(d.get_at(k)) in (int, float):
            v = d.get_at(k)
            d = d.set_at(k, float(v) if type(v) is int else int(v))   # the other exact form
        else:
            d = d.set_at(k, value(rng))
    return d


def main(directory):
    rng = random.Random(SEED)
    space = ObjectSpace(FileStorage(directory))
    try:
        db = space.new_database("db")
        tx = db.new_transaction()
        for i in range(PAIRS):
            old = build(rng)
            new = rebuilt(old) if i % 10 == 9 else edit(rng, old)
            tx.set_root_object("o%d" % i, old)
            tx.set_root_object("n%d" % i, new)
        tx.commit()
    finally:
        space.close()
    space = ObjectSpace(FileStorage(directory))
    try:
        db = space.open_database("db")
        snapshot = db.snapshot_at(db.new_transaction().snapshot_ref)
        for i in range(PAIRS):
            old, new = snapshot.get_root_object("o%d" % i), snapshot.get_root_object("n%d" % i)
            keys = list(diff.changed_keys(old.root, new.root))
            assert list(diff.changed_keys(new.root, old.root)) == keys, i
            print(" ".join([str(i), str(len(keys))] + [repr(k) for k in keys]))
    finally:
        space.close()


if __name__ == "__main__":
    main(sys.argv[1])
