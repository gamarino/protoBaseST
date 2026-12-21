"""rc6's answers to the aggregate and grouped queries chapters M4 and M5 rely on, over the ERP database (plan phase
3, Task 14b).

Usage: PROTOBASE_REPO=<proto_db checkout at v2.0.0rc6> python3 py_rc6_query_aggregate.py SPACE OUTJSONL

SPACE is the space examples/model/build_erp.py wrote. Each query of queries() below is run by rc6 as
py_rc6_query_erp.py runs its own (the same record lines, written to OUTJSONL), on a snapshot of the database's last
version. The trees name cells by the names this space gave them: Ann's and Bob's user cells (logins 'ann' and
'bob') and order 1's cell, found by queries that are not recorded. Then one line is printed on stdout:
{"calls": the number of queries recorded, "sha256": the SHA-256 of the recording's normal form}: every cell name
replaced by its type and '#<cell>', every version ref by '<ref>', and the rows of a grouped query without an
order_by sorted by their JSON text (their order follows traversal, and so the random cell names). Every expected
value of tests/unit/semantic_query_aggregate.st's ERP part comes from this output, pinned there by that line.
"""
from __future__ import annotations

import datetime
import hashlib
import json
import os
import sys

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import py_rc6_query_erp  # noqa: E402  (imports build_erp, which checks that proto_db is rc6 at PROTOBASE_REPO)

OPEN = ["lead", "qualified", "proposal"]


def queries(one) -> list:
    """(label, valid_at, tree, members): the aggregates of M4 (example 2, example 3 and the exercises) and the counts
    and groupings of M5 (examples 1 to 3, the order_by on the aggregate, exercise 2)."""
    ann, bob = one("erp.User", "login", "ann"), one("erp.User", "login", "bob")
    order = one("erp.SalesOrder", "number", 1)
    lines = ["via", ["cell", order], "lines"]
    deals = lambda user: ["via", ["cell", user], "opportunities"]          # noqa: E731
    amount, deal_one = ["attr", "amount"], ["==", ["attr", "number"], ["const", 1]]
    by_owner = [["attr", "owner", "login"]]
    return [
        ("M4 example 2: the sum of order 1's line amounts", None,
         {"from": lines, "aggregate": ["sum", amount]}, False),
        ("M4 example 3: the sum of a third of each line of order 1", None,
         {"from": lines, "aggregate": ["sum", ["/", amount, ["const", 3]]]}, False),
        ("M4 example 3: deal 1's number over 3", None,
         {"from": ["extent", "erp.Opportunity"], "where": deal_one,
          "aggregate": ["sum", ["/", ["attr", "number"], ["const", 3]]]}, False),
        ("M4 example 3: a division by zero", None,
         {"from": lines, "aggregate": ["sum", ["/", amount, ["const", 0]]]}, False),
        ("M4 exercise 1: the expected value of Ann's deals", None,
         {"from": deals(ann), "aggregate": ["sum", ["attr", "expected"]]}, False),
        ("M4 exercise 2: the amount of Bob's won deals", None,
         {"from": deals(bob), "where": ["==", ["attr", "stage"], ["const", "won"]], "aggregate": ["sum", amount]},
         False),
        ("M4 exercise 3: the average probability of Ann's deals", None,
         {"from": deals(ann), "aggregate": ["avg", ["attr", "probability"]]}, False),
        ("M5 example 1: Ann's deals, counted", None, {"from": deals(ann), "aggregate": ["count"]}, False),
        ("M5 example 1: Ann's open deals, counted", None,
         {"from": deals(ann), "where": ["in", ["attr", "stage"], ["const", OPEN]], "aggregate": ["count"]}, False),
        ("M5 example 3: the orders after a date constant, counted", None,
         {"from": ["extent", "erp.SalesOrder"],
          "where": [">", ["attr", "date"], ["const", datetime.date(2026, 2, 1)]], "aggregate": ["count"]}, False),
        ("M5 exercise 2: the deals won or lost, counted", None,
         {"from": ["extent", "erp.Opportunity"], "where": ["in", ["attr", "stage"], ["const", ["won", "lost"]]],
          "aggregate": ["count"]}, False),
        ("M5 example 2: the orders' totals by business unit, largest first", None,
         {"from": ["extent", "erp.SalesOrder"], "group_by": [["attr", "business_unit", "name"]],
          "aggregate": ["sum", ["attr", "total"]], "order_by": [["aggregate", "desc"]]}, False),
        ("M5 example 2: the deals counted by expected close", None,
         {"from": ["extent", "erp.Opportunity"], "group_by": [["attr", "expected_close"]],
          "aggregate": ["count"]}, False),
        ("M5 example 2: the earliest expected close of each owner's deals", None,
         {"from": ["extent", "erp.Opportunity"], "group_by": by_owner,
          "aggregate": ["min", ["attr", "expected_close"]]}, False),
        ("M5: the deals counted by owner, ordered by the count", None,
         {"from": ["extent", "erp.Opportunity"], "group_by": by_owner, "aggregate": ["count"],
          "order_by": [["aggregate", "desc"]]}, False),
        ("M5: a grouped order_by on the path 'aggregate'", None,
         {"from": ["extent", "erp.Opportunity"], "group_by": by_owner, "aggregate": ["count"],
          "order_by": [[["attr", "aggregate"], "desc"]]}, False),
        ("M5: an order_by on the aggregate without a group_by", None,
         {"from": ["extent", "erp.Opportunity"], "aggregate": ["count"], "order_by": [["aggregate", "desc"]]}, False),
        ("M5: an ungrouped order_by on the path 'aggregate'", None,
         {"from": ["extent", "erp.Opportunity"], "order_by": [[["attr", "aggregate"], "desc"]]}, False),
    ]


def normal_form(lines) -> str:
    """The recording without its random parts (the module docstring)."""
    def walk(value):
        if isinstance(value, dict):
            return {k: ("<ref>" if k == "ref" else walk(v)) for k, v in value.items()}
        if isinstance(value, list):
            return [walk(v) for v in value]
        if isinstance(value, str) and "#" in value:
            return value.rpartition("#")[0] + "#<cell>"
        return value
    out = []
    for line in lines:
        form = walk(json.loads(line))
        tree, answer = form["tree"], form.get("answer")
        if answer is not None and "group_by" in tree and "order_by" not in tree:
            answer["rows"] = sorted(answer["rows"], key=lambda row: json.dumps(row, sort_keys=True))
        out.append(json.dumps(form, sort_keys=True, ensure_ascii=False))
    return "\n".join(out) + "\n"


def main(space_dir: str, out: str) -> int:
    py_rc6_query_erp.main(space_dir, out, queries)
    with open(out, encoding="utf-8") as f:
        lines = [line for line in f if line.strip()]
    print(json.dumps({"calls": len(lines),
                      "sha256": hashlib.sha256(normal_form(lines).encode("utf-8")).hexdigest()}))
    return 0


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    sys.exit(main(sys.argv[1], sys.argv[2]))
