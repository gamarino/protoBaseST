#!/usr/bin/env python3
"""Builds the two spaces tx_start.st reads: one whose database lists no modules, one whose database lists modules.

Usage: PROTOBASE_REPO=<proto_db at v2.0.0rc6> python3 bench/build_tx_start_spaces.py <directory>

Writes <directory>/plain and <directory>/modules, each a space with one database, "erp", written with proto_db
2.0.0rc6:
- plain: five commits that each set a root object (a DBObject with three fields); the database has no
  `__currentModules` root, so a transaction start looks the root up, reads an empty list and takes the binding
  table's fast path for it once the database is bound.
- modules: chapter M8's database (examples/model/build_modules.py: erp_model installed, data, erp_labels and
  erp_crm installed: four commits after the empty one), whose `__currentModules` lists ('base', 'erp_model',
  'erp_labels', 'erp_crm'), so a transaction start reads the list and takes the space binding's fast path once
  the database is bound.
Both are read only by the benchmark; it never resolves through a registry, so no module code is needed on the
protoBaseST side.
"""
import os
import runpy
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.normpath(os.path.join(HERE, os.pardir))
PROTOBASE = os.path.abspath(os.environ.get("PROTOBASE_REPO") or os.path.join(REPO, os.pardir, "ProtoBase"))
sys.path[:0] = [PROTOBASE]

import proto_db  # noqa: E402

if proto_db.__version__ != "2.0.0rc6":
    sys.exit(f"build_tx_start_spaces.py: needs proto_db 2.0.0rc6 at PROTOBASE_REPO, found {proto_db.__version__}")

from proto_db import DBObject, FileStorage, ObjectSpace  # noqa: E402


def build_plain(path: str) -> None:
    space = ObjectSpace(FileStorage(path))
    try:
        db = space.new_database("erp")
        for i in range(5):
            db.run(lambda tr, i=i: tr.set_root_object(f"r{i}", DBObject(number=i, title=f"item {i}", amount=i * 10)))
    finally:
        space.close()


def main() -> None:
    if len(sys.argv) != 2:
        sys.exit("usage: build_tx_start_spaces.py <directory>")
    out = sys.argv[1]
    for name in ("plain", "modules"):
        target = os.path.join(out, name)
        if os.path.isdir(target) and os.listdir(target):
            sys.exit(f"build_tx_start_spaces.py: {target} is not empty")
    build_plain(os.path.join(out, "plain"))
    builder = runpy.run_path(os.path.join(REPO, "examples", "model", "build_modules.py"), run_name="build_modules")
    builder["build"](os.path.join(out, "modules"))


if __name__ == "__main__":
    main()
