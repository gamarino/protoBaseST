"""proto_db v2.0.0rc6's answers for computed attributes read through resolution, and for aggregate folds over
terms that are Strings (plan phase 3, Task 7 fix round 1; review findings I1 and I3).

Usage: python py_rc6_computed_vectors.py OUTDIR
       (the rc6 venv: PY_RC6; PYTHONPATH the archive root and tests/interop/rc6_computed_modules, where the mirror
       modules res_model and res_label are)

Writes OUTDIR/cases.json, a JSON list of cases, and nothing else (tests/conformance/fetch_computed_vectors.sh
writes the SHA-256 beside it). Two kinds of case:

- ``{"id", "kind": "read", "list": [module names], "parents": [registry name], "attrs": [[name, value]...],
  "attr": name, "answer": answer}``: a record built in memory, ``DBObject(parents=(parent,), **attrs)``, read
  ``getattr(record, attr)`` with ``Registry.build(list)`` current (``registry.using``), as a view reads it. The
  modules are tests/interop/rc6_computed_modules/res_model.py and res_label.py, the Python version of
  tests/unit/descriptor_resolution.st's two modules (res.Order's Computed double, twice, is_open, loop1, loop2,
  cust_name and with_total), on a record holding nothing, one holding number and state, and one holding number and
  a stored total.
- ``{"id", "kind": "fold", "op": operator, "values": [value...], "answer": answer}``: ``fold_terms(op, values)``;
  and ``{"id", "kind": "aggregate", "tree": tree, "names": [value...], "answer": answer}``: ``evaluate(tree,
  element)`` where element is ``{"items": List of DBObject(name=value)}``. Each holds a String ``'skip'`` among
  its terms (review finding I1: protoST makes a short String identical to the Symbol of the same characters).

- ``{"id", "kind": "item", "module": name, "item": item}``: the catalog Module item from code of res_model and
  res_label (``compose.module_contributions`` over the registry above), as plain JSON (lists and objects), which
  the Smalltalk declarations' items must equal (Task 7 fix round 2).

A value is ``{"none": null}``, ``{"bool": b}``, ``{"int": "digits"}``, ``{"str": s}`` or ``{"dec": "text"}``; an
answer is a value or ``{"error": class, "text": str}``, the class the first of ProtoValidationError,
ProtoCorruptionError, ProtoNotSupportedError, ProtoUserError it derives from, else its own name. The output is
deterministic: two runs write the same bytes.
"""
from __future__ import annotations

import json
import os
import sys
from decimal import Decimal

sys.dont_write_bytecode = True

from proto_db import List  # noqa: E402
from proto_db import registry as _registry  # noqa: E402
from proto_db.core.dbobject import DBObject  # noqa: E402
from proto_db.errors import (ProtoCorruptionError, ProtoNotSupportedError, ProtoUserError,  # noqa: E402
                             ProtoValidationError)
from proto_db.semantic.compose import module_contributions  # noqa: E402
from proto_db.semantic.expressions import evaluate, fold_terms  # noqa: E402

RES = ["base", "res_model", "res_label"]
MAPPING = {"res_model": "res_model", "res_label": "res_label"}
NAMES = ["double", "twice", "is_open", "loop1", "cust_name", "with_total"]
RECORDS = [("empty", []), ("stored", [["number", 7], ["state", "confirmed"]]), ("stored-total", [["number", 7], ["total", 5]])]

FOLDS = [
    ("max-skip", "max", ["apple", "skip"]),
    ("min-skip", "min", ["skip", "zebra"]),
    ("count-skip", "count", ["skip", "zebra"]),
    ("sum-skip", "sum", ["skip"]),
]
AGGREGATES = [
    ("max-names", ["max", "items", ["attr", "name"]], ["apple", "skip"]),
    ("min-names", ["min", "items", ["attr", "name"]], ["apple", "skip"]),
    ("count-where-skip", ["count", "items", ["==", ["attr", "name"], ["const", "skip"]]], ["apple", "skip"]),
    ("sum-names", ["sum", "items", ["attr", "name"]], ["skip"]),
]


def value(v):
    if v is None:
        return {"none": None}
    if isinstance(v, bool):
        return {"bool": v}
    if isinstance(v, int):
        return {"int": str(v)}
    if isinstance(v, str):
        return {"str": v}
    if isinstance(v, Decimal):
        return {"dec": str(v)}
    raise SystemExit(f"no vector form for {v!r}")


def answer(thunk) -> dict:
    try:
        return value(thunk())
    except SystemExit:
        raise
    except Exception as e:  # noqa: BLE001 - the refusal is the answer
        for cls in (ProtoValidationError, ProtoCorruptionError, ProtoNotSupportedError, ProtoUserError):
            if isinstance(e, cls):
                return {"error": cls.__name__, "text": str(e)}
        return {"error": type(e).__name__, "text": str(e)}


def main(outdir: str) -> int:
    cases = []
    registry = _registry.Registry.build(tuple(RES), mapping=MAPPING)
    for record_id, attrs in RECORDS:
        record = DBObject(parents=("res.Order",), **dict(attrs))
        with _registry.using(registry):
            for name in NAMES:
                cases.append({"id": f"read-{record_id}-{name}", "kind": "read", "list": RES, "parents": ["res.Order"],
                              "attrs": [[k, value(v)] for k, v in attrs], "attr": name,
                              "answer": answer(lambda: getattr(record, name))})
    for case_id, op, values in FOLDS:
        cases.append({"id": "fold-" + case_id, "kind": "fold", "op": op, "values": [value(v) for v in values],
                      "answer": answer(lambda: fold_terms(op, values))})
    for case_id, tree, names in AGGREGATES:
        element = {"items": List.from_iterable([DBObject(name=n) for n in names])}
        cases.append({"id": "aggregate-" + case_id, "kind": "aggregate", "tree": tree,
                      "names": [value(n) for n in names], "answer": answer(lambda: evaluate(tree, element))})
    for module in RES[1:]:
        cases.append({"id": "item-" + module, "kind": "item", "module": module,
                      "item": json.loads(json.dumps(module_contributions(registry, module)))})
    with open(os.path.join(outdir, "cases.json"), "w", encoding="utf-8") as out:
        json.dump(cases, out, indent=1, sort_keys=True, ensure_ascii=True)
        out.write("\n")
    return 0


if __name__ == "__main__":
    if len(sys.argv) != 2:
        print(__doc__, file=sys.stderr)
        sys.exit(2)
    sys.exit(main(sys.argv[1]))
