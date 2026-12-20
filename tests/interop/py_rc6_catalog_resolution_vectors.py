"""proto_db v2.0.0rc6's answers to the resolution of declared descriptors: the catalog resolution vectors of
phase 2 (Task 9d, decision P2-15).

Usage: python py_rc6_catalog_resolution_vectors.py OUTDIR    (the rc6 venv: PY_RC6, PYTHONPATH_RC6)

Writes OUTDIR/cases.json, a JSON list of cases, and nothing else (tests/conformance/fetch_catalog_resolution_vectors.sh
writes the SHA-256 beside it). The registry modules are those of tests/conformance/catalog_fixture.py at the tag
(conformance.catalog_base and conformance.catalog_sales; the copy is tests/interop/rc6_catalog_fixture.py, which the
fetch script compares with the tag) and one more, conformance.catalog_extra, declared below (EXTRA): an Extension of
conformance.sales.Order whose Field ``state`` states no default (the walk passes it over to catalog_sales' default,
R150) and whose Field ``note`` is declared nowhere else with a default (its value is None at its own position).

Each case is an object built in memory with ``DBObject(parents=..., **attrs)`` and a registry built with
``Registry.build(list, mapping=...)``; every name of NAMES is looked up on it with the registry current
(``registry.using``), and the answer is py_rc6_resolution.answer's (the item form's position, kind, value, module and
registry name; for a descriptor its class name, and no value for a Computed or an Aggregate, which rc6 evaluates and
protoBaseST refuses until phase 3). A case is::

    {"id": str, "list": [module names], "parents": [registry names], "attrs": [[name, value]...],
     "lookups": [{"name": str, ...the answer}]}

Values are in PBNotation's JSON form (proto_db.tools.notation.describe). The attributes are str and int only. The
output is deterministic: two runs write the same bytes.
"""
from __future__ import annotations

import json
import os
import shutil
import sys
import tempfile

sys.dont_write_bytecode = True

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

from proto_db import registry as _registry  # noqa: E402
from proto_db.core.dbobject import DBObject  # noqa: E402
from proto_db.tools import notation  # noqa: E402

import py_rc6_resolution as resolution_harness  # noqa: E402
import rc6_catalog_fixture as catalog_fixture  # noqa: E402

EXTRA_MODULE = "rc6catresvec_extra"
EXTRA = '''from proto_db.registry import module
from proto_db.semantic import Enum, Extension, Field

catalog_extra = module("conformance.catalog_extra", depends=("conformance.catalog_sales",))


class OrderNotes(Extension):
    __extends__ = "conformance.sales.Order"
    state = Field(Enum("open", "confirmed", "cancelled"), label="State")
    note = Field(str)
'''

CATALOG = ["base", "conformance.catalog_base", "conformance.catalog_sales"]
WITH_EXTRA = CATALOG + ["conformance.catalog_extra"]
ORDER, RUSH, CUSTOMER, LINE = ("conformance.sales.Order", "conformance.sales.RushOrder",
                               "conformance.sales.Customer", "conformance.sales.OrderLine")

#: The names looked up on every case: the reviewer's list (state, number, customer, lines, total, add_line,
#: confirm, zz) and the names of the other types of the fixture and of the extra module.
NAMES = ["state", "number", "date", "customer", "lines", "total", "add_line", "confirm", "note", "name",
         "credit_limit", "order", "product", "quantity", "price", "amount", "zz"]

#: (id, module list, parents, attributes).
CASES = [
    ("order", CATALOG, [ORDER], []),
    ("order-stored", CATALOG, [ORDER], [["number", 7], ["state", "confirmed"]]),
    ("rush-order", CATALOG, [RUSH], []),
    ("customer", CATALOG, [CUSTOMER], [["name", "Acme"]]),
    ("order-line", CATALOG, [LINE], []),
    ("order-extra", WITH_EXTRA, [ORDER], []),
    ("rush-order-extra", WITH_EXTRA, [RUSH], [["note", "rush"]]),
]


def main(outdir: str) -> int:
    work = tempfile.mkdtemp(prefix="rc6catresvec-")
    try:
        with open(os.path.join(work, EXTRA_MODULE + ".py"), "w", encoding="utf-8") as out:
            out.write(EXTRA)
        sys.path.insert(0, work)
        mapping = dict(catalog_fixture.MAPPING)
        mapping["conformance.catalog_extra"] = EXTRA_MODULE
        registries = {}
        cases = []
        for case_id, listed, parents, attrs in CASES:
            key = tuple(listed)
            if key not in registries:
                registries[key] = _registry.Registry.build(key, mapping=mapping)
            obj = DBObject(parents=tuple(parents), **dict(attrs))
            lookups = []
            with _registry.using(registries[key]):
                for name in NAMES:
                    found = resolution_harness.answer(obj, name)
                    lookups.append(dict({"name": name}, **found))
            cases.append({"id": case_id, "list": listed, "parents": parents,
                          "attrs": [[k, notation.describe(v)] for k, v in attrs], "lookups": lookups})
    finally:
        sys.path.remove(work)
        shutil.rmtree(work, ignore_errors=True)
    with open(os.path.join(outdir, "cases.json"), "w", encoding="utf-8") as out:
        json.dump(cases, out, indent=1, sort_keys=True, ensure_ascii=True)
        out.write("\n")
    return 0


if __name__ == "__main__":
    if len(sys.argv) != 2:
        print(__doc__, file=sys.stderr)
        sys.exit(2)
    sys.exit(main(sys.argv[1]))
