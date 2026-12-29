"""Generator of tests/fixtures/refusal_audit_cases.json (phase 5, Task 19): the refusal audit's cases.

The audit of Task 19 (tests/interop/rc6_refusal_map.tsv) lists every raise of proto_db v2.0.0rc6 that a semantic
write reaches. A refusal no earlier case or ported test reaches is reached here: each case drives rc6 and
protoBaseST to that refusal through the public write API, in the step language of the phase's case files (the
'about' of migration_cases.json). The cases enter the recorded refusal set (tests/interop/py_rc6_refusal_cases.py,
tests/fixtures/refusal_cases.json), whose crossed run (tests/interop/semantic_refusals_crossed.sh) checks, at each
refused step, protoBaseST's class and text and that nothing was written. A case names the area it audits; a step's
comment names the rc6 raise it reaches (file:line at the tag v2.0.0rc6).

Usage: python3 refusal_audit_cases.py <out.json>. Pure Python, no proto_db: the cases are data."""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))     # migration_cases.py, its neighbour
from migration_cases import ANN, ITEM, MIG, PROMO, QTY, RULE, begin, cells_seed, commit, items_seed, mig_seed, renamed, rules_seed

CASES = []


def case(group, name, steps, module="acme_sales", source="kit:acme_sales", database="db", **extra):
    CASES.append({"group": group, "name": name, "database": database, "module": module, "source": source,
                  **extra, "steps": steps})


def propose(kind, subject, value, **kw):
    return {"op": "propose", "kind": kind, "subject": subject, "value": value, **kw}


def migration(op, subject, **kw):
    return {"op": "declare-migration", "migration": op, "subject": subject, **kw}


CUSTOMER = "acme.sales.Customer"
DEFINITION = {"en": "A customer: a company or a person that has placed at least one order"}

# A map a refusal quotes is written with its keys in sorted order (see ROOT below).
# === task19_statements: the checks of a statement's fields (statements.py check_statement, session.py propose) ===
S = "task19_statements"
case(S, "a_proposal_is_checked_field_by_field", [
    begin(),
    propose("definition", "", DEFINITION),                                      # statements.py:223
    propose("definition", "acme_sales:open_orders", DEFINITION),                # statements.py:239
    propose("data_extension", f"{CUSTOMER}.name", {}),                          # statements.py:262
    propose("verified_query", CUSTOMER, "the open orders"),                     # statements.py:475
    propose("data_extension", CUSTOMER, {"elements": [], "extends": CUSTOMER, "module": "nodata"}),   # :598
    propose("data_type", "acme.sales.Lead", "a lead"),                          # statements.py:614
    propose("data_type", "acme.sales.Lead", {"module": "data:leads", "extends": "acme.sales.Lead",
                                             "entity": {"kind": "relationship"}, "elements": []}),   # :619
    propose("definition", CUSTOMER, DEFINITION, evidence=[1]),                  # session.py:1070
    propose("definition", CUSTOMER, DEFINITION, qualifiers="en"),               # session.py:1079
    commit()])
case(S, "an_extension_and_a_data_type_are_checked_before_they_are_proposed", [
    begin(),
    {"op": "extend", "type": "", "elements": []},                               # statements.py:661
    {"op": "extend", "type": CUSTOMER, "elements": "nickname"},                 # statements.py:663
    {"op": "extend", "type": CUSTOMER, "elements": ["nickname"]},               # statements.py:667
    {"op": "extend", "type": CUSTOMER, "elements": [], "entity": "a customer"},  # statements.py:675
    {"op": "declare-type", "type": "acme.sales.Lead", "supertypes": CUSTOMER},  # statements.py:695
    {"op": "declare-type", "type": "acme.sales.Lead", "entity": "a lead"},      # statements.py:700
    commit()])
case(S, "a_retraction_states_its_reason", [
    begin(), propose("definition", CUSTOMER, DEFINITION, label="p"), commit(),
    begin(), {"op": "accept", "id": "p", "label": "d"}, commit(),
    begin(), {"op": "retract", "id": "d"}, commit()])                           # statements.py:1133

# === task19_entities: the refusals of the entity writes (entities.py Operations) ===============================
E = "task19_entities"
case(E, "an_end_without_an_inverse_holds_a_member_once", items_seed() + [
    begin(None),
    {"op": "link", "source": "bin", "role": "items", "target": "i0"},           # entities.py:1466
    {"op": "create", "type": ITEM, "with": [["qty", 1]], "label": "i2"},
    {"op": "unlink", "source": "bin", "role": "items", "target": "i2"},         # entities.py:1473
    {"op": "invoke", "target": "i0", "intent": ""},                             # entities.py:2122
    commit()], module="acme_qty", source=QTY)
case(E, "an_alias_and_its_name_are_never_both_given", items_seed() + renamed(f"{ITEM}.label", "title", "m") + [
    begin(None),
    {"op": "create", "type": ITEM, "with": [["label", "a"], ["title", "b"]]},   # entities.py:1531
    {"op": "update", "target": "i0", "with": [["label", "a"], ["title", "b"]]},  # entities.py:1614
    commit()], module="acme_qty", source=QTY)
case(E, "an_atom_whose_roles_have_no_inverse_is_held_by_no_end", mig_seed() + cells_seed() + [
    begin(None),
    {"op": "unrelate", "type": "acme.sales.Liking",
     "with": [["customer", {"ref": "bob"}], ["target", {"ref": "widget"}]]},    # entities.py:1927
    commit()], source=MIG)

# === task19_migrations: the checks of a migration (migrations.py check_declarable, promote, backfill) ==========
M = "task19_migrations"
case(M, "a_declared_migration_is_checked_op_by_op", items_seed() + [
    begin(None),
    migration("rename", "acme.nope.Thing", to={"name": "thing"}),               # migrations.py:1399
    migration("rename", "acme.kind.Sub.size", to={"name": "bulk"}),             # migrations.py:1405
    migration("rename", f"{ITEM}.label", to={"name": "1 label"}),               # migrations.py:1440
    migration("change_type", f"{ITEM}.qty", to={"value_type": "colour"}, conversion=["attr", "qty"]),  # :1445
    migration("change_type", f"{ITEM}.qty", to={"value_type": "str"}),          # migrations.py:1451
    migration("retire", f"{ITEM}.label", conversion=["attr", "label"]),         # migrations.py:1456
    migration("rename", f"{ITEM}.label", to={"name": "caption"}, conversion=["attr", "label"]),   # :1463
    migration("change_type", f"{ITEM}.qty", to={"value_type": "str"}, conversion=5),          # :1308
    migration("change_type", f"{ITEM}.qty", to={"value_type": "str"}, conversion=["frobnicate", 1]),  # :1313
    migration("relax", f"{ITEM}.label", to={"required": False}),                # migrations.py:1484
    migration("attribute_to_role", f"{ITEM}.label", to={"name": "owner", "target": "acme.nope.Owner"},
              conversion=["attr", "label"]),                                    # migrations.py:1588
    migration("relation_to_relationship", "acme.inv.Bin.items",
              to={"relationship": ITEM, "role": "bin", "member": "item"}),      # migrations.py:1624
    commit()], module="acme_qty", source=QTY)
case(M, "a_promotion_names_a_rule_a_field_or_an_end", items_seed() + [
    begin(None),
    {"op": "promote", "subject": ITEM, "reason": "audited"},                    # migrations.py:2000
    {"op": "promote", "subject": f"{ITEM}.qty", "reason": "audited", "to": "required"},   # migrations.py:2096
    commit()], module="acme_qty", source=QTY)
case(M, "a_backfill_batch_is_a_positive_int", items_seed() + renamed(f"{ITEM}.label", "title", "m") + [
    {"op": "backfill", "id": "m", "attribution": ANN, "batch": 0}, begin(None)],    # migrations.py:1863
    module="acme_qty", source=QTY)
case(M, "a_migration_state_only_advances", items_seed() + renamed(f"{ITEM}.label", "title", "m") + [
    begin(),
    {"op": "replace-migration", "id": "m", "set": {"state": "finished"}, "reason": "done"},   # session.py:1236
    commit()], module="acme_qty", source=QTY)


# === batch 2: a verified query's tree (entities.py check_query), more migrations, the transaction's own checks ===
ROOT = ["root", "orders"]
# A map a refusal quotes is written with its keys in sorted order: rc6 quotes it in insertion order, and protoBaseST
# reads a case's JSON maps without their order (a protoST Dictionary), so only sorted keys quote alike.


def query(tree):
    return propose("verified_query", CUSTOMER, {"question": "q", "tree": tree})


case(S, "a_verified_query_tree_is_checked_term_by_term", [
    begin(),
    query("the open orders"),                                                   # entities.py:2986
    query({"from": 5}),                                                         # entities.py:2992
    query({"from": ["attr", "orders"]}),                                        # entities.py:2999
    query({"from": ROOT, "select": "number"}),                                  # entities.py:3005
    query({"from": ROOT, "aggregate": ["median", ["attr", "number"]]}),        # entities.py:3010
    query({"from": ROOT, "group_by": []}),                                      # entities.py:3019
    query({"from": ROOT, "aggregate": ["count"], "order_by": [["attr", "number"]]}),   # entities.py:3036
    query({"from": ROOT, "of_type": 5}),                                        # entities.py:3041
    propose("migration", f"{CUSTOMER}.name", {"op": "rename", "state": "declared", "to": {"name": "title"}},
            qualifiers={"lang": "en"}),                                         # statements.py:1109
    commit()])
case(S, "a_statement_is_superseded_once_in_a_transaction", [
    begin(), propose("definition", CUSTOMER, DEFINITION, label="p"), commit(),
    begin(), {"op": "accept", "id": "p", "label": "d"}, {"op": "accept", "id": "p"},   # transactions.py:3982
    commit()])
case(S, "an_attribution_is_checked_when_the_transaction_begins", [
    begin({"agent": 5}),                                                        # transactions.py:606
    commit()])
case(M, "a_migration_op_is_one_this_revision_declares", items_seed() + [
    begin(None),
    migration("explode", f"{ITEM}.label"),                                      # migrations.py:1347
    migration("change_type", ITEM, to={"value_type": "str"}, conversion=["attr", "qty"]),      # migrations.py:1436
    migration("relax", f"{ITEM}.label", to={"required": False}, conversion=["attr", "label"]),  # migrations.py:1463
    migration("tighten", f"{ITEM}.heavy", to={"required": True}),               # migrations.py:1557
    migration("tighten", f"{ITEM}.qty", to={"value_type_enforced": True}),      # migrations.py:1529
    migration("attribute_to_role", f"{ITEM}.qty", to={"name": "owner", "target": "acme.inv.Bin"},
              conversion=["attr", "qty"]),                                      # migrations.py:1578
    migration("attribute_to_role", f"{ITEM}.label", to={"name": "1 owner", "target": "acme.inv.Bin"},
              conversion=["attr", "label"]),                                    # migrations.py:1584
    migration("attribute_to_role", f"{ITEM}.label", to={"name": "owner", "target": "acme.inv.Bin"}),   # :1591
    commit()], module="acme_qty", source=QTY)
case(M, "a_retired_element_takes_no_migration", items_seed()
     + [begin(), migration("retire", f"{ITEM}.label", label="r_p"), commit(),
        begin(), {"op": "accept", "id": "r_p", "label": "r"}, commit(),
        begin(None), migration("rename", f"{ITEM}.label", to={"name": "caption"}),   # migrations.py:1403
        commit()], module="acme_qty", source=QTY)
case(M, "a_backfill_runs_a_migration_in_force_only", items_seed()
     + [begin(), migration("rename", f"{ITEM}.label", to={"name": "title"}, label="m_p"), commit(),
        {"op": "backfill", "id": "m_p", "attribution": ANN}, begin(None)],      # migrations.py:1706
     module="acme_qty", source=QTY)
case(M, "a_complete_migration_never_goes_back", items_seed() + renamed(f"{ITEM}.label", "title", "m")
     + [{"op": "backfill", "id": "m", "attribution": ANN}, begin(None)]
     + [begin(), {"op": "replace-migration", "id": "m", "set": {"state": "declared"}, "reason": "again"},
        commit()], module="acme_qty", source=QTY)                               # session.py:1242
LIKING = {"relationship": "acme.sales.Liking", "role": "customer", "member": "target"}
case(M, "a_relation_to_relationship_is_checked", mig_seed() + cells_seed() + [
    begin(None),
    migration("relation_to_relationship", f"{CUSTOMER}.liked",
              to={"relationship": "acme.sales.Liking", "role": "fan", "member": "thing"},
              conversion={"since": ["const", "2026-11-30"]}),                   # migrations.py:1633
    migration("relation_to_relationship", f"{CUSTOMER}.liked", to=LIKING, conversion=["const", 1]),   # :1649
    migration("relation_to_relationship", f"{CUSTOMER}.liked", to=LIKING,
              conversion={"colour": ["const", "red"]}),                         # migrations.py:1657
    migration("relax", "acme.sales.Liking", to={"key_enforced": False}),
    migration("tighten", "acme.sales.Liking", to={"key_enforced": True}),       # migrations.py:1514
    {"op": "unrelate", "type": 5, "with": []},                                  # entities.py:1943
    commit()], source=MIG)
case(M, "a_rule_is_relaxed_to_a_level_and_never_retired", rules_seed() + cells_seed() + [
    begin(None),
    migration("relax", RULE, to={"enforced": False, "level": "loud"}),          # migrations.py:1495
    migration("retire", RULE),                                                  # migrations.py:1454
    commit()], source=PROMO)


# === batch 3: a migration accepted after the model changed under it (migrations.py check_declarable at accept) ===
case(M, "a_migration_is_checked_again_when_it_is_accepted", items_seed() + [
    begin(), migration("rename", f"{ITEM}.label", to={"name": "title"}, label="a_p"),
    migration("rename", f"{ITEM}.label", to={"name": "caption"}, label="b_p"), commit(),
    begin(), {"op": "accept", "id": "a_p", "label": "a"}, commit(),
    begin(), {"op": "accept", "id": "b_p"}, commit()],                          # migrations.py:1399
    module="acme_qty", source=QTY)
case(M, "a_migration_declared_before_a_change_of_its_element_is_declared_again", items_seed() + [
    begin(), migration("rename", f"{ITEM}.weight", to={"name": "grams"}, label="a_p"),
    migration("change_type", f"{ITEM}.weight", to={"value_type": "float"}, conversion=["attr", "weight"],
              label="b_p"), commit(),
    begin(), {"op": "accept", "id": "b_p", "label": "b"}, commit(),
    begin(), {"op": "accept", "id": "a_p"}, commit()],                          # migrations.py:1409
    module="acme_qty", source=QTY)


if __name__ == "__main__":
    about = ("The refusal audit's cases of phase 5, Task 19 (tests/interop/rc6_refusal_map.tsv): each reaches, "
             "through the public write API, a refusal of proto_db v2.0.0rc6 that no earlier case or ported test "
             "reaches. The step language is migration_cases.json's. Recorded with the other case files into "
             "tests/fixtures/refusal_cases.json (tests/interop/py_rc6_refusal_cases.py) and crossed by "
             "tests/interop/semantic_refusals_crossed.sh. Generated.")
    json.dump({"about": about, "cases": CASES}, open(sys.argv[1], "w"), indent=1, ensure_ascii=False)
    print(len(CASES), "cases")
