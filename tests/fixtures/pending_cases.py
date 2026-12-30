"""Generator of tests/fixtures/pending_cases.json (phase 5, Task 17; decisions P3-31 and P5-10): the scenario set
whose sessions over transactions ask ``describe``, ``query``, ``list_entities``, ``notes`` and ``catalog`` after
staging writes and before the commit, over every write family phase 5 enables: entity writes, a module installed in
the transaction, accepted statements (a definition, a data type, a data extension), notes, migrations (a rename and
a retirement), a promotion (with a query whose caveats it changes), and writes that reach the ER/UML additions of D84 (bounds,
enforced tags, reclassification and an abstract tighten).

Each case commits what it starts from, then stages writes in a transaction that it never commits, and asks the calls
its writes can change, among the five, through ``probe`` steps before and after the staging (so that each call it
asks is answered both at the version the transaction read and over its own writes; no case asks all five twice:
ledger line 270). Run through tests/fixtures/record_pending_cases.sh, which writes the cases
into a new directory, compares them with the committed fixture byte for byte and checks the pinned count and SHA-256
(decision P5-3). Usage: python3 pending_cases.py <out.json>. Pure Python, no proto_db: the cases are data; the rc6
half runs them (tests/interop/py_rc6_entity_writes.py, and tests/interop/rc6_entity_modules/task17_scenario.py
under the semantic recorder) and protoBaseST the other (tests/unit/_entitycases.st, tests/unit/_pendingreplay.st)."""
import json
import sys

ANN = {"agent": "ann"}
GROUP = "task17_pending"
CASES = []


def case(name, steps, module="acme_sales", source="kit:acme_sales", database="db"):
    CASES.append({"group": GROUP, "name": name, "database": database, "module": module, "source": source,
                  "steps": steps})


def begin(attribution=None, tx=None):
    step = {"op": "begin", "attribution": attribution}
    if tx:
        step["tx"] = tx
    return step


def commit(tx=None):
    return {"op": "commit", **({"tx": tx} if tx else {})}


def at(tx, step):
    return {**step, "tx": tx} if tx else step


def dec(text):
    return {"decimal": text}


def ref(label):
    return {"ref": label}


def create(type_name, as_label=None, tx=None, **fields):
    """A create step; ``as_label`` labels the new cell (a field may be named "label")."""
    step = {"op": "create", "type": type_name, "with": [[k, v] for k, v in fields.items()]}
    if as_label:
        step["label"] = as_label
    return at(tx, step)


# -- the five calls -----------------------------------------------------------------------------------------------

def describe(type_name, tx=None):
    return at(tx, {"op": "probe", "call": "describe", "type": type_name})


def list_entities(filter_text=None, tx=None):
    step = {"op": "probe", "call": "list_entities"}
    if filter_text is not None:
        step["filter"] = filter_text
    return at(tx, step)


def catalog(tx=None):
    return at(tx, {"op": "probe", "call": "catalog"})


def notes(label, tx=None):
    return at(tx, {"op": "probe", "call": "notes", "target": label})


def query(tree, members=False, tx=None):
    step = {"op": "probe", "call": "query", "query": tree}
    if members:
        step["members"] = True
    return at(tx, step)


def count(type_name):
    return {"from": ["extent", type_name], "aggregate": ["count"]}


def named(type_name, name, select):
    return {"from": ["extent", type_name], "where": ["==", ["attr", "name"], ["const", name]],
            "select": list(select)}


def acme():
    """The world the acme_sales cases start from: a company, two customers and a product, committed."""
    return [create("acme.core.Company", "company", name="ACME"),
            create("acme.sales.Customer", "bob", name="Bob", credit_limit=dec("1000"), company=ref("company")),
            create("acme.sales.Customer", "ann", name="Ann", credit_limit=dec("100"), company=ref("company")),
            create("acme.catalog.Product", "widget", name="widget", list_price=dec("10"), company=ref("company")),
            commit(), begin()]


CUSTOMER = "acme.sales.Customer"
PRODUCT = "acme.catalog.Product"
CREDIT = {"from": ["extent", CUSTOMER], "aggregate": ["sum", ["attr", "credit_limit"]]}

# === entity writes (Tasks 9-11): creates, updates, links and an intent, read before the commit ===================
case("entity_writes_are_read_before_the_commit", acme() + [
    query(count(CUSTOMER)), query(CREDIT),
    create(CUSTOMER, "carol", name="Carol", credit_limit=dec("500"), company=ref("company")),
    {"op": "update", "target": "bob", "with": [["credit_limit", dec("2000")]]},
    query(count(CUSTOMER)), query(CREDIT),
    query(named(CUSTOMER, "Carol", ["name", "credit_limit"])),
    query({"from": ["extent", CUSTOMER], "where": ["==", ["attr", "name"], ["const", "Carol"]]}, members=True),
    query({"from": ["via", "company", "customers"], "aggregate": ["count"]}),
    notes("carol"), notes("bob"),
    describe(CUSTOMER), list_entities(), catalog(),
    query(count(CUSTOMER), tx="other"), notes("carol", tx="other")])

# === a module installed in the transaction (Task 7) ==============================================================
case("a_module_installed_in_the_transaction_is_read_before_the_commit", acme() + [
    list_entities("item"), describe("acme.inv.Item"),
    {"op": "install", "module": "acme_qty"},
    list_entities(), list_entities("item"), catalog(), describe("acme.inv.Item"),
    create("acme.inv.Item", "i0", qty=3, label="first", code="X-1", weight=10),
    query(count("acme.inv.Item")), notes("i0"),
    list_entities("item", tx="other"), describe("acme.inv.Item", tx="other")],
    source=["kit:acme_sales", "acme_qty"])

# === statements (Tasks 13-15): a definition, a data type and a data extension, accepted in the transaction ========
VISIT = "acme.service.Visit"
case("accepted_statements_are_read_before_the_commit", acme() + [
    begin(ANN),
    {"op": "propose", "kind": "definition", "subject": CUSTOMER,
     "value": {"en": "A customer: a company or a person that has placed at least one order"}, "label": "d"},
    describe(CUSTOMER),
    {"op": "accept", "id": "d"},
    describe(CUSTOMER), list_entities("customer"),
    {"op": "declare-type", "type": VISIT, "label": "visit",
     "elements": [{"name": "day", "kind": "field", "value_type": "date", "required": True,
                   "meaning": "The day of the visit"},
                  {"name": "minutes", "kind": "field", "value_type": "int"}],
     "entity": {"meaning": "A visit to a customer"}},
    list_entities("visit"), describe(VISIT),
    {"op": "accept", "id": "visit"},
    list_entities(), list_entities("visit"), describe(VISIT), catalog(),
    create(VISIT, "v0", day={"date": "2026-12-01"}, minutes=30),
    query(count(VISIT)), query({"from": ["extent", VISIT], "aggregate": ["sum", ["attr", "minutes"]]}),
    {"op": "extend", "type": CUSTOMER, "module": "loyalty", "label": "e",
     "elements": [{"name": "tier", "kind": "field", "value_type": "str", "meaning": "The loyalty tier"}]},
    describe(CUSTOMER),
    {"op": "accept", "id": "e"},
    describe(CUSTOMER), catalog(),
    {"op": "update", "target": "bob", "with": [["tier", "gold"]]},
    query(named(CUSTOMER, "Bob", ["name", "tier"])),
    describe(CUSTOMER, tx="other"), list_entities("visit", tx="other")])

# === notes (Task 13) =============================================================================================
case("notes_are_read_before_the_commit", acme() + [
    {"op": "note", "target": "bob", "name": "nickname", "value": "Bobby"},
    {"op": "note", "target": "bob", "name": "since", "value": {"date": "2020-01-02"}},
    commit(), begin(),
    notes("bob"), notes("ann"),
    {"op": "note", "target": "bob", "name": "nickname", "value": "Robert"},
    {"op": "note", "target": "bob", "name": "since", "value": None},
    {"op": "note", "target": "ann", "name": "region", "value": "south"},
    notes("bob"), notes("ann"),
    create(CUSTOMER, "dan", name="Dan", credit_limit=dec("10"), company=ref("company")),
    {"op": "note", "target": "dan", "name": "met_at", "value": "a fair"},
    notes("dan"), describe(CUSTOMER),
    notes("bob", tx="other"), notes("ann", tx="other")])

# === migrations (Task 15): a rename and a retirement accepted in the transaction =================================
case("a_rename_is_read_before_the_commit", acme() + [
    begin(ANN),
    {"op": "declare-migration", "migration": "rename", "subject": "acme.sales.Customer.credit_limit",
     "to": {"name": "limit"}, "label": "m_p"},
    commit(), begin(ANN),
    describe(CUSTOMER), query(named(CUSTOMER, "Bob", ["name", "credit_limit"])),
    {"op": "accept", "id": "m_p", "label": "m"},
    describe(CUSTOMER), catalog(), list_entities("customer"),
    query(named(CUSTOMER, "Bob", ["name", "limit"])),
    query({"from": ["extent", CUSTOMER], "aggregate": ["sum", ["attr", "limit"]]}),
    describe(CUSTOMER, tx="other")])
case("a_retirement_is_read_before_the_commit", [
    {"op": "install", "module": "acme_qty"}, commit(), begin(),
    create("acme.inv.Bin", "bin", name="A1"), commit(),
    begin(ANN),
    {"op": "declare-migration", "migration": "retire", "subject": "acme.inv.Bin", "label": "r_p"},
    {"op": "declare-migration", "migration": "retire", "subject": "acme.catalog.Product.list_price", "label": "r_e"},
    commit(), begin(ANN),
    list_entities("bin"), describe("acme.inv.Bin"), describe(PRODUCT),
    {"op": "accept", "id": "r_p"}, {"op": "accept", "id": "r_e"},
    list_entities(), list_entities("bin"), describe("acme.inv.Bin"), describe(PRODUCT), catalog(),
    query(count("acme.inv.Bin")), notes("bin"),
    list_entities("bin", tx="other")],
    source=["kit:acme_sales", "acme_qty"])

# === promotion (Task 15) =========================================================================================
# A query that reads list_price carries the caveat of positive_price while the rule is not structural (rc6
# query_caveats skips a structural rule): the promotion changes the query's answer before the commit.
# (a selected attribute is no rule read: the sum reads list_price, the select does not)
PRICE = named(PRODUCT, "widget", ["name", "list_price"])
PRICES = {"from": ["extent", PRODUCT], "aggregate": ["sum", ["attr", "list_price"]]}
case("a_promotion_is_read_before_the_commit", [{"op": "install", "module": "acme_rules"}, commit(), begin()] + acme() + [
    begin(ANN),
    describe(PRODUCT), describe(CUSTOMER), query(PRICE), query(PRICES), list_entities("product"),
    {"op": "promote", "subject": "acme.catalog.Product.positive_price", "reason": "clean"},
    describe(PRODUCT), catalog(), query(PRICE), query(PRICES), list_entities("product"),
    describe(PRODUCT, tx="other"), query(PRICES, tx="other")],
    source=["kit:acme_sales", "acme_rules"])

# === the ER/UML additions of D84 (Task 16) =======================================================================
TEAM, PLAYER, TICKET, VEHICLE = "acme.uml.Team", "acme.uml.Player", "acme.uml.Ticket", "acme.uml.Vehicle"
case("er_uml_writes_are_read_before_the_commit", [
    create(VEHICLE, "v", name="v"), create(TEAM, "t", name="t"),
    create(PLAYER, "p0", name="p0", team=ref("t")), create(PLAYER, "p1", name="p1", team=ref("t")),
    commit(), begin(ANN),
    describe(TEAM), describe(TICKET), query(count("acme.uml.Car")),
    {"op": "promote", "subject": "acme.uml.Team.members", "reason": "audited", "to": {"cardinality": "2..4"}},
    {"op": "promote", "subject": "acme.uml.Ticket.tag", "reason": "audited", "to": {"enforced": True}},
    describe(TEAM), describe(PLAYER), describe(TICKET), catalog(),
    create(PLAYER, "p2", name="p2", team=ref("t")),
    query({"from": ["via", "t", "members"], "aggregate": ["count"]}),
    {"op": "reclassify", "target": "v", "type": "acme.uml.Car"},
    query(count("acme.uml.Car")), query(count(VEHICLE)),
    # a type tighten of D84 (abstract), possible once the reclassification left Vehicle no direct instance
    describe(VEHICLE), list_entities("vehicle"),
    {"op": "promote", "subject": VEHICLE, "reason": "audited", "to": {"abstract": True}},
    describe(VEHICLE), describe("acme.uml.Car"), list_entities("vehicle"), catalog(), query(count(VEHICLE)),
    create(TICKET, "tk", priority="high", tag="red"),
    query({"from": ["extent", TICKET], "where": ["==", ["attr", "tag"], ["const", "red"]], "aggregate": ["count"]}),
    notes("tk"), list_entities("uml"),
    describe(TEAM, tx="other"), describe(VEHICLE, tx="other"), query(count("acme.uml.Car"), tx="other")],
    module="acme_uml", source="acme_uml", database="uml")


# === a statement's lifecycle inside one transaction (Tasks 13-15): proposed, accepted, replaced and retracted, a
# data type declared and extended, a rename declared and accepted, each read before the commit ===================
case("a_statement_lifecycle_in_one_transaction_is_read_before_the_commit", acme() + [
    begin(ANN),
    {"op": "propose", "kind": "definition", "subject": CUSTOMER, "value": {"en": "Someone who buys"}, "label": "d"},
    {"op": "accept", "id": "d", "label": "d_in"},
    describe(CUSTOMER), list_entities("buys"),
    {"op": "replace", "id": "d_in", "value": {"en": "Someone who buys from the company"}, "reason": "clearer",
     "label": "d2"},
    describe(CUSTOMER), list_entities("buys"), catalog(),
    {"op": "retract", "id": "d2", "reason": "not needed"},
    describe(CUSTOMER), list_entities("buys"),
    {"op": "declare-type", "type": VISIT, "label": "visit",
     "elements": [{"name": "day", "kind": "field", "value_type": "date", "required": True,
                   "meaning": "The day of the visit"}],
     "entity": {"meaning": "A visit to a customer"}},
    {"op": "accept", "id": "visit"},
    {"op": "extend", "type": VISIT, "module": "visits_more", "label": "ve",
     "elements": [{"name": "summary", "kind": "field", "value_type": "str"}]},
    {"op": "accept", "id": "ve"},
    describe(VISIT), list_entities("visit"),
    create(VISIT, "v1", day={"date": "2026-12-02"}, summary="first"),
    query({"from": ["extent", VISIT], "select": ["day", "summary"]}),
    query({"from": ["extent", VISIT]}, members=True), notes("v1"),
    {"op": "declare-migration", "migration": "rename", "subject": "acme.catalog.Product.list_price",
     "to": {"name": "price"}, "label": "mp"},
    describe(PRODUCT),
    {"op": "accept", "id": "mp"},
    describe(PRODUCT), catalog(),
    query(named(PRODUCT, "widget", ["name", "price"])),
    describe(CUSTOMER, tx="other"), describe(PRODUCT, tx="other")])

# === relationship keys and lifecycles of D84 (Task 16), a key module installed in the transaction ================
case("keys_and_lifecycles_are_read_before_the_commit", [
    create("acme.lc.Basket", "b", label="b"), create("acme.lc.Fruit", "apple", name="apple"),
    create("acme.lc.Fruit", "pear", name="pear"), create("acme.lc.Door", "door"), commit(), begin(),
    describe("acme.lc.Item"), describe("acme.lc.Door"),
    {"op": "relate", "type": "acme.lc.Item", "with": [["basket", ref("b")], ["fruit", ref("apple")]]},
    {"op": "relate", "type": "acme.lc.Slot",
     "with": [["basket", ref("b")], ["fruit", ref("pear")], ["position", 0]]},
    query({"from": ["via", "b", "items"], "aggregate": ["count"]}),
    query({"from": ["via", "b", "slots"], "select": ["position"]}),
    {"op": "install", "module": "acme_lc_key"},
    describe("acme.lc.Item"), list_entities("lc"), catalog(),
    {"op": "update", "target": "door", "with": [["state", "closed"]]},
    query({"from": ["extent", "acme.lc.Door"], "where": ["==", ["attr", "state"], ["const", "closed"]],
           "aggregate": ["count"]}),
    {"op": "note", "target": "door", "name": "painted", "value": True}, notes("door"),
    describe("acme.lc.Item", tx="other"), query({"from": ["via", "b", "items"], "aggregate": ["count"]}, tx="other")],
    module="acme_lc", source="acme_lifecycle", database="lc")

if __name__ == "__main__":
    about = ("The calls over uncommitted writes of phase 5, Task 17 (decisions P3-31 and P5-10): every case commits "
             "what it starts from, stages writes in a transaction it never commits, and asks, among the five calls of a "
             "semantic session over that transaction, those its writes can change, before and after the staging. They extend the step language of "
             "tests/fixtures/uml_cases.json with one step: probe {call, ...} asks the session of the step's "
             "transaction the call 'describe' {type}, 'list_entities' {filter?}, 'catalog', 'notes' {target} or "
             "'query' {query: a tree as a query step gives it, members?}, and answers the call's whole answer in the "
             "semantic recorder's JSON form (tests/interop/py_rc6_semantic_record.py; protoBaseST's PBSemanticJson) "
             "with every labelled cell name and statement id written '<label>' and every other one '#<new>'. A probe on "
             "the transaction 'other' reads no staged write (the transaction's isolation). Run by "
             "tests/interop/py_rc6_entity_writes.py (rc6) and tests/unit/_entitycases.st (protoBaseST); the outcomes "
             "are compared exactly. The corpus records the same probes through rc6's semantic session "
             "(tests/interop/rc6_entity_modules/task17_scenario.py), and rc6_semantic_replay.sh answers each over a "
             "protoBaseST transaction (tests/unit/_pendingreplay.st).")
    json.dump({"about": about, "cases": CASES}, open(sys.argv[1], "w"), indent=1, ensure_ascii=False)
    print(len(CASES), "cases")
