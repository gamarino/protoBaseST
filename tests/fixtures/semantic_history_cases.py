"""Generator of tests/fixtures/semantic_history_cases.json (phase 5, Task 18): the seeded concurrent histories of the
semantic history experiment over every enabled write.

Run through tests/fixtures/record_semantic_history_cases.sh, which writes the cases into a new directory, compares them
with the committed fixture byte for byte and checks the pinned count and SHA-256 (decision P5-3). Usage:
python3 semantic_history_cases.py <out.json>. Pure Python, no proto_db: the cases are data, run by
tests/interop/py_rc6_entity_writes.py (rc6) and tests/unit/_entitycases.st (protoBaseST), and judged by the semantic
serial model of tests/unit/_task18modes.st.

Each family of writes has a world (committed setup steps, over the module and source a case names, as the other case
files) and three or four transactions, each a list of steps. A case is one seeded schedule of them: every transaction
is a sequence begin, its steps, commit, under its own label (tx "a", "b", ...), and the schedule is a random merge of
those sequences drawn from random.Random(seed) (each sequence keeps its own order; one transaction may open, read and
write while another commits, which is what makes the histories concurrent). The observation steps run after the last
commit in a transaction of their own. A case records 'seed', 'schedule' [first, end) (the indices of the scheduled
steps) and 'txs' (the labels), so the serial model can rebuild the serial history of the transactions that committed,
in commit order, from the outcomes alone.
"""
import json
import random
import sys

ANN = {"agent": "ann"}
CUSTOMER = "acme.sales.Customer"
ITEM = "acme.inv.Item"
RULE = "acme.catalog.Product.positive_price"
GROUP = "task18_history"
FIRST_SEED = 1801
SEEDS_PER_FAMILY = 2
CASES = []


def begin(tx=None, attribution=ANN):
    step = {"op": "begin", "attribution": attribution}
    if tx:
        step["tx"] = tx
    return step


def commit(tx=None):
    return {"op": "commit", **({"tx": tx} if tx else {})}


def dec(text):
    return {"decimal": text}


def ref(label):
    return {"ref": label}


def read(target, attr, each=None):
    return {"op": "read", "target": target, "attr": attr, **({"each": each} if each else {})}


def update(target, **fields):
    return {"op": "update", "target": target, "with": [[k, v] for k, v in fields.items()]}


def create(type_name, as_label=None, **fields):
    """A create step; ``as_label`` labels the new cell (a field may be named "label")."""
    return {"op": "create", "type": type_name, "with": [[k, v] for k, v in fields.items()],
            **({"label": as_label} if as_label else {})}


def cells_seed():
    """The world of migration_cases.py's cells_seed: a company, two customers, two products."""
    return [begin(),
            create("acme.core.Company", "company", name="ACME"),
            create(CUSTOMER, "bob", name="Bob", credit_limit=dec("1000"), company=ref("company")),
            create(CUSTOMER, "ann", name="Ann", credit_limit=dec("100"), company=ref("company")),
            create("acme.catalog.Product", "widget", name="widget", list_price=dec("10"), company=ref("company")),
            create("acme.catalog.Product", "gadget", name="gadget", list_price=dec("25"), company=ref("company")),
            commit()]


def proposed_ext(elements, label):
    return [begin(), {"op": "extend", "type": CUSTOMER, "elements": elements, "label": label}, commit()]


VISIT = [{"name": "day", "kind": "field", "value_type": "date", "required": True, "meaning": "The day of the visit"},
         {"name": "minutes", "kind": "field", "value_type": "int"}]
SALES = {"module": "acme_sales", "source": "kit:acme_sales", "database": "db"}
LC = {"module": "acme_lc", "source": "acme_lifecycle", "database": "lc"}

# family: (what it writes, world, kwargs, transactions, observation)
FAMILIES = [
    ("entities", "entity create and update: two updates of one customer and a create that links an order to another",
     cells_seed(), SALES,
     [[read("bob", "credit_limit"), update("bob", credit_limit=dec("1500"))],
      [read("bob", "credit_limit"), update("bob", credit_limit=dec("2000"))],
      [read("ann", "credit_limit"), create("acme.sales.Order", number=7, company=ref("company"), customer=ref("ann"))]],
     [read("bob", "credit_limit"), read("ann", "orders", each="number")]),
    ("relate_keys", "relate under a relationship key: two slots at one position of a basket, and an item",
     [begin(), create("acme.lc.Basket", "b", label="b"), create("acme.lc.Fruit", "apple", name="apple"),
      create("acme.lc.Fruit", "pear", name="pear"), commit()], LC,
     [[read("b", "slots", each="position"),
       {"op": "relate", "type": "acme.lc.Slot", "with": [["basket", ref("b")], ["fruit", ref("apple")], ["position", 0]]}],
      [{"op": "relate", "type": "acme.lc.Slot", "with": [["basket", ref("b")], ["fruit", ref("pear")], ["position", 0]]}],
      [{"op": "relate", "type": "acme.lc.Item", "with": [["basket", ref("b")], ["fruit", ref("pear")]]}]],
     [read("b", "slots", each="position"), read("b", "items", each="fruit")]),
    ("reclassify", "reclassification against an update of the same entity and a create of another type",
     [begin(None), create("acme.rc.T", label="a"), commit(),
      begin(None), create("acme.rc.U", "u", x=1), commit()],
     {"module": "acme_reclass", "source": "acme_reclass", "database": "rc"},
     [[read("u", "x"), {"op": "reclassify", "target": "u", "type": "acme.rc.S"}],
      [read("u", "x"), update("u", x=2)],
      [create("acme.rc.T", label="b")]],
     [{"op": "record-type", "target": "u"}, read("u", "x")]),
    ("intents_lifecycles", "an intent and a lifecycle transition of one door, and a state of a gate",
     [begin(), create("acme.lc.Door", "d", state="closed"), create("acme.lc.Gate", "g", state="shut"), commit()], LC,
     [[read("d", "state"), {"op": "invoke", "target": "d", "intent": "force_open"}],
      [read("d", "state"), update("d", state="locked")],
      [read("g", "state"), update("g", state="open")]],
     [read("d", "state"), read("g", "state")]),
    ("statements_accept", "two disagreeing data extensions accepted, and an entity write (statements and accept, data "
     "extensions)",
     cells_seed() + proposed_ext([{"name": "segment", "kind": "field", "value_type": "str"}], "t")
     + proposed_ext([{"name": "segment", "kind": "field", "value_type": "int"}], "n"), SALES,
     [[{"op": "accept", "id": "t"}],
      [{"op": "accept", "id": "n"}],
      [read("bob", "credit_limit"), update("bob", credit_limit=dec("1200"))]],
     [{"op": "statements", "kind": "data_extension"}, read("bob", "credit_limit")]),
    ("notes", "two notes of one name on one customer, and an update of it",
     cells_seed(), SALES,
     [[{"op": "note", "target": "bob", "name": "segment", "value": "retail"}],
      [{"op": "note", "target": "bob", "name": "segment", "value": "wholesale"}],
      [read("bob", "credit_limit"), update("bob", credit_limit=dec("900"))]],
     [{"op": "notes", "target": "bob"}, read("bob", "credit_limit")]),
    ("rules_promotion", "a promotion of a rule against a violating write and a conforming one",
     [{"op": "install", "module": "acme_rules"}, commit()] + cells_seed(),
     {**SALES, "source": ["kit:acme_sales", "acme_rules"]},
     [[{"op": "promote", "subject": RULE, "reason": "clean"}],
      [read("gadget", "list_price"), update("gadget", list_price=dec("0"))],
      [read("widget", "list_price"), update("widget", list_price=dec("12"))]],
     [{"op": "constraint", "type": "acme.catalog.Product", "name": "positive_price"}, read("gadget", "list_price"),
      {"op": "statements", "kind": "migration"}]),
    ("data_types", "one data type accepted twice and another declared",
     [begin(), {"op": "declare-type", "type": "acme.service.Visit", "label": "visit", "elements": VISIT}, commit()],
     SALES,
     [[{"op": "accept", "id": "visit", "label": "visit_a"}],
      [{"op": "accept", "id": "visit", "label": "visit_b"}],
      [{"op": "declare-type", "type": "acme.service.Call", "label": "call",
        "elements": [{"name": "minutes", "kind": "field", "value_type": "int"}]}]],
     [{"op": "statements", "kind": "data_type"}]),
    ("migrations_backfill", "a backfill batch of a rename against updates of the records it converts, and another "
     "declaration",
     [{"op": "install", "module": "acme_qty"}, commit(), {"op": "install", "module": "acme_migrate"}, commit(),
      begin(None), create(ITEM, "i0", qty=3, label="first"), create(ITEM, "i1", qty=5, label="second"), commit(),
      begin(), {"op": "declare-migration", "migration": "rename", "subject": f"{ITEM}.label", "label": "m_p",
                "to": {"name": "title"}}, commit(),
      begin(), {"op": "accept", "id": "m_p", "label": "m"}, commit()],
     {**SALES, "source": ["kit:acme_sales", "acme_qty", "acme_migrate"]},
     [[{"op": "backfill-batch", "id": "m", "batch": 10, "alike": ["i0", "i1"]}],
      [read("i0", "qty"), update("i0", qty=9)],
      [read("i1", "qty"), update("i1", qty=7)],
      [{"op": "declare-migration", "migration": "rename", "subject": f"{ITEM}.qty", "label": "q_p",
        "to": {"name": "amount"}}]],
     [{"op": "stored", "target": "i0", "attr": "title"}, {"op": "stored", "target": "i0", "attr": "label"},
      {"op": "stored", "target": "i1", "attr": "title"}, {"op": "migration-state", "id": "m"},
      {"op": "statements", "kind": "migration"}]),
    ("rule_statements", "rule statements and an audit (Task 12's writes): a rule level accepted and a rule exception "
     "and a verified query proposed, against a write the level covers, an audit of a rule and a violating write of "
     "its family",
     [{"op": "install", "module": "acme_rules"}, commit()] + cells_seed()
     + [begin(), {"op": "propose", "kind": "rule_level", "subject": "acme.sales.Customer.limit_cap",
                  "value": "described", "label": "lvl_p"}, commit()],
     {**SALES, "source": ["kit:acme_sales", "acme_rules"]},
     [[{"op": "accept", "id": "lvl_p", "label": "lvl"}],
      [read("bob", "credit_limit"), update("bob", credit_limit=dec("9000"))],
      [{"op": "audit", "rule": RULE}],
      [read("gadget", "list_price"), update("gadget", list_price=dec("0"))],
      [{"op": "propose", "kind": "rule_exception", "subject": RULE, "value": [{"name_of": "widget"}, "legacy"],
        "cells": True, "label": "x_p"},
       {"op": "propose", "kind": "verified_query", "subject": "acme.sales.Order",
        "value": {"question": "q", "tree": {"from": ["root", "orders"]}}}]],
     [{"op": "describe", "type": "acme.sales.Customer", "constraint": "limit_cap", "key": "level"},
      read("bob", "credit_limit"), read("gadget", "list_price"), {"op": "reports"},
      {"op": "statements", "kind": "rule_level"}, {"op": "statements", "kind": "rule_exception"}]),
    ("statement_lifecycle", "a statement's replacement and retraction against each other, and a proposal withdrawn "
     "while it is accepted",
     [{"op": "install", "module": "acme_rules"}, commit()] + cells_seed()
     + [begin(), {"op": "propose", "kind": "rule_level", "subject": "acme.sales.Customer.limit_cap",
                  "value": "described", "label": "lvl_p"}, commit(),
        begin(), {"op": "accept", "id": "lvl_p", "label": "lvl"}, commit(),
        begin(), {"op": "propose", "kind": "rule_exception", "subject": RULE,
                  "value": [{"name_of": "widget"}, "legacy"], "cells": True, "label": "x_p"}, commit()],
     {**SALES, "source": ["kit:acme_sales", "acme_rules"]},
     [[{"op": "retract", "id": "lvl", "reason": "unused"}],
      [{"op": "replace", "id": "lvl", "value": "audited", "reason": "stricter"}],
      [{"op": "withdraw", "id": "x_p", "reason": "unused"}],
      [{"op": "accept", "id": "x_p", "label": "x"}]],
     [{"op": "describe", "type": "acme.sales.Customer", "constraint": "limit_cap", "key": "level"},
      {"op": "statements", "kind": "rule_level"}, {"op": "statements", "kind": "rule_exception"}]),
    ("d84_types", "a complete tighten against a direct instance, two reclassifications into disjoint types, and "
     "creates of a complete and an abstract type",
     [begin(), create("acme.uml.Vehicle", "v", name="v"), commit()],
     {"module": "acme_uml", "source": "acme_uml", "database": "uml"},
     [[{"op": "promote", "subject": "acme.uml.Player", "reason": "audited", "to": {"complete": True}}],
      [create("acme.uml.Player", name="late")],
      [{"op": "reclassify", "target": "v", "type": "acme.uml.Car"}],
      [{"op": "reclassify", "target": "v", "type": "acme.uml.Truck"}],
      [create("acme.uml.Shape", label="blob"), create("acme.uml.Circle", label="sun"), create("acme.uml.Concept")]],
     [{"op": "record-type", "target": "v"}, {"op": "entity-key", "type": "acme.uml.Player", "key": "complete"},
      {"op": "query", "from": ["extent", "acme.uml.Shape"], "select": ["label"]}]),
    ("d84_bounds_enumerations", "two unlinks that together break a 2..5 bound, and an enforced enumeration's value",
     [begin(), create("acme.uml.Team", "t", name="t")]
     + [create("acme.uml.Player", f"p{i}", name=f"p{i}", team=ref("t")) for i in range(3)] + [commit()],
     {"module": "acme_uml", "source": "acme_uml", "database": "uml"},
     [[{"op": "unlink", "source": "t", "role": "members", "target": "p0"}],
      [{"op": "unlink", "source": "t", "role": "members", "target": "p1"}],
      [create("acme.uml.Ticket", priority="high")]],
     [read("t", "members", each="name")]),
]


def schedule(transactions, seed):
    """A seeded random merge of the transactions' sequences (begin, steps, commit), each under its label."""
    rng = random.Random(seed)
    labels = [chr(ord("a") + i) for i in range(len(transactions))]
    sequences = [[begin(label)] + [{**step, "tx": label} for step in steps] + [commit(label)]
                 for label, steps in zip(labels, transactions)]
    positions = [0] * len(sequences)
    out = []
    while any(p < len(s) for p, s in zip(positions, sequences)):
        open_ = [i for i, (p, s) in enumerate(zip(positions, sequences)) if p < len(s)]
        i = rng.choice(open_)
        out.append(sequences[i][positions[i]])
        positions[i] += 1
    return labels, out


def overlapping(scheduled):
    """Whether some transaction commits while another is open: a begin of X, then the commit of Y, then X's commit."""
    opened, closed = {}, {}
    for i, step in enumerate(scheduled):
        (opened if step["op"] == "begin" else closed if step["op"] == "commit" else {})[step["tx"]] = i
    return any(opened[x] < closed[y] < closed[x] for x in opened for y in opened if x != y)


def seeds(transactions):
    """The first SEEDS_PER_FAMILY seeds from FIRST_SEED whose schedule overlaps (a serial schedule shows nothing)."""
    found, seed = [], FIRST_SEED
    while len(found) < SEEDS_PER_FAMILY:
        if overlapping(schedule(transactions, seed)[1]):
            found.append(seed)
        seed += 1
    return found


for family, about, world, kwargs, transactions, observation in FAMILIES:
    for seed in seeds(transactions):
        labels, scheduled = schedule(transactions, seed)
        steps = world + scheduled + [begin(None)] + observation
        CASES.append({"group": GROUP, "name": f"{family}_seed_{seed}", **kwargs, "family": family, "about": about,
                      "seed": seed, "txs": labels, "schedule": [len(world), len(world) + len(scheduled)],
                      "steps": steps})


if __name__ == "__main__":
    about = ("The seeded concurrent histories of the semantic history experiment of phase 5, Task 18, one family of "
             "enabled writes each (entity create, update, relate under a key, reclassify; intents and lifecycles; "
             "statements and accept, data extensions; notes; rules and promotion; data types; migrations and "
             "backfill; the D84 bounds and enumerations; rule statements and an audit; a statement's replacement, "
             "retraction and withdrawal; the D84 abstract, complete and disjoint types), two seeds a family (the first two from 1801 whose schedule overlaps: "
             "some transaction commits while another is open). Each case's 'schedule' [first, end) "
             "holds the scheduled steps, a seeded merge of its transactions 'txs' (each begin, steps, commit under its "
             "own tx label); the observation follows. Run by tests/interop/py_rc6_entity_writes.py (rc6) and "
             "tests/unit/_entitycases.st (protoBaseST), compared step by step, and judged by the serial model of "
             "tests/unit/_task18modes.st. Generated by tests/fixtures/semantic_history_cases.py.")
    json.dump({"about": about, "cases": CASES}, open(sys.argv[1], "w"), indent=1, ensure_ascii=False)
    print(len(CASES), "cases")
