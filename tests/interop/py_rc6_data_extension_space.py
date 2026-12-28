"""proto_db v2.0.0rc6 writes a space holding a data extension of a data type, as rc6's
test_semantic_data_types.py::test_a_later_data_extension_of_a_data_type_adds_no_required_field does (plan phase 5,
Task 14 fix round 1; the half of tests/unit/data_types_write.st that only rc6 can write until Task 15 ports data
extensions).

Usage: python py_rc6_data_extension_space.py write DIR

Run with the rc6 venv's Python ($PY_RC6) and PYTHONPATH holding PYTHONPATH_RC6 (env_rc6.sh), through
_rc6_data_extension_space.sh. Writes, in the new file space DIR, the database 'db' with the kit's acme_sales
installed (its mapping as rc6's tests give it); the data type acme.service.Visit (a required date 'day', 'minutes',
an optional role 'customer' to acme.sales.Customer whose inverse 'visits' the customer gains), proposed and accepted
in two commits; one visit; the data extension of Visit adding the field 'crew' (an int), proposed after rc6 refused
it as required, then accepted; and the data type acme.service.Call ('minutes'), which nothing extends.

Prints one JSON line: {"visit": the visit's cell name, "required_refusal": rc6's refusal of the required crew (class
and text), "crew": the describe of Visit's element crew (value_type, provenance with statement ids written
'<stmt>'), "visit_provenance": Visit's provenance (the same), "visits_provenance": the provenance of the inverse
'visits' on acme.sales.Customer (the same)}. Exit 0 when every write ran; 1 otherwise.
"""
from __future__ import annotations

import json
import re
import sys
from datetime import date


def _ids(provenance) -> list:
    return [re.sub(r"^stmt#[0-9a-f]{32}$", "<stmt>", p) for p in provenance]


def _element(described: dict, name: str) -> dict:
    for field in ("attributes", "roles", "elements"):
        for element in described.get(field, ()) or ():
            if element.get("name") == name:
                return element
    return {}


def main(argv: list) -> int:
    if len(argv) != 2 or argv[0] != "write":
        print(__doc__.split("\n\n")[1], file=sys.stderr)
        return 1
    from proto_db import FileStorage, ObjectSpace
    from proto_db.semantic import semantic
    ann = {"agent": "ann"}
    visit_type, call_type, customer = "acme.service.Visit", "acme.service.Call", "acme.sales.Customer"
    space = ObjectSpace(FileStorage(argv[1]), modules_mapping={"acme_sales": "docs.kit.semantic.acme_sales"})
    try:
        db = space.new_database("db")
        db.run(lambda tr: tr.install_module("acme_sales"))

        def declared(type_name, elements):
            proposal = db.run(lambda tr: semantic(tr).declare_type(type_name, elements=elements), attribution=ann)
            db.run(lambda tr: semantic(tr).accept(proposal), attribution=ann)
        declared(visit_type, [
            {"name": "day", "kind": "field", "value_type": "date", "required": True},
            {"name": "minutes", "kind": "field", "value_type": "int"},
            {"name": "customer", "target": customer, "cardinality": "0..1", "inverse": "visits",
             "inverse_cardinality": "many"}])
        visit = db.run(lambda tr: semantic(tr).create(visit_type, day=date(2026, 12, 1), minutes=10).name,
                       attribution=ann)
        refusal = None
        try:
            db.run(lambda tr: semantic(tr).extend(visit_type, elements=[
                {"name": "crew", "kind": "field", "value_type": "int", "required": True}]), attribution=ann)
        except Exception as e:      # rc6 refuses a required field a data extension adds (the row's first half)
            refusal = {"class": type(e).__name__, "text": str(e)}
        sid = db.run(lambda tr: semantic(tr).extend(visit_type, elements=[
            {"name": "crew", "kind": "field", "value_type": "int"}]), attribution=ann)
        db.run(lambda tr: semantic(tr).accept(sid), attribution=ann)
        declared(call_type, [{"name": "minutes", "kind": "field", "value_type": "int"}])
        session = semantic(db.snapshot_at(db.history()[0]))
        described = session.describe(visit_type)
        crew = _element(described, "crew")
        visits = _element(session.describe(customer), "visits")
        print(json.dumps({"visit": visit, "required_refusal": refusal,
                          "crew": {"value_type": crew.get("value_type"), "provenance": _ids(crew.get("provenance", ()))},
                          "visit_provenance": _ids(described.get("provenance", ())),
                          "visits_provenance": _ids(visits.get("provenance", ()))}, sort_keys=True))
    finally:
        space.close()
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
