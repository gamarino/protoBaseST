"""The rc6 half of tests/unit/agent_fail_closed.st (plan phase 3, Task 18 fix round 1): run with the rc6 venv by
_rc6_agent_spaces.sh, never on its own.

    py_rc6_agent_spaces.py ROOT OUTDIR

ROOT holds rc6's tests/ (the extraction recipe). Each case below builds, with rc6's own test helpers, the database an
rc6 test function builds over a MemoryStorage, here over a FileStorage under OUTDIR/spaces/<case>, so that
protoBaseST reads the same store; it then makes the calls the test makes in catalog mode and records each with rc6's
answer or refusal, after checking the test's own assertions on rc6's outcome (a case fails the run otherwise).

A store an rc6 test damages at read time (a monkeypatched get_atom) is damaged here at write time: every atom is
written as the test's get_atom would answer it (FileStorage.push_atom over the damaged payload), and read back
undamaged while the case builds it (get_atom undoes the damage), so the database builds as the test's does and a
fresh process reads the damaged store the test reads.

The cases (rc6 tests/unit/...):
- mistyped: test_agent_operations.py::test_a_member_of_another_type_than_its_role_or_cell_declares_refuses_the_query
  (mode catalog): the twelve probes over _mistyped_db, each a content-free ProtoCorruptionError;
- sensitivity: ::test_a_damaged_sensitivity_refuses_to_serve_never_serves_everything (mapping code, raw False);
- difference: ::test_a_code_difference_reaches_the_agent_without_stored_catalog_values (list_entities, describe,
  query; check_answerable is the agent beyond the step-6 subset);
- corrupt: ::test_a_corrupt_store_reaches_the_agent_by_its_kind_only (raw False);
- operand: ::test_the_evaluator_describes_a_record_or_a_collection_by_kind (describe_operand of seven operands);
- audits: test_semantic_audits.py::test_an_agent_query_drops_the_caveat_of_a_rule_that_reads_a_withheld_attribute
  (the agent query, _Strictest(...).rule_withheld and _caveats);
- rel: test_semantic_relationship_rules.py::test_describe_and_the_verbalization_call_an_enforced_relationship_rule_
  structural (the session's describe constraints and verbalization of acme.rel.Stock);
- stored: test_semantic_extent.py::test_the_raw_engine_refuses_an_extent and
  test_semantic_static_kinds.py::test_a_program_query_refuses_it_too_and_diagnose_reports_it (query_stored over a
  snapshot: the extent refused, the rows of D28's false comparison).

Writes OUTDIR/requests.jsonl, expected.jsonl, labels.txt and calls.txt in the form _rc6_entity_reads.sh writes them
(fn, space, database, ref, number, args), and OUTDIR/pinned.jsonl: the calls without the space and the refs, cell
and statement names numbered, which _rc6_agent_spaces.sh pins by count and SHA-256.
"""
from __future__ import annotations

import base64
import json
import os
import re
import sys
from collections import OrderedDict
from datetime import date
from decimal import Decimal

ROOT, OUTDIR = sys.argv[1:3]
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
# The entity-read recorder's module: its pytest stand-in (rc6's test modules import pytest), refusal forms and the
# numbered cell names (set agent).
sys.argv = [sys.argv[0], ROOT, os.path.join(OUTDIR, "unused"), "agent"]
import py_rc6_entity_reads as rec  # noqa: E402
import py_rc6_semantic_record  # noqa: E402

from proto_db.agent import operations  # noqa: E402
from proto_db.errors import ProtoCorruptionError, ProtoValidationError  # noqa: E402
from proto_db.semantic import semantic, store  # noqa: E402
from proto_db.storage.file import FileStorage  # noqa: E402
from proto_db.transactions import ObjectSpace  # noqa: E402
from proto_db.values import MutableObject  # noqa: E402

import tests.unit.test_agent_operations as tao  # noqa: E402
from tests.unit.semantic_modules import MAPPING  # noqa: E402

SPACES = os.path.join(OUTDIR, "spaces")
CALLS = []
COUNTER = {"n": 0}


def new_cell(self, type_name):
    """Cell names numbered over the whole run ('<type>#<n as 32 hex digits>'), as the recorder numbers them."""
    COUNTER["n"] += 1
    return f"{type_name}#{COUNTER['n']:032x}"


rec.session_module.SemanticSession._new_cell = new_cell


def storage_of(case):
    return FileStorage(os.path.join(SPACES, case))


def version_of(db):
    tr = db.new_transaction()
    try:
        return base64.b64encode(tr.snapshot_ref).decode("ascii"), tr._db_root.version
    finally:
        tr.abort()


def record(test, case, db, fn, args, call, *, shape=None):
    """Make the call, record it with rc6's answer or refusal; answer (result, error)."""
    ref, number = version_of(db)
    try:
        result, error = call(), None
    except Exception as e:      # noqa: BLE001 -- recorded, then judged by the case
        result, error = None, e
    if error is not None:
        form = {"refusal": rec.refusal(error)}
    else:
        value = result if shape is None else shape(result)
        form = {"answer": json.loads(json.dumps(value))}
    CALLS.append({"test": test, "fn": fn, "space": os.path.abspath(os.path.join(SPACES, case)), "database": db.name,
                  "ref": ref, "number": number, "args": {k: py_rc6_semantic_record.arg_form(v) for k, v in args.items()},
                  **form})
    return result, error


def check(condition, text):
    if not condition:
        raise AssertionError(text)


def walk(value, change):
    if isinstance(value, dict):
        found = change(value)
        if found is not value:
            return found
        return {key: walk(item, change) for key, item in value.items()}
    if isinstance(value, list):
        return [walk(item, change) for item in value]
    return change(value)


class Damage:
    """Atoms written damaged (damage) and read back undamaged (undo) while a case builds its store."""

    def __init__(self, damage, undo):
        self.damage, self.undo = damage, undo

    def __enter__(self):
        self.push, self.get = FileStorage.push_atom, FileStorage.get_atom
        push, get, damage, undo = self.push, self.get, self.damage, self.undo
        FileStorage.push_atom = lambda s, payload, **kw: push(s, walk(payload, damage), **kw)
        FileStorage.get_atom = lambda s, ptr: walk(get(s, ptr), undo)

    def __exit__(self, *exc):
        FileStorage.push_atom, FileStorage.get_atom = self.push, self.get
        for memo in ("_VERIFIED", "_CHECKED"):
            if hasattr(store, memo):
                setattr(store, memo, OrderedDict())


def text_damage(original, replacement):
    return Damage(lambda v: replacement if v == original else v, lambda v: original if v == replacement else v)


def content_free(error, kind, *marks):
    message = str(error)
    check(isinstance(error, kind), f"{type(error).__name__}: {message}")
    for mark in marks:
        check(mark not in message, message)
    check(error.__cause__ is None and error.__context__ is None, "a chained refusal")


T = "unit/test_agent_operations.py::"


def mistyped():
    test = T + "test_a_member_of_another_type_than_its_role_or_cell_declares_refuses_the_query[0]"
    mark = tao.MARK
    space, db, company, order = tao._mistyped_db(storage_of("mistyped"))
    try:
        orders, of_order = ["via", ["cell", company.name], "orders"], ["via", ["cell", order.name], "company"]
        trees = [{"from": orders, "select": ["company.name", "number"]},
                 {"from": of_order, "where": ["==", ["attr", "name"], ["const", f"{mark}-Bob"]], "aggregate": ["count"]},
                 {"from": of_order, "select": ["name"]},
                 {"from": orders, "where": ["==", ["attr", "company", "name"], ["const", f"{mark}-Bob"]],
                  "aggregate": ["count"]},
                 {"from": ["via", ["cell", "acme.sales.Order#spoof"], "company"],
                  "where": ["==", ["attr", "name"], ["const", f"{mark}-Bob"]], "aggregate": ["count"]},
                 {"from": ["via", ["cell", "acme.sales.Order#bob"], "company"], "aggregate": ["count"]}]
        for tree in trees:
            for guess in (f"{mark}-Bob", "someone else"):
                probe = json.loads(json.dumps(tree).replace(f"{mark}-Bob", guess))
                _, error = record(test, "mistyped", db, "agent_query", {"tree": probe},
                                  lambda: operations.query(db, probe))
                check(isinstance(error, ProtoCorruptionError), repr(error))
                check(mark not in str(error) and "Bob" not in str(error), str(error))
    finally:
        space.close()


def sensitivity():
    test = T + "test_a_damaged_sensitivity_refuses_to_serve_never_serves_everything[0]"
    with text_damage("personal", f"{tao.MARK}-sensitivity"):
        first = ObjectSpace(storage_of("sensitivity"), modules_mapping=MAPPING)
        db = first.new_database("db")
        db.run(lambda tr: tr.install_module("acme_sales"))
        company = tao._customers_of_bob(db)
        first.close()
    second = ObjectSpace(storage_of("sensitivity"), modules_mapping=MAPPING)
    try:
        bare = second.open_database("db")
        tree = {"from": ["via", ["cell", company.name], "customers"]}
        _, error = record(test, "sensitivity", bare, "agent_query", {"tree": tree}, lambda: operations.query(bare, tree))
        content_free(error, ProtoCorruptionError, tao.MARK)
    finally:
        second.close()


def difference():
    test = T + "test_a_code_difference_reaches_the_agent_without_stored_catalog_values"
    with text_damage("open", f"{tao.MARK}-default"):
        first = ObjectSpace(storage_of("difference"), modules_mapping=MAPPING)
        db = first.new_database("db")
        db.run(lambda tr: tr.install_module("acme_sales"))
        tao._customers_of_bob(db)
        first.close()
    second = ObjectSpace(storage_of("difference"), modules_mapping=MAPPING)
    try:
        bare = second.open_database("db")
        tree = {"from": ["root", "x"]}
        for fn, args, call in (("agent_list_entities", {}, lambda: operations.list_entities(bare)),
                               ("agent_describe", {"type_name": tao.ORDER}, lambda: operations.describe(bare, tao.ORDER)),
                               ("agent_query", {"tree": tree}, lambda: operations.query(bare, tree))):
            _, error = record(test, "difference", bare, fn, args, call)
            content_free(error, ProtoValidationError, tao.MARK)
            check("ProtoValidationError" in str(error), str(error))
    finally:
        second.close()


def corrupt():
    from proto_db.core.dbobject import DBObject
    test = T + "test_a_corrupt_store_reaches_the_agent_by_its_kind_only[0]"
    marker = f"{tao.MARK}-corrupt-123-45-6789"

    def damage(value):
        if isinstance(value, dict) and set(value) == {"@tup"} and isinstance(value["@tup"], list) \
                and marker in value["@tup"]:
            return {"@tup": marker}
        return value

    def undo(value):
        if isinstance(value, dict) and value == {"@tup": marker}:
            return {"@tup": [marker]}
        return value
    with Damage(damage, undo):
        first = ObjectSpace(storage_of("corrupt"), modules_mapping=MAPPING)
        db = first.new_database("d")
        tao._leaky_installed(db)
        db.run(lambda tr: tr.new_mutable("holder", DBObject(t=(marker,), n=1)))
        first.close()
    second = ObjectSpace(storage_of("corrupt"), modules_mapping=MAPPING)
    try:
        bare = second.open_database("d")
        tree = {"from": ["via", ["cell", "holder"], "t"]}
        _, error = record(test, "corrupt", bare, "agent_query", {"tree": tree}, lambda: operations.query(bare, tree))
        content_free(error, ProtoCorruptionError, tao.MARK)
        check("ProtoCorruptionError" in str(error), str(error))
    finally:
        second.close()


def operand():
    from proto_db.semantic.expressions import describe_operand
    test = T + "test_the_evaluator_describes_a_record_or_a_collection_by_kind"
    space = ObjectSpace(storage_of("operand"), modules_mapping=MAPPING)
    try:
        db, org, _ = tao.leaky(space)
        cell = tao._person_cell(db, org)
        record_ = db.snapshot_at(db.history()[0]).get_mutable(cell)
        cases = [({"record": cell}, record_, "a record of type leak.Person"),
                 ({"tuple": cell}, (record_,), "a collection (tuple)"),
                 ({"list": cell}, [record_], "a collection (list)"),
                 ({"handle": "leak.Person#1"}, MutableObject("leak.Person#1"), "an identity handle"),
                 ({"decimal": "1.5"}, Decimal("1.5"), "a Decimal"),
                 ("text", "text", "a str"), (7, 7, "an int"), (None, None, "None")]
        for spec, value, expected in cases:
            ref, number = version_of(db)
            found = describe_operand(value)
            check(found == expected, f"{found!r} != {expected!r}")
            CALLS.append({"test": test, "fn": "describe_operand", "space": os.path.abspath(os.path.join(SPACES, "operand")),
                          "database": db.name, "ref": ref, "number": number, "args": {"operand": spec},
                          "answer": found})
    finally:
        space.close()


def audits():
    import tests.unit.test_semantic_audits as audits_module
    test = "unit/test_semantic_audits.py::test_an_agent_query_drops_the_caveat_of_a_rule_that_reads_a_withheld_attribute"
    rule = audits_module.RULE
    space = ObjectSpace(storage_of("audits"), modules_mapping=MAPPING)
    try:
        database = space.new_database("secret2")
        for module in ("acme_sales", "acme_rules", "acme_tighten"):
            database.run(lambda tr, module=module: tr.install_module(module))
        world = tao._load(database)
        tree = {"from": ["via", ["cell", world["company"].name], "products"], "aggregate": ["sum", ["attr", "list_price"]]}
        answer, _ = record(test, "audits", database, "agent_query", {"tree": tree},
                           lambda: operations.query(database, tree))
        check([c["rule"] for c in answer["caveats"]] == [rule], repr(answer))
        policy = operations._Strictest(operations._Withholding(semantic(database.new_transaction()).catalog()))
        for name, expected in (("acme.sales.Customer.limit_cap", True), (rule, False)):
            found, _ = record(test, "audits", database, "rule_withheld", {"rule": name},
                              lambda name=name: bool(policy.rule_withheld(name)))
            check(found is expected, name)
        caveats = [{"rule": "acme.sales.Customer.limit_cap"}, {"rule": rule}]
        found, _ = record(test, "audits", database, "caveats", {"caveats": caveats},
                          lambda: operations._caveats(caveats, policy))
        check(found == [{"rule": rule}], repr(found))
    finally:
        space.close()


def rel():
    test = ("unit/test_semantic_relationship_rules.py::"
            "test_describe_and_the_verbalization_call_an_enforced_relationship_rule_structural")
    space = ObjectSpace(storage_of("rel"), modules_mapping=MAPPING)
    try:
        db = space.new_database("rel")
        db.run(lambda tr: tr.install_module("acme_rel"))
        tr = db.new_transaction()
        s = semantic(tr)
        described, _ = record(test, "rel", db, "describe_constraints", {"type_name": "acme.rel.Stock"},
                              lambda: s.describe("acme.rel.Stock")["constraints"], shape=operations.to_json)
        [rule] = described
        check("not_enforced" not in rule and "not_checked" not in rule, repr(rule))
        lines, _ = record(test, "rel", db, "verbalization", {"type_name": "acme.rel.Stock"},
                          lambda: list(s.verbalization("acme.rel.Stock")))
        check(any("positive_qty (structural)" in line for line in lines), repr(lines))
        tr.abort()
    finally:
        space.close()


def stored():
    from proto_db.semantic.entities import query_stored
    import tests.unit.test_semantic_extent as extent_module
    import tests.unit.test_semantic_static_kinds as kinds_module
    test = "unit/test_semantic_extent.py::test_the_raw_engine_refuses_an_extent"
    space = ObjectSpace(storage_of("stored-extent"), modules_mapping=MAPPING)
    try:
        db = extent_module.db(space)
        extent_module.cells(db)
        tree = {"from": ["extent", extent_module.ORDER]}
        snapshot = db.snapshot_at(db.new_transaction().snapshot_ref)
        _, error = record(test, "stored-extent", db, "query_stored", {"tree": tree},
                          lambda: query_stored(snapshot, tree), shape=lambda a: {"rows": a["rows"]})
        check(isinstance(error, ProtoValidationError) and re.search("extent.*catalog", str(error)), repr(error))
    finally:
        space.close()
    test = "unit/test_semantic_static_kinds.py::test_a_program_query_refuses_it_too_and_diagnose_reports_it"
    space = ObjectSpace(storage_of("stored-kinds"), modules_mapping=MAPPING)
    try:
        full = kinds_module.full(space)
        world = kinds_module._load(full)
        raw = {"from": ["via", ["cell", world["company"].name], "orders"], "where": kinds_module.AFTER_A_TEXT,
               "aggregate": ["count"]}
        snapshot = full.snapshot_at(full.new_transaction().snapshot_ref)
        answer, error = record(test, "stored-kinds", full, "query_stored", {"tree": raw},
                               lambda: query_stored(snapshot, raw), shape=lambda a: {"rows": a["rows"]})
        check(error is None and answer["rows"] == [{"count": 0}], repr(error or answer))
    finally:
        space.close()


def main():
    os.makedirs(SPACES)
    for case in (mistyped, sensitivity, difference, corrupt, operand, audits, rel, stored):
        case()
    write()


def write():
    requests, expected, labels, kinds, pinned = [], [], [], [], []
    numbers = {}

    def number(m):
        key = m.group(0)
        if key not in numbers:
            numbers[key] = sum(1 for k in numbers if k.startswith(m.group(1) + "#")) + 1
        return f"{m.group(1)}#{numbers[key]}"
    for call in CALLS:
        requests.append({k: call[k] for k in ("fn", "space", "database", "ref", "number", "args")})
        expected.append({k: call[k] for k in ("answer", "refusal") if k in call})
        labels.append(f"{call['test']} {call['fn']}({json.dumps(call['args'], ensure_ascii=False)[:120]})")
        kinds.append(call["fn"])
        form = {k: v for k, v in call.items() if k not in ("space", "ref")}
        text = json.dumps(form, ensure_ascii=False, sort_keys=True)
        text = re.sub(r'"ref": "[A-Za-z0-9+/=]+"', '"ref": "<ref>"', text)
        pinned.append(re.sub(r"([\w.]+)#[0-9a-f]{32}", number, text))
    for name, rows in (("requests.jsonl", requests), ("expected.jsonl", expected)):
        with open(os.path.join(OUTDIR, name), "w", encoding="utf-8") as f:
            f.write("".join(json.dumps(row, ensure_ascii=False) + "\n" for row in rows))
    for name, rows in (("labels.txt", labels), ("calls.txt", kinds), ("pinned.jsonl", pinned)):
        with open(os.path.join(OUTDIR, name), "w", encoding="utf-8") as f:
            f.write("".join(row + "\n" for row in rows))
    print(f"recorded {len(CALLS)} calls")


if __name__ == "__main__":
    main()
