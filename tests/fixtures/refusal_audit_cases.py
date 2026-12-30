"""Generator of tests/fixtures/refusal_audit_cases.json (phase 5, Task 19): the refusal audit's cases.

The audit of Task 19 (tests/interop/rc6_refusal_map.tsv) lists every raise of proto_db v2.0.0rc6 that a semantic
write reaches. A refusal no earlier case or ported test reaches is reached here: each case drives rc6 and
protoBaseST to that refusal through the public write API (batch 9 excepted: its probe-migration and validation-report
steps call rc6's function over a patched copy of the model, and the refusal map counts the rows they reach apart, as
reached by a probe step; fix wave, ledger line 319), in the step language of the phase's case files (the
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
    begin(), {"op": "accept", "id": "p", "label": "d"}, {"op": "accept", "id": "p"},   # session.py:1027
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


# === batch 4 (pre-review round): relationship atoms, evidence as given, a migration's state ====================
IDN = {"module": "acme_idn", "source": "acme_identified", "database": "idn"}


def ref(label):
    return {"ref": label}


case(E, "a_relationship_atom_is_written_through_relate_and_unrelate_only", [
    {"op": "create", "type": "acme.idn.Order", "with": [["number", 7]], "label": "order"},
    {"op": "create", "type": "acme.idn.Item", "with": [["name", "bolt"]], "label": "item"},
    {"op": "create", "type": "acme.idn.Depot", "with": [["name", "north"]], "label": "depot"}, commit(),
    begin(None),
    {"op": "relate", "type": "acme.idn.Line", "label": "line", "version": "line_v",
     "with": [["order", ref("order")], ["item", ref("item")], ["position", 1], ["qty", 2], ["price", 5]]},
    {"op": "relate", "type": "acme.idn.Shipment", "version": "ship_v",
     "with": [["line", ref("line")], ["depot", ref("depot")], ["qty", 1]]}, commit(),
    begin(None),
    {"op": "version-note", "version": "ship_v", "name": "checked", "value": "yes"},     # entities.py:715
    {"op": "link", "source": "line", "role": "order", "target": "order"},       # entities.py:1518
    {"op": "relate", "type": "acme.idn.Line", "with": [["order", ref("order")], ["item", ref("item")],
                                                       ["position", 2], ["qty", 1], ["price", 1],
                                                       ["shipments", ref("depot")]]},  # entities.py:1745
    {"op": "unrelate", "version": "ship_v", "with": [["qty", 1]]},             # entities.py:1894
    {"op": "unrelate", "type": "acme.idn.Shipment", "with": [["line", None], ["depot", ref("depot")]]},  # :1220
    {"op": "unrelate", "version": "ship_v"},
    {"op": "unrelate", "version": "ship_v"},                                    # entities.py:1949
    commit()], **IDN)
case(S, "evidence_is_a_sequence_not_a_str", [
    begin(),
    propose("definition", CUSTOMER, DEFINITION, evidence="a source", evidence_as_given=True),   # session.py:1070
    commit()])
case(M, "a_backfilling_migration_never_goes_back_to_declared", items_seed() + renamed(f"{ITEM}.label", "title", "m")
     + [{"op": "backfill", "id": "m", "attribution": ANN, "batch": 1, "interrupt_after": 1}, begin(None),
        begin(), {"op": "label-statement", "kind": "migration", "status": "accepted", "label": "mb", "last": True},
        {"op": "replace-migration", "id": "mb", "set": {"state": "declared"}, "reason": "again"},   # session.py:1242
        commit()], module="acme_qty", source=QTY)


# === batch 5 (pre-review round): queries, periods, invariants, audits, reclassification, data types ============
R = "task19_review"
case(R, "a_verified_query_tree_is_checked_after_its_from", [
    begin(),
    query({"from": ["via", ["self"], "orders"]}),                               # entities.py:2999
    query({"aggregate": ["count"], "from": ROOT, "group_by": []}),              # entities.py:3019
    query({"aggregate": ["count"], "from": ROOT, "order_by": [[["attr", "number"], "asc"]]}),   # entities.py:3036
    commit()])
case(R, "a_record_with_a_period_holds_its_start", [
    {"op": "create", "type": "acme.vt.Contract", "with": [["number", 1]]},        # entities.py:1549 first
    {"op": "create", "type": "acme.vt.Customer", "with": [["name", "Bob"]], "label": "bob"},
    {"op": "create", "type": "acme.vt.Contract", "with": [["number", 1], ["valid_from", {"date": "2026-01-01"}],
                                                          ["customer", {"ref": "bob"}]], "label": "c"}, commit(),
    {"op": "update", "target": "c", "with": [["valid_from", None]]},           # entities.py:1640 (161)
    commit()], module="acme_vt", source="acme_valid_time", database="vt")
case(R, "an_invariant_gives_a_boolean", [
    begin(),
    {"op": "declare-type", "type": "acme.service.Tally", "label": "tally",
     "elements": [{"name": "minutes", "kind": "field", "value_type": "int"},
                  {"name": "counted", "scope": "entity", "expression": {"ast": ["attr", "minutes"]}}]},
    commit(),
    begin(), {"op": "accept", "id": "tally", "label": "tally_ok"}, commit(),
    {"op": "create", "type": "acme.service.Tally", "with": [["minutes", 3]], "label": "t"},   # constraints.py:548
    commit()])
case(R, "a_rule_is_audited_only_where_it_reads_its_own_entity", [
    {"op": "install", "module": "acme_sales"}, commit()] + [
    begin(), {"op": "extend", "type": CUSTOMER, "module": "reach", "label": "e_p", "elements": [
        {"name": "named_company", "scope": "entity", "enforced": False, "level": "described",
         "meaning": "The company is named",
         "expression": {"ast": ["!=", ["attr", "company", "name"], ["const", ""]]}}]}, commit(),
    begin(), {"op": "accept", "id": "e_p", "label": "e"}, commit(),
    begin(None),
    {"op": "audit", "rule": CUSTOMER + ".named_company"},                       # rules.py:254
    {"op": "promote", "subject": "acme.sales.OrderLine", "reason": "audited", "to": {"key_enforced": True}},  # :1514
    {"op": "promote", "subject": "acme.nope.Thing", "reason": "audited"},       # migrations.py:1352 (2000)
    commit()])
case(R, "a_reclassified_record_keeps_the_ends_that_link_it", [
    begin(),
    {"op": "declare-type", "type": "acme.sales.WebCustomer", "label": "web", "supertypes": [CUSTOMER],
     "elements": [{"name": "referrer", "target": CUSTOMER, "cardinality": "0..1", "inverse": "referred",
                   "inverse_cardinality": "many"}]},
    {"op": "declare-type", "type": "acme.sales.ShopCustomer", "label": "shop", "supertypes": [CUSTOMER]},
    commit(),
    begin(), {"op": "accept", "id": "web", "label": "web_ok"}, {"op": "accept", "id": "shop", "label": "shop_ok"},
    commit(),
    {"op": "create", "type": "acme.core.Company", "with": [["name", "ACME"]], "label": "company"},
    {"op": "create", "type": CUSTOMER, "with": [["name", "Bob"], ["credit_limit", {"decimal": "100"}],
                                                ["company", {"ref": "company"}]], "label": "w"},
    commit(),
    {"op": "reclassify", "target": "w", "type": "acme.sales.WebCustomer"}, commit(),
    {"op": "reclassify", "target": "w", "type": "acme.sales.ShopCustomer"},    # entities.py:2050
    commit()])
case(R, "a_role_holds_records_handles_or_bound_references", [
    {"op": "create", "type": "acme.core.Company", "with": [["name", "ACME"]], "label": "company"},
    {"op": "create", "type": CUSTOMER, "with": [["name", "Bob"], ["credit_limit", {"decimal": "100"}],
                                                ["company", {"ref": "company"}]], "label": "bob"},
    {"op": "create", "type": "acme.sales.Order", "with": [["number", 1], ["customer", {"ref": "bob"}],
                                                          ["company", {"ref": "company"}]], "label": "o"},
    commit(),
    {"op": "engine-with", "target": "o", "with": [["customer", 5]]}, commit(),
    {"op": "read", "target": "o", "attr": "customer"},                         # entities.py:1251
    commit()])
case(R, "a_data_type_states_a_new_type_of_the_model", [
    begin(),
    {"op": "declare-type", "type": "acme.service.Leg", "entity": {"validity": {"start": "a", "end": "b"}}},  # :782
    {"op": "declare-type", "type": "acme.service.Leg", "entity": {"sensitivity": "personal"}},   # model.py:427
    {"op": "declare-type", "type": "acme.service.Leg", "entity": {"abstract": True}},           # statements.py:787
    {"op": "declare-type", "type": "acme.service.Leg", "supertypes": ["acme.nope.Thing"]},       # :1061 (793)
    {"op": "declare-type", "type": "acme.service.Leg", "supertypes": ["acme.sales.OrderLine"]},  # :1064 (797)
    propose("data_extension", "acme.nope.Thing", {"elements": [], "extends": "acme.nope.Thing",
                                                  "module": "data:x"}),       # statements.py:251 (841)
    {"op": "extend", "type": CUSTOMER, "module": "", "elements": []},           # statements.py:659 (603)
    commit()])
for group, extra in (("task19_code_supertypes", {"supertypes": [CUSTOMER]}),        # statements.py:806
                     ("task19_code_elements", {"elements": [                         # statements.py:812
                         {"name": "site", "kind": "field", "value_type": "int", "required": True},
                         {"name": "inspector", "kind": "field", "value_type": "str"}]})):
    case(group, "code_installed_over_a_data_type_that_states_another_" + group.split("_")[-1], [
        begin(), {"op": "declare-type", "type": "acme.service.Inspection", "label": "insp", **extra}, commit(),
        begin(), {"op": "accept", "id": "insp", "label": "insp_ok"}, commit(),
        {"op": "import-code", "module": "acme_service"}, {"op": "install", "module": "acme_service"},
        commit()], source="lazy:acme_service")
case(R, "an_exception_names_the_rule_where_it_is_declared", rules_seed() + [
    begin(),
    {"op": "declare-type", "type": "acme.sales.WebCustomer", "label": "web", "supertypes": [CUSTOMER]}, commit(),
    begin(), {"op": "accept", "id": "web", "label": "web_ok"}, commit(),
    begin(),
    propose("rule_exception", "acme.sales.WebCustomer.limit_cap", {"cell": "x"}),   # statements.py:292
    commit()], source=PROMO)


# === batch 6 (pre-review round): what each migration op may change ============================================
case(R, "a_migration_changes_what_its_op_changes", items_seed() + [
    begin(None),
    migration("change_type", "acme.inv.Bin.items", to={"value_type": "str"}, conversion=["attr", "items"]),  # :1436
    migration("relax", f"{ITEM}.label", to={"required": True}),                 # migrations.py:1493 (1484)
    migration("relax", "acme.inv.Bin.items", to={"cardinality": "0..1"}),      # migrations.py:1488
    migration("relax", f"{ITEM}.qty", to={"cardinality": "many"}),             # migrations.py:1488
    commit(),
    begin(ANN, tx="p"),
    {"op": "promote", "subject": "acme.inv.Bin.items", "reason": "audited", "to": {"cardinality": "1..*"}, "tx": "p"},
    {"op": "create", "type": "acme.inv.Bin", "with": [["name", "B2"]], "tx": "p"},
    commit("p")], module="acme_qty", source=QTY)                         # constraints.py:275 (2179)
case(R, "a_relaxed_or_tightened_rule_is_one_the_engine_enforces", mig_seed() + cells_seed() + [
    begin(), {"op": "extend", "type": CUSTOMER, "module": "reach", "label": "e_p", "elements": [
        {"name": "named_company", "scope": "entity", "enforced": False, "level": "described",
         "meaning": "The company is named",
         "expression": {"ast": ["!=", ["attr", "company", "name"], ["const", ""]]}}]}, commit(),
    begin(), {"op": "accept", "id": "e_p", "label": "e"}, commit(),
    begin(None),
    migration("relax", CUSTOMER + ".invariant_9d9f212a", to={"enforced": False, "level": "loud"}),   # :1495
    migration("tighten", CUSTOMER + ".named_company", to={"enforced": True}),   # migrations.py:1567
    migration("change_type", "acme.sales.Order.state", to={"value_type": "int"}, conversion=["attr", "state"]),  # :1448
    migration("relation_to_relationship", f"{CUSTOMER}.liked",
              to={"member": "customer", "relationship": "acme.sales.Liking", "role": "target"}),   # :1636
    commit()], source=MIG)
case(R, "a_field_an_index_path_reads_keeps_its_role", [
    begin(None),
    migration("attribute_to_role", "acme.keyed.Maker.name", to={"name": "owner", "target": "acme.keyed.Shelf"},
              conversion=["attr", "name"]),                                     # migrations.py:1418 (1581)
    commit()], module="acme_keyed", source="acme_keyed", database="keyed")
case(R, "a_key_part_keeps_its_kind", [
    begin(None),
    migration("change_type", "acme.idn.Line.position", to={"value_type": "str"},
              conversion=["attr", "position"]),                                 # migrations.py:1419 (978)
    migration("change_type", "acme.idn.Order.number", to={"value_type": "str"}, conversion=["attr", "number"]),  # :1426
    migration("promote_note", "acme.idn.Order.number"),                         # migrations.py:1604
    commit()], **IDN)


# === batch 7 (pre-review round): what a data extension lets a migration meet ===================================
UML = {"module": "acme_uml", "source": "acme_uml", "database": "uml"}
case(R, "an_enumeration_becomes_structural_over_its_defaults", [
    begin(), {"op": "extend", "type": "acme.uml.Ticket", "module": "shades", "label": "e_p", "elements": [
        {"name": "shade", "kind": "field", "value_type": "str", "enumeration": "acme.uml.Tag", "values": ["red", "blue"],
         "default": "green"}]},
    commit(),
    begin(), {"op": "accept", "id": "e_p", "label": "e"}, commit(),
    begin(None),
    migration("tighten", "acme.uml.Ticket.tag", to={"enforced": True}),         # migrations.py:1551
    commit()], **UML)
case(R, "a_relation_becomes_a_relationship_of_its_own_ends", mig_seed() + cells_seed() + [
    begin(), {"op": "extend", "type": CUSTOMER, "module": "watching", "label": "w_p", "elements": [
        {"name": "watched", "target": "acme.core.Company", "cardinality": "many"}]},
    {"op": "extend", "type": "acme.sales.Liking", "module": "weights", "elements": [
        {"name": "weight", "kind": "field", "value_type": "int", "required": True}]},   # statements.py:951
    commit(),
    begin(), {"op": "accept", "id": "w_p", "label": "w"}, commit(),
    begin(None),
    migration("relation_to_relationship", f"{CUSTOMER}.watched", to=LIKING),   # migrations.py:1639
    commit()], source=MIG)
case(R, "a_data_type_and_a_data_extension_compose_with_the_model", [
    begin(),
    {"op": "declare-type", "type": "acme.uml.Tag"},                             # statements.py:354
    {"op": "extend", "type": "acme.uml.Ticket", "module": "first", "label": "a_p", "elements": [
        {"name": "nickname", "kind": "field", "value_type": "str"}]},
    {"op": "extend", "type": "acme.uml.Ticket", "module": "second", "label": "b_p", "elements": [
        {"name": "nickname", "kind": "field", "value_type": "int"}]},
    commit(),
    begin(), {"op": "accept", "id": "a_p", "label": "a"}, commit(),
    begin(), {"op": "accept", "id": "b_p", "label": "b"},                       # statements.py:887
    commit()], **UML)
case(R, "a_data_type_composes_with_the_statements_in_force", [
    begin(),
    {"op": "declare-type", "type": "acme.service.Lead", "elements": [
        {"name": "owner", "target": CUSTOMER, "cardinality": "0..1", "inverse": "orders",
         "inverse_cardinality": "many"}]},                                      # statements.py:951
    {"op": "declare-type", "type": "acme.service.Lead", "elements": [
        {"name": "owner", "target": CUSTOMER, "cardinality": "0..1", "inverse": "name",
         "inverse_cardinality": "many"}]},                                      # statements.py:951
    commit()])


# === batch 8 (pre-review round): a commit whose catalog a concurrent install changed ===========================
case(R, "the_union_of_two_concurrent_installs_is_built_at_commit", [
    {"op": "install", "module": "acme_qty"}, commit(),
    begin(), migration("rename", f"{ITEM}.label", to={"name": "title"}, label="m_p"), commit(),
    begin(None, tx="a"), {"op": "install", "module": "acme_qty_reuse", "tx": "a"},
    begin(ANN, tx="b"), {"op": "accept", "id": "m_p", "label": "m", "tx": "b"}, commit("b"),
    commit("a")], module="acme_qty", source=QTY)                            # transactions.py:4182
import migration_cases as _mc
_OLD = next(c for c in _mc.CASES if c["name"] == "a_promotion_accepts_an_int_stored_in_a_decimal_field")
case(R, "a_write_before_a_promotion_is_checked_at_commit", [
    begin(None),
    {"op": "label-cell", "prefix": "acme.sales.Customer#", "label": "customer"},
    begin(ANN, tx="p"),
    {"op": "update", "target": "customer", "with": [["credit_limit", 2000.5]], "tx": "p"},
    {"op": "promote", "subject": f"{CUSTOMER}.credit_limit", "reason": "a limit is an amount",
     "to": {"value_type_enforced": True}, "tx": "p"},
    commit("p")],                                                       # migrations.py:2174 (2489)
    database=_OLD["database"], module=None, source=_OLD["source"], earlier=_OLD["earlier"],
    seed_steps=_OLD["seed_steps"])
case(R, "a_statement_is_checked_against_the_elements_it_composes_into", [
    begin(),
    propose("pref_label", CUSTOMER + ".invariant_9d9f212a", {"en": "Limit"}),  # statements.py:266 (1426)
    propose("rule_level", CUSTOMER + ".name", "warned"),                       # statements.py:285 (1485)
    propose("defined_concept", "acme.nope.Thing.big", [">", ["attr", "x"], ["const", 1]]),   # :316 (1461)
    propose("definition", CUSTOMER + ".nope", DEFINITION),                     # statements.py:254 (1401)
    commit()])
case(R, "a_database_of_the_space_is_opened_by_its_name", [
    {"op": "open-database", "name": "nope"},                                   # transactions.py:2752 (2813)
    begin(), commit()])

# === batch 9 (pre-review round): what no fixture module declares, over a patched copy of the model ============
# probe-migration: rc6 migrations.declared (and check_declarable) over a copy of the session's model with each
# [path, value] of "patch" put over it (a {"name": n} part picks the element of a list named n); the same call of
# protoBaseST's PBMigrations. What a relationship of a module could declare, no fixture module declares.
LIKING_ROLES = ["entities", "acme.sales.Liking", "roles"]
LIKING_FIELDS = ["entities", "acme.sales.Liking", "attributes"]
case(R, "a_relation_becomes_a_relationship_of_plain_atoms", mig_seed() + cells_seed() + [
    begin(None),
    {"op": "probe-migration", "migration": "relation_to_relationship", "subject": f"{CUSTOMER}.liked", "to": LIKING,
     "patch": [[LIKING_ROLES + [{"name": "target"}, "index_by"], ["since"]]]},          # migrations.py:1642
    {"op": "probe-migration", "migration": "relation_to_relationship", "subject": f"{CUSTOMER}.liked", "to": LIKING,
     "patch": [[LIKING_FIELDS + [{"name": "since"}, "kind"], "computed_stored"]]},      # migrations.py:1646
    {"op": "probe-migration", "migration": "relation_to_relationship", "subject": f"{CUSTOMER}.liked", "to": LIKING,
     "patch": [[LIKING_FIELDS + [{"name": "since"}, "required"], True]]},               # migrations.py:1670
    {"op": "probe-migration", "migration": "rename", "subject": "acme.sales.Order.number", "to": {"name": "seq"},
     "before": True, "patch": [[["entities", "acme.sales.OrderLine", "roles", {"name": "product"}, "index_by"],
                                ["number"]]]},                                           # migrations.py:1471
    {"op": "validation-report", "fields": {"checked": 1, "conforming": 2, "exempted": 0, "kind": "audit",
                                           "rule": "acme.sales.Customer.limit_cap", "version": 4}},   # atoms.py:637
    commit()], source=MIG)
case(R, "an_enumeration_becomes_structural_over_the_defaults_of_its_fields", [
    begin(None),
    {"op": "probe-migration", "migration": "tighten", "subject": "acme.uml.Ticket.tag", "to": {"enforced": True},
     "patch": [[["entities", "acme.uml.Ticket", "attributes", {"name": "note"}, "enumeration"], "acme.uml.Tag"],
               [["entities", "acme.uml.Ticket", "attributes", {"name": "note"}, "default"], "green"]]},  # :1551
    commit()], **UML)

# === batch 10 (fix round 1): what the review found reachable =================================================
F = "task19_fix1"
EW = {"module": "ew_base", "database": "ew", "source": None}
case(F, "a_link_meets_an_inverse_end_the_engine_left_out_of_step", [
    {"op": "create", "type": "ew.Region", "label": "r", "with": [["name", "North"]]},
    {"op": "create", "type": "ew.Shop", "label": "s", "with": [["name", "Main"], ["city", "Lyon"], ["region", {"ref": "r"}]]},
    commit(), begin(None),
    {"op": "raw-new", "name": "ew.Shop#t19copy", "like": "s", "with": [], "label": "s2"},
    {"op": "unlink", "source": "s2", "role": "region", "target": "r"},          # entities.py:1473 (1683)
    {"op": "engine-with", "target": "s", "with": [["region", None]]},
    {"op": "link", "source": "s", "role": "region", "target": "r"},             # entities.py:1466 (1681)
    commit()], **EW)
case(F, "an_atom_is_unrelated_by_its_version_not_by_an_entity_record", mig_seed() + cells_seed() + [
    begin(None),
    {"op": "unrelate", "stored": "bob"},                                        # entities.py:1905
    commit()], source=MIG)
case(F, "a_relax_or_a_tighten_converts_nothing", mig_seed() + cells_seed() + [
    begin(None),
    migration("relax", "acme.catalog.Product.name", to={"required": False}, conversion=["attr", "name"]),  # :1463
    migration("relation_to_relationship", f"{CUSTOMER}.liked", to=LIKING,
              conversion={"since": ["const", 5]}),                              # migrations.py:1664
    commit()], source=MIG)
case(F, "a_value_type_enforced_after_its_tighten_was_declared", [
    begin(None),
    {"op": "probe-migration", "migration": "tighten", "subject": f"{CUSTOMER}.credit_limit",
     "to": {"value_type_enforced": True}, "before": True,
     "patch": [[["modules", "acme_sales", "value_types_enforced"], True]]},     # migrations.py:1529 (1365)
    commit()],
    database=_OLD["database"], module=None, source=_OLD["source"], earlier=_OLD["earlier"],
    seed_steps=_OLD["seed_steps"])

case(F, "an_acceptance_policy_that_accepts_the_proposal_again", [
    begin(),
    propose("definition", CUSTOMER, DEFINITION, label="d_p"),
    {"op": "accept", "id": "d_p", "label": "d"},                                # transactions.py:3982
    commit()], policy="reentrant")

SELF = {"module": "ew_self", "database": "ew", "source": None}
case(F, "an_end_that_is_its_own_inverse_links_a_person_to_herself", [
    {"op": "create", "type": "ew.Person", "label": "p", "with": [["name", "Ann"]]},
    commit(), begin(None),
    {"op": "link", "source": "p", "role": "friends", "target": "p"},             # entities.py:1466
    commit(), begin(None),
    {"op": "engine-with", "target": "p", "with": [["friends", {"list": ["p"]}]]},
    {"op": "unlink", "source": "p", "role": "friends", "target": "p"},           # entities.py:1473
    commit()], **SELF)

FILE_EW = {"module": "ew_base", "database": "ew", "source": None, "file": True}
case(F, "a_union_another_process_made_unbuildable_is_refused_at_its_import_round", [
    {"op": "install", "module": "ew_cyc_y"},
    {"op": "other-writer-install", "module": "ew_cyc_x"},
    commit()], **FILE_EW)                                                              # transactions.py:4223
case(F, "every_import_round_of_a_commit_meets_another_install", [
    {"op": "install", "module": "ew_self"},
    {"op": "other-writer-install", "module": "ew_chain_1"},
    {"op": "arm-chain"},
    commit(),                                                                          # transactions.py:4348
    {"op": "arm-chain", "off": True}], directory="chain", **FILE_EW)

case(F, "an_intent_its_module_shadows_with_a_plain_value_is_refused_when_read", [
    {"op": "install", "module": "ew_code"}, commit(), begin(None),
    {"op": "create", "type": "ew.CodeBox", "label": "b", "with": [["label", "a"]]},
    {"op": "read", "target": "b", "attr": "label_of"}], **EW)                         # entities.py:1303

RATING = {"name": "rating", "kind": "field", "value_type": "int", "meaning": "The rating"}
case(F, "a_data_extension_enforces_its_value_type_over_a_record_the_transaction_wrote_before", [
    {"op": "create", "type": "ew.Region", "label": "g", "with": [["name", "North"]]},
    {"op": "create", "type": "ew.Shop", "label": "s", "with": [["name", "S"], ["region", {"ref": "g"}]]}, commit(),
    begin(), {"op": "extend", "type": "ew.Shop", "elements": [RATING], "label": "r_p"}, commit(),
    begin(),
    {"op": "raw-new", "name": "ew.Shop#t19rated", "like": "s", "with": [["rating", "high"]], "label": "s2"},
    {"op": "update", "target": "s2", "with": [["name", "T"]]},
    {"op": "accept", "id": "r_p", "label": "r"},
    commit()], **EW)                                                                  # migrations.py:2489

case(F, "a_data_type_named_like_an_element_a_migration_is_about", [
    begin(), {"op": "declare-migration", "migration": "rename", "subject": "ew.Shop.city", "to": {"name": "town"},
              "label": "m_p"}, commit(),
    begin(), {"op": "accept", "id": "m_p", "label": "m"}, commit(),
    begin(), {"op": "declare-type", "type": "ew.Shop.city", "label": "t_p",                # statements.py:1530
              "elements": [{"name": "zip", "kind": "field", "value_type": "str"}]}], **EW)  # (and :1031)
case(F, "a_data_type_named_like_a_rule_a_level_is_about", rules_seed() + [
    begin(), propose("rule_level", RULE, "warned", label="l_p"), commit(),
    begin(), {"op": "accept", "id": "l_p", "label": "l"}, commit(),
    begin(), {"op": "declare-type", "type": RULE, "label": "t_p",                          # statements.py:1485
              "elements": [{"name": "zip", "kind": "field", "value_type": "str"}]}],      # (and :1031)
     module="acme_sales", source=PROMO)

case(F, "a_data_type_proposed_as_an_item_names_its_module", [
    begin(None), propose("data_type", "ew.Visit", {"extends": "ew.Visit", "module": "visits",
                                                   "entity": {"kind": "entity"}}),           # statements.py:603
    propose("data_type", "ew.Visit", {"extends": "ew.Visit", "module": "data:visits",
                                      "entity": {"kind": "entity"}})], **EW)

BIG = [">", ["attr", "stock"], ["const", 10]]
case(F, "a_defined_concept_retracted_while_a_subtype_copy_is_described", [
    begin(), {"op": "declare-type", "type": "ew.BigShop", "label": "b_p", "supertypes": ["ew.Shop"]},
    {"op": "accept", "id": "b_p", "label": "b"},
    propose("defined_concept", "ew.Shop.big", BIG, label="c_p"), {"op": "accept", "id": "c_p", "label": "c"},
    commit(),
    begin(), propose("definition", "ew.BigShop.big", {"en": "A big shop"}, label="d_p"),
    {"op": "accept", "id": "d_p", "label": "d"}, commit(),
    begin(), {"op": "retract", "id": "c", "reason": "unused"},
    commit()], **EW)                                                                    # statements.py:1401

case(F, "a_promotion_whose_field_the_same_transaction_renames", [
    begin(), {"op": "promote", "subject": "ew.Shop.city", "to": {"required": True}, "reason": "audited"},
    {"op": "declare-migration", "migration": "rename", "subject": "ew.Shop.city", "to": {"name": "town"},
     "label": "m_p"}, {"op": "accept", "id": "m_p", "label": "m"},
    commit()], **EW)                                                                    # migrations.py:2000

LN = {"module": "acme_ln", "source": "acme_lineage", "database": "ln"}
case(F, "a_role_bound_by_lineage_an_engine_write_points_at_a_record_without_a_period", [
    {"op": "create", "type": "acme.ln.Customer", "with": [["name", "ann"]], "label": "cu"},
    {"op": "create", "type": "acme.ln.Product", "with": [["name", "bolt"]], "label": "bolt"}, commit(),
    begin(None), {"op": "engine-with", "target": "cu", "with": [["contract", ref("bolt")]]}, commit(),
    begin(None), {"op": "read", "target": "cu", "attr": "contract"}], **LN)               # entities.py:1132
case(F, "a_record_with_a_period_an_engine_write_left_without_its_start", [
    {"op": "create", "type": "acme.ln.Contract", "with": [["number", 1], ["valid_from", {"date": "2026-01-01"}]],
     "label": "k"}, commit(),
    begin(None), {"op": "raw-new", "name": "acme.ln.Contract#t19open", "like": "k",
                  "with": [["valid_from", None]], "label": "k2"},
    {"op": "update", "target": "k2", "with": [["number", 2]]}, commit()], **LN)        # constraints.py:161

case(F, "an_identified_atom_whose_role_an_engine_write_cleared_is_unrelated", [
    {"op": "create", "type": "acme.ln.PriceList", "with": [["name", "retail"]], "label": "list"},
    {"op": "create", "type": "acme.ln.Product", "with": [["name", "bolt"]], "label": "bolt"}, commit(),
    begin(None), {"op": "relate", "type": "acme.ln.Price", "label": "p",
                  "with": [["pricelist", ref("list")], ["product", ref("bolt")], ["price", 100],
                           ["valid_from", {"date": "2026-01-01"}]]}, commit(),
    begin(None), {"op": "engine-with", "target": "p", "with": [["pricelist", None]]}, commit(),
    begin(None), {"op": "unrelate", "target": "p"}, commit()], **LN)                    # entities.py:2000

case(F, "an_install_gives_a_key_over_a_field_a_change_of_type_moved", [
    begin(ANN), {"op": "declare-migration", "migration": "change_type", "subject": "acme.lc.Item.grade",
                 "to": {"value_type": "int"}, "conversion": ["const", 0], "label": "m_p"},
    {"op": "accept", "id": "m_p", "label": "m"}, commit(),
    begin(ANN), {"op": "install", "module": "t19_lc_grade_key"}, commit()],                 # migrations.py:978
     module="acme_lc", source="acme_lifecycle", database="lc")

if __name__ == "__main__":
    about = ("The refusal audit's cases of phase 5, Task 19 (tests/interop/rc6_refusal_map.tsv): each reaches, "
             "through the public write API, a refusal of proto_db v2.0.0rc6 that no earlier case or ported test "
             "reaches, except the probe-migration and validation-report steps, which call rc6's function over a "
             "patched copy of the model. The step language is migration_cases.json's. Recorded with the other case files into "
             "tests/fixtures/refusal_cases.json (tests/interop/py_rc6_refusal_cases.py) and crossed by "
             "tests/interop/semantic_refusals_crossed.sh. Generated.")
    json.dump({"about": about, "cases": CASES}, open(sys.argv[1], "w"), indent=1, ensure_ascii=False)
    print(len(CASES), "cases")
