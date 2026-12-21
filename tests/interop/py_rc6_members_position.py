"""rc6's answers to a position read off the members of an end (plan phase 3, Task 12b fix round 1; decision P3-21).

Usage: PROTOBASE_REPO=<proto_db checkout at v2.0.0rc6> python3 py_rc6_members_position.py SPACE OUTJSON

SPACE is the space examples/model/build_erp.py wrote. Opened with build_erp.py's module mapping, rc6 navigates the
ordered end ``quotes`` of deal 4 (two quotes) and of a deal that holds none, and indexes the Members it answers
(entities.py Members.__getitem__, reaching collections/lists.py List._position) with each position of POSITIONS.
OUTJSON is ``{"deal": the cell of deal 4, "empty": the cell of the deal with no quotes, "count": 2,
"refusals": [{"end": "deal" | "empty", "index": {"int": digits} | {"str": text} | {"float": repr} | null,
"answer": {"error": class, "text": str(e)}}]}``, an error's class being the first of ProtoValidationError,
ProtoUserError it derives from, else its own name (IndexError for an end that holds nothing). Only refusals are
recorded: a position that answers a member is not one of POSITIONS.
"""
from __future__ import annotations

import json
import os
import sys

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, os.pardir, os.pardir, "examples", "model"))

import build_erp  # noqa: E402  (checks that proto_db is rc6 at PROTOBASE_REPO and sets its import path)
from proto_db import FileStorage, MutableObject, ObjectSpace  # noqa: E402
from proto_db.errors import ProtoUserError, ProtoValidationError  # noqa: E402
from proto_db.semantic import semantic  # noqa: E402

# Out of range above and below on a two-member end, and three positions that are not an int.
POSITIONS = [("deal", 5), ("deal", -3), ("deal", "1"), ("deal", 1.5), ("deal", None),
             ("empty", 0), ("empty", "1")]


def form(index):
    if index is None:
        return None
    if isinstance(index, int):
        return {"int": str(index)}
    if isinstance(index, float):
        return {"float": repr(index)}
    return {"str": index}


def error_of(e: BaseException) -> dict:
    for cls in (ProtoValidationError, ProtoUserError):
        if isinstance(e, cls):
            return {"error": cls.__name__, "text": str(e)}
    return {"error": type(e).__name__, "text": str(e)}


def main(space_dir: str, out: str) -> int:
    # The cell names come from a space opened for that alone (see py_rc6_python_computed_space.py).
    space = ObjectSpace(FileStorage(space_dir), modules_mapping=build_erp.MAPPING)
    try:
        lister = space.open_database(build_erp.DATABASE).new_transaction()
        cells = sorted(n for n in lister.mutable_names() if n.startswith("erp.Opportunity#"))
        lister.abort()
    finally:
        space.close()
    space = ObjectSpace(FileStorage(space_dir), modules_mapping=build_erp.MAPPING)
    try:
        tr = space.open_database(build_erp.DATABASE).new_transaction()
        s = semantic(tr)
        versions = {cell: s.get(MutableObject(cell)) for cell in cells}
        deal = [c for c, v in versions.items() if v.number == 4]
        empty = [c for c, v in sorted(versions.items(), key=lambda p: p[1].number)
                 if s.navigate(v, "quotes").collection is None]
        if len(deal) != 1 or not empty:
            raise SystemExit(f"build_erp's database holds {len(deal)} deals numbered 4 and {len(empty)} without quotes")
        ends = {"deal": s.navigate(versions[deal[0]], "quotes"), "empty": s.navigate(versions[empty[0]], "quotes")}
        if len(ends["deal"]) != 2 or not ends["deal"].ordered:
            raise SystemExit("deal 4's quotes are not an ordered end of two members")
        refusals = []
        for end, index in POSITIONS:
            try:
                ends[end][index]
            except Exception as e:  # noqa: BLE001  (the refusal is what is recorded)
                refusals.append({"end": end, "index": form(index), "answer": error_of(e)})
            else:
                raise SystemExit(f"{end}[{index!r}] answered a member; only refusals are recorded")
        tr.abort()
    finally:
        space.close()
    with open(out, "w", encoding="utf-8") as f:
        json.dump({"deal": deal[0], "empty": empty[0], "count": 2, "refusals": refusals}, f, indent=1, sort_keys=True)
        f.write("\n")
    return 0


if __name__ == "__main__":
    if len(sys.argv) != 3:
        raise SystemExit(__doc__)
    sys.exit(main(sys.argv[1], sys.argv[2]))
