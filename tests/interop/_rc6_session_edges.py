#!/usr/bin/env python3
"""What proto_db v2.0.0rc6's semantic session answers at its edges over examples/model/build_erp.py's database
(tests/unit/semantic_verified_memo.st reads it; plan phase 3, Task 11, fix round 1).

Usage: PROTOBASE_REPO=<proto_db at v2.0.0rc6> "$PY_RC6" -I _rc6_session_edges.py SPACE OUT

Writes OUT, one JSON outcome per line, in the record form of py_rc6_semantic_record.py (``_outcome``: ``answer``
or ``refusal``, and ``members``), for these calls in this order:
  1. semantic(db): a Database is refused (rc6's test_semantic_takes_a_transaction_or_a_snapshot, its first assertion);
  2. statement_view() of the snapshot of version 5 (no statements stored);
  3. statement_view() of version 9 (the glossary review's statements);
  4. statement_view({"business_unit": "Retail"}) of version 9 (a qualified view);
  5. statement_view({"": 1}) of version 9 (refused: a qualifier is a non-empty str).
The space is opened with build_erp.py's modules mapping, so the session verifies its catalog as the builder wrote it.
Deterministic: the answers name no cell and no ref.
"""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.normpath(os.path.join(HERE, os.pardir, os.pardir))
PROTOBASE = os.path.abspath(os.environ.get("PROTOBASE_REPO") or os.path.join(REPO, os.pardir, "ProtoBase"))
sys.path[:0] = [HERE, PROTOBASE, os.path.join(PROTOBASE, "examples", "tutorial")]

import proto_db  # noqa: E402

if proto_db.__version__ != "2.0.0rc6":
    sys.exit(f"_rc6_session_edges.py: needs proto_db 2.0.0rc6, found {proto_db.__version__}")
from proto_db import FileStorage, ObjectSpace  # noqa: E402
from proto_db.semantic import semantic  # noqa: E402
from py_rc6_semantic_record import _outcome  # noqa: E402

MAPPING = {"erp_model": "erp_model", "erp_sales": "erp_sales", "erp_unknown": "erp_unknown",
           "erp_pricing": "erp_pricing"}


def outcome(fn):
    try:
        return _outcome("statement_view", fn(), None)
    except proto_db.ProtoDBError as e:  # the refusals compared; anything else fails the script
        return _outcome("statement_view", None, e)


def main(space_path: str, out: str) -> None:
    space = ObjectSpace(FileStorage(space_path), modules_mapping=MAPPING)
    try:
        db = space.open_database("erp")
        at = {entry.version: entry for entry in db.history()}
        v5, v9 = db.snapshot_at(at[5]), db.snapshot_at(at[9])
        rows = [
            outcome(lambda: semantic(db)),
            outcome(lambda: semantic(v5).statement_view()),
            outcome(lambda: semantic(v9).statement_view()),
            outcome(lambda: semantic(v9).statement_view({"business_unit": "Retail"})),
            outcome(lambda: semantic(v9).statement_view({"": 1})),
        ]
    finally:
        space.close()
    with open(out, "w", encoding="utf-8") as f:
        f.write("".join(json.dumps(row, ensure_ascii=False) + "\n" for row in rows))


if __name__ == "__main__":
    main(*sys.argv[1:3])
