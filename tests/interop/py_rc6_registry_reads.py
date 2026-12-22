"""Records what proto_db v2.0.0rc6 answers for registry reads no rc6 test makes (phase 3, final fix wave), over a
FileStorage space this script writes, for tests/unit/registry_method_reads.st.

    py_rc6_registry_reads.py ROOT OUT

ROOT holds rc6's tests/ and docs/ (the extraction recipe: git archive of the pinned rc6 commit). Run with the rc6
venv's Python, PYTHONPATH holding PYTHONPATH_RC6, ROOT and tests/interop/rc6_computed_modules.

Case "method" (finding L275 of the phase-final review): the space rc6's
test_an_expression_over_a_field_a_migration_retyped_is_judged_by_the_kind_in_force builds (acme_sales,
acme_float_field, the change_type migration of acme.sales.Customer.surface to decimal, acme_half_surface, and Bob
with surface 9), plus the module acme_half_method (rc6_computed_modules/acme_half_method.py), installed last. Over
a transaction at the last version, rc6's semantic session reads Bob's version: ``half`` and ``surface`` through
Operations.attribute (inside reading(), the migrated-names hook installed), and the methods ``half_of`` and
``surface_of`` called on the version (the method found inside reading(), its body run after reading() exits).

Case "bound": see bound_case below; its space is OUT/bound and its cells OUT/bound_cells.json.
Case "vt": see vt_case below; its space is OUT/vt.
Case "alias": see alias_case below; its space is OUT/alias and its cells OUT/alias_cells.json.

It writes OUT/space (the space), OUT/cells.json ({"bob": cell name}) and OUT/answers.jsonl, one line per read:
{"case", "read", "answer"} with the answer {"repr": repr(value), "type": type name} or {"error": class name, "text":
str(error)}. The lines are in a fixed order, so the file is pinned by line count and SHA-256 by its test.
"""
import json
import os
import sys
from decimal import Decimal

ROOT, OUT = sys.argv[1], sys.argv[2]
sys.path.insert(0, ROOT)

from proto_db.semantic import semantic  # noqa: E402
from proto_db.storage.file import FileStorage  # noqa: E402
from proto_db.transactions import ObjectSpace  # noqa: E402
from tests.unit.semantic_modules import MAPPING  # noqa: E402

PERSON = {"agent": "carla"}
CUSTOMER = "acme.sales.Customer"


def answer(thunk):
    try:
        value = thunk()
    except Exception as error:  # noqa: BLE001 -- every outcome is recorded
        return {"error": type(error).__name__, "text": str(error)}
    return {"repr": repr(value), "type": type(value).__name__}


def method_case(lines):
    mapping = dict(MAPPING, acme_half_method="acme_half_method")
    space = ObjectSpace(FileStorage(os.path.join(OUT, "space")), modules_mapping=mapping)
    try:
        db = space.new_database("db")
        db.run(lambda tr: tr.install_module("acme_sales"))
        db.run(lambda tr: tr.install_module("acme_float_field"))
        proposal = db.run(lambda tr: semantic(tr).declare_migration(
            "change_type", "acme.sales.Customer.surface", to={"value_type": "decimal"},
            conversion=["const", Decimal(0)]), attribution=PERSON)
        db.run(lambda tr: semantic(tr).accept(proposal), attribution=PERSON)
        db.run(lambda tr: tr.install_module("acme_half_surface"))

        def create(tr):
            s = semantic(tr)
            company = s.create("acme.core.Company", name="ACME")
            return s.create(CUSTOMER, name="Bob", company=company, credit_limit=Decimal("1000"), surface=Decimal("9"))
        bob = db.run(create)
        db.run(lambda tr: tr.install_module("acme_half_method"))
        with open(os.path.join(OUT, "cells.json"), "w", encoding="utf-8") as f:
            json.dump({"bob": bob.name}, f)
        tr = db.new_transaction()
        try:
            version = semantic(tr).get(bob)
            for read, thunk in (("half", lambda: version.half), ("surface", lambda: version.surface),
                                ("half_of", lambda: version.half_of()),
                                ("surface_of", lambda: version.surface_of())):
                lines.append({"case": "method", "read": read, "answer": answer(thunk)})
        finally:
            tr.abort()
    finally:
        space.close()


def bound_case(lines):
    """Case "bound" (finding L214): the space of rc6's
    test_a_version_bound_before_the_promotion_reads_no_note_on_both_paths (the erp fixture of test_semantic_notes.py
    over a FileStorage, built with that module's own helpers): Pat's note region EMEA, a quote of the opportunity
    whose recipient binds Pat's version, a later note APAC, then region declared and promoted from the note; then
    Pat renamed Pat Roe and a second quote binding that version; then erp.Person.company renamed organisation
    (a rename migration in force over every stored Person). Over a fresh transaction: the first quote's bound
    recipient read twice, each through a get of the opportunity and its quotes (rc6's ``==`` and ``hash`` of the two
    reads, its session memoizing a conversion, and the region each reads); the two quotes' recipients compared and
    named; each compared with Pat's version read now; and the opportunity's own version read twice."""
    import tests.unit.test_semantic_notes as notes
    shared = os.path.join(ROOT, "examples", "tutorial")
    if shared not in sys.path:
        sys.path.insert(0, shared)
    space = ObjectSpace(FileStorage(os.path.join(OUT, "bound")))
    try:
        db = space.new_database("erp")
        db.run(lambda tr: tr.install_module("erp_model"))

        def load(tr):
            s = semantic(tr)
            ann_ = s.create("erp.User", login="ann", name="Ann Lee")
            pat = s.create("erp.Person", name="Pat Doe", company="Globex")
            opp = s.create("erp.Opportunity", number=1, title="t", amount=Decimal("1"), owner=ann_, contact=pat)
            return opp, pat
        opp, pat = db.run(load)
        db.run(lambda tr: semantic(tr).note(pat, "region", "EMEA"))
        db.run(lambda tr: semantic(tr).relate("erp.Quote", opportunity=opp, recipient=pat, amount=Decimal("1")))
        db.run(lambda tr: semantic(tr).note(pat, "region", "APAC"))
        notes._declare_and_promote_region(db)
        db.run(lambda tr: semantic(tr).update(pat, name="Pat Roe"))
        db.run(lambda tr: semantic(tr).relate("erp.Quote", opportunity=opp, recipient=pat, amount=Decimal("2")))
        from tests.support.semantic_statements import renamed
        renamed(db, "erp.Person.company", "organisation")
        with open(os.path.join(OUT, "bound_cells.json"), "w", encoding="utf-8") as f:
            json.dump({"opp": opp.name}, f)
        tr = db.new_transaction()
        try:
            s = semantic(tr)
            first = next(iter(s.get(opp).quotes)).recipient
            second = next(iter(s.get(opp).quotes)).recipient
            lines.append({"case": "bound", "read": "recipient twice: ==, hash ==, regions",
                          "answer": answer(lambda: [first == second, hash(first) == hash(second),
                                                    first.region, second.region])})
            again = next(iter(s.get(opp).quotes)).recipient
            lines.append({"case": "bound", "read": "recipient read again after the rename: ==, organisation",
                          "answer": answer(lambda: [first == again, again.organisation])})
            quotes = list(s.get(opp).quotes)
            lines.append({"case": "bound", "read": "the two quotes' recipients: ==, names",
                          "answer": answer(lambda: [quotes[0].recipient == quotes[1].recipient,
                                                    quotes[0].recipient.name, quotes[1].recipient.name])})
            lines.append({"case": "bound", "read": "each recipient == Pat read now",
                          "answer": answer(lambda: [quotes[0].recipient == s.get(pat),
                                                    quotes[1].recipient == s.get(pat)])})
            lines.append({"case": "bound", "read": "opportunity twice: ==, hash ==",
                          "answer": answer(lambda: [s.get(opp) == s.get(opp), hash(s.get(opp)) == hash(s.get(opp))])})
        finally:
            tr.abort()
    finally:
        space.close()


VT_DATES = (None, "2026-07-01", "2026-10-01")


def vt_case(lines):
    """Case "vt" (findings L131 and L150): acme_vt and acme_vt_holder installed; a price list L, a product, two
    prices of it on L (97 from 2026-01-01, 100 from 2026-09-01, both open-ended) and a holder H of L. Over a
    transaction at the last version, rc6's semantic session answers a query over the holders' extent selecting
    the registry computed ``list_total`` (``list.price_total``, the maintained aggregate rc6 recomputes under the
    query's periods), the path ``list.price_total`` and the aggregate on the list itself, with no valid_at and at
    each date of VT_DATES; then the same query selecting ``nosuch``, a name nothing declares, at 2026-07-01. The
    answers' rows only (each a list of maps, keys sorted) or the refusal."""
    import datetime
    mapping = dict(MAPPING, acme_vt_holder="acme_vt_holder")
    space = ObjectSpace(FileStorage(os.path.join(OUT, "vt")), modules_mapping=mapping)
    try:
        db = space.new_database("db")
        db.run(lambda tr: tr.install_module("acme_vt"))
        db.run(lambda tr: tr.install_module("acme_vt_holder"))

        def load(tr):
            s = semantic(tr)
            price_list = s.create("acme.vt.PriceList", name="L")
            product = s.create("acme.vt.Product", name="P")
            s.relate("acme.vt.Price", pricelist=price_list, product=product, price=97,
                     starts=datetime.date(2026, 1, 1))
            return price_list, product
        price_list, product = db.run(load)
        product2 = db.run(lambda tr: semantic(tr).create("acme.vt.Product", name="Q"))
        db.run(lambda tr: semantic(tr).relate("acme.vt.Price", pricelist=price_list, product=product2, price=100,
                                              starts=datetime.date(2026, 9, 1)))
        db.run(lambda tr: semantic(tr).create("acme.vt.Holder", name="H", list=price_list))
        tr = db.new_transaction()
        try:
            s = semantic(tr)

            def rows(select, when):
                tree = {"from": ["extent", "acme.vt.Holder"], "select": select}
                if when is not None:
                    tree["valid_at"] = datetime.date.fromisoformat(when)
                return [dict(sorted(row.items())) for row in s.query(tree)["rows"]]
            for when in VT_DATES:
                lines.append({"case": "vt", "read": "list_total, list.price_total at %s" % when,
                              "answer": answer(lambda: rows(["list_total", "list.price_total"], when))})
            lines.append({"case": "vt", "read": "nosuch at 2026-07-01",
                          "answer": answer(lambda: rows(["nosuch"], "2026-07-01"))})
        finally:
            tr.abort()
    finally:
        space.close()


def alias_case(lines):
    """Case "alias" (finding L274): erp_model and acme_org_reader installed; Pat (company Globex) and Lee (no
    company) created; then erp.Person.company renamed organisation (tests/support/semantic_statements.renamed).
    Over a fresh transaction, each person's ``org_label`` (a registry computed attribute reading ``company``, now an
    alias whose storage key Lee's record does not hold), ``company`` and ``organisation``."""
    from tests.support.semantic_statements import renamed
    shared = os.path.join(ROOT, "examples", "tutorial")
    if shared not in sys.path:
        sys.path.insert(0, shared)
    space = ObjectSpace(FileStorage(os.path.join(OUT, "alias")),
                        modules_mapping={"acme_org_reader": "acme_org_reader"})
    try:
        db = space.new_database("erp")
        db.run(lambda tr: tr.install_module("erp_model"))
        db.run(lambda tr: tr.install_module("acme_org_reader"))

        def load(tr):
            s = semantic(tr)
            return s.create("erp.Person", name="Pat Doe", company="Globex"), s.create("erp.Person", name="Lee Roe")
        pat, lee = db.run(load)
        renamed(db, "erp.Person.company", "organisation")
        with open(os.path.join(OUT, "alias_cells.json"), "w", encoding="utf-8") as f:
            json.dump({"pat": pat.name, "lee": lee.name}, f)
        tr = db.new_transaction()
        try:
            s = semantic(tr)
            for who, handle in (("pat", pat), ("lee", lee)):
                for name in ("org_label", "company", "organisation"):
                    lines.append({"case": "alias", "read": "%s %s" % (who, name),
                                  "answer": answer(lambda: getattr(s.get(handle), name))})
        finally:
            tr.abort()
    finally:
        space.close()


def main():
    lines = []
    method_case(lines)
    bound_case(lines)
    vt_case(lines)
    alias_case(lines)
    with open(os.path.join(OUT, "answers.jsonl"), "w", encoding="utf-8") as f:
        f.write("".join(json.dumps(line, sort_keys=True) + "\n" for line in lines))
    print(f"recorded {len(lines)} registry reads")


main()
