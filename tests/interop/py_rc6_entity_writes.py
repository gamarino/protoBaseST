"""The rc6 half of the entity-write tests of phase 5, Task 9 (tests/unit/entity_writes.st,
tests/unit/entity_writes_concurrency.st, tests/unit/semantic_tx_reads.st).

Usage (the rc6 venv: PY_RC6, PYTHONPATH the archive root and tests/interop/rc6_entity_modules, as
_rc6_entity_writes.sh sets them):
    python py_rc6_entity_writes.py run CASES GROUP
        runs every case of the group GROUP of the case file CASES (tests/fixtures/entity_write_cases.json, whose
        'about' gives the step language) through proto_db v2.0.0rc6's semantic session, and prints one JSON line
        per case: {"name": the case, "outcomes": [the outcome of each step]}. An outcome is {"answer": form} or
        {"refusal": {"class", "text"}} (with {"unit": {"kind", "root", "key", "index"}} for a conflict, and
        {"constraint": {"constraint", "meaning", "entity", "values": the names of its values, sorted}} for a
        ProtoConstraintError), every cell
        name the case labelled replaced by '<label>'. The forms: null, booleans, ints and strings as themselves; a
        Decimal {"decimal": str}; a float {"float": repr}; a date {"date": isoformat}; UNKNOWN {"unknown": true};
        NO_VALUE {"no_value": true}; an entity (a handle or a version) {"cell": its label}; the members of a many end
        {"members": [forms]}; a query's answer {"rows": [forms]}; a units step the read log's units, sorted.
Exit status 0 when every case ran (a refusal is an outcome, not a failure).
"""
import datetime
import json
import sys
from decimal import Decimal

from proto_db import ObjectSpace
from proto_db.errors import ProtoConflictError, ProtoConstraintError, ProtoDBError
from proto_db.storage.memory import MemoryStorage
from proto_db.semantic import semantic
from proto_db.semantic.entities import Members, Version
from proto_db.values import NO_VALUE, UNKNOWN, MutableObject


class Case:
    def __init__(self, name: str):
        self.name = name
        self.space = ObjectSpace(MemoryStorage())
        self.db = self.space.new_database("ew")
        self.db.run(lambda tr: tr.install_module("ew_base"))
        self.txs: dict = {}
        self.labels: dict = {}          # label -> cell name

    def tx(self, name: str):
        tr = self.txs.get(name)
        if tr is None or not tr.is_active:
            tr = self.txs[name] = self.db.new_transaction()
        return tr

    def text(self, text: str) -> str:
        for label, cell in sorted(self.labels.items(), key=lambda item: -len(item[1])):
            text = text.replace(cell, f"<{label}>")
        return text

    def label_of(self, cell: str) -> str:
        for label, name in self.labels.items():
            if name == cell:
                return label
        return cell

    def value(self, spec):
        if isinstance(spec, dict):
            if "ref" in spec:
                return MutableObject(self.labels[spec["ref"]])
            if "cell" in spec:
                return MutableObject(spec["cell"])
            if "raw" in spec:
                return spec["raw"]
            if "decimal" in spec:
                return Decimal(spec["decimal"])
            if "date" in spec:
                return datetime.date.fromisoformat(spec["date"])
            if spec == {"unknown": True}:
                return UNKNOWN
            if spec == {"no_value": True}:
                return NO_VALUE
            raise ValueError(f"unknown value form {spec!r}")
        return spec

    def entity(self, spec):
        if isinstance(spec, str):
            return MutableObject(self.labels[spec])
        return self.value(spec)

    def form(self, value):
        if isinstance(value, Version):
            return {"cell": self.label_of(value.entity.name)} if value.entity is not None else {"atom": True}
        if isinstance(value, MutableObject):
            return {"cell": self.label_of(value.name)}
        if isinstance(value, Members):
            return {"members": [self.form(member) for member in value]}
        if value is UNKNOWN:
            return {"unknown": True}
        if value is NO_VALUE:
            return {"no_value": True}
        if value is None or isinstance(value, (bool, int, str)):
            return value
        if isinstance(value, Decimal):
            return {"decimal": str(value)}
        if isinstance(value, float):
            return {"float": repr(value)}
        if isinstance(value, datetime.date):
            return {"date": value.isoformat()}
        raise ValueError(f"no form for {type(value).__name__}")

    def unit_form(self, unit):
        key = unit.key
        if isinstance(key, str):
            key = self.text(key)
        return {"kind": unit.kind.value, "root": unit.root, "key": key, "index": unit.index}

    def step(self, step: dict):
        op = step["op"]
        tr = self.tx(step.get("tx", "main"))
        s = semantic(tr)
        if op == "create":
            handle = s.create(step["type"], **{name: self.value(v) for name, v in step["with"]})
            if "label" in step:
                self.labels[step["label"]] = handle.name
            return self.form(handle)
        if op == "update":
            s.update(self.entity(step["target"]), **{name: self.value(v) for name, v in step["with"]})
            return None
        if op in ("link", "unlink"):
            method = s.link if op == "link" else s.unlink
            method(self.entity(step["source"]), step["role"], self.entity(step["target"]))
            return None
        if op == "read":
            version = s.get(self.entity(step["target"]))
            return self.form(s._operations().attribute(version, step["attr"]))
        if op == "cells":
            return len(tr.mutable_names())
        if op == "commit":
            tr.commit()
            return "committed"
        if op == "report":
            tr.set_root_object("report", tr.new_object(done=True))
            return None
        if op == "root":
            tr.set_root_object(step["name"], tr.new_list().extend(
                [MutableObject(self.labels[label]) for label in step["refs"]]))
            return None
        if op in ("query", "snapshot-query"):
            query = {key: value for key, value in step.items() if key not in ("op", "tx")}
            frm = query["from"]
            if frm[0] == "via":
                query["from"] = ["via", ["cell", self.labels[frm[1]]], frm[2]]
            if op == "snapshot-query":
                snapshot = semantic(self.db.snapshot_at(tr.snapshot_ref))
                snapshot.describe("ew.Shop")
                rows = snapshot.query(query)["rows"]
                s.describe("ew.Shop")
            else:
                rows = s.query(query)["rows"]
            return {"rows": [self.form(row) for row in rows]}
        if op == "units":
            log = tr._read_log
            return sorted((self.unit_form(unit) for unit in log.preconditions()),
                          key=lambda u: json.dumps(u, sort_keys=True))
        raise ValueError(f"unknown step {op!r}")

    def run(self, steps: list) -> list:
        outcomes = []
        for step in steps:
            try:
                outcomes.append({"answer": self.step(step)})
            except ProtoDBError as error:
                outcome = {"refusal": {"class": type(error).__name__, "text": self.text(str(error))}}
                if isinstance(error, ProtoConflictError):
                    outcome["unit"] = None if error.unit is None else self.unit_form(error.unit)
                if isinstance(error, ProtoConstraintError):
                    outcome["constraint"] = {"constraint": error.constraint, "meaning": error.meaning,
                                             "entity": None if error.entity is None else self.text(error.entity),
                                             "values": sorted(error.values)}
                outcomes.append(outcome)
        return outcomes


def run(cases_path: str, group: str) -> int:
    with open(cases_path, encoding="utf-8") as handle:
        cases = json.load(handle)["cases"]
    for case in cases:
        if case["group"] != group:
            continue
        outcomes = Case(case["name"]).run(case["steps"])
        print(json.dumps({"name": case["name"], "outcomes": outcomes}, sort_keys=True, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    if len(sys.argv) == 4 and sys.argv[1] == "run":
        sys.exit(run(sys.argv[2], sys.argv[3]))
    print(__doc__, file=sys.stderr)
    sys.exit(2)
