"""rc6's extent over a cell whose name has no '#' (plan phase 3, Task 14a fix round 1).

Usage: python py_rc6_extent_prefix.py RC6_ROOT OUTDIR
       (the rc6 venv; RC6_ROOT the extraction of rc6's tests/ at the pinned commit, as _rc6_entity_reads.sh makes it)

rc6's _extent finds its cells by migrations.family_cells, which takes the prefix of a name as
``name.rpartition("#")[0]``: a name without a '#' has the prefix '' and is never in an extent. This script builds,
under OUTDIR/space, a file-storage space with the database ``db`` (acme_sales installed; a company, a
customer and two orders, in the shape of test_agent_operations._load) and a cell named exactly
'acme.sales.Order' holding the record of the first order cell (new_mutable), then writes OUTDIR/recorded.json:
``{"ref": base64 of the last version's reference, "tree": the extent query (members true), "answer": rc6's answer form,
"bare_cell": "acme.sales.Order", "calls": 1, "sha256": the SHA-256 of the answer's normal form}``. The normal form
(normal_form below) replaces the random cell names and the version ref, and sorts the rows and members by order
number, so the recording is pinned by its count and that digest (the test holds both). The answer itself is
compared whole by tests/unit/semantic_query_shape.st.
"""
from __future__ import annotations

import base64
import hashlib
from decimal import Decimal
import json
import os
import sys

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

TREE = {"from": ["extent", "acme.sales.Order"], "select": ["number"]}
BARE = "acme.sales.Order"


def normal_form(answer) -> str:
    """The answer as canonical JSON with its random parts replaced: every cell name by its type and '#<cell>', the
    version ref by '<ref>', the rows and members sorted by their order number."""
    def walk(value):
        if isinstance(value, dict):
            return {k: ("<ref>" if k == "ref" else walk(v)) for k, v in value.items()}
        if isinstance(value, list):
            return [walk(v) for v in value]
        if isinstance(value, str) and "#" in value:
            return value.rpartition("#")[0] + "#<cell>"
        return value
    form = walk(answer)
    form["rows"] = sorted(form["rows"], key=lambda row: row["number"])
    form["members"] = sorted(form["members"], key=lambda member: member["values"]["number"])
    return json.dumps(form, sort_keys=True, ensure_ascii=False)


def main(rc6_root: str, outdir: str) -> int:
    sys.path.insert(0, rc6_root)
    import py_rc6_semantic_record as record
    from proto_db import FileStorage, ObjectSpace
    from proto_db.semantic import semantic
    from tests.unit.semantic_modules import MAPPING
    from datetime import date

    space = ObjectSpace(FileStorage(os.path.join(outdir, "space")), modules_mapping=MAPPING)
    try:
        db = space.new_database("db")
        db.run(lambda tr: tr.install_module("acme_sales"))
        def build(tr):
            # A company, a customer and two orders (test_agent_operations._load's shape, every one role set).
            s = semantic(tr)
            company = s.create("acme.core.Company", name="ACME")
            bob = s.create("acme.sales.Customer", name="Bob", credit_limit=Decimal("1000"), company=company)
            for number in (1, 2):
                s.create(BARE, number=number, date=date(2026, 6, number), company=company, customer=bob)
        db.run(build)

        def bare(tr):
            # The stored record of the first order cell, put again under the bare name: a valid Order record.
            first = sorted(n for n in tr.mutable_names() if n.startswith(BARE + "#"))[0]
            tr.new_mutable(BARE, tr.get_mutable(first))
        db.run(bare)
        tr = db.new_transaction()
        ref = tr.snapshot_ref
        tr.abort()
        answer = semantic(db.snapshot_at(ref)).query(TREE, members=True)
        found = {"ref": base64.b64encode(ref).decode("ascii"), "tree": record.arg_form(TREE),
                 "answer": record.answer_form(answer), "bare_cell": BARE, "calls": 1}
        found["sha256"] = hashlib.sha256(normal_form(found["answer"]).encode("utf-8")).hexdigest()
    finally:
        space.close()
    with open(os.path.join(outdir, "recorded.json"), "w", encoding="utf-8") as f:
        json.dump(found, f, ensure_ascii=False)
        f.write("\n")
    return 0


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    sys.exit(main(sys.argv[1], sys.argv[2]))
