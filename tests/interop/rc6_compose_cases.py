"""Cases of protoBaseST's own for the composition vectors (plan phase 3, Task 8, fix round 1), in rc6's test style.

py_rc6_compose_vectors.py runs them with proto_db v2.0.0rc6 like the rc6 tests compose_tests.txt lists (the lines
'interop/rc6_compose_cases.py::<function>'), and records every call they make into the composition with rc6's
answer; tests/unit/catalog_model.st replays them. They reach what no rc6 test checks and rc6 still answers: the
order of the keys rc6 writes (decision P3-12) and the first failure a fold or a check names when two differ.
Not a test of the runner: it runs only under the recorder, which stands in for pytest.
"""
import pytest

from proto_db.catalog.model import check_model
from proto_db import ProtoValidationError
from proto_db.registry import Registry
from proto_db.semantic import Field
from proto_db.semantic.compose import compose, compose_modules, describe
from tests.unit.semantic_modules import MAPPING


def _module(name, elements, depends=(), entity=None):
    extension = {"module": name, "extends": "t.T"}
    if entity is not None:
        extension["entity"] = entity
    extension["elements"] = elements
    item = {"name": name, "version": "1"}
    if depends:
        item["depends"] = list(depends)
    item["extensions"] = [extension]
    return item


def test_a_redefinition_is_folded_in_the_order_it_states_its_fields():
    # The review's case: both the expression and the unit differ, and rc6 names the first the item states.
    def stored(expression, unit):
        return {"name": "t", "kind": "computed_stored", "expression": {"ast": expression}, "unit": unit}
    m1 = _module("m1", [{"name": "a", "kind": "field", "value_type": "int"}, stored(["attr", "a"], "kg")])
    m2 = _module("m2", [stored(["+", ["attr", "a"], 1], "g")], depends=["m1"])
    with pytest.raises(ProtoValidationError, match="field 'expression'"):
        compose_modules({"m1": m1, "m2": m2})


def test_a_redefinition_names_the_first_differing_field_in_its_own_order():
    m1 = _module("m1", [{"name": "x", "kind": "field", "value_type": "int", "unit": "kg"}])
    for stated, named in (((("kind", "field"), ("value_type", "str"), ("unit", "g")), "value_type"),
                          ((("unit", "g"), ("kind", "field"), ("value_type", "str")), "unit")):
        element = {"name": "x"}
        for field, value in stated:
            element[field] = value
        with pytest.raises(ProtoValidationError, match=f"field '{named}'"):
            compose_modules({"m1": m1, "m2": _module("m2", [element], depends=["m1"])})


def test_the_model_check_names_the_first_invalid_entity_in_its_order():
    # The review's case: entities b.B then a.A, each with an unknown field; rc6 names b.B.
    model = {"module_set": ["m"], "modules": {"m": {"name": "m", "version": "1"}}, "entities": {
        "b.B": {"type_name": "b.B", "provenance": ["m"], "bogus": 1},
        "a.A": {"type_name": "a.A", "provenance": ["m"], "bogus": 1}}}
    with pytest.raises(ProtoValidationError, match=r"entities\['b.B'\]"):
        check_model(model)
    model["entities"] = {"a.A": model["entities"]["a.A"], "b.B": model["entities"]["b.B"]}
    with pytest.raises(ProtoValidationError, match=r"entities\['a.A'\]"):
        check_model(model)


def test_describe_writes_the_keys_in_the_order_rc6_builds_them():
    # Fields stated out of their record's order; a computed redefined (its expression moves to the end); a rule
    # that states its level (described keeps its place) and one that does not (level last); a required field (its
    # rule after the declared ones); an entity map stated out of order; a relationship-free type.
    m1 = _module("m1", [
        {"unit": "kg", "name": "weight", "kind": "field", "value_type": "int", "required": True},
        {"name": "state", "values": ["a", "b"], "kind": "field", "value_type": "str", "meaning": "the state"},
        {"expression": {"ast": ["*", ["attr", "weight"], ["const", 2]]}, "name": "twice", "kind": "computed"},
        {"name": "positive", "scope": "entity", "expression": {"ast": [">", ["attr", "weight"], ["const", 0]]},
         "meaning": "m", "level": "warned", "enforced": False},
        {"scope": "entity", "name": "small", "expression": {"ast": ["<", ["attr", "weight"], ["const", 100]]}, "meaning": "s"},
    ], entity={"synonyms": ["thing"], "meaning": "a thing", "label": {"en": "Thing"}})
    m2 = _module("m2", [
        {"name": "twice", "kind": "computed", "expression": {"ast": ["+", ["attr", "weight"], ["attr", "weight"]]},
         "label": {"en": "Twice"}},
        {"name": "weight", "help": {"en": "kg"}, "kind": "field"},
    ], depends=["m1"])
    model = compose_modules({"m1": m1, "m2": m2})
    described = describe(model, "t.T")
    assert list(described)[-1] == "kind"


def test_a_restated_field_names_the_first_field_its_descriptor_states():
    # The review's case, through rc6's own declarations: an int in kg restated as a str in g. Field.element writes
    # value_type before unit, so the fold names value_type.
    m1 = _module("rr_m1", [Field(int, unit="kg").element("x")])
    m2 = _module("rr_m2", [Field(str, unit="g").element("x")], depends=["rr_m1"])
    with pytest.raises(ProtoValidationError, match="field 'value_type'"):
        compose_modules({"rr_m1": m1, "rr_m2": m2})


def test_the_demo_is_described_in_the_order_rc6_builds_it():
    # The demo's two modules (acme_sales, acme_delivery) composed from their declarations, and every type described:
    # catalog_model.st composes protoBaseST's Smalltalk declarations of them and compares each describe, with its
    # key order at every depth.
    model = compose(Registry.build(("base", "acme_sales", "acme_delivery"), mapping=MAPPING))
    for type_name in model["entities"]:
        describe(model, type_name)
