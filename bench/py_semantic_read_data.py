"""The database and the expected work of bench/semantic_read.st (plan phase 3, Task 22; run by bench/run_semantic_read.sh).

    py_semantic_read_data.py OUTDIR CUSTOMERS ORDERS

Run with the rc6 venv's interpreter and PYTHONPATH_RC6 (tests/interop/env_rc6.sh), so that proto_db v2.0.0rc6 and the
semantic kit (docs.kit.semantic: acme_sales and queries) import. It writes, under OUTDIR (which must exist and be
empty):

- OUTDIR/space: a FileStorage space whose database 'acme' installs acme_sales (the demo's module) and holds one
  company (ACME), the three products of the kit's queries (widget, gadget, gizmo) and CUSTOMERS customers, then
  ORDERS orders over them, each with one to three lines, from the pinned seed 20261222 (random.Random), committed
  in transactions of 50 orders. Every credit limit is far above what the orders commit, so the enforced invariant
  committed <= credit_limit never refuses an order. A tenth of the orders is cancelled (state 'cancelled', kept
  out of committed), a third confirmed, the rest open;
- OUTDIR/cells.txt: the company's cell, the widget's cell, then every customer's cell in code-point order (one per
  line), which the bench reads;
- OUTDIR/expected.json: what proto_db answers for the bench's work at the database's last version, through
  semantic(snapshot):
    customers                 the customers' cells, in cells.txt's order
    entity                    per customer, in that order: its name's length, and credit_limit + committed as an
                              exact Decimal text (the three attributes workload (a) reads)
    query                     QUESTIONS['widget_units_in_june'] of docs/kit/semantic/queries.py over these cells (the
                              tree, in the agent JSON form, which the bench reads back with PBSemanticJson fromJson:
                              as rc6's operations.from_json reads it, and the rows rc6's session answers for that
                              tree: their count and the sum, a Decimal text)
    describe                  per type of TYPES, the number of attributes and of constraints of describe(type),
                              and their names, sorted (findings L278: the bench checks the content, not only counts)
    grouped                   two group_by trees over the orders (by state: a count, and the sum of total) and the
                              rows rc6's session answers for them: per state, the count and the sum as a Decimal
                              text (workload d, finding L273: the planner's group path)

bench/run_semantic_read.sh multiplies these by the number of calls of each run and compares the bench's WORK lines
with the products. Nothing is timed here.
"""
import json
import os
import random
import sys
from datetime import date
from decimal import Decimal

from proto_db import FileStorage, ObjectSpace
from proto_db.agent import operations
from proto_db.semantic import semantic

from docs.kit.semantic import queries

SEED = 20261222
TYPES = ("acme.core.Company", "acme.sales.Customer", "acme.catalog.Product", "acme.sales.Order",
         "acme.sales.OrderLine")
PRICES = {"widget": "12.50", "gadget": "30.00", "gizmo": "7.25"}


def main() -> None:
    outdir, customers_n, orders_n = sys.argv[1], int(sys.argv[2]), int(sys.argv[3])
    if not os.path.isdir(outdir) or os.listdir(outdir):
        raise SystemExit(f"py_semantic_read_data: {outdir} is not an empty directory")
    rnd = random.Random(SEED)
    space = ObjectSpace(FileStorage(os.path.join(outdir, "space")), modules_mapping=queries.MAPPING)
    try:
        db = space.new_database(queries.DATABASE)
        db.run(lambda tr: tr.install_module("acme_sales"))

        def load(tr):
            s = semantic(tr)
            company = s.create(queries.COMPANY, name="ACME")
            products = {name: s.create("acme.catalog.Product", name=name, list_price=Decimal(price), company=company)
                        for name, price in PRICES.items()}
            people = [s.create("acme.sales.Customer", name=f"Customer {i:05d}",
                               credit_limit=Decimal(rnd.randrange(10_000_000, 20_000_000)) / 100, company=company)
                      for i in range(customers_n)]
            return company, products, people
        company, products, people = db.run(load)
        names = list(products)
        for first in range(0, orders_n, 50):
            plan = []
            for number in range(first + 1, min(first + 50, orders_n) + 1):
                draw = rnd.random()
                state = "cancelled" if draw < 0.1 else "confirmed" if draw < 0.43 else "open"
                day = date(2026, rnd.randrange(1, 13), rnd.randrange(1, 29))
                lines = [(names[rnd.randrange(3)], Decimal(rnd.randrange(1, 40)),
                          Decimal(rnd.randrange(100, 5000)) / 100) for _ in range(rnd.randrange(1, 4))]
                plan.append((number, state, day, rnd.randrange(customers_n), lines))

            def orders(tr, plan=plan):
                s = semantic(tr)
                for number, state, day, who, lines in plan:
                    order = s.create("acme.sales.Order", number=number, state=state, date=day, company=company,
                                     customer=people[who])
                    for product, quantity, price in lines:
                        s.relate("acme.sales.OrderLine", order=order, product=products[product], quantity=quantity,
                                 price=price)
            db.run(orders)

        tr = db.new_transaction()
        ref = tr.snapshot_ref
        tr.abort()
        snap = db.snapshot_at(ref)
        s = semantic(snap)
        handles = sorted(people, key=lambda p: p.name)
        cells = [h.name for h in handles]
        entity = []
        for handle in handles:
            v = s.get(handle)
            entity.append({"name_length": len(v.name), "limit_and_committed": str(v.credit_limit + v.committed)})
        tree = queries.QUESTIONS["widget_units_in_june"]({"company": company.name, "widget": products["widget"].name})
        answer = s.query(operations.from_json(tree))
        rows = answer["rows"]
        described = {t: {"attributes": len(s.describe(t)["attributes"]),
                         "constraints": len(s.describe(t).get("constraints", [])),
                         "names": sorted([a["name"] for a in s.describe(t)["attributes"]]
                                         + [c["name"] for c in s.describe(t).get("constraints", [])])}
                     for t in TYPES}
        grouped_tree = {"from": ["extent", "acme.sales.Order"], "group_by": [["attr", "state"]],
                        "aggregate": ["count"]}
        grouped_sum_tree = {"from": ["extent", "acme.sales.Order"], "group_by": [["attr", "state"]],
                            "aggregate": ["sum", ["attr", "total"]]}
        grouped = {"tree": grouped_tree, "sum_tree": grouped_sum_tree,
                   "counts": {str(r["group"][0]): r["count"] for r in s.query(grouped_tree)["rows"]},
                   "sums": {str(r["group"][0]): str(r["sum"]) for r in s.query(grouped_sum_tree)["rows"]}}
        with open(os.path.join(outdir, "cells.txt"), "w", encoding="utf-8") as f:
            f.write("\n".join([company.name, products["widget"].name] + cells) + "\n")
        expected = {"customers": cells, "entity": entity,
                    "query": {"name": "widget_units_in_june", "tree": tree, "rows": len(rows),
                              "sum": str(rows[0]["sum"])},
                    "describe": described, "grouped": grouped}
        with open(os.path.join(outdir, "expected.json"), "w", encoding="utf-8") as f:
            json.dump(expected, f, indent=1, default=str)
        print(f"py_semantic_read_data: {customers_n} customers, {orders_n} orders, query rows {len(rows)} "
              f"sum {rows[0]['sum']}")
    finally:
        space.close()


if __name__ == "__main__":
    main()
