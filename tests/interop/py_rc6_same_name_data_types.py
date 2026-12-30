"""proto_db v2.0.0rc6's side of tests/unit/same_name_data_types.st (phase 5 fix wave, closing round, re-review R7;
ledger line 244): one data type name declared by two databases of one space with different supertypes, and the
record of each read with no session, where rc6 decodes a record as the process's class of its type name.

Usage: python py_rc6_same_name_data_types.py SPACE ORDER

Run with the rc6 venv's Python ($PY_RC6), PYTHONPATH holding PYTHONPATH_RC6 (env_rc6.sh). SPACE is a new, empty
directory; ORDER is 'ab' or 'ba'. In one process, for each database of ORDER: the database is created, acme_sales
installed, the data type acme.sales.WebOrder declared and accepted (in 'a' a subtype of acme.sales.Order, whose field
state defaults to 'open'; in 'b' a subtype of acme.catalog.Product, which has no field state) and one WebOrder record
created (root 'web'). Then a snapshot of each database is taken, in ORDER (each builds the data classes of its
version's catalog, classes.py catalog_data_classes), and the attribute state of each database's record is read with
no session: one line per database, '<db>: <value>' ('None' when the class the record decodes as has no field state),
then 'rc6 same-name ok'.
"""
from __future__ import annotations

import os
import sys

MAPPING = {"acme_sales": "docs.kit.semantic.acme_sales"}
SUPERTYPES = {"a": ["acme.sales.Order"], "b": ["acme.catalog.Product"]}


def run(path: str, order: str) -> None:
    from datetime import date
    from decimal import Decimal
    from proto_db import FileStorage, ObjectSpace
    from proto_db.semantic import semantic
    space = ObjectSpace(FileStorage(path), modules_mapping=MAPPING)
    try:
        for name in order:
            db = space.new_database(name)
            db.run(lambda tr: tr.install_module("acme_sales"))
            tr = db.new_transaction(attribution={"agent": "ann"})
            s = semantic(tr)
            sid = s.declare_type("acme.sales.WebOrder", supertypes=SUPERTYPES[name])
            s.accept(sid)
            tr.commit()
            tr = db.new_transaction(attribution={"agent": "ann"})
            s = semantic(tr)
            company = s.create("acme.core.Company", name="ACME")
            if name == "a":
                bob = s.create("acme.sales.Customer", name="Bob", credit_limit=Decimal("1000"), company=company)
                fields = {"number": 2, "date": date(2026, 1, 1), "company": company, "customer": bob}
            else:
                fields = {"name": "bolt", "company": company}
            web = s.create("acme.sales.WebOrder", **fields)
            tr.set_root_object("web", web.name)
            tr.commit()
        snapshots = {}
        for name in order:
            db = space.open_database(name)
            snapshots[name] = db.snapshot_at(db.history()[0])
        for name in "ab":
            snap = snapshots[name]
            print(f"{name}: {getattr(snap.get_mutable(snap.get_root_object('web')), 'state')}")
    finally:
        space.close()
    print("rc6 same-name ok")


def main(argv: list) -> int:
    if len(argv) != 2 or argv[1] not in ("ab", "ba") or not os.path.isdir(argv[0]) or os.listdir(argv[0]):
        print(__doc__.split("\n\n")[1], file=sys.stderr)
        return 1
    run(argv[0], argv[1])
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
