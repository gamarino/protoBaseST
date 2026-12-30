"""Generator of tests/fixtures/uml_cases.json (phase 5, Task 16): each case transcribes one rc6 test whose writes
reach an ER/UML addition of D84 (abstract, complete and disjoint types, multiplicity bounds, enforced enumerations,
lifecycles, relationship keys), or one the pre-flight routed here by that reach.

Run through tests/fixtures/record_uml_cases.sh, which writes the cases into a new directory, compares them with the
committed fixture byte for byte and checks the pinned count and SHA-256 (decision P5-3). Usage:
python3 uml_cases.py <out.json>. Pure Python, no proto_db: the cases are data; the rc6 half runs them
(tests/interop/py_rc6_entity_writes.py) and protoBaseST the other (tests/unit/_entitycases.st)."""
import json
import sys

ANN = {"agent": "ann"}
CASES = []


def begin(attribution=None, tx=None):
    step = {"op": "begin", "attribution": attribution}
    if tx:
        step["tx"] = tx
    return step


def commit(tx=None):
    return {"op": "commit", **({"tx": tx} if tx else {})}


def at(tx, step):
    """``step`` in the transaction ``tx``."""
    return {**step, "tx": tx}


def _runs(steps):
    """``steps`` with a begin after each commit that a step of its transaction follows (unless that step is a begin):
    as rc6's db.run, which aborts the transaction a refused commit leaves, the next write starts a new one."""
    out = []
    for i, step in enumerate(steps):
        out.append(step)
        if step["op"] == "commit":
            name = step.get("tx", "main")
            later = next((s for s in steps[i + 1:] if s.get("tx", "main") == name), None)
            if later is not None and later["op"] != "begin":
                out.append(begin(tx=step.get("tx")))
    return out


def case(group, name, steps, module, source, database, **extra):
    CASES.append({"group": group, "name": name, "database": database, "module": module, "source": source,
                  **extra, "steps": _runs(steps)})


def dec(text):
    return {"decimal": text}


def day(text):
    return {"date": text}


def ref(label):
    return {"ref": label}


# === task16_erp: rc6's erp_db and erp_cells (docs/kit/semantic/erp_experiment.py) ===============================
ERP = "task16_erp"
ERP_SOURCE = ["tutorial-path:erp_model", "tutorial-path:erp_sales"]
#: erp_experiment.starting_cells by role: (label, cell type, attribute, value); the warehouse is the first one
#: delivery_with_packages finds (by name here: its cell name is random on each side).
ERP_CELLS = (("order", "erp.SalesOrder", "number", 1), ("company", "erp.Company", "name", "Northgate Trading"),
             ("key_account", "erp.Company", "name", "Meridian Holdings"),
             ("distributor", "erp.Distributor", "name", "Polar Distribution"),
             ("widget", "erp.Product", "name", "widget"), ("gadget", "erp.Product", "name", "gadget"),
             ("gizmo", "erp.Product", "name", "gizmo"), ("warehouse", "erp.Warehouse", "name", "Rosario"))


def erp_cells():
    return [at("cells", {"op": "label-where", "type": type_name, "attr": attr, "equals": value, "label": label})
            for label, type_name, attr, value in ERP_CELLS]


def erp(name, steps, group=ERP):
    case(group, name, erp_cells() + steps, None, ERP_SOURCE, "erp", erp=True)


def delivery_with_packages(count, label="d"):
    """rc6 delivery_with_packages: a delivery of the first order, from a warehouse, with ``count`` packages."""
    return [{"op": "create", "type": "erp.Delivery", "label": label,
             "with": [["date", day("2026-06-01")], ["order", ref("order")], ["warehouse", ref("warehouse")]]}] + [
        {"op": "create", "type": "erp.Package", "with": [["number", n], ["weight", dec("1.5")], ["delivery", ref(label)]]}
        for n in range(1, count + 1)]


def order_ends():
    """The ends of the first order a new order copies (rc6: getattr(first, end).entity)."""
    return [at("cells", {"op": "label-value", "target": "order", "attr": end, "label": end})
            for end in ("customer", "contact", "opportunity", "business_unit")]


def new_order(number, label="new"):
    return {"op": "create", "type": "erp.SalesOrder", "label": label,
            "with": [["number", number]] + [[end, ref(end)] for end in ("customer", "contact", "opportunity",
                                                                          "business_unit")]}


def line(product, order="order", quantity=dec("1"), price=dec("9.50"), tx=None):
    step = {"op": "relate", "type": "erp.OrderLine",
            "with": [["order", ref(order)], ["product", ref(product)], ["quantity", quantity], ["agreed_price", price]]}
    return at(tx, step) if tx else step


erp("bounds_are_checked_at_commit", delivery_with_packages(21) + [commit()])
erp("an_enforced_enumeration_refuses_an_undeclared_value",
    [{"op": "update", "target": "order", "with": [["state", "Z"]]}, commit()])
erp("an_abstract_type_has_no_direct_instances", [{"op": "create", "type": "erp.Party", "with": [["name", "x"]]}, commit()])
erp("disjoint_types_refuse_reclassification_between_them",
    [{"op": "reclassify", "target": "key_account", "type": "erp.Distributor"}, commit()])
erp("a_count_within_the_bounds_commits", delivery_with_packages(20) + [commit(), begin(),
    {"op": "query", "from": ["via", "d", "packages"], "aggregate": ["count"]}])
erp("a_lower_bound_refuses_an_end_with_too_few", delivery_with_packages(0) + [commit()])
erp("an_order_without_lines_is_refused", order_ends() + [new_order(900), commit()])
erp("reclassification_from_company_to_key_account_still_works",
    [{"op": "reclassify", "target": "company", "type": "erp.KeyAccount"}, commit()])
erp("a_relationship_key_refuses_a_second_line_for_one_product", [line("widget"), line("widget"), commit()])
erp("a_lifecycle_refuses_an_undeclared_transition",
    [{"op": "update", "target": "order", "with": [["state", "X"]]}, commit(),
     {"op": "update", "target": "order", "with": [["state", "A"]]}, commit()])
erp("a_lifecycle_allows_a_declared_transition",
    [{"op": "update", "target": "order", "with": [["state", "H"]]}, commit(), begin(),
     {"op": "read", "target": "order", "attr": "state"}])
erp("a_relationship_key_refuses_a_line_for_a_product_the_order_holds", [line("gadget"), commit()])
erp("a_relationship_key_is_unique_per_owner_only", [line("widget"), commit(), begin(),
    {"op": "read", "target": "order", "attr": "lines", "each": "product"}])
erp("a_new_order_with_two_lines_for_one_product_is_refused", order_ends() + [
    new_order(901), line("widget", order="new", price=dec("1")), line("widget", order="new", price=dec("1")),
    commit()])
erp("a_final_state_is_left_by_no_write",
    [{"op": "update", "target": "order", "with": [["state", "C"]]}, commit()]
    + [step for state in ("A", "X", None) for step in (
        begin(), {"op": "update", "target": "order", "with": [["state", state]]}, commit())])
erp("writing_the_same_state_is_no_transition",
    [{"op": "update", "target": "order", "with": [["state", "X"]]}, commit(),
     {"op": "update", "target": "order", "with": [["state", "X"]]}, commit()])

# test_semantic_diagnostics.py (Task 11's routing of test rows that write erp.Company and erp.Payment)
erp("the_unit_findings_judge_the_transaction_s_own_writes_as_its_rows_do",
    [{"op": "create", "type": "erp.Company", "label": "probe", "with": [["name", "Probe Co"]]}]
    + [{"op": "create", "type": "erp.Payment", "with": [["date", day(f"2026-01-0{d}")], ["amount", dec(amount)],
                                                       ["currency", currency], ["company", ref("probe")]]}
       for d, amount, currency in ((1, "100", "USD"), (2, "200", "EUR"))]
    + [{"op": "diagnosed-query", "from": ["extent", "erp.Payment"],
        "where": ["==", ["attr", "company", "name"], ["const", "Probe Co"]], "aggregate": ["sum", ["attr", "amount"]]}])
erp("a_pending_fix_to_one_currency_carries_no_unit_error",
    [{"op": "update-members", "target": "company", "end": "payments", "attr": "currency", "unless": "USD",
      "set": "USD"},
     {"op": "diagnosed-query", "from": ["via", "company", "payments"], "aggregate": ["sum", ["attr", "amount"]]},
     at("other", {"op": "diagnosed-query", "from": ["via", "company", "payments"],
                  "aggregate": ["sum", ["attr", "amount"]]})])

# test_semantic_backfill.py (the reclassification rows over the erp)
erp("reclassify_keeps_identity_and_links",
    [{"op": "linked", "target": "company"}, {"op": "reclassify", "target": "company", "type": "erp.KeyAccount"},
     commit(), begin(), {"op": "record-type", "target": "company"}, {"op": "linked", "target": "company"},
     {"op": "read", "target": "company", "attr": "account_manager"}])
erp("reclassify_above_the_cell_type_is_refused",
    [{"op": "reclassify", "target": "key_account", "type": "erp.Party"}, commit()])
erp("reclassify_back_to_the_cell_type_drops_nothing_held",
    [{"op": "reclassify", "target": "key_account", "type": "erp.Company"}, commit()])

# test_semantic_statements_concurrency.py
erp("two_concurrent_lines_for_one_product_conflict",
    [line("widget", tx="a"), line("widget"), commit(), commit("a")])


# === task16_uml: acme_uml (tests/unit/semantic_modules/acme_uml.py) ===========================================
UML = "task16_uml"


def uml(name, steps, group=UML, **extra):
    case(group, name, steps, "acme_uml", "acme_uml", "uml", **extra)


def create(type_name, as_label=None, tx=None, **fields):
    """A create step; ``as_label`` labels the new cell (a field may be named "label")."""
    step = {"op": "create", "type": type_name, "with": [[k, v] for k, v in fields.items()]}
    if as_label:
        step["label"] = as_label
    return at(tx, step) if tx else step


def two_players(team="t"):
    """rc6 two_players: a team with two players, committed."""
    return [create("acme.uml.Team", team, name="t"), create("acme.uml.Player", "p0", name="p0", team=ref(team)),
            create("acme.uml.Player", "p1", name="p1", team=ref(team)), commit()]


def promote(subject, to, tx=None):
    """rc6 promote(db, subject, to): db.run(semantic(tr).promote(subject, reason="audited", to=to), attribution=ann)."""
    name = tx or "main"
    step = {"op": "promote", "subject": subject, "reason": "audited", **({"to": to} if to is not None else {})}
    return [begin(ANN, name), at(name, step), commit(name)]


def declare_and_accept(subject, to, label):
    """rc6 declare_and_accept: a tighten declared in one commit and accepted in a later one."""
    return [begin(ANN), {"op": "declare-migration", "migration": "tighten", "subject": subject, "to": to,
                         "label": label}, commit(),
            begin(ANN), {"op": "accept", "id": label, "reason": "audited"}, commit()]


uml("a_bound_counts_the_members_after_an_unlink", two_players()
    + [{"op": "unlink", "source": "t", "role": "members", "target": "p0"}, commit()])
uml("an_enforced_enumeration_refuses_at_creation_and_accepts_its_values",
    [create("acme.uml.Ticket", escalation="urgent"), commit(),
     create("acme.uml.Ticket", "tk", priority="high", escalation=None), commit(), begin(),
     {"op": "read", "target": "tk", "attr": "priority"}])
uml("an_operational_enumeration_never_refuses",
    [create("acme.uml.Ticket", "tk", tag="green"), commit(), begin(), {"op": "read", "target": "tk", "attr": "tag"}])
uml("a_complete_type_has_no_direct_instances",
    [create("acme.uml.Shape", label="blob"), commit(), create("acme.uml.Circle", label="sun"), commit()])
uml("reclassification_into_an_abstract_type_is_refused",
    [create("acme.uml.Vehicle", "v", name="v"), commit(),
     {"op": "reclassify", "target": "v", "type": "acme.uml.Concept"}, commit(),
     {"op": "reclassify", "target": "v", "type": "acme.uml.Truck"}, commit()])
uml("a_subtype_of_a_disjoint_type_is_disjoint_too",
    [create("acme.uml.Vehicle", "c", name="c"), commit(), {"op": "reclassify", "target": "c", "type": "acme.uml.Car"},
     commit(), {"op": "reclassify", "target": "c", "type": "acme.uml.Truck"}, commit()])
uml("an_install_adding_a_lower_bound_counts_the_subtypes_entities",
    [create("acme.uml.Truck"), commit(), {"op": "install", "module": "acme_uml_bound"}, commit()])
uml("an_entity_written_in_the_installing_transaction_meets_an_added_end[acme_uml_bound]",
    [create("acme.uml.Vehicle", name="v"), {"op": "install", "module": "acme_uml_bound"}, commit()])
uml("an_entity_written_in_the_installing_transaction_meets_an_added_end[acme_uml_one]",
    [create("acme.uml.Player", name="p"), {"op": "install", "module": "acme_uml_one"}, commit()])
uml("an_install_adding_a_one_end_is_audited_only_over_stored_entities",
    [create("acme.uml.Player", name="p"), commit(), {"op": "install", "module": "acme_uml_one"}, commit()])
uml("an_install_adding_a_one_end_is_audited_only_over_stored_entities[fresh]",
    [{"op": "install", "module": "acme_uml_one"}, commit(), begin(), {"op": "installed"}])
uml("an_invariant_over_an_aggregate_the_same_install_adds_is_refused_without_claiming_violators", two_players()
    + [{"op": "install", "module": "acme_uml_counted"}, commit(), begin(),
       {"op": "install", "module": "acme_uml_counted_audited"}, commit()]
    + promote("acme.uml.Team.staffed", None)
    + [begin(), {"op": "constraint", "type": "acme.uml.Team", "name": "staffed"}])
uml("a_stored_violator_of_a_subtype_refuses_the_install",
    [create("acme.uml.Truck", name=""), commit(), {"op": "install", "module": "acme_uml_named"}, commit(), begin(),
     create("acme.uml.Car", name="ok"), commit()])

TIGHTEN = "task16_tighten"
uml("a_type_becomes_abstract_only_without_direct_instances",
    [create("acme.uml.Vehicle", "v", name="v"), commit()]
    + promote("acme.uml.Vehicle", {"abstract": True})
    + [begin(), {"op": "reclassify", "target": "v", "type": "acme.uml.Car"}, commit()]
    + promote("acme.uml.Vehicle", {"abstract": True})
    + [begin(), {"op": "entity-key", "type": "acme.uml.Vehicle", "key": "abstract"},
       create("acme.uml.Vehicle", name="w"), commit()], group=TIGHTEN)
uml("a_type_becomes_complete_through_a_tighten", promote("acme.uml.Player", {"complete": True})
    + [begin(), {"op": "entity-key", "type": "acme.uml.Player", "key": "complete"}], group=TIGHTEN)
uml("a_direct_instance_created_in_the_promoting_transaction_is_refused_at_commit",
    [begin(ANN), create("acme.uml.Vehicle", name="mine"),
     {"op": "promote", "subject": "acme.uml.Vehicle", "reason": "audited", "to": {"abstract": True}}, commit()],
    group=TIGHTEN)
uml("a_concurrent_direct_instance_conflicts_the_promotion",
    [begin(ANN, "p"), at("p", {"op": "promote", "subject": "acme.uml.Vehicle", "reason": "audited",
                               "to": {"abstract": True}}),
     create("acme.uml.Vehicle", name="late"), commit(), commit("p")]
    + promote("acme.uml.Vehicle", {"abstract": True}), group=TIGHTEN)
uml("a_write_that_read_the_catalog_before_the_promotion_conflicts",
    [create("acme.uml.Vehicle", tx="w", name="slow")] + promote("acme.uml.Vehicle", {"abstract": True}, tx="p")
    + [commit("w"), begin(), create("acme.uml.Vehicle", name="slow"), commit()], group=TIGHTEN)
uml("a_bound_is_tightened_only_to_a_narrower_one",
    promote("acme.uml.Team.members", {"cardinality": "1..6"}) + promote("acme.uml.Team.members",
                                                                         {"cardinality": "3..5"})
    + [begin(), {"op": "element", "type": "acme.uml.Team", "name": "members", "key": "cardinality"},
       {"op": "element", "type": "acme.uml.Player", "name": "team", "key": "inverse_cardinality"}], group=TIGHTEN)
uml("a_bound_tighten_is_refused_while_a_stored_entity_violates_it", two_players()
    + promote("acme.uml.Team.members", {"cardinality": "3..5"}), group=TIGHTEN)
uml("accepting_a_declared_bound_tighten_audits_the_bound", two_players()
    + declare_and_accept("acme.uml.Team.members", {"cardinality": "3..5"}, "b1")
    + [begin(), {"op": "element", "type": "acme.uml.Team", "name": "members", "key": "cardinality"},
       create("acme.uml.Player", name="p2", team=ref("t")), commit()]
    + declare_and_accept("acme.uml.Team.members", {"cardinality": "3..5"}, "b2")
    + [begin(), {"op": "element", "type": "acme.uml.Team", "name": "members", "key": "cardinality"}], group=TIGHTEN)
uml("accepting_a_declared_required_tighten_audits_the_field",
    [create("acme.uml.Ticket", "tk"), commit()]
    + declare_and_accept("acme.uml.Ticket.note", {"required": True}, "r1")
    + [begin(), {"op": "update", "target": "tk", "with": [["note", "seen"]]}, commit()]
    + declare_and_accept("acme.uml.Ticket.note", {"required": True}, "r2")
    + [begin(), {"op": "element", "type": "acme.uml.Ticket", "name": "note", "key": "required"}], group=TIGHTEN)
for _key in ("abstract", "complete"):
    uml(f"accepting_a_declared_type_tighten_audits_the_direct_instances[{_key}]",
        [create("acme.uml.Vehicle", "v", name="v"), commit()]
        + declare_and_accept("acme.uml.Vehicle", {_key: True}, "t1")
        + [begin(), {"op": "reclassify", "target": "v", "type": "acme.uml.Truck"}, commit()]
        + declare_and_accept("acme.uml.Vehicle", {_key: True}, "t2")
        + [begin(), {"op": "entity-key", "type": "acme.uml.Vehicle", "key": _key}], group=TIGHTEN)
uml("accepting_a_declared_enumeration_tighten_audits_the_values",
    [create("acme.uml.Ticket", "tk", tag="green"), commit()]
    + declare_and_accept("acme.uml.Ticket.tag", {"enforced": True}, "e1")
    + [begin(), {"op": "update", "target": "tk", "with": [["tag", "blue"]]}, commit()]
    + declare_and_accept("acme.uml.Ticket.tag", {"enforced": True}, "e2")
    + [begin(), {"op": "enumeration", "name": "acme.uml.Tag", "key": "enforced"}], group=TIGHTEN)
uml("a_described_enumeration_is_promoted_over_conforming_data",
    [create("acme.uml.Ticket", tag="red"), commit(), create("acme.uml.Ticket", tag=None), commit(), begin(),
     {"op": "describe-enumeration", "name": "acme.uml.Tag", "key": "level"}]
    + promote("acme.uml.Ticket.tag", {"enforced": True})
    + [begin(), {"op": "describe-enumeration", "name": "acme.uml.Tag", "key": "enforced"},
       {"op": "describe-enumeration", "name": "acme.uml.Tag", "key": "level"},
       {"op": "enumeration", "name": "acme.uml.Tag", "key": "enforced", "code": True},
       create("acme.uml.Ticket", tag="green"), commit()], group=TIGHTEN)
uml("a_described_enumeration_is_not_promoted_over_a_violating_value",
    [create("acme.uml.Ticket", tag="green"), commit()] + promote("acme.uml.Ticket.tag", {"enforced": True})
    + [begin(), {"op": "enumeration", "name": "acme.uml.Tag", "key": "enforced"}], group=TIGHTEN)
uml("an_enforced_enumeration_is_not_tightened_again", promote("acme.uml.Ticket.priority", {"enforced": True}),
    group=TIGHTEN)
uml("a_concurrent_violating_value_conflicts_the_enumeration_promotion",
    [begin(ANN, "p"), at("p", {"op": "promote", "subject": "acme.uml.Ticket.tag", "reason": "audited",
                               "to": {"enforced": True}}),
     create("acme.uml.Ticket", tag="green"), commit(), commit("p")]
    + promote("acme.uml.Ticket.tag", {"enforced": True}), group=TIGHTEN)
uml("a_violating_value_written_in_the_promoting_transaction_is_refused_at_commit",
    [begin(ANN), create("acme.uml.Ticket", tag="green"),
     {"op": "promote", "subject": "acme.uml.Ticket.tag", "reason": "audited", "to": {"enforced": True}}, commit()],
    group=TIGHTEN)
uml("a_write_that_read_the_catalog_before_the_enumeration_promotion_conflicts",
    [create("acme.uml.Ticket", tx="w", tag="green")] + promote("acme.uml.Ticket.tag", {"enforced": True}, tx="p")
    + [commit("w")], group=TIGHTEN)


# === task16_keys and task16_lifecycles: acme_lc (tests/unit/semantic_modules/acme_lifecycle.py) =================
KEYS = "task16_keys"
LIFE = "task16_lifecycles"


def lc(name, steps, group=KEYS, **extra):
    case(group, name, steps, "acme_lc", "acme_lifecycle", "lc", **extra)


def basket_with(kind, fruits, basket="b", position=None):
    """rc6 basket_with: a basket with one ``kind`` atom per fruit (a Slot at its index unless ``position``), committed;
    the fruits labelled ``<basket>_<name>``."""
    steps = [create("acme.lc.Basket", basket, label="b")]
    for i, name in enumerate(fruits):
        steps.append(create("acme.lc.Fruit", f"{basket}_{name}", name=name))
        extra = [["position", i if position is None else position]] if kind == "acme.lc.Slot" else []
        steps.append({"op": "relate", "type": kind, "with": [["basket", ref(basket)], ["fruit", ref(f"{basket}_{name}")]]
                      + extra})
    return steps + [commit()]


def relate_item(fruit, basket="b", tx=None):
    step = {"op": "relate", "type": "acme.lc.Item", "with": [["basket", ref(basket)], ["fruit", ref(fruit)]]}
    return at(tx, step) if tx else step


def stored_duplicate():
    """rc6 stored_duplicate (the case's 'earlier' installs acme_lc_key unmarked): a basket whose items end holds two
    atoms of one fruit."""
    return basket_with("acme.lc.Item", ["apple"]) + [relate_item("b_apple"), commit()]


def drop_one_item():
    """rc6 drop_one_item: unrelate the basket's first atom of items."""
    return [{"op": "pick-atom", "target": "b", "end": "items", "version": "first"}, {"op": "unrelate",
                                                                                      "version": "first"}, commit()]


def raw_duplicate():
    """rc6 raw_duplicate: acme_lc_key installed, a basket with one item, and a second atom of the same fruit added by
    a raw write."""
    return [{"op": "install", "module": "acme_lc_key"}, commit()] + basket_with("acme.lc.Item", ["apple"]) + [
        {"op": "raw-add-atom", "target": "b", "end": "items", "with": [["grade", "b"]]}, commit()]


EARLIER_KEY = {"earlier": ["acme_lc_key"]}

lc("a_key_with_a_field_refuses_one_position_twice", basket_with("acme.lc.Slot", ["apple", "pear"])
   + basket_with("acme.lc.Slot", ["apple", "pear"], basket="c", position=3))
lc("a_relationship_without_a_key_takes_duplicates", basket_with("acme.lc.Item", ["apple"])
   + [relate_item("b_apple"), commit(), begin(), {"op": "read", "target": "b", "attr": "items"}])
lc("an_install_adding_a_key_is_refused_over_stored_duplicates", basket_with("acme.lc.Item", ["apple"])
   + [relate_item("b_apple"), commit(), {"op": "install", "module": "acme_lc_key"}, commit()])
lc("an_install_adding_a_key_is_accepted_over_unique_atoms_and_then_enforced",
   basket_with("acme.lc.Item", ["apple", "pear"]) + [{"op": "install", "module": "acme_lc_key"}, commit(),
                                                    relate_item("b_apple"), commit()])
lc("a_concurrent_duplicate_conflicts_the_install_adding_the_key", basket_with("acme.lc.Item", ["apple"])
   + [{"op": "install", "module": "acme_lc_key", "tx": "i"}, relate_item("b_apple"), commit(), commit("i"),
      begin(), {"op": "install", "module": "acme_lc_key"}, commit()])
lc("a_duplicate_written_in_the_installing_transaction_is_refused_at_commit", basket_with("acme.lc.Item", ["apple"])
   + [{"op": "install", "module": "acme_lc_key"}, relate_item("b_apple"), commit()])
lc("a_change_of_type_of_a_key_field_is_refused",
   [begin(ANN), {"op": "declare-migration", "migration": "change_type", "subject": "acme.lc.Slot.position",
                 "to": {"value_type": "decimal"}, "conversion": ["attr", "position"]}, commit()])
lc("a_renamed_key_field_keeps_the_key", basket_with("acme.lc.Slot", ["apple"])
   + [begin(ANN), {"op": "declare-migration", "migration": "rename", "subject": "acme.lc.Slot.position",
                   "to": {"name": "place"}, "label": "m"}, commit(),
      begin(ANN), {"op": "accept", "id": "m"}, commit(), begin(),
      {"op": "relate", "type": "acme.lc.Slot", "with": [["basket", ref("b")], ["fruit", ref("b_apple")], ["place", 0]]},
      {"op": "commit", "forms": True}, begin(),
      {"op": "relate", "type": "acme.lc.Slot", "with": [["basket", ref("b")], ["fruit", ref("b_apple")], ["place", 1]]},
      commit()])
lc("an_upgrade_never_enforces_a_stored_key", stored_duplicate()
   + [relate_item("b_apple"), commit(), {"op": "install", "module": "acme_lc_flow"}, commit(),
      relate_item("b_apple"), commit(), begin(),
      {"op": "describe-type", "type": "acme.lc.Item", "key": "key"},
      {"op": "describe-type", "type": "acme.lc.Item", "key": "key_level"},
      {"op": "describe-type", "type": "acme.lc.Item", "key": "key_enforced"},
      {"op": "read", "target": "b", "attr": "items"}], **EARLIER_KEY)
lc("a_stored_key_is_audited_as_not_enforced", stored_duplicate()
   + [{"op": "audit", "rule": "acme.lc.Item.key"}, commit(), begin(), {"op": "reports"}], **EARLIER_KEY)
lc("a_stored_key_is_promoted_only_once_its_duplicates_are_resolved", stored_duplicate()
   + [begin(ANN), {"op": "promote", "subject": "acme.lc.Item", "reason": "one item per fruit",
                   "to": {"key_enforced": True}}, commit(), begin()] + drop_one_item()
   + [begin(ANN), {"op": "promote", "subject": "acme.lc.Item", "reason": "one item per fruit",
                   "to": {"key_enforced": True}}, commit(), begin(),
      {"op": "describe-type", "type": "acme.lc.Item", "key": "key_level"},
      {"op": "audit", "rule": "acme.lc.Item.key"}, commit(), begin(), relate_item("b_apple"), commit()],
   **EARLIER_KEY)
lc("a_concurrent_duplicate_conflicts_the_promotion_of_a_key", stored_duplicate() + drop_one_item()
   + [begin(ANN, "p"), at("p", {"op": "promote", "subject": "acme.lc.Item", "reason": "one item per fruit",
                                "to": {"key_enforced": True}}),
      relate_item("b_apple"), commit(), commit("p")], **EARLIER_KEY)
lc("a_later_module_that_restates_a_stored_key_is_audited", stored_duplicate()
   + [{"op": "install", "module": "acme_lc_key_again"}, commit(), begin()] + drop_one_item()
   + [{"op": "install", "module": "acme_lc_key_again"}, commit(), begin(),
      {"op": "describe-type", "type": "acme.lc.Item", "key": "key_level"}], **EARLIER_KEY)
lc("a_stored_duplicate_refuses_no_unrelated_commit", raw_duplicate()
   + [create("acme.lc.Fruit", "pear", name="pear"), commit(), relate_item("pear"), commit(),
      {"op": "update", "target": "b", "with": [["label", "c"]]}, commit()])
lc("an_atom_added_beside_a_stored_duplicate_is_refused_even_when_one_is_removed", raw_duplicate()
   + [{"op": "pick-atom", "target": "b", "end": "items", "version": "first"}, {"op": "unrelate", "version": "first"},
      relate_item("b_apple"), commit()])
lc("an_end_the_commit_did_not_change_is_not_recounted", raw_duplicate()
   + [{"op": "update", "target": "b", "with": [["label", "c"]]}, {"op": "commit", "patched": "key_token"}])
# The control of the patch (no rc6 test): a commit that changes the keyed end calls key_token, so under the patch it
# is refused on both sides; the case above then shows the end it did not change is not recounted.
lc("control_an_end_the_commit_changed_is_recounted_under_the_patch", raw_duplicate()
   + [create("acme.lc.Fruit", "pear", name="pear"), relate_item("pear"), {"op": "commit", "patched": "key_token"}])

lc("creation_may_set_any_declared_state",
   [create("acme.lc.Door", "d", state="locked"), commit(), {"op": "update", "target": "d", "with": [["state", "open"]]},
    commit(), {"op": "update", "target": "d", "with": [["state", "closed"]]}, commit()], group=LIFE)
lc("an_intent_meets_the_lifecycle",
   [create("acme.lc.Door", "d", state="locked"), commit(), {"op": "invoke", "target": "d", "intent": "force_open"},
    commit()], group=LIFE)
lc("an_install_adding_a_lifecycle_over_stored_states_is_accepted_and_enforced",
   [create("acme.lc.Gate", "g", state="shut"), commit(), {"op": "install", "module": "acme_lc_flow"}, commit(),
    {"op": "update", "target": "g", "with": [["state", "open"]]}, commit()], group=LIFE)


# === task16_rows: the rows routed here by their reach (lineage, identity, bounds of format 6) ================
ROWS = "task16_rows"


def ln(name, steps, **extra):
    case(ROWS, name, steps, "acme_ln", "acme_lineage", "ln", **extra)


LN_WORLD = [create("acme.ln.PriceList", "list", name="retail"), create("acme.ln.PriceList", "other", name="wholesale"),
            create("acme.ln.Product", "bolt", name="bolt"), create("acme.ln.Product", "nut", name="nut"), commit()]


def price(value, valid_from, label):
    return [{"op": "relate", "type": "acme.ln.Price", "label": label,
             "with": [["pricelist", ref("list")], ["product", ref("bolt")], ["price", value],
                      ["valid_from", day(valid_from)]]}, commit()]


def supersede(target, instant, label, **changes):
    return [{"op": "supersede", "target": target, "at": day(instant), "label": label,
             "with": [[k, v] for k, v in changes.items()]}, commit()]


LN_HISTORY = price(100, "2026-01-01", "january") + supersede("january", "2026-06-01", "june", price=90)

ln("supersede_writes_the_links_in_both_cells", LN_WORLD + LN_HISTORY
   + [{"op": "links", "target": "january"}, {"op": "links", "target": "june"}]
   + supersede("june", "2026-10-01", "october", price=80)
   + [{"op": "links", "target": "june"}, {"op": "links", "target": "october"}, {"op": "links", "target": "january"}])
ln("links_are_written_only_by_supersede_and_kept_by_an_update", LN_WORLD + price(100, "2026-01-01", "january")
   + [{"op": "links", "target": "january"}, {"op": "stored", "target": "january", "attr": "~predecessors"},
      {"op": "stored", "target": "january", "attr": "~successors"}]
   + supersede("january", "2026-06-01", "june", price=90)
   + [{"op": "update", "target": "june", "with": [["price", 95]]}, commit(),
      {"op": "update", "target": "january", "with": [["price", 99]]}, commit(),
      {"op": "links", "target": "june"}, {"op": "links", "target": "january"},
      {"op": "read", "target": "june", "attr": "price"},
      {"op": "update", "target": "june", "with": [["~successors", {"tuple": [ref("january")]}]]}, commit(),
      {"op": "attribute", "type": "acme.ln.Price", "name": "~successors"}])
ln("unrelate_takes_the_last_member_out_of_its_lineage", LN_WORLD + LN_HISTORY
   + [{"op": "unrelate", "target": "january"}, commit(), {"op": "unrelate", "target": "june"}, commit(),
      {"op": "links", "target": "january"}, {"op": "update", "target": "january", "with": [["valid_to", None]]},
      commit(), {"op": "lineage", "target": "january"}])
ln("a_fresh_session_on_disk_reads_the_links_back", LN_WORLD + LN_HISTORY
   + [create("acme.ln.Customer", "ann", name="ann"),
      {"op": "relate", "type": "acme.ln.Quote", "label": "holder",
       "with": [["customer", ref("ann")], ["standing", ref("january")], ["quoted", ref("january")], ["quantity", 1]]},
      commit(), {"op": "reopen"}, {"op": "lineage", "target": "june"},
      {"op": "read-at-date", "target": "holder", "path": ["standing", "price"], "valid_at": day("2026-07-01")},
      {"op": "links", "target": "january"}], file=True)


def idn(name, steps):
    case(ROWS, name, steps, "acme_idn", "acme_identified", "idn")


IDN_WORLD = [create("acme.idn.Order", "order", number=7), create("acme.idn.Order", "other", number=8),
             create("acme.idn.Item", "item", name="bolt"), create("acme.idn.Depot", "depot", name="north"), commit()]


def idn_line(label, position=1, qty=2, price=5, order="order"):
    return [{"op": "relate", "type": "acme.idn.Line", "label": label, "version": label,
             "with": [["order", ref(order)], ["item", ref("item")], ["position", position], ["qty", qty],
                      ["price", price]]}, commit()]


idn("relate_creates_a_cell_and_answers_a_version_with_its_entity", IDN_WORLD + idn_line("line")
    + [begin(), {"op": "read", "target": "line", "attr": "qty"}, {"op": "read", "target": "line", "attr": "amount"},
       {"op": "read", "target": "line", "attr": "order"}, {"op": "read", "target": "line", "attr": "item"},
       {"op": "read", "target": "order", "attr": "lines"}, {"op": "read", "target": "item", "attr": "lines"},
       {"op": "read", "target": "order", "attr": "total"}, {"op": "raw-elements", "target": "order", "end": "lines"},
       {"op": "raw-elements", "target": "item", "end": "lines"}])
idn("an_update_rewrites_the_cell_in_place", IDN_WORLD + idn_line("line")
    + [{"op": "mark-version", "label": "before"}, {"op": "raw-elements", "target": "order", "end": "lines"},
       {"op": "update", "target": "line", "with": [["qty", 3]]}, commit(),
       {"op": "read", "target": "line", "attr": "qty"}, {"op": "read", "target": "order", "attr": "total"},
       {"op": "raw-elements", "target": "order", "end": "lines"},
       {"op": "read-at", "mark": "before", "target": "line", "attr": "qty"},
       {"op": "query", "from": ["via", "order", "lines"], "select": ["qty"]}])
idn("an_update_refuses_a_role", IDN_WORLD + idn_line("line")
    + [{"op": "update", "target": "line", "with": [["order", ref("other")]]}, commit()])
idn("an_update_that_repeats_a_key_value_of_another_atom_is_refused", IDN_WORLD + idn_line("first", position=1)
    + idn_line("second", position=2) + idn_line("third", position=1, order="other")
    + [{"op": "update", "target": "second", "with": [["position", 1]]}, commit(), begin(),
       {"op": "update", "target": "second", "with": [["position", 3]]}, commit(),
       {"op": "read", "target": "second", "attr": "position"}])
idn("an_update_checks_the_structural_invariants", IDN_WORLD + idn_line("line")
    + [{"op": "update", "target": "line", "with": [["qty", 0]]}, commit(), begin()]
    + idn_line("zero", position=4, qty=0))
idn("a_warned_rule_of_an_identified_relationship_is_checked_at_commit_and_audited", IDN_WORLD
    + idn_line("line", price=0) + [{"op": "commit-report"}] + idn_line("second", position=2, price=3)
    + [{"op": "audit", "rule": "acme.idn.Line.priced"}, commit(),
       {"op": "update", "target": "line", "with": [["price", 4]]}, commit(), begin(), {"op": "commit-report"}])
idn("unrelate_removes_the_handle_from_every_end_and_the_cell", IDN_WORLD + idn_line("line")
    + idn_line("kept", position=2, qty=1)
    + [{"op": "mark-version", "label": "before"}, {"op": "unrelate", "version": "line"}, commit(),
       {"op": "read", "target": "order", "attr": "lines"}, {"op": "read", "target": "item", "attr": "lines"},
       {"op": "read", "target": "order", "attr": "total"}, {"op": "cell-exists", "target": "line"},
       {"op": "read-at", "mark": "before", "target": "line", "attr": "qty"},
       {"op": "unrelate", "type": "acme.idn.Line", "with": [["order", ref("order")], ["item", ref("item")],
                                                           ["position", 2]]}, commit(),
       {"op": "read", "target": "order", "attr": "lines"}, {"op": "cell-exists", "target": "kept"}])
idn("unrelate_refuses_an_identified_atom_another_relationship_still_holds", IDN_WORLD + idn_line("line")
    + [{"op": "relate", "type": "acme.idn.Shipment", "with": [["line", ref("line")], ["depot", ref("depot")],
                                                              ["qty", 1]]}, commit(),
       {"op": "unrelate", "version": "line"}, commit()])
idn("a_relationship_that_is_not_identified_is_unchanged", IDN_WORLD + idn_line("line")
    + [{"op": "relate", "type": "acme.idn.Shipment", "version": "shipment",
        "with": [["line", ref("line")], ["depot", ref("depot")], ["qty", 1]]}, commit(),
       {"op": "update", "version": "shipment", "with": [["qty", 2]]}, commit(), begin(),
       {"op": "note", "version": "shipment", "name": "packing", "value": "fragile"}, commit(), begin(),
       {"op": "cells-named", "prefix": "acme.idn.Shipment#"}])

case(ROWS, "unrelate_is_refused_under_a_lower_bound",
     [create("acme.rel.Crate", "crate", name="c"), create("acme.rel.Item", "good", name="i"),
      {"op": "relate", "type": "acme.rel.Packed", "with": [["crate", ref("crate")], ["item", ref("good")]]}, commit(),
      {"op": "unrelate", "type": "acme.rel.Packed", "with": [["crate", ref("crate")], ["item", ref("good")]]},
      commit()], "acme_rel_bounded", "acme_rel_rules", "bounded")


def favourites_build():
    return [create("acme.core.Company", "co", name="ACME"),
            create("acme.catalog.Product", "widget", name="widget", list_price=dec("10"), company=ref("co")),
            create("acme.sales.Customer", "dan", name="Dan", credit_limit=dec("1"), company=ref("co"))]


case(ROWS, "cardinality_at_least_one_is_enforced",
     [{"op": "install", "module": "acme_sales"}, {"op": "install", "module": "acme_favourites"}, commit()]
     + favourites_build() + [commit(), begin()] + favourites_build()
     + [{"op": "link", "source": "dan", "role": "favourites", "target": "widget"}, commit(), begin(),
        {"op": "read", "target": "dan", "attr": "favourites"}],
     None, ["kit:acme_sales", "acme_constraints"], "db")


# Fix wave, ledger line 278: a complete tighten read before its commit, as Task 17's pending cases read the abstract
# one (tests/fixtures/pending_cases.py). rc6 has no disjoint tighten (migrations.py :1211, tighten keys), so the
# complete one is the type tighten left to probe. The calls are the probe steps of pending_cases.json.
TIGHTEN_PENDING = "task16_tighten_pending"
uml("a_complete_tighten_is_read_before_the_commit",
    [create("acme.uml.Vehicle", "v", name="v"), commit(),
     begin(ANN), {"op": "reclassify", "target": "v", "type": "acme.uml.Car"},
     {"op": "probe", "call": "describe", "type": "acme.uml.Vehicle"},
     {"op": "promote", "subject": "acme.uml.Vehicle", "reason": "audited", "to": {"complete": True}},
     {"op": "probe", "call": "describe", "type": "acme.uml.Vehicle"},
     {"op": "probe", "call": "describe", "type": "acme.uml.Car"},
     {"op": "probe", "call": "list_entities", "filter": "vehicle"},
     {"op": "probe", "call": "catalog"},
     {"op": "entity-key", "type": "acme.uml.Vehicle", "key": "complete"},
     create("acme.uml.Vehicle", name="w"), commit()], group=TIGHTEN_PENDING)


if __name__ == "__main__":
    about = ("The ER/UML cases of phase 5, Task 16 (D84: abstract, complete and disjoint types, bounds, enforced "
             "enumerations, lifecycles and relationship keys), over rc6's fixture modules (acme_uml, acme_lifecycle, "
             "acme_lineage, acme_identified, acme_rel_rules, acme_constraints; a case's 'source' names them) and rc6's "
             "erp_db. They extend the step language of tests/fixtures/migration_cases.json. A case with 'erp' runs over "
             "the space docs/kit/semantic/erp_experiment.py build writes (rc6 erp_db; protoBaseST opens the space rc6 "
             "writes, py_rc6_entity_writes.py seed), a case with 'file' over a file space on both sides. The steps: "
             "label-where {type, attr, equals, label} (the one cell named for the type whose attribute equals the "
             "value, labelled; the number found), linked {target} (the cells each stored end of the record links, "
             "by end, sorted: rc6 test_semantic_backfill.py linked_cells), update-members {target, end, attr, unless, "
             "set} (each member of the end whose attr is not 'unless' updated to 'set'), diagnosed-query (a query's "
             "rows and the [code, severity] of its diagnostics, null when it has none), entity-key {type, key}, "
             "enumeration {name, key, code?} (a key of the catalog's entity, or of its enumeration or code "
             "enumeration), describe-enumeration {name, key}, raw-elements {target, end} (the elements of the end the "
             "record stores, sorted: a handle's form, or an entry's {member, key} forms), cells-named {prefix} (how many cells of the transaction's "
             "version are named with the prefix), links {target} (the [predecessors, successors] the "
             "record stores), reopen (the file space closed and opened again), read-at-date {target, path, valid_at} "
             "(an attribute path read by a session at the date), raw-add-atom {target, end, with} (an engine write: "
             "the end's first atom with the changes, added to the end), cell-exists {target}, and a note {version} of an "
             "atom without identity; pick-atom without 'attr' keeps the first atom of the end, and a value {tuple: "
             "[values]} is a tuple of them; a step 'patched' "
             "'key_token' refuses a call of rc6 key_token (protoBaseST PBConstraints keyToken:...) inside it. Run by "
             "tests/interop/py_rc6_entity_writes.py (rc6) and tests/unit/_entitycases.st (protoBaseST); the outcomes "
             "are compared exactly. Generated; each case is named after the rc6 test it transcribes.")
    json.dump({"about": about, "cases": CASES}, open(sys.argv[1], "w"), indent=1, ensure_ascii=False)
    print(len(CASES), "cases")
