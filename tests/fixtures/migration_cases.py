"""Generator of tests/fixtures/migration_cases.json (phase 5, Task 15): each case transcribes one rc6 test.

Run through tests/fixtures/record_migration_cases.sh, which writes the cases into a new directory, compares them with
the committed fixture byte for byte and checks the pinned count and SHA-256 (decision P5-3). Usage:
python3 migration_cases.py <out.json>. Pure Python, no proto_db: the cases are data; the rc6 half runs them
(tests/interop/py_rc6_entity_writes.py) and protoBaseST the other (tests/unit/_entitycases.st)."""
import json, sys

ANN = {"agent": "ann"}
ITEM = "acme.inv.Item"
CASES = []


def begin(attribution=ANN, tx=None):
    step = {"op": "begin", "attribution": attribution}
    if tx:
        step["tx"] = tx
    return step


def commit(tx=None):
    return {"op": "commit", **({"tx": tx} if tx else {})}


def items_seed():
    """rc6 test_semantic_migrations.py's fixture items: acme_qty installed, two items held by one bin."""
    return [{"op": "install", "module": "acme_qty"}, commit(),
            {"op": "create", "type": ITEM, "with": [["qty", 3], ["label", "first"], ["code", "X-1"], ["weight", 10]],
             "label": "i0"},
            {"op": "create", "type": ITEM, "with": [["qty", 5], ["label", "second"], ["code", "X-2"], ["weight", 2000]],
             "label": "i1"},
            {"op": "create", "type": "acme.inv.Bin", "with": [["name", "A1"]], "label": "bin"},
            {"op": "link", "source": "bin", "role": "items", "target": "i0"},
            {"op": "link", "source": "bin", "role": "items", "target": "i1"},
            commit()]


def declared(migration, subject, label, refused=False, **kw):
    """rc6 _declared: declare in one commit, accept in a second (attribution ann); a declaration the case expects
    refused is the first commit alone."""
    first = [begin(), {"op": "declare-migration", "migration": migration, "subject": subject,
                       "label": label + "_p", **kw}, commit()]
    if refused:
        return first
    return first + [begin(), {"op": "accept", "id": label + "_p", "label": label}, commit()]


def renamed(subject, new, label, refused=False):
    return declared("rename", subject, label, refused=refused, to={"name": new})


def accepted(kind, subject, value, label, refused=False):
    first = [begin(), {"op": "propose", "kind": kind, "subject": subject, "value": value, "label": label + "_p"},
             commit()]
    if refused:
        return first
    return first + [begin(), {"op": "accept", "id": label + "_p", "label": label}, commit()]


def backfill(label):
    """rc6 complete: migrations.backfill(db, id, attribution=ann), then a fresh transaction (db.run)."""
    return [{"op": "backfill", "id": label, "attribution": ANN}, begin(None)]


def case(group, name, steps, module="acme_sales", source="kit:acme_sales", database="db", **extra):
    CASES.append({"group": group, "name": name, "database": database, "module": module, "source": source,
                  **extra, "steps": steps})


QTY = ["kit:acme_sales", "acme_qty"]

# === task15_migrations: test_semantic_migrations.py ===============================================================
G = "task15_migrations"
case(G, "an_alias_is_written_until_complete_then_refused", items_seed() + renamed(f"{ITEM}.label", "title", "m")
     + [{"op": "update", "target": "i0", "with": [["label", "again"]]}, commit(),
        {"op": "read", "target": "i0", "attr": "title"}]
     + backfill("m")
     + [{"op": "update", "target": "i0", "with": [["label", "refused"]]}, commit(),
        {"op": "read", "target": "i0", "attr": "label"}], source=QTY)
case(G, "a_renamed_name_is_never_reused", items_seed() + renamed(f"{ITEM}.label", "title", "m")
     + accepted("defined_concept", f"{ITEM}.label", ["const", True], "c", refused=True)
     + renamed(f"{ITEM}.qty", "label", "m2", refused=True) + renamed(f"{ITEM}.qty", "title", "m3", refused=True),
     source=QTY)
case(G, "retiring_an_element_the_catalog_reads_is_refused", items_seed()
     + [begin(), {"op": "declare-migration", "migration": "retire", "subject": f"{ITEM}.weight"}, commit()],
     source=QTY)
case(G, "a_reclassification_is_not_a_migration_statement", items_seed()
     + [begin(), {"op": "declare-migration", "migration": "reclassify", "subject": ITEM}, commit()], source=QTY)
case(G, "a_migration_is_never_retracted", items_seed() + renamed(f"{ITEM}.label", "title", "m")
     + [begin(), {"op": "retract", "id": "m", "reason": "changed my mind"}, commit()], source=QTY)
case(G, "a_replacement_changes_the_state_only", items_seed() + renamed(f"{ITEM}.label", "title", "m")
     + [begin(), {"op": "replace-migration", "id": "m", "set": {"to": {"name": "caption"}}, "reason": "another name"},
        commit()], source=QTY)
case(G, "a_conversion_reads_the_stored_record_only", items_seed()
     + [begin(), {"op": "declare-migration", "migration": "change_type", "subject": f"{ITEM}.qty",
                  "to": {"value_type": "decimal"},
                  "conversion": ["*", ["attr", "qty"], ["sum", "items", ["attr", "qty"]]]}, commit()], source=QTY)
case(G, "an_update_after_a_migration_writes_the_converted_shape", items_seed()
     + renamed(f"{ITEM}.label", "title", "m")
     + [{"op": "update", "target": "i0", "with": [["qty", 4]]}, commit(),
        {"op": "stored", "target": "i0", "attr": "title"}, {"op": "stored", "target": "i0", "attr": "label"}],
     source=QTY)
case(G, "a_retired_element_is_refused_like_an_undeclared_name", items_seed()
     + declared("retire", f"{ITEM}.label", "r")
     + [{"op": "read", "target": "i0", "attr": "label"},
        {"op": "query", "from": ["via", "bin", "items"], "select": ["label"]},
        {"op": "update", "target": "i0", "with": [["label", "refused"]]}, commit()]
     + renamed(f"{ITEM}.qty", "label", "m2", refused=True), source=QTY)

# === task15_backfill: test_semantic_backfill.py ===================================================================
MIG = ["kit:acme_sales", "acme_qty", "acme_migrate"]


def mig_seed():
    """rc6 test_semantic_backfill.py's db: acme_sales, acme_qty and acme_migrate installed, one commit each."""
    return [{"op": "install", "module": "acme_qty"}, commit(), {"op": "install", "module": "acme_migrate"}, commit()]


def cells_seed():
    """rc6 test_agent_operations.py _load, the entities these cases read: a company, two customers, two products."""
    return [{"op": "create", "type": "acme.core.Company", "with": [["name", "ACME"]], "label": "company"},
            {"op": "create", "type": "acme.sales.Customer", "label": "bob",
             "with": [["name", "Bob"], ["credit_limit", {"decimal": "1000"}], ["company", {"ref": "company"}]]},
            {"op": "create", "type": "acme.sales.Customer", "label": "ann",
             "with": [["name", "Ann"], ["credit_limit", {"decimal": "100"}], ["company", {"ref": "company"}]]},
            {"op": "create", "type": "acme.catalog.Product", "label": "widget",
             "with": [["name", "widget"], ["list_price", {"decimal": "10"}], ["company", {"ref": "company"}]]},
            {"op": "create", "type": "acme.catalog.Product", "label": "gadget",
             "with": [["name", "gadget"], ["list_price", {"decimal": "25"}], ["company", {"ref": "company"}]]},
            commit()]


def two_items():
    return [{"op": "create", "type": ITEM, "with": [["qty", 3], ["label", "first"]], "label": "i0"},
            {"op": "create", "type": ITEM, "with": [["qty", 5], ["label", "second"]], "label": "i1"}, commit()]


def many_items():
    return [{"op": "create", "type": ITEM, "with": [["qty", i], ["label", f"item {i}"]], "label": f"n{i}"}
            for i in range(20)] + [commit()]


def stored_all(attr, labels):
    return [{"op": "stored", "target": label, "attr": attr} for label in labels]


B = "task15_backfill"
N = [f"n{i}" for i in range(20)]
case(B, "an_interrupted_backfill_resumes_and_converges", mig_seed() + many_items()
     + renamed(f"{ITEM}.label", "title", "m")
     + [{"op": "backfill", "id": "m", "attribution": ANN, "batch": 5, "interrupt_after": 1}, begin(None),
        {"op": "migration-state", "id": "m"}, {"op": "stored-count", "targets": N, "attr": "label"},
        {"op": "backfill", "id": "m", "attribution": ANN, "batch": 5}, begin(None),
        {"op": "stored-count", "targets": N, "attr": "label"}], source=MIG)
case(B, "a_backfill_is_idempotent", mig_seed() + two_items() + renamed(f"{ITEM}.label", "title", "m")
     + backfill("m") + [{"op": "history-version", "at": 0}] + backfill("m") + [{"op": "history-version", "at": 0}],
     source=MIG)
case(B, "a_backfill_on_behalf_of_someone_is_refused", mig_seed() + many_items()
     + renamed(f"{ITEM}.label", "title", "m")
     + [{"op": "backfill", "id": "m", "attribution": {"agent": "bot", "on_behalf_of": "ann"}, "batch": 5}, begin(None)]
     + stored_all("label", N), source=MIG)
case(B, "a_backfill_batch_conflicts_with_a_concurrent_change_and_retries", mig_seed() + many_items()
     + renamed(f"{ITEM}.label", "title", "m")
     + [{"op": "backfill", "id": "m", "attribution": ANN, "batch": 20,
         "concurrent_update": {"target": "n0", "with": [["title", "concurrent"]]}}, begin(None),
        {"op": "read", "target": "n0", "attr": "title"}], source=MIG)
case(B, "a_backfill_batch_records_its_reads", mig_seed() + two_items() + renamed(f"{ITEM}.label", "title", "m")
     + [begin(ANN, tx="b"), {"op": "backfill-batch", "tx": "b", "id": "m", "batch": 10, "alike": ["i0", "i1"]},
        begin(None, tx="o"), {"op": "update", "tx": "o", "target": "i0", "with": [["title", "changed"]]}, commit("o"),
        commit("b"), begin(None), {"op": "read", "target": "i0", "attr": "title"}], source=MIG)
case(B, "a_migration_is_complete_only_when_nothing_is_left_to_convert", mig_seed() + two_items()
     + renamed(f"{ITEM}.label", "title", "m")
     + [begin(), {"op": "replace-migration", "id": "m", "set": {"state": "complete"}, "reason": "claimed complete"},
        commit(), begin(None), {"op": "update", "target": "i0", "with": [["qty", 1]]},
        {"op": "update", "target": "i1", "with": [["qty", 1]]}, commit(),
        begin(), {"op": "replace-migration", "id": "m", "set": {"state": "complete"}, "reason": "claimed complete"},
        commit(), {"op": "migration-state", "id": "m"}], source=MIG)
case(B, "a_snapshot_before_the_backfill_still_reads_the_old_shape", mig_seed() + two_items()
     + renamed(f"{ITEM}.label", "title", "m") + [{"op": "mark-version", "label": "before"}] + backfill("m")
     + [{"op": "stored-at", "mark": "before", "target": "i0", "attr": "label"},
        {"op": "read-at", "mark": "before", "target": "i0", "attr": "title"}], source=MIG)
case(B, "a_dry_run_writes_nothing", mig_seed() + two_items()
     + [begin(None), {"op": "declare-migration", "migration": "rename", "subject": f"{ITEM}.label",
                      "to": {"name": "title"}, "label": "m_p"}, commit(),
        {"op": "history-version", "at": 0}, {"op": "dry-run", "id": "m_p", "sort": True}, {"op": "history-version", "at": 0}],
     source=MIG)
case(B, "a_dry_run_reports_the_failures", mig_seed() + two_items()
     + [begin(None), {"op": "declare-migration", "migration": "change_type", "subject": f"{ITEM}.qty",
                      "to": {"value_type": "decimal"}, "conversion": ["const", "many"], "label": "m_p"}, commit(),
        {"op": "dry-run", "id": "m_p", "sample": 1, "sort": True}], source=MIG)


def retyped_to_text(conversion, label):
    return [begin(None), {"op": "declare-migration", "migration": "change_type", "subject": f"{ITEM}.qty",
                          "to": {"value_type": "str"}, "conversion": conversion, "label": label}, commit()]


case(B, "a_migration_whose_conversion_fails_is_not_accepted", mig_seed() + two_items()
     + retyped_to_text(["attr", "qty"], "m_p") + [{"op": "dry-run", "id": "m_p", "sort": True}, {"op": "history-version", "at": 0},
                                                 begin(), {"op": "accept", "id": "m_p", "alike": ["i0", "i1"]},
                                                 commit(),
                                                 {"op": "history-version", "at": 0}, begin(None),
                                                 {"op": "read", "target": "i0", "attr": "qty"},
                                                 {"op": "read", "target": "i1", "attr": "qty"}], source=MIG)
case(B, "a_migration_whose_conversion_converts_every_record_is_accepted", mig_seed() + two_items()
     + retyped_to_text(["const", "many"], "m_p") + [begin(), {"op": "accept", "id": "m_p"}, commit(), begin(None),
                                                   {"op": "read", "target": "i0", "attr": "qty"}], source=MIG)
case(B, "a_record_written_before_the_acceptance_conflicts_it", mig_seed() + two_items()
     + retyped_to_text(["const", "many"], "m_p")
     + [begin(ANN, tx="a"), {"op": "accept", "tx": "a", "id": "m_p"}, begin(None, tx="o"),
        {"op": "create", "tx": "o", "type": ITEM, "with": [["qty", 7], ["label", "late"]], "label": "late"},
        commit("o"), commit("a")], source=MIG)
case(B, "an_earlier_failing_migration_does_not_block_a_later_one", mig_seed() + two_items()
     + [begin(None), {"op": "declare-migration", "migration": "change_type", "subject": f"{ITEM}.qty",
                      "to": {"value_type": "decimal"}, "conversion": ["+", ["attr", "qty"], ["const", 0]],
                      "label": "d_p"}, commit(), begin(), {"op": "accept", "id": "d_p"}, commit(), begin(None),
        {"op": "engine-with", "target": "i0", "with": [["qty", "abc"]]}, commit(), begin(None),
        {"op": "read", "target": "i0", "attr": "qty"}]
     + retyped_to_text(["const", "many"], "l_p") + [begin(), {"op": "accept", "id": "l_p"}, commit(), begin(None),
                                                   {"op": "read", "target": "i1", "attr": "qty"}], source=MIG)
case(B, "a_dry_run_as_of_an_earlier_version", mig_seed() + two_items()
     + [{"op": "mark-version", "label": "before"}, begin(None),
        {"op": "create", "type": ITEM, "with": [["qty", 9], ["label", "later"]]}, commit(),
        begin(None), {"op": "declare-migration", "migration": "rename", "subject": f"{ITEM}.label",
                      "to": {"name": "title"}, "label": "m_p"}, commit(),
        {"op": "dry-run", "id": "m_p", "sort": True}, {"op": "dry-run", "id": "m_p", "mark": "before", "sort": True}], source=MIG)


def owner_items():
    return [{"op": "create", "type": ITEM, "with": [["qty", 1], ["owner_name", {"name_of": "bob"}]], "label": "o0",
             "cells": True},
            {"op": "create", "type": ITEM, "with": [["qty", 1], ["owner_name", {"name_of": "ann"}]], "label": "o1",
             "cells": True}, commit()]


OWNER = {"name": "owner", "target": "acme.sales.Customer"}
case(B, "attribute_to_role_links_the_target", mig_seed() + cells_seed() + owner_items()
     + declared("attribute_to_role", f"{ITEM}.owner_name", "r", to=OWNER, conversion=["attr", "owner_name"])
     + [begin(None), {"op": "read", "target": "o0", "attr": "owner"}, {"op": "stored", "target": "o0", "attr": "owner_name", "named": True},
        {"op": "read", "target": "o0", "attr": "owner_name"}], source=MIG)
case(B, "attribute_to_role_refuses_a_target_of_another_type", mig_seed() + cells_seed()
     + [{"op": "create", "type": ITEM, "with": [["qty", 1], ["owner_name", {"name_of": "widget"}]], "label": "w0",
         "cells": True}, commit()]
     + declared("attribute_to_role", f"{ITEM}.owner_name", "r", to=OWNER, conversion=["attr", "owner_name"])
     + [begin(None), {"op": "engine-with", "target": "w0", "with": [["owner_name", None]]}, commit()]
     + declared("attribute_to_role", f"{ITEM}.owner_name", "r2", to=OWNER, conversion=["attr", "owner_name"])
     + [begin(None), {"op": "engine-with", "target": "w0", "with": [["owner_name", {"name_of": "widget"}]],
                      "cells": True}, commit(),
        begin(None), {"op": "read", "target": "w0", "attr": "owner"}], source=MIG)
case(B, "attribute_to_role_backfills_and_links_after", mig_seed() + cells_seed() + owner_items()
     + declared("attribute_to_role", f"{ITEM}.owner_name", "r", to=OWNER, conversion=["attr", "owner_name"])
     + backfill("r") + [{"op": "stored", "target": "o0", "attr": "owner"},
                        {"op": "stored", "target": "o0", "attr": "owner_name"},
                        {"op": "create", "type": ITEM, "with": [["qty", 2]], "label": "fresh"}, commit(),
                        {"op": "link", "source": "fresh", "role": "owner", "target": "ann"}, commit(),
                        begin(None), {"op": "read", "target": "fresh", "attr": "owner"}], source=MIG)

LIKING = {"relationship": "acme.sales.Liking", "role": "customer", "member": "target"}


def liked():
    return [{"op": "link", "source": "bob", "role": "liked", "target": "widget"},
            {"op": "link", "source": "bob", "role": "liked", "target": "gadget"}, commit()]


case(B, "relation_to_relationship_reads_transient_atoms", mig_seed() + cells_seed() + liked()
     + declared("relation_to_relationship", "acme.sales.Customer.liked", "r", to=LIKING,
                conversion={"since": ["const", "2026-11-30"]})
     + [begin(None), {"op": "read", "target": "bob", "attr": "liked", "each": "since"},
        {"op": "read", "target": "bob", "attr": "liked", "each": "target"},
        {"op": "stored", "target": "bob", "attr": "liked"}], source=MIG)
case(B, "relation_to_relationship_backfills_atoms_and_relates_after", mig_seed() + cells_seed() + liked()
     + declared("relation_to_relationship", "acme.sales.Customer.liked", "r", to=LIKING,
                conversion={"since": ["const", "2026-11-30"]})
     + backfill("r") + [{"op": "entries", "target": "bob", "end": "liked"},
                        {"op": "relate", "type": "acme.sales.Liking",
                         "with": [["customer", {"ref": "ann"}], ["target", {"ref": "widget"}], ["since", "2026-12-01"]]},
                        commit(), begin(None), {"op": "read", "target": "ann", "attr": "liked", "each": "since"},
                        {"op": "read", "target": "ann", "attr": "liked", "each": "target"}], source=MIG)
case(B, "relation_to_relationship_conversion_reads_constants_only", mig_seed() + cells_seed()
     + [begin(), {"op": "declare-migration", "migration": "relation_to_relationship",
                  "subject": "acme.sales.Customer.liked", "to": LIKING, "conversion": {"since": ["attr", "name"]}},
        commit()], source=MIG)
case(B, "relax_makes_a_required_field_optional", mig_seed() + cells_seed()
     + [{"op": "create", "type": "acme.catalog.Product",
         "with": [["list_price", {"decimal": "1"}], ["company", {"ref": "company"}]]}, commit()]
     + declared("relax", "acme.catalog.Product.name", "r", to={"required": False})
     + [begin(None), {"op": "create", "type": "acme.catalog.Product",
                      "with": [["list_price", {"decimal": "1"}], ["company", {"ref": "company"}]], "label": "p"},
        commit()], source=MIG)
case(B, "relax_never_tightens", mig_seed() + cells_seed()
     + [begin(), {"op": "declare-migration", "migration": "relax", "subject": f"{ITEM}.label",
                  "to": {"required": True}}, commit()], source=MIG)


# === task15_promotion: test_semantic_promotion.py ================================================================
PROMO = ["kit:acme_sales", "acme_rules"]
RULE = "acme.catalog.Product.positive_price"
PRICE = "acme.catalog.Product.list_price"
AGENT = {"agent": "claude", "on_behalf_of": "ann"}
LEVEL = {"op": "constraint", "type": "acme.catalog.Product", "name": "positive_price"}


def rules_seed():
    return [{"op": "install", "module": "acme_rules"}, commit()]


def zero_priced(n, prefix="z"):
    return [begin(None)] + [{"op": "create", "type": "acme.catalog.Product", "label": f"{prefix}{i}",
                             "with": [["name", f"free {i}"], ["list_price", {"decimal": "0"}],
                                      ["company", {"ref": "company"}]]} for i in range(n)] + [commit()]


def promote(subject=RULE, attribution=ANN, reason="clean", tx="p", label=None):
    step = {"op": "promote", "subject": subject, "reason": reason, "tx": tx}
    if label:
        step["label"] = label
    return [begin(attribution, tx=tx), step, commit(tx)]


def exception_accepted(target, label="x"):
    return [begin(None), {"op": "propose", "kind": "rule_exception", "subject": RULE,
                          "value": [{"name_of": target}, "legacy"], "cells": True, "label": f"{label}_p"}, commit(),
            begin(), {"op": "accept", "id": f"{label}_p", "label": label}, commit()]


def tighten_proposed(label="t_p"):
    return [begin(AGENT), {"op": "declare-migration", "migration": "tighten", "subject": RULE,
                           "to": {"enforced": True}, "label": label}, commit()]


P = "task15_promotion"
base = lambda: rules_seed() + cells_seed()
case(P, "promotion_is_refused_while_a_violation_exists", base() + zero_priced(1) + promote(), source=PROMO)
case(P, "promotion_is_refused_while_an_exception_is_in_force", base() + exception_accepted("widget") + promote(),
     source=PROMO)
case(P, "after_promotion_the_rule_refuses_commits", base() + promote()
     + [begin(None), {"op": "update", "target": "widget", "with": [["list_price", {"decimal": "0"}]]}, commit()],
     source=PROMO)
case(P, "promotion_writes_a_proposal_and_its_acceptance", rules_seed() + promote()
     + [begin(None), {"op": "statements", "kind": "migration"}], source=PROMO)
case(P, "the_promoted_rule_is_structural_with_no_level", base() + promote()
     + [begin(None), LEVEL, {"op": "statements", "kind": "migration"}], source=PROMO)
case(P, "the_promotion_stores_its_audit_report_in_the_same_commit", base() + [{"op": "history-version", "at": 0}]
     + promote() + [begin(None), {"op": "reports"}, {"op": "history-version", "at": 0}], source=PROMO)
case(P, "a_structural_rule_admits_no_exception_after_promotion", base() + promote()
     + [begin(None), {"op": "propose", "kind": "rule_exception", "subject": RULE,
                      "value": [{"name_of": "widget"}, "legacy"], "cells": True}, commit()], source=PROMO)
case(P, "a_structural_rule_is_not_promoted_again", base() + promote() + promote(), source=PROMO)
case(P, "an_agent_cannot_promote", base() + promote(attribution=AGENT)
     + [begin(None), {"op": "statements", "kind": "migration"}], source=PROMO)
case(P, "accepting_a_declared_tighten_runs_the_audit", base() + tighten_proposed() + zero_priced(1)
     + [begin(), {"op": "accept", "id": "t_p"}, commit(), begin(None), LEVEL], source=PROMO)
case(P, "an_agent_proposes_a_tighten_and_a_person_accepts_it", base() + tighten_proposed()
     + [begin(), {"op": "accept", "id": "t_p"}, commit(), begin(None), LEVEL, {"op": "reports"}], source=PROMO)
case(P, "a_tighten_only_tightens", base()
     + [begin(), {"op": "declare-migration", "migration": "tighten", "subject": "acme.catalog.Product.name",
                  "to": {"required": True}}, commit(),
        begin(), {"op": "declare-migration", "migration": "tighten", "subject": RULE, "to": {"enforced": False}},
        commit()], source=PROMO)
case(P, "retracting_the_only_exception_and_promoting_in_one_transaction_is_refused", base() + zero_priced(1)
     + exception_accepted("z0")
     + [begin(), {"op": "retract", "id": "x", "reason": "cleanup"}, {"op": "promote", "subject": RULE,
                                                                       "reason": "clean"}, commit(),
        begin(None), LEVEL, {"op": "stored", "target": "z0", "attr": "list_price"}], source=PROMO)
case(P, "accepting_a_tighten_while_retracting_the_only_exception_is_refused", base() + zero_priced(1)
     + exception_accepted("z0") + tighten_proposed()
     + [begin(), {"op": "retract", "id": "x", "reason": "cleanup"}, {"op": "accept", "id": "t_p"}, commit(),
        begin(None), LEVEL], source=PROMO)
case(P, "an_exempted_entity_that_conforms_still_blocks_promotion_until_the_exception_is_retracted", base()
     + exception_accepted("widget") + [begin(), {"op": "retract", "id": "x", "reason": "resolved"}, commit()]
     + promote() + [begin(None), LEVEL], source=PROMO)
case(P, "a_violation_written_by_the_promoting_transaction_is_refused_at_commit", base()
     + [begin(), {"op": "update", "target": "gadget", "with": [["list_price", {"decimal": "0"}]]},
        {"op": "promote", "subject": RULE, "reason": "clean"}, commit(), begin(None), LEVEL], source=PROMO)
case(P, "a_violation_written_after_the_promotion_in_the_same_transaction_is_refused", base()
     + [begin(), {"op": "promote", "subject": RULE, "reason": "clean"},
        {"op": "update", "target": "gadget", "with": [["list_price", {"decimal": "0"}]]}], source=PROMO)
case(P, "a_promoted_rule_over_a_renamed_field_refuses_commits", base() + renamed(PRICE, "price", "m")
     + [begin(None), {"op": "update", "target": "widget", "with": [["price", {"decimal": "11"}]]}, commit()]
     + promote() + [begin(None), {"op": "update", "target": "widget", "with": [["price", {"decimal": "0"}]]},
                    commit()], source=PROMO)
case(P, "promotion_needs_a_reason", base() + promote(reason=""), source=PROMO)
case(P, "an_unknown_rule_is_not_promoted", base() + promote("acme.catalog.Product.no_such_rule"), source=PROMO)
case(P, "a_field_promotion_is_refused_while_an_entity_lacks_it", base()
     + [begin(None), {"op": "create", "type": "acme.catalog.Product",
                      "with": [["name", "unpriced"], ["company", {"ref": "company"}]]}, commit()]
     + promote(PRICE), source=PROMO)
case(P, "a_field_promotion_makes_the_field_required", base() + promote(PRICE)
     + [begin(None), {"op": "create", "type": "acme.catalog.Product",
                      "with": [["name", "unpriced"], ["company", {"ref": "company"}]]}, commit(),
        begin(None), {"op": "create", "type": "acme.catalog.Product",
                      "with": [["name", "priced"], ["list_price", {"decimal": "1"}], ["company", {"ref": "company"}]]},
        commit(), begin(None), {"op": "statements", "kind": "migration", "status": "accepted"}], source=PROMO)
case(P, "a_field_promotion_sees_an_entity_reclassified_from_another_cell_type",
     [begin(None), {"op": "create", "type": "acme.rc.T", "with": [["label", "a"]]}, commit(), begin(None),
      {"op": "create", "type": "acme.rc.U", "with": [["x", 1]], "label": "u"}, commit(), begin(None),
      {"op": "reclassify", "target": "u", "type": "acme.rc.S"}, commit()] + promote("acme.rc.T.label"),
     module="acme_reclass", source="acme_reclass", database="rc")
case(P, "a_field_written_without_value_by_the_promoting_transaction_is_refused_at_commit", base()
     + [begin(), {"op": "create", "type": "acme.catalog.Product",
                  "with": [["name", "unpriced"], ["company", {"ref": "company"}]]},
        {"op": "promote", "subject": PRICE, "reason": "clean"}, commit()], source=PROMO)


# === task15_concept_audit: test_semantic_concept_audit.py ========================================================
CUSTOMER = "acme.sales.Customer"
VIP = CUSTOMER + ".vip"
NO_VIP = CUSTOMER + ".no_vip"
CA = "task15_concept_audit"
EXPR = {"op": "attribute", "type": CUSTOMER, "name": "vip", "key": "expression"}
NO_VIP_LEVEL = {"op": "constraint", "type": CUSTOMER, "name": "no_vip"}


def limit_above(amount):
    return [">", ["attr", "credit_limit"], ["const", amount]]


def accepted_statement(kind, subject, value, label):
    return [begin(None), {"op": "propose", "kind": kind, "subject": subject, "value": value, "label": f"{label}_p"},
            commit(), begin(), {"op": "accept", "id": f"{label}_p", "label": label}, commit()]


def extended(type_name, module, elements, label="e"):
    return [begin(), {"op": "extend", "type": type_name, "module": module, "elements": elements,
                      "label": f"{label}_p"}, commit(),
            begin(), {"op": "accept", "id": f"{label}_p", "label": label}, commit()]


def world():
    """rc6 test_semantic_concept_audit.py world: the cells, the concept vip (above 5000) and the audited no_vip."""
    return cells_seed() + accepted_statement("defined_concept", VIP, limit_above(5000), "vip") + extended(
        CUSTOMER, "limits", [{"name": "no_vip", "scope": "entity", "enforced": False, "level": "audited",
                              "meaning": "No customer is a VIP",
                              "expression": {"ast": ["==", ["attr", "vip"], ["const", False]]}}])


def structural():
    return world() + promote(NO_VIP, reason="no VIP customers")


def replace_vip(amount, id_="vip"):
    return [begin(), {"op": "replace", "id": id_, "value": limit_above(amount), "reason": "new threshold"}, commit()]


case(CA, "a_replacement_that_breaks_a_structural_rule_over_stored_data_is_refused", structural() + replace_vip(500)
     + [begin(None), EXPR])
case(CA, "a_replacement_the_stored_data_satisfies_is_accepted_and_the_rule_binds", structural() + replace_vip(2000)
     + [begin(None), EXPR, {"op": "update", "target": "ann", "with": [["credit_limit", {"decimal": "3000"}]]}, commit()])
case(CA, "fixing_the_violators_then_replacing_is_accepted", structural()
     + [begin(None), {"op": "update", "target": "bob", "with": [["credit_limit", {"decimal": "400"}]]}, commit()]
     + replace_vip(500) + [begin(None), EXPR])
case(CA, "retracting_a_concept_a_structural_rule_reads_is_refused", structural()
     + [begin(), {"op": "retract", "id": "vip", "reason": "unused"}, commit(), begin(None), EXPR])
case(CA, "accepting_a_conflicting_concept_a_structural_rule_reads_is_refused", structural()
     + [begin(), {"op": "propose", "kind": "defined_concept", "subject": VIP, "value": limit_above(9000),
                  "label": "c_p"}, commit(), begin(), {"op": "accept", "id": "c_p"}, commit(), begin(None), EXPR])
case(CA, "a_replacement_over_an_operational_rule_is_accepted_and_reported", world() + replace_vip(500)
     + [begin(), {"op": "audit", "rule": NO_VIP}, commit()])
case(CA, "a_write_of_the_replacing_transaction_before_the_replacement_is_checked_at_commit", structural()
     + [begin(), {"op": "update", "target": "ann", "with": [["credit_limit", {"decimal": "3000"}]]},
        {"op": "replace", "id": "vip", "value": limit_above(2000), "reason": "new threshold"}, commit(),
        begin(None), EXPR])
case(CA, "a_write_of_the_replacing_transaction_after_the_replacement_is_refused", structural()
     + [begin(), {"op": "replace", "id": "vip", "value": limit_above(2000), "reason": "new threshold"},
        {"op": "update", "target": "ann", "with": [["credit_limit", {"decimal": "3000"}]]}])
case(CA, "a_change_no_structural_rule_reads_runs_no_audit", structural()
     + accepted_statement("definition", VIP, {"en": "A customer with a high credit limit"}, "d")
     + [begin(None), NO_VIP_LEVEL])
for first in (True, False):
    steps = [{"op": "promote", "subject": NO_VIP, "reason": "no VIP customers"},
             {"op": "replace", "id": "vip", "value": limit_above(500), "reason": "new threshold"}]
    case(CA, f"a_promotion_and_a_concept_change_in_one_transaction_are_audited_together_{'promote' if first else 'replace'}_first",
         world() + [begin()] + (steps if first else steps[::-1]) + [commit(), begin(None), EXPR, NO_VIP_LEVEL])
    steps = [{"op": "promote", "subject": NO_VIP, "reason": "no VIP customers"},
             {"op": "replace", "id": "vip", "value": limit_above(2000), "reason": "new threshold"}]
    case(CA, f"a_promotion_and_a_concept_change_that_together_hold_are_accepted_{'promote' if first else 'replace'}_first",
         world() + [begin()] + (steps if first else steps[::-1]) + [commit(), begin(None), EXPR, NO_VIP_LEVEL])
case(CA, "a_replacement_that_fixes_the_concept_lets_a_promotion_through_in_one_transaction", world() + replace_vip(500)
     + [begin(), {"op": "label-statement", "subject": VIP, "kind": "defined_concept", "status": "accepted",
                  "label": "cur", "last": True},
        {"op": "promote", "subject": NO_VIP, "reason": "no VIP customers"},
        {"op": "replace", "id": "cur", "value": limit_above(2000), "reason": "new threshold"}, commit(),
        begin(None), NO_VIP_LEVEL])
case(CA, "retracting_a_concept_any_rule_reads_is_refused_naming_the_rule", world()
     + [begin(), {"op": "retract", "id": "vip", "reason": "unused"}, commit()])
for first in (True, False):
    steps = [{"op": "reclassify", "target": "u", "type": "acme.rc.S"},
             {"op": "promote", "subject": "acme.rc.T.labelled", "reason": "labelled"}]
    case(CA, f"a_violating_entity_reclassified_into_the_type_and_a_promotion_in_one_transaction_are_refused_{'reclassify' if first else 'promote'}_first",
         [begin(None), {"op": "create", "type": "acme.rc.T", "with": [["label", "a"]]}, commit(), begin(None),
          {"op": "create", "type": "acme.rc.U", "with": [["x", 1]], "label": "u"}, commit()]
         + extended("acme.rc.T", "labels", [{"name": "labelled", "scope": "entity", "enforced": False,
                                             "level": "audited", "meaning": "A T has a label",
                                             "expression": {"ast": ["not", ["is_missing", ["attr", "label"]]]}}])
         + [begin()] + (steps if first else steps[::-1]) + [commit(), begin(None),
                                                            {"op": "constraint", "type": "acme.rc.T", "name": "labelled"}],
         module="acme_reclass", source="acme_reclass", database="rc")
for first in (True, False):
    steps = [{"op": "install", "module": "acme_vip_rule"},
             {"op": "replace", "id": "vip", "value": limit_above(500), "reason": "new threshold"}]
    case(CA, f"an_install_adding_a_structural_rule_and_a_change_of_the_concept_it_reads_are_refused_{'install' if first else 'replace'}_first",
         world() + [begin()] + (steps if first else steps[::-1]) + [commit(), begin(None), EXPR,
                                                                    {"op": "install", "module": "acme_vip_rule"},
                                                                    commit()],
         source=["kit:acme_sales", "acme_vip_rule"])


# === task15_data_modules: test_semantic_data_modules.py ===========================================================
DM = "task15_data_modules"
ORDER = "acme.sales.Order"
SEGMENT = {"name": "segment", "kind": "field", "value_type": "str", "meaning": "The sales segment"}


def ext(type_name, elements, label="e", refused=False, **options):
    """rc6 accepted_extension: extend (attributed to ann) in one transaction, accept in another; refused: the
    extension is refused when written, so there is nothing to accept."""
    step = {"op": "extend", "type": type_name, "elements": elements, "label": f"{label}_p", **options}
    out = [begin(), step, commit()]
    if not refused:
        out += [begin(), {"op": "accept", "id": f"{label}_p", "label": label}, commit()]
    return out


case(DM, "a_data_module_cannot_change_a_structural_field",
     ext(CUSTOMER, [{"name": "credit_limit", "kind": "field", "value_type": "int"}], refused=True))
case(DM, "a_data_module_declares_no_behaviour", ext(ORDER, [{"name": "ship", "meaning": "Ship it"}], refused=True))
case(DM, "a_data_module_never_reuses_an_alias", renamed(f"{CUSTOMER}.credit_limit", "limit", "m")
     + ext(CUSTOMER, [{"name": "credit_limit", "kind": "field", "value_type": "str"}], refused=True))
case(DM, "a_data_module_never_reuses_a_retired_name",
     declared("retire", "acme.catalog.Product.list_price", "r")
     + ext("acme.catalog.Product", [{"name": "list_price", "kind": "field", "value_type": "decimal"}], refused=True))
case(DM, "a_data_module_does_not_name_what_a_migration_renamed", renamed(f"{CUSTOMER}.credit_limit", "limit", "m")
     + ext(CUSTOMER, [{"name": "limit", "kind": "field", "value_type": "decimal", "meaning": "The limit"}],
           refused=True))
case(DM, "a_data_module_does_not_extend_a_retired_type", [{"op": "install", "module": "acme_qty"}, commit()]
     + declared("retire", "acme.inv.Bin", "r") + ext("acme.inv.Bin", [SEGMENT], refused=True),
     source=["kit:acme_sales", "acme_qty"])
case(DM, "a_data_extension_is_never_retracted_or_replaced", ext(CUSTOMER, [SEGMENT])
     + [begin(), {"op": "retract", "id": "e", "reason": "unused"}, commit(),
        begin(), {"op": "replace", "id": "e", "value": {"extends": CUSTOMER}, "reason": "other"}, commit()])
for i, item in enumerate([
        {"name": "lifetime", "kind": "computed_stored", "expression": {"ast": ["count", "orders"]}},
        {"name": "tier", "kind": "field", "value_type": "str", "default": "bronze"},
        {"name": "tier", "kind": "field", "value_type": "str", "required": True},
        {"name": "positive", "scope": "entity", "expression": {"ast": [">", ["attr", "credit_limit"], ["const", 0]]}},
        {"name": "named", "kind": "computed", "languages": ["python"]},
        {"name": "committed", "kind": "computed_stored", "meaning": "x"},
        {"name": "referrer", "target": CUSTOMER, "cardinality": "one"},
        {"name": "segment", "kind": "field", "value_type": "str", "aliases": ["credit_limit"]},
        {"name": "credit_limit", "kind": "field", "value_type": "decimal", "retired": True},
        {"name": "referrer", "target": CUSTOMER, "cardinality": "0..1", "inverse": "referred",
         "inverse_cardinality": "1..*"}]):
    case(DM, f"a_data_module_declares_only_what_needs_no_code_and_no_audit_{i}", ext(CUSTOMER, [item], refused=True))
case(DM, "a_data_module_does_not_redefine_a_code_expression",
     ext("acme.sales.OrderLine", [{"name": "amount", "kind": "computed", "expression": {"ast": ["attr", "price"]}}],
         refused=True))
case(DM, "a_data_module_extends_a_type_of_the_model", ext("acme.sales.Nothing", [SEGMENT], refused=True))
case(DM, "a_data_module_states_free_entity_fields_only",
     ext(CUSTOMER, [SEGMENT], label="k", refused=True, entity={"key": ["segment"]})
     + ext(CUSTOMER, [SEGMENT], entity={"meaning": "A buyer"})
     + [begin(None), {"op": "describe-type", "type": CUSTOMER, "key": "meaning"}])
case(DM, "a_data_extension_is_written_with_extend_not_propose",
     [begin(), {"op": "propose", "kind": "data_extension", "subject": CUSTOMER, "value": {"extends": CUSTOMER}},
      commit()])
case(DM, "an_install_that_disagrees_with_a_data_extension_is_refused",
     ext(ORDER, [{"name": "delivery_date", "kind": "field", "value_type": "str"}])
     + [begin(None), {"op": "install", "module": "acme_delivery"}, commit()],
     source=["kit:acme_sales", "kit:acme_delivery"])
case(DM, "a_data_operational_rule_is_reported_at_commit", cells_seed()
     + ext(CUSTOMER, [{"name": "cautious", "scope": "entity", "enforced": False, "level": "warned",
                       "expression": {"ast": ["<=", ["attr", "credit_limit"], ["const", 500]]}}])
     + [begin(None), {"op": "update", "target": "ann", "with": [["credit_limit", {"decimal": "900"}]]}, commit(),
        begin(None), {"op": "commit-report"}])
for i, (type_name, item) in enumerate([
        (CUSTOMER, {"name": "name", "kind": "field", "value_type": "str", "values": ["Zed"]}),
        (ORDER, {"name": "date", "kind": "field", "value_type": "date", "unit": "x"}),
        (CUSTOMER, {"name": "orders", "target": ORDER, "cardinality": "many", "ordered": True}),
        (CUSTOMER, {"name": "credit_limit", "kind": "field", "value_type": "decimal", "certification": "audited"}),
        (CUSTOMER, {"name": "credit_limit", "kind": "field", "value_type": "decimal", "deprecated": True}),
        (CUSTOMER, {"name": "credit_limit", "kind": "field", "value_type": "decimal", "ext": {"k": 1}})]):
    case(DM, f"a_data_module_changes_only_descriptive_fields_of_a_code_element_{i}", ext(type_name, [item], refused=True))
case(DM, "a_field_the_model_does_not_know_is_refused", ext(CUSTOMER, [{**SEGMENT, "colour": "blue"}], refused=True)
     + ext(CUSTOMER, [{"name": "credit_limit", "kind": "field", "colour": "blue"}], label="f", refused=True))
case(DM, "a_data_module_states_no_certification_of_a_type",
     ext(CUSTOMER, [SEGMENT], refused=True, entity={"certification": "audited"}))


# === task15_migrations (continued): test_semantic_migrations.py ==================================================
M = "task15_migrations"
case(M, "a_later_module_restates_a_name_before_any_migration",
     [{"op": "install", "module": "acme_qty"}, commit(), {"op": "install", "module": "acme_qty_reuse"}, commit()],
     source=QTY, database="other")
case(M, "a_later_module_cannot_declare_a_renamed_or_retired_name", items_seed()
     + renamed(f"{ITEM}.label", "title", "m") + [begin(None), {"op": "install", "module": "acme_qty_reuse"}, commit()],
     source=QTY)
case(M, "an_element_the_catalog_reads_is_renamed_and_its_old_name_keeps_resolving", items_seed()
     + renamed(f"{ITEM}.weight", "grams", "m")
     + [begin(None), {"op": "update", "target": "i0", "with": [["grams", 1500]]}, commit(), begin(None),
        {"op": "read", "target": "i0", "attr": "heavy"}, {"op": "read", "target": "i1", "attr": "heavy"},
        {"op": "stored", "target": "i0", "attr": "grams"}, {"op": "stored", "target": "i0", "attr": "weight"}],
     source=QTY)
case(M, "a_new_subtype_or_a_supertype_extension_cannot_reuse_a_perennial_name", items_seed()
     + renamed("acme.kind.Sub.note", "remark", "m")
     + [begin(None), {"op": "install", "module": "acme_qty_leaf"}, commit(),
        begin(None), {"op": "install", "module": "acme_qty_base"}, commit()], source=QTY)
case(M, "a_write_racing_the_acceptance_conflicts_and_its_retry_writes_the_new_shape", items_seed()
     + [begin(), {"op": "declare-migration", "migration": "rename", "subject": f"{ITEM}.label",
                  "to": {"name": "title"}, "label": "m_p"}, commit(),
        begin(None, tx="a"), {"op": "update", "tx": "a", "target": "i0", "with": [["qty", 7]]},
        begin(ANN, tx="b"), {"op": "accept", "tx": "b", "id": "m_p"}, commit("b"), commit("a"),
        begin(None), {"op": "update", "target": "i0", "with": [["qty", 7]]}, commit(), begin(None),
        {"op": "stored", "target": "i0", "attr": "qty"}, {"op": "stored", "target": "i0", "attr": "title"},
        {"op": "stored", "target": "i0", "attr": "label"}], source=QTY)


def rows(name, value=3):
    return {"op": "query", "from": ["via", "shelf", "placements"], "where": ["==", ["attr", name], ["const", value]],
            "select": [name]}


case(M, "a_renamed_indexed_field_is_read_by_its_new_name",
     [begin(None), {"op": "create", "type": "acme.keyed.Shelf", "with": [], "label": "shelf"},
      {"op": "create", "type": "acme.keyed.Maker", "with": [["name", "m"]], "label": "maker"}]
     + [{"op": "create", "type": "acme.keyed.Item", "label": f"k{w}",
         "with": [["weight", w], ["shelf", {"ref": "shelf"}], ["maker", {"ref": "maker"}]]} for w in range(4)]
     + [{"op": "relate", "type": "acme.keyed.Placement",
         "with": [["shelf", {"ref": "shelf"}], ["item", {"ref": f"k{w}"}], ["slot", w]]} for w in range(4)]
     + [commit()] + renamed("acme.keyed.Placement.slot", "pos", "m")
     + [begin(None), {"op": "relate", "type": "acme.keyed.Placement",
                      "with": [["shelf", {"ref": "shelf"}], ["item", {"ref": "k0"}], ["pos", 3]]}, commit(),
        begin(None), rows("pos"), rows("slot")] + backfill("m") + [rows("pos"), rows("slot")],
     module="acme_keyed", source="acme_keyed", database="keyed")

# === task15_names: concept_names, data_types, expression_kinds, relationship_identity ============================
NM = "task15_names"
for first in (True, False):
    steps = [{"op": "propose", "kind": "defined_concept", "subject": "acme.kind.Sub.foo", "value": ["const", True],
              "label": "c_p"}, {"op": "accept", "id": "c_p"},
             {"op": "extend", "type": "acme.kind.Base", "elements": [{"name": "foo", "kind": "field",
                                                                      "value_type": "str"}], "label": "x_p"},
             {"op": "accept", "id": "x_p"}]
    case(NM, f"one_transaction_with_the_concept_and_a_data_extension_of_its_name_is_refused_{'concept' if first else 'extension'}_first",
         [begin()] + (steps[:3] if first else steps[2:] + steps[:1]) + [begin(None),
                                                                     {"op": "attribute", "type": "acme.kind.Sub",
                                                                      "name": "foo"}],
         module="acme_qty", source="acme_qty", database="kinds")
case(NM, "a_data_extension_of_a_supertype_cannot_take_the_name_of_a_subtypes_concept",
     accepted_statement("defined_concept", "acme.kind.Sub.foo", ["const", True], "c")
     + ext("acme.kind.Base", [{"name": "foo", "kind": "field", "value_type": "str"}], refused=True)
     + [begin(None), {"op": "attribute", "type": "acme.kind.Sub", "name": "foo", "key": "kind"}],
     module="acme_qty", source="acme_qty", database="kinds")

VISIT, EMERGENCY = "acme.service.Visit", "acme.service.EmergencyVisit"
VISIT_ELEMENTS = [
    {"name": "day", "kind": "field", "value_type": "date", "required": True, "meaning": "The day of the visit"},
    {"name": "minutes", "kind": "field", "value_type": "int"},
    {"name": "summary", "kind": "field", "value_type": "str"},
    {"name": "customer", "target": CUSTOMER, "cardinality": "0..1", "inverse": "visits",
     "inverse_cardinality": "many"},
    {"name": "long", "kind": "computed", "value_type": "bool", "expression": "minutes > 60"},
    {"name": "positive_minutes", "scope": "entity", "expression": {"ast": [">", ["attr", "minutes"], ["const", 0]]}}]


def declared_type(type_name, label, refused=False, **options):
    out = [begin(), {"op": "declare-type", "type": type_name, "label": f"{label}_p", **options}, commit()]
    return out if refused else out + [begin(), {"op": "accept", "id": f"{label}_p", "label": label}, commit()]


case(NM, "a_later_data_extension_of_a_data_type_adds_no_required_field",
     declared_type(VISIT, "v", elements=VISIT_ELEMENTS, entity={"meaning": "A visit to a customer"})
     + ext(VISIT, [{"name": "crew", "kind": "field", "value_type": "int", "required": True}], label="r", refused=True)
     + ext(VISIT, [{"name": "crew", "kind": "field", "value_type": "int"}])
     + [begin(None), {"op": "attribute", "type": VISIT, "name": "crew", "key": "value_type"}])
case(NM, "a_retired_type_name_is_perennial_and_no_supertype",
     declared_type(VISIT, "v", elements=[{"name": "day", "kind": "field", "value_type": "date"}])
     + declared("retire", VISIT, "r")
     + [begin(None), {"op": "entity-retired", "type": VISIT}]
     + declared_type(VISIT, "v2", refused=True, elements=[{"name": "day", "kind": "field", "value_type": "date"}])
     + declared_type(EMERGENCY, "e2", refused=True, supertypes=[VISIT])
     + [begin(), {"op": "retract", "id": "v", "reason": "unused"}, commit()])
# Fix round 1 (Important 1): the implicit parents a space's view gives the records of a data type retired after a
# version the process read (rc6: the record classes are the process's, built for every version it reads, and a
# retirement unregisters none). The type is read before the retirement and after it, through the space.
ORDER_OF = lambda n: [["number", n], ["date", {"date": "2026-01-01"}], ["company", {"ref": "company"}],
                      ["customer", {"ref": "bob"}]]
case(NM, "a_space_view_gives_a_retired_data_type_its_supertypes",
     [begin(), {"op": "declare-type", "type": "acme.sales.WebOrder", "label": "web_type",
                "supertypes": ["acme.sales.Order"]},
      {"op": "accept", "id": "web_type", "label": "web_ok"},
      {"op": "create", "type": "acme.core.Company", "with": [["name", "ACME"]], "label": "company"},
      {"op": "create", "type": "acme.sales.Customer", "with": [["name", "Bob"], ["credit_limit", {"decimal": "1000"}],
                                                              ["company", {"ref": "company"}]], "label": "bob"},
      {"op": "create", "type": "acme.sales.WebOrder", "with": ORDER_OF(2), "label": "web"},
      commit(),
      {"op": "space-view-read", "target": "web", "attr": "state"}]
     + declared("retire", "acme.sales.WebOrder", "r")
     + [{"op": "space-view-read", "target": "web", "attr": "state"},
        begin(None), {"op": "entity-retired", "type": "acme.sales.WebOrder"},
        {"op": "view-read", "target": "web", "attr": "state"}, commit()])
case(NM, "a_data_module_computed_attribute_over_a_float_field_is_refused",
     [{"op": "install", "module": "acme_float_field"}, commit(),
      begin(), {"op": "extend", "type": CUSTOMER, "module": "shop", "elements": [
          {"name": "half", "kind": "computed", "expression": {"ast": ["/", ["attr", "surface"], ["const", 2]]}}]},
      commit()], source=["kit:acme_sales", "acme_ill_kinded"])
# Fix wave (ledger line 238): E3 for the two declarations that name a new element, a data type's element and an
# attribute_to_role's role, each named with the alias a rename left (rc6 check_declarable: a perennial name).
case(NM, "a_data_type_element_cannot_take_a_renamed_alias",
     [{"op": "install", "module": "acme_qty"}, commit()]
     + renamed("acme.kind.Sub.note", "remark", "m")
     + declared_type("acme.kind.Twig", "twig", refused=True, supertypes=["acme.kind.Sub"],
                     elements=[{"name": "note", "kind": "field", "value_type": "str"}]), source=QTY)
case(NM, "an_attribute_to_role_cannot_take_a_renamed_alias",
     mig_seed() + renamed(f"{ITEM}.label", "title", "m")
     + declared("attribute_to_role", f"{ITEM}.owner_name", "r", refused=True,
                to={"name": "label", "target": "acme.sales.Customer"}, conversion=["attr", "owner_name"]), source=MIG)
case(NM, "a_relation_cannot_become_an_identified_relationship_by_migration",
     [begin(), {"op": "declare-migration", "migration": "relation_to_relationship",
                "subject": "acme.idn.Order.watchers",
                "to": {"relationship": "acme.idn.Watch", "role": "order", "member": "item"}, "conversion": {}},
      commit()], module="acme_idn", source="acme_identified")


# === task15_notes: test_semantic_notes.py ========================================================================
NT = "task15_notes"
SEG = {"name": "segment", "kind": "field", "value_type": "str"}


def note(target, name, value):
    return [begin(None), {"op": "note", "target": target, "name": name, "value": value}, commit()]


def noted():
    return cells_seed() + note("bob", "segment", "retail") + note("ann", "segment", "wholesale") + ext(CUSTOMER, [SEG])


def promoted_note(name, label="pn", refused=False, **kw):
    return declared("promote_note", f"{CUSTOMER}.{name}", label, refused=refused, **kw)


case(NT, "a_name_a_migration_made_perennial_is_no_note", cells_seed()
     + renamed(f"{CUSTOMER}.credit_limit", "limit", "m") + note("bob", "credit_limit", 5))
case(NT, "a_read_converted_by_a_note_conflicts_with_a_change_of_the_notes", cells_seed()
     + note("bob", "segment", "retail") + ext(CUSTOMER, [SEG]) + promoted_note("segment")
     + [begin(None, tx="a"), {"op": "read", "tx": "a", "target": "bob", "attr": "segment"},
        {"op": "update", "tx": "a", "target": "bob", "with": [["credit_limit", {"decimal": "900"}]]}]
     + note("bob", "other", 1) + [commit("a")])
case(NT, "a_write_after_the_promotion_stores_the_field_and_keeps_the_note", noted() + promoted_note("segment")
     + [begin(None), {"op": "update", "target": "bob", "with": [["credit_limit", {"decimal": "900"}]]}, commit(),
        begin(None), {"op": "stored", "target": "bob", "attr": "segment"}, {"op": "notes", "target": "bob"}])
case(NT, "a_backfill_writes_the_field_leaves_the_note_and_completes", noted() + promoted_note("segment")
     + [{"op": "dry-run", "id": "pn", "sort": True}] + backfill("pn")
     + [{"op": "stored", "target": "ann", "attr": "segment"}, {"op": "notes", "target": "ann"},
        {"op": "dry-run", "id": "pn", "sort": True}])
case(NT, "a_note_of_another_kind_is_refused_on_read_and_reported_by_a_dry_run", cells_seed()
     + note("bob", "visits", "many") + ext(CUSTOMER, [{"name": "visits", "kind": "field", "value_type": "int"}])
     + declared("promote_note", f"{CUSTOMER}.visits", "v")
     + [begin(), {"op": "declare-migration", "migration": "promote_note", "subject": f"{CUSTOMER}.visits",
                  "label": "w_p"}, commit(), {"op": "dry-run", "id": "w_p", "sort": True},
        begin(None), {"op": "update", "target": "bob", "with": [["visits", 2]]}, commit(),
        begin(), {"op": "accept", "id": "w_p"}, commit(), begin(None), {"op": "read", "target": "bob", "attr": "visits"}])
case(NT, "a_promotion_takes_a_stored_field", cells_seed()
     + [step for subject in ("acme.sales.Customer.company", "acme.sales.Customer.committed", "acme.sales.Customer",
                             "acme.sales.Customer.nothing")
        for step in (begin(), {"op": "declare-migration", "migration": "promote_note", "subject": subject}, commit())]
     + [begin(), {"op": "declare-migration", "migration": "promote_note", "subject": f"{CUSTOMER}.credit_limit",
                  "to": {"name": "x"}}, commit()])
case(NT, "a_promotion_conversion_reads_the_note_and_constants_only", noted()
     + [begin(), {"op": "declare-migration", "migration": "promote_note", "subject": f"{CUSTOMER}.segment",
                  "conversion": ["attr", "name"]}, commit()])

# === task15_value_types: test_semantic_value_types.py ============================================================
VT = "task15_value_types"
PRODUCT = "acme.catalog.Product"
NUMBER = f"{ORDER}.number"
SKU = [{"name": "sku_n", "kind": "field", "value_type": "int"}]
OLD = {"module": None, "database": "old", "earlier": ["acme_sales"]}


def vt_base():
    return [begin(None), {"op": "create", "type": "acme.core.Company", "with": [["name", "ACME"]], "label": "company"},
            {"op": "create", "type": CUSTOMER, "label": "customer",
             "with": [["name", "Bob"], ["credit_limit", {"decimal": "1000"}], ["company", {"ref": "company"}]]},
            {"op": "create", "type": PRODUCT, "label": "product",
             "with": [["name", "widget"], ["list_price", {"decimal": "10"}], ["company", {"ref": "company"}]]},
            commit()]


def vt_order(number, label=None):
    step = {"op": "create", "type": ORDER, "with": [["number", number], ["company", {"ref": "company"}],
                                                    ["customer", {"ref": "customer"}]]}
    if label:
        step["label"] = label
    return [begin(None), step, commit()]


def promote_number(tx=None):
    step = {"op": "promote", "subject": NUMBER, "reason": "an order number is an int", "to": {"value_type_enforced": True}}
    return [step] if tx == "inline" else [begin(), step, commit()]


def vt_field(type_name, name):
    return {"op": "attribute", "type": type_name, "name": name, "key": "value_type_enforced"}


def vt_case(name, steps, old=True, **kw):
    options = dict(OLD) if old else {}
    options.update(kw)
    case(VT, name, steps, source=["kit:acme_sales", "acme_typed"], **options)


def relabel():
    """The seed's cells, labelled again for the steps (a seed's labels stay in the seed)."""
    return [begin(None), {"op": "label-cell", "prefix": "acme.core.Company#", "label": "company"},
            {"op": "label-cell", "prefix": CUSTOMER + "#", "label": "customer"},
            {"op": "label-cell", "prefix": PRODUCT + "#", "label": "product"}]


vt_case("a_promotion_accepts_an_int_stored_in_a_decimal_field", relabel()
        + [{"op": "read", "target": "customer", "attr": "credit_limit"},
           begin(), {"op": "promote", "subject": f"{CUSTOMER}.credit_limit", "reason": "a limit is an amount",
                     "to": {"value_type_enforced": True}}, commit(), begin(None), vt_field(CUSTOMER, "credit_limit")],
        seed_steps=vt_base() + [begin(None), {"op": "update", "target": "customer",
                                              "with": [["credit_limit", 1500]], "patched": "value_type"}, commit()])
vt_case("a_stored_value_no_write_would_accept_is_refused_naming_the_rewrite", vt_base() + vt_order("abc")
        + promote_number() + [begin(None), {"op": "install", "module": "acme_typed"}, commit()])
vt_case("a_field_a_data_extension_declares_is_enforced", vt_base() + ext(PRODUCT, SKU)
        + [begin(None), vt_field(PRODUCT, "sku_n"),
           {"op": "update", "target": "product", "with": [["sku_n", "abc"]]}, commit(),
           begin(None), {"op": "update", "target": "product", "with": [["sku_n", 5]]}, commit()], old=False)
RESTATED = [{**SKU[0], "label": {"und": "SKU number"}}]
vt_case("accepting_a_data_extension_over_stored_violators_is_refused", relabel()
        + [{"op": "update", "target": "product", "with": [["sku_n", "abc"]]}, commit()]
        + ext(PRODUCT, RESTATED, label="r") + [begin(None), vt_field(PRODUCT, "sku_n"),
                                              {"op": "update", "target": "product", "with": [["sku_n", 5]]}, commit()]
        + ext(PRODUCT, RESTATED, label="r2") + [begin(None), vt_field(PRODUCT, "sku_n")],
        old=False, module="acme_sales", database="db",
        seed_steps=vt_base() + [begin(), {"op": "extend", "type": PRODUCT, "elements": SKU, "label": "s_p",
                                          "patched": "data_extension_unmarked"}, commit(),
                                begin(), {"op": "accept", "id": "s_p", "patched": "data_extension_unmarked"}, commit()])
vt_case("an_old_catalog_refuses_nothing_until_a_promotion_audits_it", vt_base() + vt_order("seven", "bad")
        + [begin(None), {"op": "install", "module": "acme_typed_weight"}, commit()] + vt_order("eight", "eight")
        + [begin(None), vt_field(ORDER, "number"), vt_field(PRODUCT, "weight")] + promote_number()
        + [begin(None), vt_field(ORDER, "number"), {"op": "update", "target": "bad", "with": [["number", 7]]}, commit(),
           begin(None), {"op": "update", "target": "eight", "with": [["number", 8]]}, commit()] + promote_number()
        + [begin(None), vt_field(ORDER, "number")] + vt_order("nine") + [begin(None), vt_field(ORDER, "state")])
vt_case("a_promotion_checks_the_transactions_own_writes_at_commit", vt_base()
        + [begin(), {"op": "create", "type": ORDER, "with": [["number", "seven"], ["company", {"ref": "company"}],
                                                             ["customer", {"ref": "customer"}]]}] + promote_number("inline")
        + [commit(), begin()] + promote_number("inline")
        + [{"op": "create", "type": ORDER, "with": [["number", "seven"], ["company", {"ref": "company"}],
                                                    ["customer", {"ref": "customer"}]]}, commit(),
           begin(None), vt_field(ORDER, "number")])
vt_case("what_a_value_type_promotion_takes_on_an_old_catalog",
        [step for subject in (f"{ORDER}.customer", f"{ORDER}.total", ORDER)
         for step in (begin(), {"op": "promote", "subject": subject, "reason": "r",
                                "to": {"value_type_enforced": True}}, commit())])
vt_case("what_a_value_type_promotion_takes_on_a_current_catalog", promote_number(), old=False)
vt_case("an_install_of_this_revision_marks_its_module_and_no_field",
        [begin(None), {"op": "module-record", "module": "acme_sales"},
         {"op": "field-record", "type": ORDER, "name": "number"}], old=False)
vt_case("a_promotion_marks_its_field_and_no_module", promote_number()
        + [begin(None), {"op": "field-record", "type": ORDER, "name": "number"},
           {"op": "field-record", "type": ORDER, "name": "state"}, {"op": "module-record", "module": "acme_sales"}])


# === task15_uml: test_semantic_uml.py =============================================================================
UM = "task15_uml"


def wheel(size, label=None):
    step = {"op": "create", "type": "acme.uml.Wheel", "with": [["size", size]]}
    if label:
        step["label"] = label
    return [begin(None), step, commit()]


def uml_promote(subject):
    return [begin(), {"op": "promote", "subject": subject, "reason": "audited"}, commit()]


case(UM, "the_audited_way_installs_the_rule_operational_fixes_the_data_and_promotes_it", wheel(0, "flat")
     + [begin(None), {"op": "install", "module": "acme_uml_positive_audited"}, commit()]
     + uml_promote("acme.uml.Wheel.size_positive")
     + [begin(None), {"op": "update", "target": "flat", "with": [["size", 5]]}, commit()]
     + uml_promote("acme.uml.Wheel.size_positive")
     + [begin(None), {"op": "constraint", "type": "acme.uml.Wheel", "name": "size_positive"}] + wheel(0),
     module="acme_uml", source="acme_uml", database="uml")
case(UM, "a_data_module_cannot_add_the_additions",
     [step for entity in ({"abstract": True}, {"complete": True}, {"disjoint_with": ["acme.uml.Car"]})
      for step in (begin(), {"op": "extend", "type": "acme.uml.Vehicle", "elements": [], "entity": entity}, commit())]
     + [begin(), {"op": "extend", "type": "acme.uml.Vehicle", "elements": [
         {"name": "colour", "kind": "field", "value_type": "str", "values": ["red"], "enumeration": "acme.uml.Tag"}]},
        commit(),
        begin(), {"op": "extend", "type": "acme.uml.Vehicle", "elements": [
            {"name": "spare", "target": "acme.uml.Wheel", "cardinality": "0..4"}]}, commit()],
     module="acme_uml", source="acme_uml", database="uml")
case(UM, "a_data_module_cannot_declare_a_lifecycle",
     [begin(), {"op": "extend", "type": "acme.lc.Gate", "elements": [
         {"name": "mood", "kind": "field", "value_type": "str", "values": ["a", "b"], "transitions": {"a": ["b"]}}]},
      commit()], module="acme_lc", source="acme_lifecycle", database="lc")


# === task15_relationship_rules: test_semantic_relationship_rules.py ==============================================
RR = "task15_relationship_rules"
RBASE = {"module": "acme_rel_base", "source": "acme_rel_rules", "database": "base"}
ROLD = {"module": None, "source": "acme_rel_rules", "database": "old", "earlier": ["acme_rel"]}


def rel_pair(item="acme.rel.Item", place="acme.rel.Place", a="item", b="place"):
    return [begin(None), {"op": "create", "type": item, "with": [["name", "i"]], "label": a},
            {"op": "create", "type": place, "with": [["name", "p"]], "label": b}, commit()]


def rel_lot(qty):
    return [begin(None), {"op": "relate", "type": "acme.rel.Lot",
                          "with": [["good", {"ref": "good"}], ["depot", {"ref": "depot"}], ["qty", qty]]}, commit()]


def rel_renamed():
    return declared("rename", "acme.rel.Lot.qty", "m", to={"name": "amount"})


def amounts(owner):
    return {"op": "read", "target": owner, "attr": "lots", "each": "amount"}


def stock(qty, tx=None):
    step = {"op": "relate", "type": "acme.rel.Stock",
            "with": [["item", {"ref": "item"}], ["place", {"ref": "place"}], ["qty", qty]]}
    return [step] if tx == "inline" else [begin(None), step, commit()]


def rel_promote(subject):
    return [begin(), {"op": "promote", "subject": subject, "reason": "audited"}, commit()]


GD = ("acme.rel.Good", "acme.rel.Depot", "good", "depot")
case(RR, "unrelate_by_version_after_a_rename_of_the_relationship", rel_pair(*GD) + rel_lot(1) + rel_lot(2)
     + rel_renamed() + [begin(None), {"op": "pick-atom", "target": "good", "end": "lots", "attr": "amount",
                                      "equals": 2, "version": "two"}, {"op": "unrelate", "version": "two"}, commit(),
                        begin(None), amounts("good"), amounts("depot")], **RBASE)
case(RR, "an_intent_unrelates_atoms_read_through_a_migration", rel_pair(*GD) + rel_lot(1) + rel_lot(2)
     + rel_renamed() + [begin(None), {"op": "invoke", "target": "good", "intent": "clear_lots"}, commit(),
                        begin(None), amounts("good"), amounts("depot")], **RBASE)
case(RR, "a_stored_relationship_invariant_is_enforced_by_an_audited_promotion", rel_pair() + stock(0) + stock(3)
     + rel_promote("acme.rel.Stock.positive_qty")
     + [begin(None), {"op": "unrelate", "type": "acme.rel.Stock",
                      "with": [["item", {"ref": "item"}], ["place", {"ref": "place"}], ["qty", 0]]}, commit()]
     + rel_promote("acme.rel.Stock.positive_qty")
     + [begin(None), {"op": "describe", "type": "acme.rel.Stock", "constraint": "positive_qty", "key": "not_enforced"},
        {"op": "verbalization", "type": "acme.rel.Stock", "contains": "positive_qty (structural)"}] + stock(0), **ROLD)
case(RR, "a_promotion_binds_the_atoms_its_own_transaction_relates", rel_pair()
     + [begin()] + stock(0, "inline") + [{"op": "promote", "subject": "acme.rel.Stock.positive_qty",
                                          "reason": "audited"}, commit()], **ROLD)
case(RR, "a_concurrent_violating_relate_conflicts_the_promotion", rel_pair()
     + [begin(ANN, tx="p"), {"op": "promote", "tx": "p", "subject": "acme.rel.Stock.positive_qty", "reason": "audited"}]
     + stock(0) + [commit("p")], **ROLD)
case(RR, "a_warned_relationship_rule_reads_as_described_and_a_promotion_audits_it",
     [{"op": "install", "module": "acme_rel_warned"}, commit()] + rel_pair(*GD) + rel_lot(0) + rel_lot(2)
     + [begin(None), {"op": "install", "module": "acme_rel"}, commit(),
        begin(None), {"op": "describe", "type": "acme.rel.Lot", "constraint": "warned_lot", "key": "not_checked"},
        {"op": "verbalization", "type": "acme.rel.Lot", "contains": "warned_lot (described)"}]
     + rel_promote("acme.rel.Lot.warned_lot")
     + [begin(None), {"op": "unrelate", "type": "acme.rel.Lot",
                      "with": [["good", {"ref": "good"}], ["depot", {"ref": "depot"}], ["qty", 0]]}, commit()]
     + rel_promote("acme.rel.Lot.warned_lot") + rel_lot(0), **RBASE)


# === task15_concurrency: the deterministic interleavings of the four concurrency files ==========================
CC = "task15_concurrency"
RULE_P = "acme.catalog.Product.positive_price"


def promo_seed():
    return rules_seed() + cells_seed()


case(CC, "promotion_conflicts_with_a_concurrent_violating_write", promo_seed()
     + [begin(ANN, tx="a"), {"op": "promote", "tx": "a", "subject": RULE_P, "reason": "clean"},
        begin(None), {"op": "update", "target": "gadget", "with": [["list_price", {"decimal": "0"}]]}, commit(),
        commit("a")] + promote(), source=PROMO)
case(CC, "promotion_conflicts_with_a_concurrent_new_violating_entity", promo_seed()
     + [begin(ANN, tx="a"), {"op": "promote", "tx": "a", "subject": RULE_P, "reason": "clean"},
        begin(None), {"op": "create", "type": "acme.catalog.Product", "with": [["name", "free"],
                     ["list_price", {"decimal": "0"}], ["company", {"ref": "company"}]]}, commit(), commit("a")],
     source=PROMO)
case(CC, "a_violating_write_that_read_the_catalog_before_the_promotion_conflicts", promo_seed()
     + [begin(None, tx="b"), {"op": "update", "tx": "b", "target": "gadget", "with": [["list_price", {"decimal": "0"}]]}]
     + promote() + [commit("b"), begin(None),
                    {"op": "update", "target": "gadget", "with": [["list_price", {"decimal": "0"}]]}, commit(),
                    begin(None), {"op": "read", "target": "gadget", "attr": "list_price"}], source=PROMO)
RC = {"module": "acme_reclass", "source": "acme_reclass", "database": "rc"}
RC_SEED = [begin(None), {"op": "create", "type": "acme.rc.T", "with": [["label", "a"]]}, commit(),
           begin(None), {"op": "create", "type": "acme.rc.U", "with": [["x", 1]], "label": "u"}, commit()]
T_LABEL = {"op": "attribute", "type": "acme.rc.T", "name": "label", "key": "required"}
case(CC, "a_reclassification_into_the_type_committed_first_conflicts_the_promotion", RC_SEED
     + [begin(ANN, tx="p"), {"op": "promote", "tx": "p", "subject": "acme.rc.T.label", "reason": "clean"},
        begin(None), {"op": "reclassify", "target": "u", "type": "acme.rc.S"}, commit(), commit("p")]
     + promote("acme.rc.T.label") + [begin(None), T_LABEL], **RC)
case(CC, "a_reclassification_into_the_type_committed_after_the_promotion_conflicts", RC_SEED
     + [begin(None, tx="w"), {"op": "reclassify", "tx": "w", "target": "u", "type": "acme.rc.S"}]
     + promote("acme.rc.T.label") + [commit("w"), begin(None), {"op": "reclassify", "target": "u", "type": "acme.rc.S"},
                                     commit(), begin(None), T_LABEL, {"op": "record-type", "target": "u"}], **RC)
case(CC, "a_violating_write_committed_first_conflicts_the_replacement", structural()
     + [begin(ANN, tx="a"), {"op": "replace", "tx": "a", "id": "vip", "value": limit_above(2000),
                             "reason": "new threshold"},
        begin(None), {"op": "update", "target": "ann", "with": [["credit_limit", {"decimal": "3000"}]]}, commit(),
        commit("a")] + replace_vip(2000) + [begin(None), EXPR])
case(CC, "a_write_that_read_the_old_catalog_conflicts_after_the_replacement", structural()
     + [begin(None, tx="b"), {"op": "update", "tx": "b", "target": "ann", "with": [["credit_limit", {"decimal": "3000"}]]}]
     + replace_vip(2000) + [commit("b"), begin(None),
                            {"op": "update", "target": "ann", "with": [["credit_limit", {"decimal": "3000"}]]}, commit(),
                            begin(None), {"op": "read", "target": "ann", "attr": "credit_limit"}])
TEXT_DELIVERY = [{"name": "delivery_date", "kind": "field", "value_type": "str"}]
DLV = ["kit:acme_sales", "kit:acme_delivery"]


def proposed_ext(type_name, elements, label):
    return [begin(), {"op": "extend", "type": type_name, "elements": elements, "label": label}, commit()]


case(CC, "an_install_opened_before_a_disagreeing_acceptance_is_refused_at_commit",
     proposed_ext(ORDER, TEXT_DELIVERY, "d")
     + [begin(None, tx="i"), {"op": "install", "tx": "i", "module": "acme_delivery"},
        begin(), {"op": "accept", "id": "d"}, commit(), commit("i"), begin(None), {"op": "installed"}], source=DLV)
case(CC, "an_acceptance_checked_before_a_disagreeing_install_conflicts_and_its_retry_is_refused",
     proposed_ext(ORDER, TEXT_DELIVERY, "d")
     + [begin(ANN, tx="a"), {"op": "accept", "tx": "a", "id": "d"},
        begin(None), {"op": "install", "module": "acme_delivery"}, commit(), commit("a"),
        begin(), {"op": "accept", "id": "d"}, commit()], source=DLV)
case(CC, "two_disagreeing_data_acceptances_conflict",
     proposed_ext(CUSTOMER, [{"name": "segment", "kind": "field", "value_type": "str"}], "t")
     + proposed_ext(CUSTOMER, [{"name": "segment", "kind": "field", "value_type": "int"}], "n")
     + [begin(ANN, tx="f"), {"op": "accept", "tx": "f", "id": "t"}, begin(ANN, tx="s"),
        {"op": "accept", "tx": "s", "id": "n"}, commit("f"), commit("s"),
        begin(), {"op": "accept", "id": "n"}, commit()])
case(CC, "an_install_that_disagrees_with_an_accepted_data_extension_is_refused_at_the_call",
     proposed_ext(ORDER, TEXT_DELIVERY, "d") + [begin(), {"op": "accept", "id": "d"}, commit(),
                                                begin(None), {"op": "install", "module": "acme_delivery"},
                                                {"op": "installed"}], source=DLV)
case(CC, "a_write_of_another_kind_committed_first_conflicts_the_promotion", vt_base() + vt_order(1)
     + [begin(ANN, tx="p"), {**promote_number("inline")[0], "tx": "p"}] + vt_order("two") + [commit("p")]
     + promote_number() + [begin(None), vt_field(ORDER, "number")], source=["kit:acme_sales", "acme_typed"], **OLD)
case(CC, "a_write_that_read_the_old_catalog_conflicts_after_the_promotion", vt_base() + vt_order(1)
     + [begin(None, tx="w"), {"op": "create", "tx": "w", "type": ORDER, "with": [["number", "two"],
                              ["company", {"ref": "company"}], ["customer", {"ref": "customer"}]]}]
     + promote_number() + [commit("w")] + vt_order("two")
     + [begin(None), {"op": "label-cell", "prefix": ORDER + "#", "label": "only"},
        {"op": "stored", "target": "only", "attr": "number"}], source=["kit:acme_sales", "acme_typed"], **OLD)
case(CC, "a_write_of_another_kind_committed_first_conflicts_the_install", vt_base() + vt_order(1)
     + [begin(None, tx="i"), {"op": "install", "tx": "i", "module": "acme_typed"}] + vt_order("two")
     + [commit("i"), begin(None), {"op": "install", "module": "acme_typed"}, commit()],
     source=["kit:acme_sales", "acme_typed"], **OLD)


# === task15_backfill, the rows of test_semantic_backfill.py's tail (completion, linearity, dangling links) =========
RC_B = {"module": "acme_reclass", "source": ["kit:acme_sales", "acme_reclass"], "database": "rc"}
case(B, "complete_is_never_set_over_a_record_in_a_cell_of_another_supertype",
     [begin(None), {"op": "create", "type": "acme.rc.U", "with": [["x", 1]], "label": "u"}, commit(),
      begin(None), {"op": "reclassify", "target": "u", "type": "acme.rc.S"}, commit(),
      begin(None), {"op": "update", "target": "u", "with": [["label", "hi"]]}, commit(),
      begin(None), {"op": "create", "type": "acme.rc.T", "with": [["label", "t1"]], "label": "t"}, commit()]
     + renamed("acme.rc.T.label", "title", "m")
     + [begin(None), {"op": "still-to-convert", "id": "m"}, {"op": "dry-run", "id": "m"},
        {"op": "backfill", "id": "m", "attribution": ANN}, begin(None), {"op": "still-to-convert", "id": "m"},
        {"op": "stored", "target": "u", "attr": "title"}, {"op": "stored", "target": "u", "attr": "label"}], **RC_B)
case(B, "complete_is_never_set_while_a_record_still_needs_conversion", mig_seed() + two_items()
     + renamed(f"{ITEM}.label", "title", "m")
     + [{"op": "backfill", "id": "m", "attribution": ANN, "batch": 1, "count_batches": True}, begin(None),
        {"op": "migration-state", "id": "m"}, {"op": "still-to-convert", "id": "m"}], source=MIG)
LATE = ITEM + "#" + "f" * 32
case(B, "a_record_written_in_the_old_shape_during_the_completing_batch_conflicts_it", mig_seed() + two_items()
     + renamed(f"{ITEM}.label", "title", "m")
     + [{"op": "backfill", "id": "m", "attribution": ANN, "batch": 20,
         "raw_create": {"name": LATE, "like": "i1", "with": [["label", "late"]], "label": "late"}}, begin(None),
        {"op": "still-to-convert", "id": "m"}, {"op": "stored", "target": "late", "attr": "title"}], source=MIG)
case(B, "batches_visit_each_cell_once", mig_seed() + many_items() + renamed(f"{ITEM}.label", "title", "m")
     + [{"op": "backfill", "id": "m", "attribution": ANN, "batch": 1, "count_batches": True, "count_pending": 20},
        begin(None),
        {"op": "stored-count", "targets": N, "attr": "title"}], source=MIG)
MISSING_CUSTOMER = "acme.sales.Customer#" + "0" * 32
case(B, "a_conversion_never_creates_a_dangling_link", mig_seed() + cells_seed()
     + [begin(None), {"op": "create", "type": ITEM, "with": [["qty", 1], ["owner_name", {"name_of": "bob"}]], "label": "good",
                      "cells": True},
        {"op": "create", "type": ITEM, "with": [["qty", 1], ["owner_name", MISSING_CUSTOMER]], "label": "bad"}, commit()]
     + declared("attribute_to_role", f"{ITEM}.owner_name", "r", to=OWNER, conversion=["attr", "owner_name"])
     + [begin(None), {"op": "engine-with", "target": "bad", "with": [["owner_name", None]]}, commit()]
     + declared("attribute_to_role", f"{ITEM}.owner_name", "r2", to=OWNER, conversion=["attr", "owner_name"])
     + [begin(None), {"op": "engine-with", "target": "bad", "with": [["owner_name", MISSING_CUSTOMER]]}, commit(),
        {"op": "backfill", "id": "r2", "attribution": ANN}, begin(None),
        {"op": "stored", "target": "good", "attr": "owner_name", "named": True},
        {"op": "stored", "target": "bad", "attr": "owner_name"},
        {"op": "read", "target": "bad", "attr": "owner"}, {"op": "dry-run", "id": "r2"}], source=MIG)
case(B, "a_target_removed_before_the_backfill_blocks_completion_until_the_record_is_repaired", mig_seed() + cells_seed()
     + [begin(None), {"op": "create", "type": "acme.sales.Customer", "label": "victim",
                      "with": [["name", "Gone"], ["credit_limit", {"decimal": "100"}], ["company", {"ref": "company"}]]},
        commit(),
        begin(None), {"op": "create", "type": ITEM, "with": [["qty", 1], ["owner_name", {"name_of": "victim"}]],
                      "label": "item", "cells": True}, commit()]
     + declared("attribute_to_role", f"{ITEM}.owner_name", "r", to=OWNER, conversion=["attr", "owner_name"])
     + [begin(None), {"op": "remove-cell", "target": "victim"}, commit(),
        {"op": "backfill", "id": "r", "attribution": ANN}, {"op": "backfill", "id": "r", "attribution": ANN},
        begin(None), {"op": "engine-with", "target": "item", "with": [["owner_name", None]]}, commit(),
        {"op": "backfill", "id": "r", "attribution": ANN}, begin(None), {"op": "read", "target": "item", "attr": "owner"}],
     source=MIG)
# Both items name bob, so the cell the converted one links is bob whichever the batch converts (the cells' uuids
# order the batch): the conflict's unit names one cell on either side.
case(B, "a_removal_racing_a_converting_batch_conflicts_it", mig_seed() + cells_seed()
     + [{"op": "create", "type": ITEM, "with": [["qty", 1], ["owner_name", {"name_of": "bob"}]], "label": label,
         "cells": True} for label in ("o0", "o1")] + [commit()]
     + declared("attribute_to_role", f"{ITEM}.owner_name", "r", to=OWNER, conversion=["attr", "owner_name"])
     + [begin(ANN, tx="b"), {"op": "backfill-batch", "tx": "b", "id": "r", "batch": 1, "alike": ["o0", "o1"]},
        {"op": "label-defined", "tx": "b", "targets": ["o0", "o1"], "attr": "owner", "label": "converted"},
        {"op": "label-value", "tx": "b", "target": "converted", "attr": "owner", "label": "linked"},
        begin(None), {"op": "remove-cell", "target": "linked"}, commit(), commit("b")], source=MIG)

# test_semantic_migration_property.py: read-time conversion equals backfill, over fixed rows (rc6 draws them with
# hypothesis; the rows here hold its edges: negative and zero quantities, an empty and a non-ASCII label, updates).
PROPERTY_ROWS = [(-10 ** 6, ""), (0, "a"), (7, "\u00e9t\u00e9"), (10 ** 6, "z" * 8), (3, "x y"), (-1, "\u65e5"),
                 (42, "label"), (5, "5"), (9, "nine"), (11, "eleven"), (12, ""), (13, "t")]
PROPERTY_UPDATED = [0, 3, 3, 11, 29]
PL = [f"p{i}" for i in range(len(PROPERTY_ROWS))]
case(B, "read_time_conversion_equals_backfill",
     [{"op": "install", "module": "acme_qty"}, commit()]
     + [{"op": "create", "type": ITEM, "with": [["qty", q], ["label", lab]], "label": f"p{i}"}
        for i, (q, lab) in enumerate(PROPERTY_ROWS)] + [commit()]
     + renamed(f"{ITEM}.label", "title", "m1")
     + declared("change_type", f"{ITEM}.qty", "m2", to={"value_type": "decimal"},
                conversion=["*", ["attr", "qty"], ["const", {"decimal": "1.000"}]])
     + sum([[begin(None), {"op": "update", "target": f"p{i}", "with": [["title", "u"]]}, commit()]
            for i in PROPERTY_UPDATED if i < len(PROPERTY_ROWS)], [])
     + [begin(None)] + sum([[{"op": "read", "target": p, "attr": "title"}, {"op": "read", "target": p, "attr": "qty"}]
                            for p in PL], [])
     + [{"op": "backfill", "id": "m2", "attribution": ANN, "batch": 7}, begin(None)]
     + sum([[{"op": "read", "target": p, "attr": "title"}, {"op": "read", "target": p, "attr": "qty"}] for p in PL], [])
     + [{"op": "stored-count", "targets": PL, "attr": "qty"}, {"op": "stored-count", "targets": PL, "attr": "label"}],
     module=None, source=QTY)


# === task15_seeds: spaces rc6 writes for the schedule tests protoBaseST runs alone (no steps) ===================
case("task15_seeds", "a_rules_world_for_a_schedule", promo_seed(), source=PROMO)
case("task15_seeds", "a_structural_vip_for_a_schedule", structural())
case("task15_seeds", "an_old_catalog_for_a_schedule", vt_base(), source=["kit:acme_sales", "acme_typed"], **OLD)


if __name__ == "__main__":
    about = ("The migration, promotion, backfill and data-extension cases of phase 5, Task 15, over the kit's "
             "acme_sales and rc6's fixture modules (acme_qty, acme_migrate, ...; a case's 'source' names them). They "
             "extend the step language of tests/fixtures/data_type_cases.json: declare-migration {migration, subject, "
             "to?, conversion?, reason?, label?} (rc6 declare_migration, protoBaseST "
             "proposeMigration:about:to:conversion:reason:), replace-migration {id, set, reason} (a replacement of the "
             "migration whose value is the one in force with the keys of 'set' put over it), promote {subject, "
             "reason?, to?, label?} (rc6 promote, protoBaseST promote:reason:to:), extend {type, elements, entity?, "
             "module?, label?} (rc6 extend, protoBaseST proposeExtensionOf:elements:entity:module:), backfill {id, "
             "attribution, batch?} (rc6 migrations.backfill, protoBaseST PBDatabase backfill:attributedTo:batch:), "
             "backfill-batch {id, batch?, after?} (rc6 migrations.backfill_batch in the step's transaction, "
             "protoBaseST PBMigrations backfillBatch:id:batch:after:; [converted, state, cursor]) and dry-run {id, at?, "
             "sample?} (rc6 migrations.dry_run, protoBaseST PBDatabase dryRun:asOf:sample:). Run by "
             "tests/interop/py_rc6_entity_writes.py (rc6) and tests/unit/_entitycases.st (protoBaseST); the outcomes "
             "are compared exactly. Generated; each case is named after the rc6 test it transcribes.")
    json.dump({"about": about, "cases": CASES}, open(sys.argv[1], "w"), indent=1, ensure_ascii=False)
    print(len(CASES), "cases")
