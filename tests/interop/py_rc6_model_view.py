"""The rc6 half of tests/unit/model_view.st's ERP part (plan phase 3, Task 19): proto_db v2.0.0rc6's answers to the
reads of the model view that no recorded rc6 test makes, over the ERP database of examples/model/build_erp.py.

Usage: python3 -I py_rc6_model_view.py SPACE OUT

SPACE is a new directory: build_erp.py builds the ERP database there. Then, over a new transaction of that
database (a read snapshot), this writes OUT/requests.jsonl (one read per line: fn, ref, and the read's arguments)
and OUT/expected.jsonl (rc6's outcome of each, {"answer": ...} or {"refusal": {"class", "text"}}), every answer in
the agent interface's JSON (proto_db.agent.operations.to_json), and OUT/calls.txt (each read's fn: a query's
explain and terms are compared for presence only). The reads:

- statements: session.statements() whole, and statements(subject=s) and statements(subject=s, kind=k) for each
  subject and kind of the accepted statements (build_erp's STATEMENTS), in their order, each subject once;
- query: a group_by over an entity (each customer of erp.SalesOrder, its count and its sum of total), rc6 giving
  each group value as the customer's cell, and the same grouped by the customer's name (S3-Q: Task 19 decides how
  a Smalltalk row shows a cell as a group value and checks it here);
- lineage: session.lineage(handle) of every erp.PriceAgreement cell, in cell-name order;
- describe: session.describe(t) of erp.Product (a rename's alias), erp.Opportunity and erp.PriceAgreement, then
  session.describe(t, qualifiers=q) for each of DESCRIBED_QUALIFIED (erp.SalesOrder in each business unit, whose
  qualified definitions of total differ, and with no qualifier the view knows; findings L217 and L230).

Prints 'recorded N reads'. The recording varies from one build to the next (cell names, statement ids, refs), so
model_view.st pins its shape: the count of reads and the SHA-256 of OUT/pinned.txt, each expected line in a
canonical form that does not vary: every 32-digit hexadecimal run '<hex>', the ref '<ref>', keys sorted, every
list sorted and the lines sorted (an order follows the random cell names where rc6 breaks a tie by them; the comparison, not the
pin, checks the order)."""

from __future__ import annotations

import base64
import json
import os
import re
import sys

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, os.pardir, os.pardir, "examples", "model"))

import build_erp  # noqa: E402  (checks that proto_db is rc6 at PROTOBASE_REPO and sets its import path)
from proto_db import FileStorage, MutableObject, ObjectSpace  # noqa: E402
from proto_db.agent.operations import to_json  # noqa: E402
from proto_db.semantic import semantic  # noqa: E402
from erp_experiment import STATEMENTS  # noqa: E402

GROUPED = (
    {"from": ["extent", "erp.SalesOrder"], "group_by": [["attr", "customer"]], "aggregate": ["count"]},
    {"from": ["extent", "erp.SalesOrder"], "group_by": [["attr", "customer"]], "aggregate": ["sum", ["attr", "total"]],
     "order_by": [["aggregate", "desc"]]},
    {"from": ["extent", "erp.SalesOrder"], "group_by": [["attr", "customer", "name"]], "aggregate": ["count"]},
)
DESCRIBED = ("erp.Product", "erp.Opportunity", "erp.PriceAgreement")
DESCRIBED_QUALIFIED = (("erp.SalesOrder", {"business_unit": "Retail"}),
                       ("erp.SalesOrder", {"business_unit": "Wholesale"}),
                       ("erp.SalesOrder", {"region": "AR"}))


def outcome(read):
    try:
        return {"answer": to_json(read())}
    except Exception as error:  # noqa: BLE001  (a refusal is recorded as rc6 gives it)
        return {"refusal": {"class": type(error).__name__, "text": str(error)}}


def main(space_dir: str, out: str) -> int:
    build_erp.build(space_dir)
    os.makedirs(out, exist_ok=True)
    space = ObjectSpace(FileStorage(space_dir), modules_mapping=build_erp.MAPPING)
    requests, expected = [], []
    try:
        snapshot = space.open_database(build_erp.DATABASE).new_transaction()
        ref = base64.b64encode(snapshot.snapshot_ref).decode("ascii")
        s = semantic(snapshot)

        def add(request, read):
            requests.append({"ref": ref, **request})
            expected.append(outcome(read))

        add({"fn": "statements"}, lambda: s.statements())
        subjects = []
        for kind, subject, _value, _qualifiers in STATEMENTS:
            if subject not in subjects:
                subjects.append(subject)
                add({"fn": "statements", "subject": subject}, lambda subject=subject: s.statements(subject=subject))
            add({"fn": "statements", "subject": subject, "kind": kind},
                lambda subject=subject, kind=kind: s.statements(subject=subject, kind=kind))
        for tree in GROUPED:
            add({"fn": "query", "tree": tree}, lambda tree=tree: s.query(tree))
        cells = sorted(name for name in snapshot.mutable_names() if name.startswith("erp.PriceAgreement#"))
        for cell in cells:
            add({"fn": "lineage", "cell": cell}, lambda cell=cell: s.lineage(MutableObject(cell)))
        for type_name in DESCRIBED:
            add({"fn": "describe", "type_name": type_name}, lambda type_name=type_name: s.describe(type_name))
        for type_name, qualifiers in DESCRIBED_QUALIFIED:
            add({"fn": "describe", "type_name": type_name, "qualifiers": qualifiers},
                lambda type_name=type_name, qualifiers=qualifiers: s.describe(type_name, qualifiers=qualifiers))
        snapshot.abort()
    finally:
        space.close()
    lines = [json.dumps(each, ensure_ascii=False) for each in expected]
    with open(os.path.join(out, "requests.jsonl"), "w", encoding="utf-8") as f:
        f.write("".join(json.dumps(each, ensure_ascii=False) + "\n" for each in requests))
    with open(os.path.join(out, "expected.jsonl"), "w", encoding="utf-8") as f:
        f.write("".join(line + "\n" for line in lines))
    with open(os.path.join(out, "calls.txt"), "w", encoding="utf-8") as f:
        f.write("".join(each["fn"] + "\n" for each in requests))
    def canonical(value):
        if isinstance(value, dict):
            return {key: canonical(v) for key, v in sorted(value.items())}
        if isinstance(value, list):
            return sorted((canonical(v) for v in value), key=lambda v: json.dumps(v, sort_keys=True))
        if isinstance(value, str):
            return re.sub("[0-9a-f]{32}", "<hex>", value.replace(ref, "<ref>"))
        return value

    pinned = sorted(json.dumps(canonical(each), sort_keys=True, ensure_ascii=False) for each in expected)
    with open(os.path.join(out, "pinned.txt"), "w", encoding="utf-8") as f:
        f.write("".join(line + "\n" for line in pinned))
    print(f"recorded {len(requests)} reads")
    return 0


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit("usage: py_rc6_model_view.py SPACE OUT")
    sys.exit(main(sys.argv[1], sys.argv[2]))
