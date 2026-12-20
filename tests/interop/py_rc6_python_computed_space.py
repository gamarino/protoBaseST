"""The fixture space of a computed value defined in Python (plan phase 3, Task 7; pre-flight F5; decisions P3-4, P3-11).

Usage: python py_rc6_python_computed_space.py OUTDIR
       (the rc6 venv: PY_RC6; PYTHONPATH the archive root and the tests/unit directory of rc6's tests, taken with the
       extraction recipe, where the package semantic_modules is)

rc6's tests/unit/semantic_modules fixtures acme_lambda_total, acme_via_python and acme_deep_python each declare a
Computed whose expression is a Python callable (catalogued with languages ["python"] and no expression, R276):
acme.lambdas.Item.doubled (``self.price * 2``), acme.via.Part.py and acme.deep.Thing.py (``5``), and
acme.deep.Thing.via_py (``py + 1``) and via_via (``via_py * 2``) read the last one through expressions. Writes:

- OUTDIR/space/: a file-storage space with one database, ``fixtures``, whose roots hold one record of each type,
  parented by its registry name: ``item`` (acme.lambdas.Item, price 3), ``part`` (acme.via.Part) and ``thing``
  (acme.deep.Thing, a 1). The database lists no module: rc6 refuses to install each fixture (below), so a record
  is read under a registry built from the fixture's module list, as the reader of the space builds it.
- OUTDIR/expected.json: ``{"install": {module: {"error": class, "text": str}}, "reads": [{"root", "list",
  "attr", "answer"}]}``. ``install`` is rc6's refusal of ``install_module`` for each fixture, in a space of its
  own (each declares a maintained aggregate over a Python-only computed, which composition refuses). ``reads`` is
  what rc6 answers reading each computed attribute of the stored record, with the registry
  ``Registry.build(list, mapping=MAPPING)`` current (``registry.using``): an answer is ``{"int": "digits"}`` or
  ``{"error": class, "text": str}``. An error's class is the first of ProtoValidationError, ProtoCorruptionError,
  ProtoNotSupportedError, ProtoUserError it derives from, else its own name.
"""
from __future__ import annotations

import json
import os
import sys

sys.dont_write_bytecode = True

from proto_db import FileStorage, ObjectSpace  # noqa: E402
from proto_db import registry as _registry  # noqa: E402
from proto_db.errors import (ProtoCorruptionError, ProtoNotSupportedError, ProtoUserError,  # noqa: E402
                             ProtoValidationError)
from semantic_modules import MAPPING  # noqa: E402

DATABASE = "fixtures"
#: (root, module, registry name, stored attributes, computed attributes read)
RECORDS = [
    ("item", "acme_lambda_total", "acme.lambdas.Item", {"price": 3}, ["doubled"]),
    ("part", "acme_via_python", "acme.via.Part", {}, ["py"]),
    ("thing", "acme_deep_python", "acme.deep.Thing", {"a": 1}, ["py", "via_py", "via_via"]),
]


def error_of(e: BaseException) -> dict:
    for cls in (ProtoValidationError, ProtoCorruptionError, ProtoNotSupportedError, ProtoUserError):
        if isinstance(e, cls):
            return {"error": cls.__name__, "text": str(e)}
    return {"error": type(e).__name__, "text": str(e)}


def answer_of(value) -> dict:
    if isinstance(value, int) and not isinstance(value, bool):
        return {"int": str(value)}
    raise SystemExit(f"no answer form for {value!r}")


def main(outdir: str) -> int:
    install = {}
    for _root, module, _type, _attrs, _names in RECORDS:
        space = ObjectSpace(FileStorage(os.path.join(outdir, "install-" + module)), modules_mapping=MAPPING)
        try:
            tr = space.new_database("db").new_transaction()
            try:
                tr.install_module(module)
                tr.commit()
            except Exception as e:  # noqa: BLE001 - the refusal is the answer
                install[module] = error_of(e)
            else:
                raise SystemExit(f"rc6 installed {module}; the fixture expects a refusal")
        finally:
            space.close()

    space = ObjectSpace(FileStorage(os.path.join(outdir, "space")), modules_mapping=MAPPING)
    try:
        tr = space.new_database(DATABASE).new_transaction()
        for root, _module, type_name, attrs, _names in RECORDS:
            tr.set_root_object(root, tr.new_object(parents=(type_name,), **attrs))
        tr.commit()
        reader = space.open_database(DATABASE).new_transaction()
        reads = []
        for root, module, _type, _attrs, names in RECORDS:
            listed = ("base", module)
            record = reader.get_root_object(root)
            with _registry.using(_registry.Registry.build(listed, mapping=MAPPING)):
                for name in names:
                    try:
                        found = answer_of(getattr(record, name))
                    except Exception as e:  # noqa: BLE001 - the refusal is the answer
                        found = error_of(e)
                    reads.append({"root": root, "list": list(listed), "attr": name, "answer": found})
        reader.abort()
    finally:
        space.close()
    with open(os.path.join(outdir, "expected.json"), "w", encoding="utf-8") as out:
        json.dump({"install": install, "reads": reads}, out, indent=1, sort_keys=True)
        out.write("\n")
    return 0


if __name__ == "__main__":
    if len(sys.argv) != 2:
        print(__doc__, file=sys.stderr)
        sys.exit(2)
    sys.exit(main(sys.argv[1]))
