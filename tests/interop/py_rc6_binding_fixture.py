"""The space binding's mismatch, written by proto_db v2.0.0rc6 (plan phase 2, Task 9a; tests/interop/rc6_binding_mismatch.sh).

Usage:
    python py_rc6_binding_fixture.py OUTDIR

Run with the rc6 venv's Python, PYTHONPATH holding the archive root. It writes:

- OUTDIR/stage1/: a file-storage space with the database ``db``, ``conformance.base`` installed, and the root
  ``thing``, a record with the plain field ``label`` = ``'t'`` and the registry-name parent ``acme.sales.Order``;
- OUTDIR/stage2/: a copy of stage1 after another space (another FileStorage over the same directory) installed
  ``conformance.sales``;
- OUTDIR/expected.json: what proto_db answers in a space that bound ``db`` on stage1's list before the other
  space installed: ``mismatch`` (the class and text of ``Transaction.registry`` in a transaction started after the
  install), ``before`` and ``after`` (the reads of ``thing`` through the transaction that bound, and through a
  transaction after ``ObjectSpace.reload_registry('db')``: ``label``, ``kind``, ``status``, and the registry key),
  and ``plain`` (``thing.label`` in the mismatching transaction: plain data needs no registry);
- OUTDIR/empty1/: a space whose database ``db`` lists no modules (no ``__currentModules``) and holds the root
  ``thing``, a record with ``label`` = ``'e'`` and no parents; OUTDIR/empty2/: a copy of empty1 after another
  space installed ``conformance.base``; and, in expected.json, ``empty``: what proto_db answers in a space that
  bound ``db`` to the empty list before that install (``before_registry``, the registry of the transaction
  that bound: None; ``mismatch``, the class, text and ``listed_modules`` of ``Transaction.registry`` in a
  transaction started after it; ``plain``, ``thing.label`` there) and in a space that starts its first
  transaction after the install (``first_after``, its registry key: the database binds the new list).

The modules are tests/conformance/registry_fixture.py at the tag, verbatim (written to OUTDIR/modules/).
"""
from __future__ import annotations

import json
import os
import shutil
import sys

#: tests/conformance/registry_fixture.py at v2.0.0rc6, verbatim (the modules of the registry vector).
CONFORMANCE_FIXTURE = '''"""The registry modules the ``registry`` conformance vector installs (``generate.py``).

``conformance.sales`` depends on ``conformance.base``; both are mapped to this Python module
(:data:`MAPPING`).  Installing ``conformance.sales`` writes the module list, the catalog and a
catalog object for each of the registry names below.
"""
from proto_db.registry import module

#: Registry module name -> the import path of the Python module that declares it.
MAPPING = {"conformance.base": __name__, "conformance.sales": __name__}

base = module("conformance.base")
sales = module("conformance.sales", depends=("conformance.base",))


@base.extends("acme.Partner")
class Partner:
    kind = "partner"


@sales.extends("acme.sales.Order", parents=("acme.Partner",))
class Order:
    status = "draft"
'''
FIXTURE_MODULE = "rc6binding_registry_fixture"


def reads(tr) -> dict:
    thing = tr.get_root_object("thing")
    registry = tr.registry
    return {"label": thing.label, "kind": thing.kind, "status": thing.status,
            "key": None if registry is None else list(registry.key)}


def empty_list(out: str, mapping: dict, ObjectSpace, FileStorage) -> dict:
    """A database bound to the empty list (no ``__currentModules``), then another space's install: rc6 binds the
    absent list as ``()`` at the start (``registry.listed_modules``) and raises the mismatch at the first
    resolution after the install."""
    empty1, empty2 = os.path.join(out, "empty1"), os.path.join(out, "empty2")
    writer = ObjectSpace(FileStorage(empty1), modules_mapping=mapping)
    db = writer.new_database("db")
    tr = db.new_transaction()
    tr.set_root_object("thing", tr.new_object(label="e"))
    tr.commit()
    writer.close()
    shutil.copytree(empty1, empty2)
    answer = {}
    binder = ObjectSpace(FileStorage(empty2), modules_mapping=mapping)
    bound = binder.open_database("db").new_transaction()
    answer["before_registry"] = bound.registry
    bound.abort()
    installer = ObjectSpace(FileStorage(empty2), modules_mapping=mapping)
    tr = installer.open_database("db").new_transaction()
    tr.install_module("conformance.base")
    tr.commit()
    installer.close()
    stale = binder.open_database("db").new_transaction()
    try:
        stale.registry
        raise SystemExit("proto_db raised no mismatch after an install on a database bound to the empty list")
    except Exception as e:                       # noqa: BLE001 - the refusal is the answer
        answer["mismatch"] = {"error": type(e).__name__, "text": str(e),
                              "listed_modules": list(getattr(e, "listed_modules", ()))}
    answer["plain"] = stale.get_root_object("thing").label
    stale.abort()
    binder.close()
    fresh = ObjectSpace(FileStorage(empty2), modules_mapping=mapping)
    first = fresh.open_database("db").new_transaction()
    answer["first_after"] = list(first.registry.key)
    first.abort()
    fresh.close()
    return answer


def main(out: str) -> int:
    modules = os.path.join(out, "modules")
    os.makedirs(modules)
    with open(os.path.join(modules, FIXTURE_MODULE + ".py"), "w", encoding="utf-8") as f:
        f.write(CONFORMANCE_FIXTURE)
    sys.path.insert(0, modules)
    from proto_db import FileStorage, ObjectSpace

    mapping = {"conformance.base": FIXTURE_MODULE, "conformance.sales": FIXTURE_MODULE}
    stage1, stage2 = os.path.join(out, "stage1"), os.path.join(out, "stage2")

    writer = ObjectSpace(FileStorage(stage1), modules_mapping=mapping)
    db = writer.new_database("db")
    tr = db.new_transaction()
    tr.install_module("conformance.base")
    tr.commit()
    tr = db.new_transaction()
    tr.set_root_object("thing", tr.new_object(label="t", parents=("acme.sales.Order",)))
    tr.commit()
    writer.close()
    shutil.copytree(stage1, stage2)

    expected = {}
    binder = ObjectSpace(FileStorage(stage2), modules_mapping=mapping)
    bound = binder.open_database("db").new_transaction()
    expected["before"] = reads(bound)
    bound.abort()
    installer = ObjectSpace(FileStorage(stage2), modules_mapping=mapping)
    tr = installer.open_database("db").new_transaction()
    tr.install_module("conformance.sales")
    tr.commit()
    installer.close()
    stale = binder.open_database("db").new_transaction()
    try:
        stale.registry
        raise SystemExit("proto_db raised no mismatch after the other space's install")
    except Exception as e:                       # noqa: BLE001 - the refusal is the answer
        expected["mismatch"] = {"error": type(e).__name__, "text": str(e),
                                "listed_modules": list(getattr(e, "listed_modules", ()))}
    expected["plain"] = stale.get_root_object("thing").label
    stale.abort()
    reloaded = binder.reload_registry("db")
    expected["reloaded"] = list(reloaded.key)
    after = binder.open_database("db").new_transaction()
    expected["after"] = reads(after)
    expected["after_is_reloaded"] = after.registry is reloaded
    after.abort()
    binder.close()
    expected["empty"] = empty_list(out, mapping, ObjectSpace, FileStorage)
    with open(os.path.join(out, "expected.json"), "w", encoding="utf-8") as f:
        json.dump(expected, f, indent=1, sort_keys=True)
    return 0


if __name__ == "__main__":
    if len(sys.argv) != 2:
        raise SystemExit(__doc__)
    sys.exit(main(sys.argv[1]))
