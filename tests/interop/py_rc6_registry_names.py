"""The rc6 half of tests/unit/entity_registry_names.st (plan phase 3, Task 20 fix round 1; decision P3-46): what
proto_db v2.0.0rc6 answers when a name the catalog does not describe, but the deal's registry modules define, is
sent to a semantic version, over the database of examples/model/build_modules.py.

Usage: python3 -I py_rc6_registry_names.py SPACE OUT

SPACE is a new directory: build_modules.py builds the database there (erp_model, erp_labels, erp_crm, two of Ann's
deals). OUT is a new file: one JSON object per line, {"key": ..., "outcome": {"answer": ...} or
{"refusal": {"class", "text"}}}, for deal 1 (found by its number) read through semantic(...).get at two versions:
the newest ("now") and the one before erp_crm was installed ("before", history()[1]). The reads:

- now.label: deal.label() (erp_crm's label, which calls erp_labels' through _super());
- now.currency: deal.currency (erp_crm's data default);
- now.label_module: the module of the method deal.label answers (bound, as the version reads it);
- now.label_called_with_an_argument: deal.label(3), a method called with the wrong arity (Python's TypeError);
- now.read_data_file: deal.read_data_file('none.txt') from outside a method (base's keyword method; its refusal);
- now.misspelt: deal.labl (a name nothing defines);
- before.label, before.currency, before.label_module: the same reads at the version before erp_crm.

Prints 'recorded N reads'."""

from __future__ import annotations

import json
import os
import sys

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, os.pardir, os.pardir, "examples", "model"))

import build_modules  # noqa: E402  (checks that proto_db is rc6 at PROTOBASE_REPO and sets its import path)
from proto_db import FileStorage, ObjectSpace  # noqa: E402
from proto_db.semantic import semantic  # noqa: E402


def outcome(read):
    try:
        return {"answer": read()}
    except Exception as error:  # noqa: BLE001  (a refusal is recorded as rc6 gives it)
        return {"refusal": {"class": type(error).__name__, "text": str(error)}}


def deal_one(source):
    s = semantic(source)
    rows = s.query({"from": ["extent", "erp.Opportunity"], "where": ["==", ["attr", "number"], ["const", 1]]})["rows"]
    return rows[0]


def main(space_dir: str, out: str) -> int:
    build_modules.build(space_dir)
    space = ObjectSpace(FileStorage(space_dir), modules_mapping=build_modules.MAPPING)
    lines = []
    try:
        db = space.open_database(build_modules.DATABASE)

        def module_of(deal):
            return deal.label.__func__.__module__

        def now(tr):
            deal = deal_one(tr)
            lines.append(("now.label", outcome(lambda: deal.label())))
            lines.append(("now.currency", outcome(lambda: deal.currency)))
            lines.append(("now.label_module", outcome(lambda: module_of(deal))))
            lines.append(("now.label_called_with_an_argument", outcome(lambda: deal.label(3))))
            lines.append(("now.read_data_file", outcome(lambda: deal.read_data_file("none.txt"))))
            lines.append(("now.misspelt", outcome(lambda: deal.labl)))
        db.run(now)
        old = db.snapshot_at(db.history()[1])
        deal = deal_one(old)
        lines.append(("before.label", outcome(lambda: deal.label())))
        lines.append(("before.currency", outcome(lambda: deal.currency)))
        lines.append(("before.label_module", outcome(lambda: module_of(deal))))
    finally:
        space.close()
    with open(out, "w", encoding="utf-8") as f:
        for key, found in lines:
            f.write(json.dumps({"key": key, "outcome": found}, sort_keys=True) + "\n")
    print(f"recorded {len(lines)} reads")
    return 0


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit(__doc__.split("\n\n")[1])
    sys.exit(main(sys.argv[1], sys.argv[2]))
