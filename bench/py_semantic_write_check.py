"""proto_db's reading of a space bench/semantic_write.st wrote (plan phase 5, Task 23; run by bench/run_semantic_write.sh).

    py_semantic_write_check.py SPACE

Run with the rc6 venv's interpreter and PYTHONPATH_RC6 (tests/interop/env_rc6.sh), so that proto_db v2.0.0rc6 and the
semantic kit (docs.kit.semantic: acme_sales) import. It opens SPACE with FileStorage, reads the last version of the
database 'acme' through semantic(snapshot) and prints one line:

    RC6 version=<the version's number> customers=<count of acme.sales.Customer> total=<sum of their credit_limit>

from two of rc6's own queries over the extent (aggregate count, aggregate sum). The runner compares it with what the
run must have written. Nothing is timed here, and the space is only read.
"""
import sys

from proto_db import FileStorage, ObjectSpace
from proto_db.semantic import semantic

from docs.kit.semantic import queries


def main() -> None:
    space = ObjectSpace(FileStorage(sys.argv[1]), modules_mapping=queries.MAPPING)
    try:
        db = space.open_database("acme")
        tr = db.new_transaction()
        ref = tr.snapshot_ref
        tr.abort()
        s = semantic(db.snapshot_at(ref))
        extent = ["extent", "acme.sales.Customer"]
        count = s.query({"from": extent, "aggregate": ["count"]})
        total = s.query({"from": extent, "aggregate": ["sum", ["attr", "credit_limit"]]})
        print(f"RC6 version={count['version']['number']} customers={count['rows'][0]['count']} "
              f"total={total['rows'][0]['sum']}")
    finally:
        space.close()


if __name__ == "__main__":
    main()
