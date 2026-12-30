"""The rc6 half of tests/unit/semantic_write_gate.st (phase 4, Task 17; decision P4-19).

Usage (the rc6 venv: PY_RC6, PYTHONPATH the archive root and its examples/tutorial directory, as
_rc6_gate_space.sh sets them):
    python py_rc6_gate_space.py write DIR    proto_db v2.0.0rc6 writes a file-storage space in DIR: database
                                             'erp', the tutorial module erp_model installed (its semantic
                                             catalog), a user, a person and an opportunity created through the semantic
                                             session (rc6's semantic(tr).create; a second opportunity, 'Support', owned by the same user), the note
                                             'priority' = 'high' of the first
                                             opportunity (semantic(tr).note, in __semanticNotes), the root 'deals' (a
                                             List holding the opportunity's handle) and the root 'plain' = 1.
                                             Prints one JSON line: {"opportunity": its cell name, "user": its
                                             cell name, "person": its cell name, "support": the second opportunity's cell name}.
    python py_rc6_gate_space.py read DIR     reads the space back through proto_db's public API and prints one
                                             JSON line: the root version, the roots 'plain', 'copied' (the
                                             stored record it holds, described as proto_db's notation does)
                                             and the cell 'plain_cell' as their repr (null when absent), the
                                             opportunity's stage and title read through the semantic session,
                                             and the verifier's exit status over DIR (proto_db.tools.verify,
                                             the tutorial module imported so that its records decode as their
                                             classes); and the roots 'parented', 'unknown' and 'novalue'
                                             (records of formats 5 and 8 protoBaseST writes, phase 5 Task 5):
                                             each {"n": repr of its attribute n, "parents": the repr of each
                                             persisted parent}, or null when absent; and "history": the database's
                                             versions, newest first, each {"version", "attribution": the
                                             HistoryEntry.attribution rc6 reads (null: none)} (phase 5, Task 6).
    python py_rc6_gate_space.py install DIR MODULE
                                             rc6 installs the tutorial module MODULE into 'erp' and commits; prints
                                             one JSON line: {"refusal": "<class>: <message>"} for the error the
                                             install or its commit raises, or {"refusal": null} when it lands
                                             (phase 5, Task 8: the install audit's texts over stored entities).
    python py_rc6_gate_space.py write-audit DIR
                                             proto_db v2.0.0rc6 writes the audit space in DIR (phase 5, Task 8 fix
                                             round 1): database 'erp', the module gate_base of rc6_gate_fixtures.py
                                             installed, two gate.Item entities ('one', 'two'), a gate.Link atom (a
                                             cell) and a gate.Bond atom (in the ends) between them, created through
                                             the semantic session, then the raw label 5 on the item 'two' (a value of
                                             another kind than the field gate_typed adds). Prints {"one", "two"}: the
                                             cell names of the items.
    python py_rc6_gate_space.py audit-identity DIR
                                             rc6's _audit_identity over DIR, for gate.Link made no longer identified
                                             (no install states it: a False is no statement); prints {"refusal"}.
    python py_rc6_gate_space.py relabel DIR CELL TEXT
                                             commits the raw label TEXT on the record of CELL (a plain write).
    python py_rc6_gate_space.py check-installed DIR CELL MODULE
                                             rc6's check_installed in a transaction that installs MODULE, the record of
                                             CELL touched with the label 7 (an int); prints {"refusal"}.
    python py_rc6_gate_space.py task15 DIR  Task 15's writes over the gate space, each in a transaction rc6 aborts
                                             after it; prints the JSON list of their outcomes (null, or [class,
                                             message]; fix wave, ledger line 235).
    python py_rc6_gate_space.py key-storage
                                             rc6's _check_key_storage over gate.Bond, whose field code a change of
                                             type moved (storage 'code~str'), for the key (a, code); prints
                                             {"refusal"}.
"""
import contextlib
import io
import json
import sys

sys.dont_write_bytecode = True

from decimal import Decimal  # noqa: E402

import msgpack  # noqa: E402

from proto_db import FileStorage, ObjectSpace  # noqa: E402
from proto_db.semantic import semantic  # noqa: E402
from proto_db.tools import notation, verify  # noqa: E402


def write(directory: str) -> int:
    space = ObjectSpace(FileStorage(directory))
    try:
        db = space.new_database("erp")
        db.run(lambda tr: tr.install_module("erp_model"))

        def load(tr):
            s = semantic(tr)
            ann = s.create("erp.User", login="ann", name="Ann Lee")
            pat = s.create("erp.Person", name="Pat Doe", company="Globex")
            deal = s.create("erp.Opportunity", number=1, title="ERP licences", amount=Decimal("12000"), owner=ann,
                            contact=pat)
            support = s.create("erp.Opportunity", number=2, title="Support", amount=Decimal("3000"), owner=ann,
                               contact=pat)
            s.note(deal, "priority", "high")
            tr.set_root_object("deals", tr.new_list().append_last(deal))
            tr.set_root_object("plain", 1)
            return ann, pat, deal, support
        ann, pat, deal, support = db.run(load)
    finally:
        space.close()
    print(json.dumps({"opportunity": deal.name, "user": ann.name, "person": pat.name, "support": support.name}))
    return 0


def read(directory: str, cell: str) -> int:
    import erp_model  # noqa: F401  (the tutorial module: its records decode as their classes)
    with open(f"{directory}/space.root", "rb") as f:
        version = msgpack.unpackb(f.read()[4:])["version"]
    space = ObjectSpace(FileStorage(directory))
    try:
        db = space.open_database("erp")
        tr = db.new_transaction()
        try:
            names = tr.root_names()
            copied = tr.get_root_object("copied") if "copied" in names else None
            deal = semantic(tr).get(_handle(cell))
            out = {"root_version": version,
                   "plain": repr(tr.get_root_object("plain")) if "plain" in names else None,
                   "copied": None if copied is None else notation.describe(copied),
                   "copied_is_the_stored_record": None if copied is None else (
                       copied.atom_pointer == tr.get_mutable(cell).atom_pointer),
                   "plain_cell": repr(tr.get_mutable("plain_cell")) if "plain_cell" in tr.mutable_names() else None,
                   "stage": deal.stage, "title": deal.title}
            # The records of formats 5 and 8 protoBaseST writes (phase 5, Task 5): each as rc6 reads it.
            for name in ("parented", "unknown", "novalue"):
                value = tr.get_root_object(name) if name in names else None
                out[name] = None if value is None else {
                    "n": repr(value.n), "parents": [repr(p) for p in value._persisted_parents()]}
            out["history"] = [{"version": entry.version, "attribution": entry.attribution} for entry in db.history()]
        finally:
            tr.abort()
    finally:
        space.close()
    with contextlib.redirect_stdout(io.StringIO()):
        out["verify"] = verify.main([directory])
    print(json.dumps(out, sort_keys=True))
    return 0


def update(directory: str, cell: str) -> int:
    """A concurrent change of the cell CELL alone: proto_db v2.0.0rc6 commits a new version of the record it holds
    (DBObject.with_, of the same state), a plain write that changes that cell's token and no other, over the space a
    protoBaseST process holds open. (rc6's semantic update of an opportunity also rewrites its owner's cell, so it
    could not tell which cell a reader read.)"""
    import erp_model  # noqa: F401
    space = ObjectSpace(FileStorage(directory))
    try:
        db = space.open_database("erp")
        db.run(lambda tr: tr.set_mutable(cell, tr.get_mutable(cell).with_()))
    finally:
        space.close()
    return 0


def install(directory: str, module: str) -> int:
    space = ObjectSpace(FileStorage(directory), modules_mapping=_mapping())
    try:
        db = space.open_database("erp")
        tr = db.new_transaction()
        try:
            tr.install_module(module)
            tr.commit()
            refusal = None
        except Exception as e:  # noqa: BLE001 - the refusal is the answer
            refusal = f"{type(e).__name__}: {e}"
            with contextlib.suppress(Exception):
                tr.abort()
    finally:
        space.close()
    print(json.dumps({"refusal": refusal}))
    return 0


def _mapping():
    from rc6_gate_fixtures import MAPPING
    return MAPPING


def write_audit(directory: str) -> int:
    space = ObjectSpace(FileStorage(directory), modules_mapping=_mapping())
    try:
        db = space.new_database("erp")
        db.run(lambda tr: tr.install_module("gate_base"))

        def load(tr):
            s = semantic(tr)
            one = s.create("gate.Item", name="one")
            two = s.create("gate.Item", name="two")
            s.relate("gate.Link", source=one, target=two, weight=1)
            s.relate("gate.Bond", a=one, b=two, code="x")
            return one.name, two.name
        one, two = db.run(load)
        db.run(lambda tr: tr.set_mutable(two, tr.get_mutable(two).with_(label=5)))
    finally:
        space.close()
    print(json.dumps({"one": one, "two": two}))
    return 0


def _refusal(block) -> str | None:
    try:
        block()
    except Exception as e:  # noqa: BLE001 - the refusal is the answer
        return f"{type(e).__name__}: {e}"
    return None


def audit_identity(directory: str) -> int:
    from proto_db.semantic.migrations import _audit_identity
    from proto_db.semantic.store import read_stored
    space = ObjectSpace(FileStorage(directory), modules_mapping=_mapping())
    try:
        db = space.open_database("erp")
        tr = db.new_transaction()
        stored = read_stored(tr._objects)[0]
        snapshot = db.snapshot_at(tr.snapshot_ref)
        refusal = _refusal(lambda: _audit_identity(stored, [("gate.Link", False)], {}, snapshot))
        tr.abort()
    finally:
        space.close()
    print(json.dumps({"refusal": refusal}))
    return 0


def check_installed(directory: str, cell: str, module: str) -> int:
    from proto_db import MutableObject
    from proto_db.semantic.migrations import check_installed as check
    space = ObjectSpace(FileStorage(directory), modules_mapping=_mapping())
    try:
        db = space.open_database("erp")
        tr = db.new_transaction()
        tr.install_module(module)
        model = semantic(tr).catalog()
        refusal = _refusal(lambda: check(tr, model, {MutableObject(cell): tr.get_mutable(cell).with_(label=7)}))
        tr.abort()
    finally:
        space.close()
    print(json.dumps({"refusal": refusal}))
    return 0


def relabel(directory: str, cell: str, text: str) -> int:
    space = ObjectSpace(FileStorage(directory), modules_mapping=_mapping())
    try:
        db = space.open_database("erp")
        db.run(lambda tr: tr.set_mutable(cell, tr.get_mutable(cell).with_(label=text)))
    finally:
        space.close()
    return 0


def key_storage() -> int:
    from proto_db.semantic.migrations import _check_key_storage
    model = {"entities": {"gate.Bond": {"type_name": "gate.Bond", "attributes": [
        {"name": "code", "kind": "field", "value_type": "str", "storage": "code~str"}]}}}
    refusal = _refusal(lambda: _check_key_storage(model, "gate.Bond", ["a", "code"],
                                                  "The install gives the stored relationship"))
    print(json.dumps({"refusal": refusal}))
    return 0


def task15(directory: str) -> int:
    """Task 15's writes over the gate space, each run by rc6 in a transaction aborted after it (fix wave, ledger line
    235: semantic_write_gate.st takes its expected outcomes from here, not from literals): extend of erp.Person with no
    element, a rename of erp.Person.company without its new name, the promotion of a rule that is already structural,
    a backfill of an id that names no migration, and the other spellings of the first and third (module 'm'; to=None).
    Prints one JSON line: the list of outcomes, each null (no error) or [class, message]."""
    from proto_db.semantic.migrations import backfill
    import erp_model  # noqa: F401
    space = ObjectSpace(FileStorage(directory))
    out = []
    try:
        db = space.open_database("erp")

        def run(block):
            tr = db.new_transaction()
            try:
                block(tr, semantic(tr))
                return None
            except Exception as e:  # noqa: BLE001 - the refusal is the answer
                return [type(e).__name__, str(e)]
            finally:
                with contextlib.suppress(Exception):
                    tr.abort()
        out.append(run(lambda tr, s: s.extend("erp.Person", elements=[], entity=None)))
        out.append(run(lambda tr, s: s.declare_migration("rename", "erp.Person.company", to=None, conversion=None,
                                                         reason="r")))
        out.append(run(lambda tr, s: s.promote("erp.Opportunity.probability_range", reason="audited")))
        try:
            backfill(db, "stmt#" + "0" * 32, attribution={"agent": "ann"}, batch=10)
            out.append(None)
        except Exception as e:  # noqa: BLE001 - the refusal is the answer
            out.append([type(e).__name__, str(e)])
        out.append(run(lambda tr, s: s.extend("erp.Person", elements=[], entity=None, module="m")))
        out.append(run(lambda tr, s: s.promote("erp.Opportunity.probability_range", reason="audited", to=None)))
    finally:
        space.close()
    print(json.dumps(out))
    return 0


def _handle(cell: str):
    from proto_db import MutableObject
    return MutableObject(cell)


if __name__ == "__main__":
    if len(sys.argv) == 3 and sys.argv[1] == "write":
        sys.exit(write(sys.argv[2]))
    if len(sys.argv) == 4 and sys.argv[1] == "read":
        sys.exit(read(sys.argv[2], sys.argv[3]))
    if len(sys.argv) == 4 and sys.argv[1] == "update":
        sys.exit(update(sys.argv[2], sys.argv[3]))
    if len(sys.argv) == 4 and sys.argv[1] == "install":
        sys.exit(install(sys.argv[2], sys.argv[3]))
    if len(sys.argv) == 3 and sys.argv[1] == "write-audit":
        sys.exit(write_audit(sys.argv[2]))
    if len(sys.argv) == 3 and sys.argv[1] == "audit-identity":
        sys.exit(audit_identity(sys.argv[2]))
    if len(sys.argv) == 5 and sys.argv[1] == "check-installed":
        sys.exit(check_installed(sys.argv[2], sys.argv[3], sys.argv[4]))
    if len(sys.argv) == 5 and sys.argv[1] == "relabel":
        sys.exit(relabel(sys.argv[2], sys.argv[3], sys.argv[4]))
    if len(sys.argv) == 3 and sys.argv[1] == "task15":
        sys.exit(task15(sys.argv[2]))
    if len(sys.argv) == 2 and sys.argv[1] == "key-storage":
        sys.exit(key_storage())
    sys.exit("usage: py_rc6_gate_space.py write DIR | read DIR CELL | update DIR CELL | install DIR MODULE | write-audit DIR | audit-identity DIR "
             "| relabel DIR CELL TEXT "
             "| check-installed DIR CELL MODULE | key-storage | task15 DIR")
