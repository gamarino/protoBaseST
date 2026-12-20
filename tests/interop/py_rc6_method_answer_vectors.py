"""proto_db v2.0.0rc6's answers of the tutorial's module methods: the method-answer vectors of phase 2 (Task 11, fix
rounds 1 and 2; decision P2-22).

Usage: python py_rc6_method_answer_vectors.py OUTDIR
       (the rc6 venv: PY_RC6; PYTHONPATH the archive root, its examples/tutorial, where the erp_* modules are, and its
       docs/kit/semantic, where the acme_* modules are)

Writes OUTDIR/cases.json, a JSON list of cases, and nothing else (tests/conformance/fetch_method_answer_vectors.sh
writes the SHA-256 beside it). Each case is an object built in memory, ``DBObject(parents=(parent,), **attrs)``
(parent ``erp.Opportunity``, or ``acme.sales.Order`` for the acme cases), and a registry built with
``Registry.build(list)`` from the tutorial's or the kit's modules; the method is called with the registry current
(``registry.using``), as a module method runs, with the call's first argument positional and its keywords as
keyword arguments, in call order. The object with no attributes is what an
install writes as the catalog entry of ``erp.Opportunity`` (transactions.py:3780-3781), the object every corpus
database listing erp_labels holds. A case is::

    {"id": str, "list": [module names], "parents": [registry name], "attrs": [[name, value]...],
     "call": [method] or [method, argument] or [method, argument, [[keyword, argument]...]],
     "answer": {"str": text} or {"error": class, "text": str}}

A value is ``{"none": null}``, ``{"bool": b}``, ``{"int": "digits"}``, ``{"str": s}``, ``{"dec": "text"}`` (the
Decimal's str) or ``{"float": "repr"}``. An error's class is the first of ProtoValidationError,
ProtoCorruptionError, ProtoNotSupportedError, ProtoUserError it derives from, else its own name.

Covered: erp_labels' ``label`` (erp_labels.py:16-17) on the catalog entry and on records whose number, title and
stage are missing, None, Strings, Integers, Decimals (plain, scientific, small), a Float or Booleans; erp_model's
intent ``move_to`` (erp_model.py:83-86), refused off a semantic session, and refused with a bind error when it is
called with no argument or an unexpected keyword; acme_sales' intents ``confirm`` and ``add_line``
(acme_sales.py:86-95; Task 12, fix round 1), refused off a semantic session when well-formed and with each bind
error of ``inspect.Signature.bind`` (classes.py:441-451) a call through a Smalltalk message can produce: a missing
argument, too many positional arguments, an unexpected keyword argument, multiple values for an argument (the first
parameter given again as a keyword). A keyword ``self`` is not recorded: Python refuses it in IntentInvoker.__call__'s
own signature (a TypeError naming ``IntentInvoker.__call__()``), before any bind. erp_crm's ``label``
(erp_crm.py:15-16; phase 3, Task 7), which reads erp_model's Computed ``expected`` (``amount * probability``,
erp_model.py:71) and the earlier ``label`` through ``self._super()``: on the catalog entry, with amount and
probability Decimals, Integers, a probability left at its default, a zero, and with an operand of the wrong kind (a
str, a float, a bool, None), which the evaluation refuses.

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
ACME = ["base", "acme_sales"]
CRM = ["base", "erp_model", "erp_labels", "erp_crm"]
OPPORTUNITY = "erp.Opportunity"
ORDER = "acme.sales.Order"
D = Decimal

#: (id, module list, attributes, call), each record parented by erp.Opportunity; a call is [name], [name, the
#: first argument] or [name, the first argument, [[keyword, value]...]], the keywords in call order.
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
    ("move-to-missing", LABELS, [["number", 7]], ["move_to"]),
    ("move-to-unexpected", LABELS, [["number", 7]], ["move_to", "won", [["when", 1]]]),
    ("crm-catalog-entry", CRM, [], ["label"]),
    ("crm-default-probability", CRM, [["number", 7], ["title", "Ten desks"], ["amount", D("1500.00")]], ["label"]),
    ("crm-full", CRM, [["number", 7], ["title", "T"], ["stage", "won"], ["amount", D("1500.00")],
                       ["probability", D("0.75")]], ["label"]),
    ("crm-int-amount", CRM, [["number", 7], ["title", "T"], ["amount", 2000]], ["label"]),
    ("crm-int-operands", CRM, [["number", 7], ["title", "T"], ["amount", 2000], ["probability", 1]], ["label"]),
    ("crm-zero-probability", CRM, [["number", 7], ["title", "T"], ["amount", D("10")], ["probability", D("0")]],
     ["label"]),
    ("crm-long-product", CRM, [["number", 7], ["title", "T"], ["amount", D("12345678901234567890.123456789")],
                               ["probability", D("0.333333333333333333333333333333")]], ["label"]),
    ("crm-scientific", CRM, [["number", 7], ["title", "T"], ["amount", D("1E+3")], ["probability", D("5E-1")]],
     ["label"]),
    ("crm-missing-amount", CRM, [["number", 7], ["title", "T"], ["probability", D("0.5")]], ["label"]),
    ("crm-str-amount", CRM, [["number", 7], ["title", "T"], ["amount", "1500"]], ["label"]),
    ("crm-float-amount", CRM, [["number", 7], ["title", "T"], ["amount", 1.5]], ["label"]),
    ("crm-bool-probability", CRM, [["number", 7], ["title", "T"], ["amount", D("10")], ["probability", True]],
     ["label"]),
    ("crm-none-probability", CRM, [["number", 7], ["title", "T"], ["amount", D("10")], ["probability", None]],
     ["label"]),
]

#: (id, attributes, call), each record parented by acme.sales.Order under ACME (Task 12, fix round 1): acme_sales'
#: intents confirm (no parameter) and add_line (product, quantity, price), well-formed and with each bind error
#: inspect.Signature.bind raises for a call S1's argument rule can express.
ACME_CASES = [
    ("confirm", [["number", 7]], ["confirm"]),
    ("confirm-too-many", [["number", 7]], ["confirm", 1]),
    ("confirm-too-many-keywords", [["number", 7]], ["confirm", 1, [["when", 2]]]),
    ("add-line", [["number", 7]], ["add_line", "p", [["quantity", 2], ["price", 3]]]),
    ("add-line-other-order", [["number", 7]], ["add_line", "p", [["price", 3], ["quantity", 2]]]),
    ("add-line-no-argument", [["number", 7]], ["add_line"]),
    ("add-line-missing-quantity", [["number", 7]], ["add_line", "p"]),
    ("add-line-missing-quantity-price-given", [["number", 7]], ["add_line", "p", [["price", 3]]]),
    ("add-line-missing-price", [["number", 7]], ["add_line", "p", [["quantity", 2]]]),
    ("add-line-unexpected", [["number", 7]], ["add_line", "p", [["quantity", 2], ["price", 3], ["discount", 1]]]),
    ("add-line-unexpected-and-missing", [["number", 7]], ["add_line", "p", [["discount", 1], ["quantity", 2]]]),
    ("add-line-multiple-values", [["number", 7]], ["add_line", "p", [["quantity", 2], ["product", "q"], ["price", 3]]]),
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
    every = [(i, listed, OPPORTUNITY, attrs, call) for i, listed, attrs, call in CASES]
    every += [("acme-" + i, ACME, ORDER, attrs, call) for i, attrs, call in ACME_CASES]
    for case_id, listed, parent, attrs, call in every:
        key = tuple(listed)
        if key not in registries:
            registries[key] = _registry.Registry.build(key)
        obj = DBObject(parents=(parent,), **dict(attrs))
        with _registry.using(registries[key]):
            try:
                answer = getattr(obj, call[0])(*call[1:2], **dict(call[2] if len(call) > 2 else ()))
            except Exception as e:  # noqa: BLE001 - the refusal is the answer
                found = error_of(e)
            else:
                if not isinstance(answer, str):
                    raise SystemExit(f"case {case_id}: the answer {answer!r} is not a str")
                found = {"str": answer}
        cases.append({"id": case_id, "list": listed, "parents": [parent], "attrs": [[k, value(v)] for k, v in attrs],
                      "call": call, "answer": found})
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
