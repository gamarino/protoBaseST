"""The crossed write scenario of phase 5, Task 9: entity create, update, link and unlink over ``ew_base`` (the
module of this directory, and ew_late, which adds maintained aggregates to types with entities), with refused writes
among them, as a chapter script is written (one MemoryStorage space,
kept on disk by the recorder as mem-1).

Recorded under proto_db v2.0.0rc6 by ``tests/interop/py_rc6_semantic_writes.py task9_entity_writes DIR`` (a task
scenario: recorded by name, never listed among the chapter scenarios whose counts are pinned). Its Smalltalk half is
the writer of ``task9_entity_writes`` in ``tests/interop/_st_semantic_scenario.st``, which makes the same writes, the
same refused writes and the same reads, in the same order and the same transactions; ``st_semantic_to_py.sh`` then
compares the two spaces (check 1), the reads' answers and the refusals (check 2) and the catalog (check 3).

The reads are the recorder's session calls (``describe`` and ``query``) on a new transaction's session after each
commit; their arguments name no cell, so the calls are the same on both sides. The refused writes each run in a
transaction that goes on and commits: a refusal undoes only its own operation.
"""
from decimal import Decimal

from proto_db import MemoryStorage, ObjectSpace
from proto_db.errors import ProtoDBError
from proto_db.semantic import semantic

import ew_base  # noqa: F401 - declares the registry module ew_base
import ew_late  # noqa: F401 - declares the registry module ew_late

ITEMS = {"from": ["extent", "ew.Item"], "order_by": [[["attr", "label"], "asc"]]}
SHOPS = {"from": ["extent", "ew.Shop"], "order_by": [[["attr", "name"], "asc"]]}
TOTALS = {"from": ["extent", "ew.Region"], "select": ["name", "stock"], "order_by": [[["attr", "name"], "asc"]]}


def read(db) -> None:
    tr = db.new_transaction()
    s = semantic(tr)
    for tree in (ITEMS, SHOPS, TOTALS):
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
db = space.new_database("ew")
db.run(lambda tr: tr.install_module("ew_base"))

# 1. create, linking one ends at creation and a many end after it
tr = db.new_transaction()
s = semantic(tr)
print(s.describe("ew.Shop"))
north = s.create("ew.Region", name="North")
main = s.create("ew.Shop", name="Main", region=north)
annex = s.create("ew.Shop", name="Annex", city="Oslo", region=north)
bolt = s.create("ew.Item", label="bolt", qty=2, price=Decimal("1.50"), shop=main)
nut = s.create("ew.Item", label="nut", qty=3, shop=main)
acme = s.create("ew.Maker", name="Acme")
s.link(bolt, "maker", acme)
s.link(nut, "maker", acme)
tr.commit()
read(db)

# 2. update (the aggregates move two steps), unlink and link again
tr = db.new_transaction()
s = semantic(tr)
s.update(bolt, qty=5)
s.update(main, city="Bergen")
s.unlink(nut, "shop", main)
s.link(nut, "shop", annex)
s.update(nut, active=False)
tr.commit()
read(db)

# 3. refused writes, each undone alone; the transaction goes on and commits
tr = db.new_transaction()
s = semantic(tr)
refused(lambda: s.create("ew.Tag", code=1))
refused(lambda: s.create("ew.Item", label="gear", qty="many"))
refused(lambda: s.create("ew.Item", label="gear", colour="red"))
refused(lambda: s.create("ew.Nope", name="x"))
refused(lambda: s.link(nut, "shop", main))
s.create("ew.Tag", name="kept", code=7)
tr.commit()
read(db)

# 4. a late module adds maintained aggregates to types that have entities (rc6 I1): the first write that moves one
#    seeds it by one evaluation (create, link), a member's change of contribution seeds it settled (update)
db.run(lambda tr: tr.install_module("ew_late"))
tr = db.new_transaction()
s = semantic(tr)
gear = s.create("ew.Item", label="gear", qty=1, shop=main)
s.link(gear, "maker", acme)
s.update(nut, active=True)
tr.commit()
read(db)
