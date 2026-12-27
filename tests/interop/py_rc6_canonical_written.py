"""proto_db v2.0.0rc6's side of tests/conformance/rc6_canonical_written.st (plan phase 5, Task 8; Review Focus 2): the
canonical form of the semantic catalog an install writes.

Usage: python py_rc6_canonical_written.py read <space>
           for the last version of the database 'db' of <space> (only read): 'stored <hex>', the canonical form
           (catalog.model.canonical_form) of its __semanticCatalog read by rc6 (catalog.model.from_atoms), then
           'recomposed <hex>', the canonical form of the catalog recomposed from its stored Module items and its
           statements in force (the composition py_recompose_catalog.py checks: compose.compose_modules, then
           statements.compose_statements over the code layer)
       python py_rc6_canonical_written.py install <space> <name>...
           a new space at <space>: rc6 installs each <name> in a transaction of its own, in order, into the database
           'db'; then 'rc6 <hex>', the canonical form of the __semanticCatalog rc6 wrote

Run with the rc6 venv's Python ($PY_RC6), PYTHONPATH holding PYTHONPATH_RC6, the venv's proto_db checkout root (the
kit's docs.kit.semantic modules) and its examples/tutorial directory (the ERP modules, imported by their top-level
names). The kit's modules are mapped as the kit maps them (docs/kit/semantic/queries.py MAPPING), the gate modules
to rc6_gate_fixtures.py. Exit 0 and the
lines above; 1 with 'FAIL: <why>'.
"""
import sys

MAPPING = {"acme_sales": "docs.kit.semantic.acme_sales", "acme_delivery": "docs.kit.semantic.acme_delivery",
           # the gate modules of the install-audit rows (rc6_gate_fixtures.py, beside this script; fix round 1)
           **{name: "rc6_gate_fixtures" for name in ("gate_base", "gate_unidentified", "gate_identified", "gate_period",
                                                    "gate_keyed", "gate_bond_rule", "gate_counted", "gate_lower",
                                                    "gate_typed")}}


def _space(directory):
    from proto_db import FileStorage, ObjectSpace
    return ObjectSpace(FileStorage(directory), modules_mapping=MAPPING)


def _hex(model) -> str:
    from proto_db.catalog.model import canonical_form
    return canonical_form(model).hex()


def read(directory) -> int:
    from proto_db.catalog.model import from_atoms
    from proto_db.semantic.compose import compose_modules
    from proto_db.semantic.statements import compose_statements, statement_items
    from proto_db.semantic.store import code_model
    space = _space(directory)
    try:
        db = space.open_database("db")
        tr = db.new_transaction()
        try:
            catalog = tr.get_root_object("__semanticCatalog")
            if catalog is None:
                print("FAIL: the database holds no semantic catalog")
                return 1
            model = from_atoms(catalog)
            items = statement_items(tr.get_root_object("__semanticStatements"))
        finally:
            tr.abort()
        code = code_model(model)
        recomposed = compose_modules(model["modules"])
        layer = {**code, "entities": recomposed["entities"]}
        layer.pop("enumerations", None)
        if "enumerations" in recomposed:
            layer["enumerations"] = recomposed["enumerations"]
        print(f"stored {_hex(model)}")
        print(f"recomposed {_hex(compose_statements(layer, items))}")
        return 0
    finally:
        space.close()


def install(directory, names) -> int:
    from proto_db.catalog.model import from_atoms
    space = _space(directory)
    try:
        db = space.new_database("db")
        for name in names:
            db.run(lambda tr, name=name: tr.install_module(name))
        tr = db.new_transaction()
        try:
            print(f"rc6 {_hex(from_atoms(tr.get_root_object('__semanticCatalog')))}")
        finally:
            tr.abort()
        return 0
    finally:
        space.close()


if __name__ == "__main__":
    if len(sys.argv) >= 3 and sys.argv[1] == "read":
        sys.exit(read(sys.argv[2]))
    if len(sys.argv) >= 4 and sys.argv[1] == "install":
        sys.exit(install(sys.argv[2], sys.argv[3:]))
    print(__doc__.split("\n\n")[1], file=sys.stderr)
    sys.exit(2)
