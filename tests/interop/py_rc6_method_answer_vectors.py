"""proto_db v2.0.0rc6's answers of the tutorial's module methods: the method-answer vectors of phase 2 (Task 11, fix
rounds 1 and 2; decision P2-22).

Usage: python py_rc6_method_answer_vectors.py OUTDIR
       (the rc6 venv: PY_RC6; PYTHONPATH the archive root and its examples/tutorial, where the erp_* modules are)

Writes OUTDIR/cases.json, a JSON list of cases, and nothing else (tests/conformance/fetch_method_answer_vectors.sh
writes the SHA-256 beside it). Each case is an object built in memory, ``DBObject(parents=("erp.Opportunity",),
**attrs)``, and a registry built with ``Registry.build(list)`` from the tutorial's modules; the method is called with
the registry current (``registry.using``), as a module method runs. The object with no attributes is what an
install writes as the catalog entry of ``erp.Opportunity`` (transactions.py:3780-3781), the object every corpus
database listing erp_labels holds. A case is::

    {"id": str, "list": [module names], "attrs": [[name, value]...], "call": [method, argument...],
     "answer": {"str": text} or {"error": class, "text": str}}

A value is ``{"none": null}``, ``{"bool": b}``, ``{"int": "digits"}``, ``{"str": s}``, ``{"dec": "text"}`` (the
Decimal's str) or ``{"float": "repr"}``. An error's class is the first of ProtoValidationError,
ProtoCorruptionError, ProtoNotSupportedError, ProtoUserError it derives from, else its own name.

Covered: erp_labels' ``label`` (erp_labels.py:16-17) on the catalog entry and on records whose number, title and
stage are missing, None, Strings, Integers, Decimals (plain, scientific, small), a Float or Booleans; erp_model's
intent ``move_to`` (erp_model.py:83-86), refused off a semantic session. Not covered: erp_crm's ``label``, which
reads the Computed ``expected`` (phase 3 evaluates it).

The pyStr cases (fix round 2) record Python's ``str()`` of one value each, the function ``PBCodec pyStr:`` ports:
``{"id": str, "call": ["pyStr"], "value": <proto_db.tools.notation.describe of the value>, "answer": {"str":
str(value)}}``: every leaf kind the codec decodes (None, bool, int, str, Decimal, float, date, time, datetime,
timedelta, UUID, bytes, a mutable cell, UNKNOWN, NO_VALUE) in the forms where str and repr differ or the text has
edge cases, and a list, a tuple and a map (whose str is their repr). A datetime in an IANA zone is not recorded:
protoBaseST refuses its str (no time-zone database, design 4.3). The output is deterministic: two runs write the
same bytes.
"""
from __future__ import annotations

import json
import os
import sys
from decimal import Decimal

sys.dont_write_bytecode = True

import datetime as dt  # noqa: E402
import uuid  # noqa: E402
import zoneinfo  # noqa: E402

from proto_db import NO_VALUE, UNKNOWN, MutableObject  # noqa: E402
from proto_db import registry as _registry  # noqa: E402
from proto_db.tools import notation  # noqa: E402
from proto_db.core.dbobject import DBObject  # noqa: E402
from proto_db.errors import (ProtoCorruptionError, ProtoNotSupportedError, ProtoUserError,  # noqa: E402
                             ProtoValidationError)

LABELS = ["base", "erp_model", "erp_labels"]
D = Decimal

#: (id, module list, attributes, call).
CASES = [
    ("catalog-entry", LABELS, [], ["label"]),
    ("full", LABELS, [["number", 7], ["title", "Ten desks"], ["stage", "won"]], ["label"]),
    ("missing-title", LABELS, [["number", 7]], ["label"]),
    ("none-title", LABELS, [["number", 7], ["title", None]], ["label"]),
    ("none-stage", LABELS, [["number", 7], ["title", "T"], ["stage", None]], ["label"]),
    ("string-number", LABELS, [["number", "7"], ["title", "T"]], ["label"]),
    ("int-stage", LABELS, [["number", 7], ["title", "T"], ["stage", 3]], ["label"]),
    ("int-title", LABELS, [["number", 7], ["title", 42]], ["label"]),
    ("decimal-number", LABELS, [["number", D("1500.00")], ["title", "T"]], ["label"]),
    ("decimal-scientific", LABELS, [["number", D("1E+3")], ["title", "T"]], ["label"]),
    ("decimal-small", LABELS, [["number", D("0.0000001")], ["title", "T"]], ["label"]),
    ("float-number", LABELS, [["number", 1.5], ["title", "T"]], ["label"]),
    ("bool-values", LABELS, [["number", True], ["title", False]], ["label"]),
    ("move-to", LABELS, [["number", 7], ["title", "T"]], ["move_to", "won"]),
]


UTC = dt.timezone.utc
WEST = dt.timezone(dt.timedelta(hours=-3, seconds=-7))
IST = dt.timezone(dt.timedelta(hours=5, minutes=30), "IST")
ODD = dt.timezone(dt.timedelta(hours=1, microseconds=250))
ROME = zoneinfo.ZoneInfo("Europe/Rome")

#: (id, value): Python's str() of each value.
PY_STR = [
    ("none", None), ("true", True), ("false", False), ("int-zero", 0), ("int-negative", -7), ("int-large", 2 ** 70),
    ("str", "Ten desks"), ("str-empty", ""), ("str-quote", "it's"),
    ("dec-plain", D("1500.00")), ("dec-scientific", D("1E+3")), ("dec-1e2", D("1E+2")), ("dec-minus-zero", D("-0")),
    ("dec-zero-exp", D("0E+2")), ("dec-small", D("0.0000001")), ("dec-normalised", D("-12.5E-10")),
    ("dec-nan", D("NaN")), ("dec-minus-inf", D("-Infinity")), ("dec-snan", D("sNaN")),
    ("float", 1.5), ("float-minus-zero", -0.0), ("float-1e-05", 1e-05), ("float-1e16", 1e16), ("float-tenth", 0.1),
    ("float-nan", float("nan")), ("float-minus-inf", float("-inf")),
    ("date", dt.date(2026, 12, 19)), ("date-year-5", dt.date(5, 1, 2)),
    ("time", dt.time(10, 20, 30)), ("time-micro", dt.time(10, 20, 30, 5)), ("time-midnight", dt.time(0, 0)),
    ("time-utc", dt.time(1, 2, 3, 4, tzinfo=UTC)), ("time-west", dt.time(10, 20, 30, 5, tzinfo=WEST)),
    ("time-fold", dt.time(1, 2, fold=1)), ("time-rome", dt.time(12, 30, 0, 7, tzinfo=ROME)),
    ("time-odd-offset", dt.time(9, 0, tzinfo=ODD)),
    ("datetime", dt.datetime(2026, 12, 19, 10, 20, 30)), ("datetime-micro", dt.datetime(2026, 12, 19, 10, 20, 30, 123)),
    ("datetime-year-5", dt.datetime(5, 1, 2, 3, 4, 5)), ("datetime-utc", dt.datetime(2026, 1, 1, 9, 0, 5, tzinfo=UTC)),
    ("datetime-west", dt.datetime(2026, 1, 1, 9, 0, tzinfo=WEST)), ("datetime-named", dt.datetime(2026, 1, 1, 9, 0, tzinfo=IST)),
    ("datetime-fold", dt.datetime(2026, 1, 1, 1, 2, fold=1, tzinfo=UTC)),
    ("timedelta-zero", dt.timedelta(0)), ("timedelta-day", dt.timedelta(days=1)),
    ("timedelta-negative", dt.timedelta(days=-1, seconds=5)), ("timedelta-micro", dt.timedelta(days=2, microseconds=7)),
    ("timedelta-hour", dt.timedelta(seconds=3661)), ("timedelta-minus-days", dt.timedelta(days=-3)),
    ("timedelta-minus-micro", dt.timedelta(microseconds=-1)),
    ("uuid", uuid.UUID("12345678-1234-5678-1234-56781234abcd")),
    ("bytes", b"ab"), ("bytes-quote", b"a'b"), ("bytes-escapes", bytes([0, 9, 92, 65, 255])),
    ("mutable", MutableObject("cell")), ("unknown", UNKNOWN), ("no-value", NO_VALUE),
    ("list", [None, True, "a", D("2")]), ("tuple-one", (1,)), ("map", {"k": dt.date(2026, 1, 2)}),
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
    if isinstance(v, float):
        return {"float": repr(v)}
    raise TypeError(f"no vector form for {v!r}")


def error_of(e: BaseException) -> dict:
    for cls in (ProtoValidationError, ProtoCorruptionError, ProtoNotSupportedError, ProtoUserError):
        if isinstance(e, cls):
            return {"error": cls.__name__, "text": str(e)}
    return {"error": type(e).__name__, "text": str(e)}


def main(outdir: str) -> int:
    registries = {}
    cases = []
    for case_id, listed, attrs, call in CASES:
        key = tuple(listed)
        if key not in registries:
            registries[key] = _registry.Registry.build(key)
        obj = DBObject(parents=("erp.Opportunity",), **dict(attrs))
        with _registry.using(registries[key]):
            try:
                answer = getattr(obj, call[0])(*call[1:])
            except Exception as e:  # noqa: BLE001 - the refusal is the answer
                found = error_of(e)
            else:
                if not isinstance(answer, str):
                    raise SystemExit(f"case {case_id}: the answer {answer!r} is not a str")
                found = {"str": answer}
        cases.append({"id": case_id, "list": listed, "attrs": [[k, value(v)] for k, v in attrs], "call": call,
                      "answer": found})
    for case_id, v in PY_STR:
        cases.append({"id": "pyStr-" + case_id, "call": ["pyStr"], "value": notation.describe(v),
                      "answer": {"str": str(v)}})
    with open(os.path.join(outdir, "cases.json"), "w", encoding="utf-8") as out:
        json.dump(cases, out, indent=1, sort_keys=True, ensure_ascii=True)
        out.write("\n")
    return 0


if __name__ == "__main__":
    if len(sys.argv) != 2:
        print(__doc__, file=sys.stderr)
        sys.exit(2)
    sys.exit(main(sys.argv[1]))
