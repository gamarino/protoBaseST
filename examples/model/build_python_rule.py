#!/usr/bin/env python3
"""Builds the database of chapter M4's edge example: a computed value defined in Python (docs/tutorial/model/).

Usage: PROTOBASE_REPO=<proto_db checkout at v2.0.0rc6> python3 examples/model/build_python_rule.py <space directory>

PROTOBASE_REPO names a checkout (or an export) of proto_db at the tag v2.0.0rc6; it defaults to ../ProtoBase
beside this repository, as for tests/run_tests.sh and build_erp.py. The builder runs proto_db from that checkout,
imports erp_model from its examples/tutorial, and imports erp_python_rule from this directory
(examples/model/erp_python_rule.py): an extension of erp.Opportunity whose computed attribute python_expected is
a Python function, catalogued as Python-only (languages ["python"], no expression). Nothing of proto_db is copied
here. It refuses another proto_db release and a space directory that already holds files.

The space holds one database, "erp", in three commits after the empty one: erp_model installed, erp_python_rule
installed, and the data: Ann (login 'ann') and her deal 1, "Northgate supply", 12000 at probability 0.5, whose
contact is Lena Ruiz of Northgate Trading. In Python, deal 1's python_expected reads 6000.0, as its expected
does. This database is apart from build_erp.py's on purpose: a reader without the Smalltalk version of
erp_python_rule is refused the first resolution of every database that lists it (R-P4), and the ERP database of
the other chapters must not depend on it.
"""
import os
import sys
from decimal import Decimal

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.normpath(os.path.join(HERE, os.pardir, os.pardir))
PROTOBASE = os.path.abspath(os.environ.get("PROTOBASE_REPO") or os.path.join(REPO, os.pardir, "ProtoBase"))
sys.path[:0] = [PROTOBASE, os.path.join(PROTOBASE, "examples", "tutorial"), HERE]

import proto_db  # noqa: E402

if not os.path.abspath(proto_db.__file__).startswith(os.path.join(PROTOBASE, "")):
    sys.exit(f"build_python_rule.py: proto_db was imported from {os.path.dirname(proto_db.__file__)}, not from "
             f"PROTOBASE_REPO ({PROTOBASE}); give PROTOBASE_REPO a proto_db checkout at v2.0.0rc6")

if proto_db.__version__ != "2.0.0rc6":
    sys.exit(f"build_python_rule.py: needs proto_db 2.0.0rc6 at PROTOBASE_REPO ({PROTOBASE}), "
             f"found {proto_db.__version__}")

from proto_db import FileStorage, ObjectSpace  # noqa: E402
from proto_db.semantic import semantic  # noqa: E402

DATABASE = "erp"
MAPPING = {"erp_model": "erp_model", "erp_python_rule": "erp_python_rule"}
LOADER = {"agent": "loader", "source": "crm-import"}


def _populate(tr) -> None:
    s = semantic(tr)
    ann = s.create("erp.User", login="ann", name="Ann Lee")
    lena = s.create("erp.Person", name="Lena Ruiz", company="Northgate Trading")
    s.create("erp.Opportunity", number=1, title="Northgate supply", amount=Decimal("12000"), stage="proposal",
             probability=Decimal("0.5"), owner=ann, contact=lena)


def build(space_path: str) -> None:
    """Create the space at ``space_path`` with the database ``erp`` described in the module docstring."""
    if os.path.isdir(space_path) and os.listdir(space_path):
        sys.exit(f"build_python_rule.py: {space_path} is not empty; give a new directory")
    space = ObjectSpace(FileStorage(space_path), modules_mapping=MAPPING)
    try:
        db = space.new_database(DATABASE)
        for name in MAPPING:
            db.run(lambda tr, name=name: tr.install_module(name))
        db.run(_populate, attribution=LOADER)
    finally:
        space.close()


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__.split("\n\n")[1])
    build(sys.argv[1])
    print(f"build_python_rule.py: database {DATABASE!r} written to {sys.argv[1]}")
