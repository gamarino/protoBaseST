"""Cases of protoBaseST's own for the statement vectors (plan phase 3, Task 9, fix round 1), in rc6's test style.

py_rc6_compose_vectors.py's statements set runs them with proto_db v2.0.0rc6 like the rc6 tests statement_tests.txt
lists (the lines 'interop/rc6_statement_cases.py::<function>'), and records every call they make into
proto_db/semantic/statements.py with rc6's answer; tests/unit/statements_read.st replays them. They reach what no
rc6 test of Task 9 records: hidden labels in a view, and the migration operations rc6's own statement tests never
compose (rename with its inverses, change_type, relax, retire of an element and of a type, attribute_to_role,
relation_to_relationship, promote_note, and every branch of tighten), with the refusals of the migration composer.
The statement items are written directly (the composition reads items, never records), over the catalog vector's
model (tests/conformance/rc6/catalog_model.json, rc6's own conformance input). The assertions only make sure each
call composes what the case means; the expected values are what rc6 answers, as recorded.
Not a test of the runner: it runs only under the recorder, which stands in for pytest.
"""
import copy
import json
import os

import pytest

from proto_db import ProtoValidationError
from proto_db.semantic import statements

HERE = os.path.dirname(os.path.abspath(__file__))
SALES = "conformance.sales."


def _catalog():
    with open(os.path.join(HERE, os.pardir, "conformance", "rc6", "catalog_model.json"), encoding="utf-8") as f:
        return json.load(f)


def _item(n, kind, subject, value, qualifiers=None, transaction=2, sequence=0):
    item = {"id": f"stmt#{n:032x}", "kind": kind, "subject": subject, "value": value}
    if qualifiers is not None:
        item["qualifiers"] = qualifiers
    item.update({"status": "accepted", "transaction": transaction, "sequence": sequence})
    return item


def _migration(n, subject, op, to, origin=None, sequence=0):
    value = {"op": op, "from": origin if origin is not None else {}, "to": to, "state": "declared"}
    return _item(n, "migration", subject, value, sequence=sequence)


def _entity(model, name):
    return model["entities"][SALES + name]


def _element(entity, name):
    for field in ("attributes", "roles", "intents", "constraints"):
        for element in entity.get(field, ()):
            if element["name"] == name:
                return element
    return None


# -- hidden labels -------------------------------------------------------------------------------------------

def test_hidden_labels_are_gathered_once_each_per_subject():
    items = [_item(1, "hidden_label", SALES + "Customer", {"en": "client", "es": "cliente", "und": "client"}),
             _item(2, "hidden_label", SALES + "Customer", {"en": "account", "fr": "client"}, sequence=1),
             _item(3, "hidden_label", SALES + "Order.total", {"en": "grand total"}, sequence=2),
             _item(4, "scope_note", SALES + "Customer", {"en": "Only companies"}, sequence=3)]
    view = statements.view(items)
    assert view["hidden_labels"][SALES + "Customer"] == ["client", "cliente", "account"]
    assert SALES + "Customer" not in view["notes"] or "hidden_label" not in view["notes"][SALES + "Customer"]


def test_a_qualified_hidden_label_shows_only_in_its_view():
    items = [_item(1, "hidden_label", SALES + "Customer", {"en": "buyer"}),
             _item(2, "hidden_label", SALES + "Customer", {"en": "retail buyer"}, qualifiers={"unit": "retail"},
                   sequence=1)]
    assert statements.view(items)["hidden_labels"] == {SALES + "Customer": ["buyer"]}
    qualified = statements.view(items, qualifiers={"unit": "retail"}, code_model=_catalog())
    assert qualified["hidden_labels"] == {SALES + "Customer": ["buyer", "retail buyer"]}


def test_a_retracted_hidden_label_is_not_shown():
    items = [_item(1, "hidden_label", SALES + "Customer", {"en": "buyer"}),
             {**_item(2, "hidden_label", SALES + "Customer", None, transaction=3), "status": "retracted",
              "supersedes": f"stmt#{1:032x}"}]
    assert statements.view(items)["hidden_labels"] == {}


# -- migrations: rename, change_type, relax, retire, promote_note ------------------------------------------------

def test_a_rename_keeps_the_old_name_as_an_alias_and_renames_the_inverses():
    composed = statements.compose_statements(_catalog(), [_migration(1, SALES + "Order.lines", "rename",
                                                                     {"name": "items"})])
    assert _element(_entity(composed, "Order"), "items")["aliases"] == ["lines"]
    assert _element(_entity(composed, "OrderLine"), "order")["inverse"] == "items"
    assert _element(_entity(composed, "RushOrder"), "items") is not None


def test_a_rename_through_an_alias_and_to_the_same_name():
    items = [_migration(1, SALES + "Customer.name", "rename", {"name": "title"}),
             _migration(2, SALES + "Customer.name", "rename", {"name": "label"}, sequence=1),
             _migration(3, SALES + "Customer.label", "rename", {"name": "label"}, sequence=2)]
    composed = statements.compose_statements(_catalog(), items)
    assert _element(_entity(composed, "Customer"), "label")["aliases"] == ["name", "title"]


def test_a_change_type_sets_the_value_type_and_the_storage_key():
    composed = statements.compose_statements(_catalog(), [_migration(
        1, SALES + "Order.number", "change_type", {"name": "number", "value_type": "str", "storage": "number_v2"},
        origin={"name": "number", "value_type": "int"})])
    for name in ("Order", "RushOrder"):
        element = _element(_entity(composed, name), "number")
        assert (element["value_type"], element["storage"]) == ("str", "number_v2")


def test_a_relax_takes_the_looser_fields_of_its_to():
    items = [_migration(1, SALES + "OrderLine.price", "relax", {"name": "price", "kind": "field"},
                        origin={"name": "price", "required": True}),
             _migration(2, SALES + "Customer.credit_limit_respected", "relax",
                        {"name": "credit_limit_respected", "enforced": False, "level": "warned"}, sequence=1),
             _migration(3, SALES + "Order.customer", "relax",
                        {"name": "customer", "cardinality": "0..1", "required": False}, sequence=2)]
    composed = statements.compose_statements(_catalog(), items)
    assert "required" not in _element(_entity(composed, "OrderLine"), "price")
    assert _element(_entity(composed, "Customer"), "credit_limit_respected")["level"] == "warned"


def test_a_retire_of_an_element_and_of_a_type():
    items = [_migration(1, SALES + "Product.list_price", "retire", {}),
             _migration(2, SALES + "RushOrder", "retire", {}, sequence=1)]
    composed = statements.compose_statements(_catalog(), items)
    assert _element(_entity(composed, "Product"), "list_price")["retired"] is True
    assert _entity(composed, "RushOrder")["retired"] is True


def test_a_promote_note_changes_only_the_provenance():
    composed = statements.compose_statements(_catalog(), [_migration(
        1, SALES + "Product.name", "promote_note", {"name": "name", "kind": "field", "value_type": "str"},
        origin={"name": "name", "kind": "field", "value_type": "str"})])
    assert _element(_entity(composed, "Product"), "name")["provenance"][-1] == f"stmt#{1:032x}"


# -- migrations: attribute_to_role, relation_to_relationship ---------------------------------------------------

def test_an_attribute_to_role_retires_the_attribute_and_adds_the_role_to_the_subtypes():
    role = {"name": "placed_by", "target": SALES + "Customer", "cardinality": "0..1", "storage": "placed_by"}
    composed = statements.compose_statements(_catalog(), [_migration(
        1, SALES + "Order.date", "attribute_to_role", role, origin={"name": "date", "kind": "field"})])
    assert _element(_entity(composed, "Order"), "date")["retired"] is True
    assert _element(_entity(composed, "RushOrder"), "placed_by")["inherited_from"] == SALES + "Order"


def test_a_relation_to_relationship_makes_the_end_the_relationships():
    to = {"name": "orders", "target": SALES + "OrderLine", "inverse": "order", "inverse_cardinality": "one",
          "cardinality": "many"}
    composed = statements.compose_statements(_catalog(), [_migration(
        1, SALES + "Customer.orders", "relation_to_relationship", to, origin={"name": "orders"})])
    assert _element(_entity(composed, "Customer"), "orders")["target"] == SALES + "OrderLine"
    assert _element(_entity(composed, "OrderLine"), "order")["inverse"] == "orders"


# -- migrations: every branch of tighten ------------------------------------------------------------------------

def test_a_tighten_of_a_bound_narrows_the_end_and_its_inverse():
    to = {"name": "orders", "target": SALES + "Order", "inverse": "customer", "cardinality": "1..*"}
    composed = statements.compose_statements(_catalog(), [_migration(
        1, SALES + "Customer.orders", "tighten", to, origin={"name": "orders", "cardinality": "many"})])
    assert _element(_entity(composed, "Customer"), "orders")["cardinality"] == "1..*"
    assert _element(_entity(composed, "Order"), "customer")["inverse_cardinality"] == "1..*"


def test_a_tighten_of_a_value_type_and_of_a_required_field():
    items = [_migration(1, SALES + "Product.list_price", "tighten",
                        {"name": "list_price", "value_type_enforced": True}, origin={"name": "list_price"}),
             _migration(2, SALES + "Product.list_price", "tighten", {"name": "list_price", "required": True},
                        origin={"name": "list_price"}, sequence=1)]
    composed = statements.compose_statements(_catalog(), items)
    element = _element(_entity(composed, "Product"), "list_price")
    assert (element["value_type_enforced"], element["required"]) == (True, True)


def test_a_tighten_of_a_rule_makes_it_structural():
    model = _catalog()
    rule = _element(_entity(model, "Customer"), "credit_limit_respected")
    rule["enforced"], rule["level"] = False, "warned"
    composed = statements.compose_statements(model, [_migration(
        1, SALES + "Customer.credit_limit_respected", "tighten",
        {"name": "credit_limit_respected", "atoms_enforced": True}, origin={"name": "credit_limit_respected"})])
    rule = _element(_entity(composed, "Customer"), "credit_limit_respected")
    assert "enforced" not in rule and "level" not in rule and rule["atoms_enforced"] is True


def test_a_tighten_of_an_enumeration_enforces_it():
    model = _catalog()
    _element(_entity(model, "Order"), "state")["enumeration"] = SALES + "State"
    model["enumerations"] = {SALES + "State": {"name": SALES + "State", "values": ["open", "closed"]}}
    composed = statements.compose_statements(model, [_migration(
        1, SALES + "Order.state", "tighten", {"name": "state"}, origin={"name": "state"})])
    assert composed["enumerations"][SALES + "State"]["enforced"] is True
    assert "code_enumerations" in composed


def test_a_tighten_of_an_undeclared_enumeration_is_refused():
    model = _catalog()
    _element(_entity(model, "Order"), "state")["enumeration"] = SALES + "Missing"
    with pytest.raises(ProtoValidationError, match="does not declare"):
        statements.compose_statements(model, [_migration(
            1, SALES + "Order.state", "tighten", {"name": "state"}, origin={"name": "state"})])


def test_a_tighten_of_a_type_makes_it_abstract_complete_and_its_key_enforced():
    items = [_migration(1, SALES + "Order", "tighten", {"abstract": True, "complete": True}),
             _migration(2, SALES + "Order", "tighten", {"key_enforced": True}, sequence=1)]
    composed = statements.compose_statements(_catalog(), items)
    order = _entity(composed, "Order")
    assert (order["abstract"], order["complete"], order["key_enforced"]) == (True, True, True)
    assert _entity(composed, "RushOrder").get("key_enforced") is True


# -- the migration composer's refusals ------------------------------------------------------------------------

def test_the_migration_composer_refuses_what_it_cannot_compose():
    catalog = _catalog()
    for item in (_migration(1, SALES + "Order.number", "split", {"name": "number"}),
                 _item(2, "migration", SALES + "Order.number", "rename"),
                 _migration(3, SALES + "Order.nothing", "rename", {"name": "x"}),
                 _migration(4, SALES + "Order", "rename", {"name": "Purchase"})):
        with pytest.raises(ProtoValidationError):
            statements.compose_statements(copy.deepcopy(catalog), [item])


# -- applicable, with a conflict among statements of several subjects and kinds -----------------------------------

def test_a_conflict_among_statements_of_several_subjects_and_kinds():
    items = [_item(1, "definition", SALES + "Customer", {"en": "A buyer"}),
             _item(2, "definition", SALES + "Customer", {"en": "A client"}, sequence=1),
             _item(3, "definition", SALES + "Order", {"en": "A purchase"}, sequence=2),
             _item(4, "scope_note", SALES + "Customer", {"en": "Companies only"}, sequence=3),
             _item(5, "pref_label", SALES + "Customer", {"en": "Client"}, sequence=4),
             _item(6, "scope_note", SALES + "Order", {"en": "Open ones"}, sequence=5),
             _item(7, "scope_note", SALES + "Order", {"en": "Every one"}, sequence=6)]
    found, conflicts = statements.applicable(items)
    assert [c["subject"] for c in conflicts] == [SALES + "Customer", SALES + "Order"]
    assert len(found) == 3


# -- the checks of the Statement constructor, in its order ------------------------------------------------------

def test_the_statement_constructor_refuses_unknown_fields_first():
    from proto_db.catalog.atoms import Statement
    fields = {"id": "stmt#" + "0" * 32, "kind": "definition", "subject": SALES + "Customer", "status": "maybe"}
    with pytest.raises(ProtoValidationError, match="has no fields"):
        Statement(**fields, zeta=1, colour="red")
    with pytest.raises(ProtoValidationError, match="has no fields"):
        Statement(**fields, ext_data=1)
    with pytest.raises(ProtoValidationError, match="lacks the required fields"):
        Statement(**fields)
