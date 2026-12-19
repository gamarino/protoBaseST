#!/usr/bin/env python3
"""Builds the database of chapter M8 of the model track, "Modules and extension" (docs/tutorial/model/).

Usage: PROTOBASE_REPO=<proto_db checkout at v2.0.0rc6> python3 examples/model/build_modules.py <space directory>

PROTOBASE_REPO names a checkout (or an export) of proto_db at the tag v2.0.0rc6; it defaults to ../ProtoBase
beside this repository, as for tests/run_tests.sh and build_erp.py. The builder runs proto_db from that checkout
and imports the registry modules of chapter 8 of proto_db's storage tutorial (docs/tutorial/08-extensible-models.md)
from its examples/tutorial: erp_model, which declares the ERP's entity types, erp_labels, which extends the registry
name erp.Opportunity with a method label and a data default currency = "ARS", and erp_crm, which depends on
erp_labels, overrides label (calling erp_labels' definition through self._super()) and sets currency = "USD".
Nothing of proto_db is copied here. It refuses another proto_db release and a space directory that already holds
files.

The space holds one database, "erp", in four commits after the empty one, in the order of proto_db's chapter 8:
erp_model installed; the data (Ann, Pat and two opportunities); erp_labels installed; erp_crm installed. The two
deals were written before the two later modules existed, and no record was rewritten when they were installed:
the database records the module names, `__currentModules` lists ('base', 'erp_model', 'erp_labels', 'erp_crm'),
and each registry name the modules introduced has a catalog object in `__catalog`. Every value is fixed in this
file, so two builds hold the same data (cell names carry a random identity; the programs find cells through the
model, never by name).

The data, by what chapter M8 needs:
- deal 1, "ERP licences", 12000 at probability 0.5, no stage written (it reads the default, 'lead'): proto_db's
  chapter 8 deal, whose label reads "#1 ERP licences (lead), expected 6000.0 USD" in Python with erp_crm and
  "#1 ERP licences (lead)" with erp_labels alone;
- deal 2, "Support renewal", 3000 at 'proposal', probability 0.8, so that a program does not find deal 1 by being
  the only one;
- the version before erp_crm was installed (the second newest, db.history()[1]), whose module list is
  ('base', 'erp_model', 'erp_labels'): there the chain of erp.Opportunity is erp_labels, erp_model, and currency
  reads "ARS".
"""
import os
import sys
from decimal import Decimal

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.normpath(os.path.join(HERE, os.pardir, os.pardir))
PROTOBASE = os.path.abspath(os.environ.get("PROTOBASE_REPO") or os.path.join(REPO, os.pardir, "ProtoBase"))
sys.path[:0] = [PROTOBASE, os.path.join(PROTOBASE, "examples", "tutorial")]

import proto_db  # noqa: E402

if not os.path.abspath(proto_db.__file__).startswith(os.path.join(PROTOBASE, "")):
    sys.exit(f"build_modules.py: proto_db was imported from {os.path.dirname(proto_db.__file__)}, not from "
             f"PROTOBASE_REPO ({PROTOBASE}); give PROTOBASE_REPO a proto_db checkout at v2.0.0rc6")

if proto_db.__version__ != "2.0.0rc6":
    sys.exit(f"build_modules.py: needs proto_db 2.0.0rc6 at PROTOBASE_REPO ({PROTOBASE}), "
             f"found {proto_db.__version__}")

from proto_db import FileStorage, ObjectSpace  # noqa: E402
from proto_db.semantic import semantic  # noqa: E402

DATABASE = "erp"
MAPPING = {"erp_model": "erp_model", "erp_labels": "erp_labels", "erp_crm": "erp_crm"}

#: The deals: (number, title, amount, stage or None for the default, probability).
DEALS = (
    (1, "ERP licences", "12000", None, "0.5"),
    (2, "Support renewal", "3000", "proposal", "0.8"),
)


def _populate(tr) -> None:
    s = semantic(tr)
    ann = s.create("erp.User", login="ann", name="Ann Lee")
    pat = s.create("erp.Person", name="Pat Doe", company="Globex")
    for number, title, amount, stage, probability in DEALS:
        fields = {"number": number, "title": title, "amount": Decimal(amount), "probability": Decimal(probability),
                  "owner": ann, "contact": pat}
        if stage is not None:
            fields["stage"] = stage
        s.create("erp.Opportunity", **fields)


def build(space_path: str) -> None:
    """Create the space at ``space_path`` with the database ``erp`` described in the module docstring."""
    if os.path.isdir(space_path) and os.listdir(space_path):
        sys.exit(f"build_modules.py: {space_path} is not empty; give a new directory")
    space = ObjectSpace(FileStorage(space_path), modules_mapping=MAPPING)
    try:
        db = space.new_database(DATABASE)
        db.run(lambda tr: tr.install_module("erp_model"))
        db.run(_populate)
        db.run(lambda tr: tr.install_module("erp_labels"))
        db.run(lambda tr: tr.install_module("erp_crm"))
    finally:
        space.close()


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__.split("\n\n")[1])
    build(sys.argv[1])
    print(f"build_modules.py: database {DATABASE!r} written to {sys.argv[1]}")
