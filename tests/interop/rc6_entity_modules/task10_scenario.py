"""The crossed write scenario of phase 5, Task 10: relate, unrelate, supersede and the lineage it links, over
``er_rel`` (the module of this directory): atoms without identity in their ends, identified atoms in cells of their
own, a relationship key, a period of dates, with refused writes among them, as a chapter script is written (one
MemoryStorage space, kept on disk by the recorder as mem-1).

Recorded under proto_db v2.0.0rc6 by ``tests/interop/py_rc6_semantic_writes.py task10_relationship_writes DIR`` (a
task scenario, never listed among the chapter scenarios). Its Smalltalk half is the writer of
``task10_relationship_writes`` in ``tests/interop/_st_semantic_scenario.st``, which makes the same writes, the same
refused writes and the same reads, in the same order and the same transactions; ``st_semantic_to_py.sh`` then compares
the two spaces (check 1), the reads' answers and the refusals (check 2) and the catalog (check 3).

The reads are the recorder's session calls (``describe`` and ``query``) on a new transaction's session after each
commit; their arguments name no cell. The refused writes each run in a transaction that goes on and commits: a refusal
undoes only its own operation.
"""
from datetime import date

from proto_db import MemoryStorage, ObjectSpace
from proto_db.errors import ProtoDBError
from proto_db.semantic import semantic

import er_rel  # noqa: F401 - declares the registry module er_rel

GOODS = {"from": ["extent", "er.Good"], "select": ["name", "stock"], "order_by": [[["attr", "name"], "asc"]]}
DEPOTS = {"from": ["extent", "er.Depot"], "select": ["name"], "order_by": [[["attr", "name"], "asc"]]}
RATES = {"from": ["extent", "er.Rate"], "select": ["amount", "starts", "ends"],
         "order_by": [[["attr", "starts"], "asc"], [["attr", "amount"], "asc"]]}


def read(db) -> None:
    tr = db.new_transaction()
    s = semantic(tr)
    for tree in (GOODS, DEPOTS, RATES):
        print(s.query(tree)["rows"])
    tr.abort()


def refused(write) -> None:
    try:
        write()
    except ProtoDBError as error:
        print("refused:", type(error).__name__, error)
    else:
        raise SystemExit("a write the scenario expects refused was accepted")


space = ObjectSpace(MemoryStorage())
db = space.new_database("er")
db.run(lambda tr: tr.install_module("er_rel"))

# 1. relate atoms without identity (held in both ends) and an identified atom with a period
tr = db.new_transaction()
s = semantic(tr)
print(s.describe("er.Lot"))
north = s.create("er.Depot", name="North")
south = s.create("er.Depot", name="South")
bolt = s.create("er.Good", name="bolt")
nut = s.create("er.Good", name="nut")
s.relate("er.Lot", good=bolt, depot=north, qty=5)
s.relate("er.Lot", good=bolt, depot=south, qty=3)
lot = s.relate("er.Lot", good=nut, depot=north, qty=2)
rate = s.relate("er.Rate", good=bolt, depot=north, amount=100, starts=date(2026, 1, 1))
tr.commit()
read(db)

# 2. unrelate by the relationship's roles, and by the version relate gave; supersede the rate
tr = db.new_transaction()
s = semantic(tr)
s.unrelate("er.Lot", good=bolt, depot=south)
s.unrelate(lot)
successor = s.supersede(rate, date(2026, 6, 1), amount=90)
tr.commit()
read(db)

# 3. refused writes, each undone alone; the transaction goes on and commits
tr = db.new_transaction()
s = semantic(tr)
refused(lambda: s.relate("er.Lot", good=bolt, qty=1))
refused(lambda: s.relate("er.Good", name="x"))
refused(lambda: s.unrelate("er.Lot", good=nut, depot=north))
refused(lambda: s.unrelate(rate.entity))
refused(lambda: s.supersede(bolt, date(2026, 7, 1)))
refused(lambda: s.supersede(successor, date(2026, 3, 1)))
refused(lambda: s.supersede(successor, date(2026, 9, 1), good=nut))
s.relate("er.Lot", good=nut, depot=south, qty=4)
tr.commit()
read(db)

# 4. a second lineage step, then the last member of the lineage unrelated (the undo of a supersede)
tr = db.new_transaction()
s = semantic(tr)
last = s.supersede(successor, date(2026, 9, 1), amount=80)
tr.commit()
read(db)
tr = db.new_transaction()
s = semantic(tr)
s.unrelate(last.entity)
tr.commit()
read(db)
