"""The rc6 half of the record-writer tests of phase 5, Task 5 (tests/conformance/rc6_record_writers.st,
tests/unit/attribution_write.st, tests/unit/semantic_write_gate.st): proto_db v2.0.0rc6 states what its own code
answers, and the Smalltalk tests compare protoBaseST's answers with it (decision P5-3: expected values come only
from rc6).

Usage (the rc6 venv: PY_RC6 and PYTHONPATH_RC6, as _rc6_record_writers.sh sets them):
    python py_rc6_record_writers.py features F    reads the JSON list of hexadecimal ATOM payloads in the file F and
                                                  prints a JSON list: for each payload, [the sorted names of
                                                  format.payload_features of its msgpack map, format.record_version
                                                  of its bytes]
    python py_rc6_record_writers.py evolved       prints a JSON map from each catalog record type name to
                                                  {"atoms": catalog.atoms.evolved_fields(name), "format_name":
                                                  format._EVOLVED_FIELDS[name], "format_alias":
                                                  format._EVOLVED_FIELDS[alias]} (missing entries as [])
    python py_rc6_record_writers.py texts         prints a JSON map from a case label to [the class name, the text]
                                                  of what rc6 raises for it (null when it raises nothing): the
                                                  attribution checks (transactions._checked_attribution, the
                                                  Attribution constructor), the build checks of IntentRecord,
                                                  Intent, SemanticCatalog and Migration, and the refusals of
                                                  UNKNOWN and NO_VALUE outside a record attribute (canonical, a
                                                  root, a cell, a list)
    python py_rc6_record_writers.py refuse DIR N  with format.READABLE_FORMAT_VERSIONS limited to 2..N (as rc6's tests
                                                  patch it), reads the space DIR: prints a JSON map with the sorted
                                                  segment header versions, the root version, and for decode_root,
                                                  FileStorage.read_root and each segment header above N, [the class
                                                  name raised, whether it is a ProtoNotSupportedError, whether it is
                                                  a ProtoCorruptionError] (null when nothing is raised)
    python py_rc6_record_writers.py read DIR DB   reads the database DB of the space DIR through proto_db's public
                                                  API: prints a JSON map with the root version, "roots" (each root
                                                  of the last version described with tools.notation.describe_object),
                                                  "absent" (per root that is a DBObject, its attributes whose value
                                                  is UNKNOWN or NO_VALUE, by name: "UNKNOWN" or "NO_VALUE"),
                                                  "attribution" (per root that is an Attribution, its as_dict())
                                                  and "verify", the verifier's exit status over DIR
"""
import contextlib
import io
import json
import sys
import uuid
from pathlib import Path
from unittest import mock

sys.dont_write_bytecode = True

import msgpack  # noqa: E402

from proto_db import NO_VALUE, UNKNOWN, FileStorage, ObjectSpace  # noqa: E402
from proto_db.catalog import atoms  # noqa: E402
from proto_db.core.atom import _check_not_own_parent  # noqa: E402
from proto_db.core.dbobject import DBObject  # noqa: E402
from proto_db.errors import ProtoCorruptionError, ProtoNotSupportedError  # noqa: E402
from proto_db.storage import format as fmt  # noqa: E402
from proto_db.storage.memory import MemoryStorage  # noqa: E402
from proto_db.tools import notation, verify  # noqa: E402
from proto_db.values import canonical  # noqa: E402


def features(path: str) -> int:
    out = []
    with open(path) as f:
        listed = json.load(f)
    for text in listed:
        payload = bytes.fromhex(text)
        used = fmt.payload_features(msgpack.unpackb(payload, raw=False))
        out.append([sorted(used), fmt.record_version(fmt.RecordKind.ATOM, payload)])
    print(json.dumps(out))
    return 0


def evolved() -> int:
    out = {}
    for cls in atoms.CATALOG_RECORD_TYPES:
        name = cls.__type_name__
        alias = {**fmt.CATALOG_TYPES, **fmt.SEMANTIC_EVOLUTION_TYPES}[name]
        out[name] = {"atoms": list(atoms.evolved_fields(name)), "format_name": list(fmt._EVOLVED_FIELDS.get(name, ())),
                     "format_alias": list(fmt._EVOLVED_FIELDS.get(alias, ()))}
    print(json.dumps(out, sort_keys=True))
    return 0


def _raised(call):
    try:
        call()
    except Exception as e:  # noqa: BLE001 - the class and the text are the answer
        return [type(e).__name__, str(e)]
    return None


def texts() -> int:
    from proto_db.transactions import _checked_attribution
    cases = {}
    for label, given in (("empty", {}), ("empty agent", {"agent": ""}), ("unknown field", {"agent": "a", "role": "x"}),
                         ("agent not text", {"agent": 3}), ("empty source", {"agent": "a", "source": ""}),
                         ("activity None", {"agent": "a", "activity": None}), ("a str", "ann"),
                         ("a list of pairs", [("agent", "ann")]), ("two unknown fields", {"zeta": "z", "agent": "a", "beta": "b"}),
                         ("every field", {"agent": "bot", "on_behalf_of": "ann", "activity": "load", "source": "crm:1"})):
        cases["attribution: " + label] = _raised(lambda: _checked_attribution(given))
    cases["Attribution(activity='load')"] = _raised(lambda: atoms.Attribution(activity="load"))
    cases["Attribution(agent='ann', role='x')"] = _raised(lambda: atoms.Attribution(agent="ann", role="x"))
    good = dict(intent=("t.x.T", "i"), target="t.x.T#" + "0" * 32, arguments={}, transaction=0)
    cases["IntentRecord(good)"] = _raised(lambda: atoms.IntentRecord(**good))
    for label, bad in (("intent of one part", dict(good, intent=("t.x.T",))), ("empty target", dict(good, target="")),
                       ("arguments keyed by int", dict(good, arguments={1: 2})),
                       ("transaction -1", dict(good, transaction=-1)), ("transaction True", dict(good, transaction=True))):
        cases["IntentRecord: " + label] = _raised(lambda: atoms.IntentRecord(**bad))
    cases["IntentRecord without arguments"] = _raised(
        lambda: atoms.IntentRecord(intent=("t.x.T", "i"), target="t.x.T#" + "0" * 32, transaction=0))
    cases["Intent(name='i', kind='field')"] = _raised(lambda: atoms.Intent(name="i", kind="field"))
    cases["SemanticCatalog(module_set=())"] = _raised(lambda: atoms.SemanticCatalog(module_set=()))
    cases["Migration(op='merge', state='declared')"] = _raised(lambda: atoms.Migration(op="merge", state="declared"))
    cases["Migration(op='rename', state='done')"] = _raised(lambda: atoms.Migration(op="rename", state="done"))
    for name, value in (("UNKNOWN", UNKNOWN), ("NO_VALUE", NO_VALUE)):
        cases[name + " in a list"] = _raised(lambda: canonical([value]))
        cases[name + " in a tuple"] = _raised(lambda: canonical((1, value)))
        cases[name + " as a map value"] = _raised(lambda: canonical({"k": value}))
        cases[name + " as a map key"] = _raised(lambda: canonical({value: 1}))
        space = ObjectSpace(MemoryStorage())
        try:
            tr = space.new_database("plain").new_transaction()
            cases[name + " as a root"] = _raised(lambda: tr.set_root_object("x", value))
            cases[name + " as a cell"] = _raised(lambda: tr.new_mutable("c", value))
            cases[name + " as a list element"] = _raised(lambda: tr.new_list().append_last(value))
            cases[name + " as a record attribute"] = _raised(lambda: tr.set_root_object("r", DBObject(n=value)))
            cases[name + " in a record attribute's list"] = _raised(lambda: tr.set_root_object("y", DBObject(n=[value])))
            cases[name + " in a record attribute's map"] = _raised(lambda: tr.set_root_object("y", DBObject(n={"k": value})))
            tr.abort()
        finally:
            space.close()
    own = DBObject(n=1)
    oid = uuid.UUID("5eed0000-0000-4000-8000-00000000a001")
    cases["own parent"] = _raised(lambda: _check_not_own_parent(own, (own,), oid))
    print(json.dumps(cases, sort_keys=True))
    return 0


def _segment_versions(directory: Path) -> list:
    return sorted(int.from_bytes(f.read_bytes()[8:10], "little") for f in directory.glob("*.seg"))


def _classified(call):
    try:
        call()
    except Exception as e:  # noqa: BLE001
        return [type(e).__name__, isinstance(e, ProtoNotSupportedError), isinstance(e, ProtoCorruptionError)]
    return None


def refuse(directory: str, highest: int) -> int:
    path = Path(directory)
    data = (path / "space.root").read_bytes()
    out = {"segments": _segment_versions(path), "root_version": fmt.decode_root(data).version}
    above = sorted(f for f in path.glob("*.seg") if int.from_bytes(f.read_bytes()[8:10], "little") > highest)
    with mock.patch.object(fmt, "READABLE_FORMAT_VERSIONS", frozenset(range(2, highest + 1))):
        out["decode_root"] = _classified(lambda: fmt.decode_root(data))
        out["read_root"] = _classified(lambda: FileStorage(directory).read_root())
        out["headers"] = [_classified(lambda f=f: fmt.decode_segment_header(f.read_bytes())) for f in above]
    print(json.dumps(out, sort_keys=True))
    return 0


def read(directory: str, database: str) -> int:
    with open(f"{directory}/space.root", "rb") as f:
        version = fmt.decode_root(f.read()).version
    out = {"root_version": version, "roots": {}, "absent": {}, "attribution": {}}
    space = ObjectSpace(FileStorage(directory))
    try:
        tr = space.open_database(database).new_transaction()
        try:
            for name in sorted(tr.root_names()):
                value = tr.get_root_object(name)
                out["roots"][name] = notation.describe_object(value)
                if type(value) is DBObject:
                    state = value._state()
                    out["absent"][name] = {k: ("UNKNOWN" if v is UNKNOWN else "NO_VALUE")
                                           for k, v in state.items() if v is UNKNOWN or v is NO_VALUE}
                if isinstance(value, atoms.Attribution):
                    out["attribution"][name] = value.as_dict()
        finally:
            tr.abort()
    finally:
        space.close()
    with contextlib.redirect_stdout(io.StringIO()):
        out["verify"] = verify.main([directory])
    print(json.dumps(out, sort_keys=True))
    return 0


if __name__ == "__main__":
    a = sys.argv[1:]
    if len(a) == 2 and a[0] == "features":
        sys.exit(features(a[1]))
    if a == ["evolved"]:
        sys.exit(evolved())
    if a == ["texts"]:
        sys.exit(texts())
    if len(a) == 3 and a[0] == "refuse":
        sys.exit(refuse(a[1], int(a[2])))
    if len(a) == 3 and a[0] == "read":
        sys.exit(read(a[1], a[2]))
    sys.exit("usage: py_rc6_record_writers.py features F | evolved | texts | refuse DIR N | read DIR DB")
