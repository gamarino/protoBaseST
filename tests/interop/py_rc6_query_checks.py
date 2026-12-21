"""rc6's answers to the queries chapters M5 and M6 rely on for what a query is judged by before and beside its rows,
over the ERP database (plan phase 3, Task 15).

Usage: PROTOBASE_REPO=<proto_db checkout at v2.0.0rc6> python3 py_rc6_query_checks.py SPACE OUTJSONL

SPACE is the space examples/model/build_erp.py wrote (nine commits after the empty one: version 5 is the data, version
9 the glossary review's statements and the rename of erp.Product.sku to code). Each query of queries() below is run
by rc6 on a snapshot of the version it names (Database.history), in a session opened at its valid_at when it has
one, and written to OUTJSONL as py_rc6_query_erp.py writes its own lines (label, ref, valid_at, tree, members, answer
or refusal), plus "version", the number read. The trees name cells by the names this space gave them: Ann's user
cell (login 'ann') and the gadget's product cell (name 'gadget'), found by queries that are not recorded. Then one
line is printed on stdout: {"calls": the number of queries recorded, "sha256": the SHA-256 of the recording's
normal form} (normal_form: cell names and version refs replaced, the rows of a query without an order_by sorted, as
their order follows traversal and so the random cell names). Every expected value of tests/unit/semantic_query_checks.st's ERP part comes from this
output, pinned there by that line.
"""
from __future__ import annotations

import base64
import datetime
import hashlib
import json
import os
import sys

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import py_rc6_query_aggregate  # noqa: E402
import py_rc6_query_erp  # noqa: E402  (imports build_erp, which checks that proto_db is rc6 at PROTOBASE_REPO)
import py_rc6_semantic_record as record  # noqa: E402
from proto_db import FileStorage, ObjectSpace  # noqa: E402
from proto_db.errors import ProtoDBError  # noqa: E402
from proto_db.semantic import semantic  # noqa: E402

build_erp = py_rc6_query_erp.build_erp


def queries(one) -> list:
    """(label, version, valid_at, tree, members): the refusals before reading of M5 example 3, the warnings and
    caveats of M5 and M6, and the since series of M6 (D105)."""
    ann, gadget = one("erp.User", "login", "ann"), one("erp.Product", "name", "gadget")
    deals = ["via", ["cell", ann], "opportunities"]
    agreements = ["via", ["cell", gadget], "agreements"]
    orders = ["extent", "erp.SalesOrder"]
    by_unit = {"from": orders, "group_by": [["attr", "business_unit", "name"]], "aggregate": ["sum", ["attr", "total"]]}
    stage = lambda value: ["==", ["attr", "stage"], ["const", value]]          # noqa: E731
    return [
        ("M5 example 3: an order state outside the enforced values", 9, None,
         {"from": orders, "where": ["==", ["attr", "state"], ["const", "Z"]], "select": ["number"]}, False),
        ("M5 example 3: an order date compared with a text", 9, None,
         {"from": orders, "where": [">", ["attr", "date"], ["const", "2026-02-01"]], "select": ["number"]}, False),
        ("M5 example 3: a grouped order_by on the path 'aggregate'", 9, None,
         {"from": ["extent", "erp.Opportunity"], "group_by": [["attr", "owner", "login"]], "aggregate": ["count"],
          "order_by": [[["attr", "aggregate"], "desc"]]}, False),
        ("M5 example 3: the aggregate term without group_by", 9, None,
         {"from": ["extent", "erp.Opportunity"], "aggregate": ["count"], "order_by": [["aggregate", "desc"]]}, False),
        ("M6: a since later than the version read", 5, None, {**by_unit, "since": 9}, False),
        ("M5: Ann's deals at the stage 'closed'", 9, None, {"from": deals, "where": stage("closed"),
                                                            "select": ["number"]}, False),
        ("M5: Ann's deals at the stage 'Won'", 9, None, {"from": deals, "where": stage("Won"),
                                                         "select": ["number"]}, False),
        ("M5: the sum of the orders' totals", 9, None, {"from": orders, "aggregate": ["sum", ["attr", "total"]]},
         False),
        ("M6: the gadget's agreements without a date", 9, None, {"from": agreements, "select": ["price"]}, False),
        ("M6: the gadget's agreements at 2026-07-01", 9, datetime.date(2026, 7, 1),
         {"from": agreements, "select": ["price"]}, False),
        ("M6: the totals by business unit since 5, read at 9", 9, None, {**by_unit, "since": 5}, False),
        ("M6: the totals by business unit, read at 5", 5, None, by_unit, False),
        ("M6: the totals by business unit since 5, read at 5", 5, None, {**by_unit, "since": 5}, False),
        ("M6: the products' codes since 5, read at 9", 9, None,
         {"from": ["extent", "erp.Product"], "select": ["name", "code"], "since": 5}, False),
    ]


def normal_form(lines) -> str:
    """The recording without its random parts (the module docstring)."""
    out = []
    for line in py_rc6_query_aggregate.normal_form(lines).splitlines():
        form = json.loads(line)
        if form.get("answer") is not None and "order_by" not in form["tree"]:
            form["answer"]["rows"] = sorted(form["answer"]["rows"], key=lambda row: json.dumps(row, sort_keys=True))
        out.append(json.dumps(form, sort_keys=True, ensure_ascii=False))
    return "\n".join(out) + "\n"


def main(space_dir: str, out: str) -> int:
    space = ObjectSpace(FileStorage(space_dir), modules_mapping=build_erp.MAPPING)
    try:
        db = space.open_database(build_erp.DATABASE)
        snapshots = {entry.version: db.snapshot_at(entry) for entry in db.history()}
        finder = semantic(snapshots[max(snapshots)])

        def one(type_name, name, value):
            found = finder.query({"from": ["extent", type_name], "where": ["==", ["attr", name], ["const", value]]},
                                 members=True)["members"]
            if len(found) != 1:
                raise SystemExit(f"build_erp's database holds {len(found)} {type_name} whose {name} is {value!r}")
            return found[0].entity.name
        lines = []
        for label, number, day, tree, members in queries(one):
            snapshot = db.snapshot_at(snapshots[number])
            session = semantic(snapshot, valid_at=day) if day is not None else semantic(snapshot)
            line = {"label": label, "version": number, "ref": base64.b64encode(snapshot.ref).decode("ascii")}
            if day is not None:
                line["valid_at"] = {"date": day.isoformat()}
            line["tree"] = record.arg_form(tree)
            line["members"] = members
            try:
                line["answer"] = record.answer_form(session.query(tree, members=members))
            except ProtoDBError as e:
                line["refusal"] = {"class": type(e).__name__, "text": str(e)}
            lines.append(json.dumps(line, ensure_ascii=False))
    finally:
        space.close()
    with open(out, "w", encoding="utf-8") as f:
        f.write("".join(line + "\n" for line in lines))
    print(json.dumps({"calls": len(lines), "sha256": hashlib.sha256(
        normal_form(lines).encode("utf-8")).hexdigest()}))
    return 0


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    sys.exit(main(sys.argv[1], sys.argv[2]))
