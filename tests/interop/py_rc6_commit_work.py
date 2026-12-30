"""proto_db v2.0.0rc6's side of tests/unit/commit_work_log_growth.st (phase 5 fix wave, re-review R2): the atoms
rc6's commit pushes for the same workload, counted the same way.

Usage: python py_rc6_commit_work.py SPACE

Run with the rc6 venv's Python ($PY_RC6), PYTHONPATH holding PYTHONPATH_RC6 (env_rc6.sh). SPACE is a new, empty
directory. The workload is the test's: a database 'acme' with the mutable cell 'company', a record holding the set
'customers'; the database grows by new cells 'x.Customer#<i>', each also added to that set, in transactions of at
most 400; at 100, 400, 1600 and 6400 cells four probe commits each add one more cell and set element, and the atoms
each probe commit pushes to the storage (FileStorage.push_atom, counted by a subclass) are averaged. Prints one line
per size, 'cells <n>: atoms pushed per commit <mean>', then 'rc6 commit work ok'. Exit 0 when every commit landed.
"""
from __future__ import annotations

import os
import sys


def main(argv: list) -> int:
    if len(argv) != 1 or not os.path.isdir(argv[0]) or os.listdir(argv[0]):
        print(__doc__.split("\n\n")[1], file=sys.stderr)
        return 1
    from proto_db import FileStorage, ObjectSpace

    class CountingStorage(FileStorage):
        pushed = 0

        def push_atom(self, payload, *, features=frozenset()):
            CountingStorage.pushed += 1
            return super().push_atom(payload, features=features)

    storage = CountingStorage(os.path.join(argv[0], "space"))
    space = ObjectSpace(storage)
    try:
        db = space.new_database("acme")

        def start(tr):
            tr.new_mutable("company", tr.new_object(name="ACME", customers=tr.new_set()))
        db.run(start)

        def grow(lo, hi):
            def body(tr):
                customers = tr.get_mutable("company").customers
                for i in range(lo + 1, hi + 1):
                    name = f"x.Customer#{i}"
                    tr.new_mutable(name, tr.new_object(name=name))
                    customers = customers.add(name)
                tr.set_mutable("company", tr.new_object(name="ACME", customers=customers))
            db.run(body)

        def commit_one(i):
            tr = db.new_transaction()
            name = f"x.Customer#{i}"
            tr.new_mutable(name, tr.new_object(name=name))
            customers = tr.get_mutable("company").customers.add(name)
            tr.set_mutable("company", tr.new_object(name="ACME", customers=customers))
            before = CountingStorage.pushed
            tr.commit()
            return CountingStorage.pushed - before

        built = 0
        for n in (100, 400, 1600, 6400):
            while built < n:
                nxt = min(built + 400, n)
                grow(built, nxt)
                built = nxt
            total = sum(commit_one(1000000 + n * 10 + k) for k in range(1, 5))
            built += 4
            print(f"cells {n}: atoms pushed per commit {total / 4}")
    finally:
        space.close()
    print("rc6 commit work ok")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
