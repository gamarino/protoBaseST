"""The crossed write scenario of phase 5, Task 11: intents run and the enforced invariants of the operations they make,
over the semantic kit's ``acme_sales`` (rc6 ``docs/kit/semantic/acme_sales.py``, on the rc6 archive's path): add_line
and confirm through a version and through ``SemanticSession.invoke``, the credit invariant, the requires of confirm,
the version binding of a line's product, with refused writes among them, as a chapter script is written (one
MemoryStorage space, kept on disk by the recorder as mem-1).

Recorded under proto_db v2.0.0rc6 by ``tests/interop/py_rc6_semantic_writes.py task11_intents_and_invariants DIR`` (a
task scenario, never listed among the chapter scenarios). Its Smalltalk half is the writer of
``task11_intents_and_invariants`` in ``tests/interop/_st_semantic_scenario.st``, which makes the same writes, the same
refused writes and the same reads, in the same order and the same transactions; ``st_semantic_to_py.sh`` then compares
the two spaces (check 1), the reads' answers and the refusals (check 2) and the catalog (check 3).

The reads are the recorder's session calls (``query``) on a new transaction's session after each commit; their
arguments name no cell. The refused writes each run in a transaction that goes on and commits: a refusal undoes only
its own operation.
"""
from datetime import date
from decimal import Decimal

from proto_db import MemoryStorage, ObjectSpace
from proto_db.errors import ProtoDBError
from proto_db.semantic import semantic

import docs.kit.semantic.acme_sales  # noqa: F401 - declares the registry module acme_sales

ORDERS = {"from": ["extent", "acme.sales.Order"], "select": ["number", "state", "total"],
          "order_by": [[["attr", "number"], "asc"]]}
CUSTOMERS = {"from": ["extent", "acme.sales.Customer"], "select": ["name", "committed", "credit_limit"],
             "order_by": [[["attr", "name"], "asc"]]}


def read(db) -> None:
    tr = db.new_transaction()
    s = semantic(tr)
    for tree in (ORDERS, CUSTOMERS):
        print(s.query(tree)["rows"])
    tr.abort()


def refused(write) -> None:
    try:
        write()
    except ProtoDBError as error:
        print("refused:", type(error).__name__, error)
    else:
        raise SystemExit("a write the scenario expects refused was accepted")


space = ObjectSpace(MemoryStorage(), modules_mapping={"acme_sales": "docs.kit.semantic.acme_sales"})
db = space.new_database("acme")
db.run(lambda tr: tr.install_module("acme_sales"))

# 1. the world, an order and its first line through a version (add_line runs, relating an OrderLine)
tr = db.new_transaction()
s = semantic(tr)
company = s.create("acme.core.Company", name="ACME")
bob = s.create("acme.sales.Customer", name="Bob", credit_limit=Decimal("100"), company=company)
widget = s.create("acme.catalog.Product", name="widget", list_price=Decimal("10"), company=company)
first = s.create("acme.sales.Order", number=1, date=date(2026, 6, 10), company=company, customer=bob)
s.get(first).add_line(widget, quantity=Decimal("2"), price=Decimal("10"))
tr.commit()
read(db)

# 2. a second order through SemanticSession.invoke; confirm the first (a new record of its type updates it)
tr = db.new_transaction()
s = semantic(tr)
second = s.create("acme.sales.Order", number=2, date=date(2026, 6, 11), company=company, customer=bob)
s.invoke(second, "add_line", product=widget, quantity=Decimal("3"), price=Decimal("10"))
s.get(first).confirm()
tr.commit()
read(db)

# 3. refused writes, each undone alone; the transaction goes on and commits
tr = db.new_transaction()
s = semantic(tr)
third = s.create("acme.sales.Order", number=3, date=date(2026, 6, 12), company=company, customer=bob)
refused(lambda: s.get(third).add_line(widget, quantity=Decimal("1"), price=Decimal("60")))
refused(lambda: s.get(first).confirm())
refused(lambda: s.invoke(third, "ship"))
refused(lambda: s.invoke(third, "add_line", product=widget, quantity=Decimal("1")))
refused(lambda: s.create("acme.sales.Customer", name="Carol", company=company))
s.get(third).add_line(widget, quantity=Decimal("1"), price=Decimal("40"))
tr.commit()
read(db)

# 4. a cancelled order leaves the customer's aggregate; the version binding: the product's price changes, the next
# line binds the new version
tr = db.new_transaction()
s = semantic(tr)
s.update(third, state="cancelled")
s.update(widget, list_price=Decimal("12"))
s.invoke(second, "add_line", product=widget, quantity=Decimal("1"), price=Decimal("12"))
tr.commit()
read(db)
