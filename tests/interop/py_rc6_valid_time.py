"""rc6's answers to the members of an end read at a date, and to a lineage, on the model track's ERP database (plan
phase 3, Task 13; decisions D109, D111 of proto_db, P3-21 of protoBaseST).

Usage: PROTOBASE_REPO=<proto_db checkout at v2.0.0rc6> python3 py_rc6_valid_time.py SPACE OUTJSON ORDERED

ORDERED is a directory that does not exist yet: the space of the second part is written there.

SPACE is the space examples/model/build_erp.py wrote. No rc6 test navigates a many end at a date, so this records
what rc6 answers on that database, whose gadget has two price agreements in one lineage: 38.00 from 2026-01-01,
superseded from 2026-07-01 by 39.50. On the current version (its ref in base64 as "ref"), read through a transaction
that writes nothing, for a session without a date and one opened at each of DATES (semantic(tr, valid_at=day)):

- "members": per date (the key "none" without one), the gadget's ``agreements`` navigated (Members):
  "cells" (each member's cell, in traversal order), "prices" (each member's price, its text), "size" (len),
  "collection_count" (the stored collection's count), "includes" (cell -> whether ``version in members``, for each
  agreement's version read by the session without a date), "ordered", and "first" and "past", what members[0] and
  members[len(members)] answer: {"cell": the member's cell} or the refusal {"error": class, "text": str(e)} (the end
  is unordered, so rc6 refuses every position with ProtoUserError).
- "lineage": per agreement cell, ``session.lineage(handle)`` in agent JSON (to_json): handles {"cell": name}, dates
  ISO 8601, null for an open end; and the refusal of the lineage of the gadget itself (a Product, no period).
- "session_refusal": the refusal of ``semantic(tr, valid_at="2026-07-01")`` (a str, not a date).
- "gadget", "widget_agreement", "gadget_agreements": the cells the checks name ({"old": the 38.00 agreement,
  "new": the 39.50 one}).

The gadget's agreements are an unordered end, so no position is read there. No end of rc6's data is ordered and
holds members with periods, so a second part builds one: ORDERED, a space whose database "t13" lists the module
acme_t13 (ACME_T13, written beside the space and imported from there; tests/unit/_acmefixtures.st has its Smalltalk
version): the entities acme.t13.Holder and acme.t13.Kind and an identified relationship acme.t13.Term with a period of
dates, whose role holder has the ordered inverse end terms (and whose role kind has no inverse). One holder holds three terms, n 1 (2026-01-01 to 2026-07-01), n 2 (from
2026-07-01) and n 3 (2026-03-01 to 2026-04-01). "ordered" records {"ref", "holder", "terms": n -> cell, "members": per
date of ORDERED_DATES (and "none"): "cells", "size", "first" (members[0]), "past" (members[len(members)]: Python's
IndexError at a date, rc6's list position refusal without one), "includes" (cell -> bool)}.

An error's class is the first of ProtoValidationError, ProtoUserError it derives from, else its own name.
"""
from __future__ import annotations

import base64
import datetime
import json
import os
import sys

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, os.pardir, os.pardir, "examples", "model"))

import build_erp  # noqa: E402  (checks that proto_db is rc6 at PROTOBASE_REPO and sets its import path)
from proto_db import FileStorage, MutableObject, ObjectSpace  # noqa: E402
from proto_db.agent.operations import to_json  # noqa: E402
from proto_db.errors import ProtoUserError, ProtoValidationError  # noqa: E402
from proto_db.semantic import semantic  # noqa: E402

D = datetime.date
#: Before the change, the last day of the first period, the day the successor starts, and after it.
DATES = (D(2026, 3, 15), D(2026, 6, 30), D(2026, 7, 1), D(2026, 9, 1))
#: The second part's dates: one term holds, two hold, one holds again.
ORDERED_DATES = (D(2026, 9, 1), D(2026, 3, 15), D(2026, 1, 1))

ACME_T13 = """from proto_db import DBObject
from proto_db.registry import module
from proto_db.semantic import Field, Relationship, Role, Validity

m = module("acme_t13")


class Holder(DBObject):
    __type_name__ = "acme.t13.Holder"
    __registry_module__ = "acme_t13"
    name = Field(str)


class Kind(DBObject):
    __type_name__ = "acme.t13.Kind"
    __registry_module__ = "acme_t13"
    name = Field(str)


class Term(Relationship):
    __type_name__ = "acme.t13.Term"
    __registry_module__ = "acme_t13"
    __identified__ = True
    __validity__ = Validity()
    holder = Role("acme.t13.Holder", inverse="terms", ordered=True)
    kind = Role("acme.t13.Kind")
    n = Field(int)
"""
#: The terms: (n, valid_from, valid_to or None).
TERMS = ((1, D(2026, 1, 1), D(2026, 7, 1)), (2, D(2026, 7, 1), None), (3, D(2026, 3, 1), D(2026, 4, 1)))


def error_of(e: BaseException) -> dict:
    for cls in (ProtoValidationError, ProtoUserError):
        if isinstance(e, cls):
            return {"error": cls.__name__, "text": str(e)}
    return {"error": type(e).__name__, "text": str(e)}


def members_at(session, gadget, agreements) -> dict:
    members = session.navigate(gadget, "agreements")
    found = list(members)
    out = {"cells": [m.entity.name for m in found], "prices": [str(m.price) for m in found], "size": len(members),
           "collection_count": None if members.collection is None else members.collection.count,
           "includes": {cell: version in members for cell, version in agreements.items()},
           "ordered": members.ordered}
    for key, index in (("first", 0), ("past", len(members))):
        try:
            out[key] = {"cell": members[index].entity.name}
        except Exception as e:  # noqa: BLE001  (the refusal is what is recorded)
            out[key] = error_of(e)
    return out


def outcome(read) -> dict:
    try:
        return {"cell": read().entity.name}
    except Exception as e:  # noqa: BLE001  (the refusal is what is recorded)
        return error_of(e)


def ordered_part(directory: str) -> dict:
    """The second part (see the module docstring)."""
    os.makedirs(directory)
    with open(os.path.join(directory, "acme_t13.py"), "w", encoding="utf-8") as f:
        f.write(ACME_T13)
    sys.path.insert(0, directory)
    space = ObjectSpace(FileStorage(os.path.join(directory, "space")), modules_mapping={"acme_t13": "acme_t13"})
    try:
        database = space.new_database("t13")
        database.run(lambda tr: tr.install_module("acme_t13"))

        def build(tr):
            s = semantic(tr)
            holder = s.create("acme.t13.Holder", name="h")
            kind = s.create("acme.t13.Kind", name="k")
            terms = {}
            for n, start, end in TERMS:
                fields = {"n": n, "valid_from": start, **({} if end is None else {"valid_to": end})}
                terms[str(n)] = s.relate("acme.t13.Term", holder=holder, kind=kind, **fields).entity.name
            return holder.name, terms
        holder, terms = database.run(build)
        tr = database.new_transaction()
        ref = tr.snapshot_ref
        plain = semantic(tr)
        versions = {cell: plain.get(MutableObject(cell)) for cell in terms.values()}
        members = {}
        for day in (None,) + ORDERED_DATES:
            session = plain if day is None else semantic(tr, valid_at=day)
            found = session.navigate(MutableObject(holder), "terms")
            if not found.ordered:
                raise SystemExit("acme.t13.Holder's terms are not an ordered end")
            members["none" if day is None else day.isoformat()] = {
                "cells": [m.entity.name for m in found], "size": len(found),
                "first": outcome(lambda: found[0]), "past": outcome(lambda: found[len(found)]),
                "includes": {cell: version in found for cell, version in versions.items()}}
        tr.abort()
    finally:
        space.close()
    return {"ref": base64.b64encode(ref).decode("ascii"), "holder": holder, "terms": terms, "members": members}


def main(space_dir: str, out: str, ordered_dir: str) -> int:
    # The cell names come from a space opened for that alone (as in py_rc6_members_position.py): listing them there
    # decodes no record the semantic reads below convert.
    space = ObjectSpace(FileStorage(space_dir), modules_mapping=build_erp.MAPPING)
    try:
        lister = space.open_database(build_erp.DATABASE).new_transaction()
        names = sorted(lister.mutable_names())
        lister.abort()
    finally:
        space.close()
    space = ObjectSpace(FileStorage(space_dir), modules_mapping=build_erp.MAPPING)
    try:
        database = space.open_database(build_erp.DATABASE)
        # Read through a transaction that writes nothing, at the version it read, whose ref the record holds.
        snapshot = database.new_transaction()
        ref = snapshot.snapshot_ref
        plain = semantic(snapshot)
        products = {plain.get(MutableObject(n)).name: n for n in names if n.startswith("erp.Product#")}
        agreement_cells = sorted(n for n in names if n.startswith("erp.PriceAgreement#"))
        by_product = {}
        for cell in agreement_cells:
            version = plain.get(MutableObject(cell))
            by_product.setdefault(version.product.entity.name, {})[str(version.price)] = cell
        gadget = MutableObject(products["gadget"])
        gadget_agreements = by_product[gadget.name]
        if sorted(gadget_agreements) != ["38.00", "39.50"] or len(by_product[products["widget"]]) != 1:
            raise SystemExit(f"build_erp's agreements are not the gadget's two and the widget's one: {by_product}")
        versions = {cell: plain.get(MutableObject(cell)) for cell in gadget_agreements.values()}
        members = {"none": members_at(plain, gadget, versions)}
        for day in DATES:
            members[day.isoformat()] = members_at(semantic(snapshot, valid_at=day), gadget, versions)
        lineage = {cell: to_json(plain.lineage(MutableObject(cell))) for cell in agreement_cells}
        try:
            plain.lineage(gadget)
        except Exception as e:  # noqa: BLE001  (the refusal is what is recorded)
            lineage_refusal = error_of(e)
        else:
            raise SystemExit("the lineage of a product answered")
        try:
            semantic(snapshot, valid_at="2026-07-01")
        except Exception as e:  # noqa: BLE001  (the refusal is what is recorded)
            session_refusal = error_of(e)
        else:
            raise SystemExit("a session opened at a str answered")
        snapshot.abort()
    finally:
        space.close()
    ordered = ordered_part(ordered_dir)
    with open(out, "w", encoding="utf-8") as f:
        json.dump({"ref": base64.b64encode(ref).decode("ascii"), "gadget": gadget.name, "ordered": ordered,
                   "widget_agreement": next(iter(by_product[products["widget"]].values())),
                   "gadget_agreements": {"old": gadget_agreements["38.00"], "new": gadget_agreements["39.50"]},
                   "members": members, "lineage": lineage, "lineage_refusal": lineage_refusal,
                   "session_refusal": session_refusal}, f, indent=1, sort_keys=True)
        f.write("\n")
    return 0


if __name__ == "__main__":
    if len(sys.argv) != 4:
        raise SystemExit(__doc__)
    sys.exit(main(sys.argv[1], sys.argv[2], sys.argv[3]))
