"""Check 3 of the both-ways harness (plan phase 5, Task 2): proto_db v2.0.0rc6 recomposes the semantic catalog of a
space from its modules and statements, and the canonical form of the recomposition equals the stored
``__semanticCatalog``'s.

Usage: python py_recompose_catalog.py SPACE

Run with the rc6 venv's Python ($PY_RC6), PYTHONPATH holding PYTHONPATH_RC6 (env_rc6.sh). SPACE is only read.

For every database of SPACE and every version of its history (oldest first) that holds a ``__semanticCatalog``, with
rc6's own functions (``proto_db.semantic.store``, ``compose``, ``statements``; ``proto_db.catalog.model``):

1. the stored catalog is read (``catalog.model.from_atoms``) and the version's ``__semanticStatements``
   (``statements.statement_items``; none when the root is absent);
2. the code layer is recomposed from the stored Module items alone (``compose.compose_modules``) and must equal, in
   canonical form (``catalog.model.canonical_form``), the stored code layer (``store.code_model``: ``code_entities``
   when the catalog has one, else ``entities``; the enumerations alike);
3. the stored code layer composed with the statements in force (``statements.compose_statements``) must equal, in
   canonical form, the stored catalog itself (its ``entities`` cache included).

These are the composition steps of rc6's ``store._checked_stored``, the reader's verification of a stored catalog,
run here explicitly over every version, so that a space whose catalog an implementation wrote is checked against
rc6's composition and not only against the implementation's own reading. rc6's verifier
(``proto_db.tools.verify``, check 1) decodes records and does not compose the catalog.

Prints one line per version checked, ``ok: <database> version <n>: the catalog is the composition of its modules
and statements`` or ``FAIL: <database> version <n>: <the step that differs>``, then
``py_recompose_catalog: <checked> versions, <failed> differ``. Exit 0 when at least one version was checked and none
differs; 1 otherwise (a space with no semantic catalog at all fails: the check would be vacuous); 2 on a usage error.
"""
from __future__ import annotations

import os
import sys


def _roots(snapshot):
    return snapshot.get_root_object("__semanticCatalog"), snapshot.get_root_object("__semanticStatements")


def check_version(model: dict, items: list) -> str | None:
    """The step that differs, or ``None``."""
    from proto_db.catalog.model import canonical_form
    from proto_db.semantic.compose import compose_modules
    from proto_db.semantic.statements import compose_statements
    from proto_db.semantic.store import code_model
    from proto_db.errors import ProtoValidationError
    code = code_model(model)
    try:
        recomposed = compose_modules(model["modules"])
    except ProtoValidationError as e:
        return f"the stored Module items do not compose: {e}"
    recomposed_code = {**code, "entities": recomposed["entities"]}
    recomposed_code.pop("enumerations", None)
    if "enumerations" in recomposed:
        recomposed_code["enumerations"] = recomposed["enumerations"]
    if canonical_form(recomposed_code) != canonical_form(code):
        different = sorted(name for name in set(code["entities"]) | set(recomposed["entities"])
                           if code["entities"].get(name) != recomposed["entities"].get(name))
        return f"the code layer is not the composition of the stored modules (the entities differ for {different})"
    try:
        composed = compose_statements(code, items)
    except ProtoValidationError as e:
        return f"the statements in force do not compose over the code layer: {e}"
    if canonical_form(composed) != canonical_form(model):
        different = sorted(name for name in set(model["entities"]) | set(composed["entities"])
                           if model["entities"].get(name) != composed["entities"].get(name))
        return ("the stored catalog is not the composition of its code layer and the statements in force (the "
                f"entities differ for {different})")
    return None


def main(argv: list) -> int:
    if len(argv) != 1:
        print(__doc__.split("\n\n")[1], file=sys.stderr)
        return 2
    space_dir = argv[0]
    if not os.path.isfile(os.path.join(space_dir, "space.root")):
        print(f"FAIL: no space at {space_dir}")
        return 1
    from proto_db import FileStorage, ObjectSpace
    from proto_db.catalog.model import from_atoms
    from proto_db.semantic.statements import statement_items
    checked = failed = 0
    space = ObjectSpace(FileStorage(space_dir))
    try:
        for name in sorted(space.list_databases()):
            db = space.open_database(name)
            for entry in reversed(db.history()):                    # oldest first
                snapshot = db.snapshot_at(entry)
                catalog, statements = _roots(snapshot)
                if catalog is None:
                    continue
                checked += 1
                try:
                    model = from_atoms(catalog)
                    items = statement_items(statements)
                    why = check_version(model, items)
                except Exception as e:                              # noqa: BLE001 - a stored catalog rc6 cannot read
                    why = f"rc6 cannot read the stored catalog or statements: {type(e).__name__}: {e}"
                if why is None:
                    print(f"ok: {name} version {entry.version}: the catalog is the composition of its modules and "
                          f"statements")
                else:
                    failed += 1
                    print(f"FAIL: {name} version {entry.version}: {why}")
    finally:
        space.close()
    print(f"py_recompose_catalog: {checked} versions, {failed} differ")
    if checked == 0:
        print("FAIL: no version of the space holds a semantic catalog: nothing to recompose")
        return 1
    return 0 if failed == 0 else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
