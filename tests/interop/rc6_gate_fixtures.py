"""Registry modules of the install-audit rows of tests/unit/semantic_install.st (phase 5, Task 8 fix round 1): one
module per audit branch of proto_db v2.0.0rc6 semantic/migrations.py audit_install, each over the stored data of
``gate_base``, which py_rc6_gate_space.py write-audit installs and fills. Their Smalltalk versions are in
tests/fixtures/modules/gate_fixtures.st, declaration for declaration.

- ``gate_base``: ``gate.Item`` (a name, a free label); ``gate.Link``, an identified relationship (roles ``source``
  and ``target``, inverse ends ``links_out`` and ``links_in``, a field ``weight``); ``gate.Bond``, a relationship whose
  atoms live in the ends (roles ``a`` and ``b``, inverse ends ``bonds`` and ``bonded``, a field ``code``).
- ``gate_unidentified``: makes ``gate.Link`` no longer identified (_audit_identity, atoms in cells).
- ``gate_identified``: makes ``gate.Bond`` identified (_audit_identity, atoms in the ends).
- ``gate_period``: gives ``gate.Item`` a period (_audit_periods).
- ``gate_keyed``: gives ``gate.Bond`` the key (a, code) (_audit_keys).
- ``gate_bond_rule``: a structural invariant on ``gate.Bond`` (_audit_atoms).
- ``gate_counted``: a maintained aggregate on ``gate.Item`` and a structural invariant reading it (unstored aggregates).
- ``gate_lower``: an end of ``gate.Item`` with a lower bound (_added_requirements, the end branch).
- ``gate_typed``: a value type on the stored ``gate.Item`` field ``label`` (_added_value_types).
"""
from proto_db import DBObject
from proto_db.registry import module
from proto_db.semantic import Aggregate, Extension, Field, Invariant, Relation, Relationship, Role, Validity

base = module("gate_base")
unidentified = module("gate_unidentified", depends=("gate_base",))
identified = module("gate_identified", depends=("gate_base",))
period = module("gate_period", depends=("gate_base",))
keyed = module("gate_keyed", depends=("gate_base",))
bond_rule = module("gate_bond_rule", depends=("gate_base",))
counted = module("gate_counted", depends=("gate_base",))
lower = module("gate_lower", depends=("gate_base",))
typed = module("gate_typed", depends=("gate_base",))


class Item(DBObject):
    __type_name__ = "gate.Item"
    __registry_module__ = "gate_base"
    name = Field(str)


class Link(Relationship):
    __type_name__ = "gate.Link"
    __registry_module__ = "gate_base"
    __identified__ = True
    source = Role("gate.Item", inverse="links_out")
    target = Role("gate.Item", inverse="links_in")
    weight = Field(int)


class Bond(Relationship):
    __type_name__ = "gate.Bond"
    __registry_module__ = "gate_base"
    a = Role("gate.Item", inverse="bonds")
    b = Role("gate.Item", inverse="bonded")
    code = Field(str)


class LinkUnidentified(Extension):
    __extends__ = "gate.Link"
    __registry_module__ = "gate_unidentified"
    __identified__ = False


class BondIdentified(Extension):
    __extends__ = "gate.Bond"
    __registry_module__ = "gate_identified"
    __identified__ = True


class ItemPeriod(Extension):
    __extends__ = "gate.Item"
    __registry_module__ = "gate_period"
    __validity__ = Validity()


class BondKeyed(Extension):
    __extends__ = "gate.Bond"
    __registry_module__ = "gate_keyed"
    __key__ = ("a", "code")


class BondRule(Extension):
    __extends__ = "gate.Bond"
    __registry_module__ = "gate_bond_rule"
    __constraints__ = (Invariant("code != ''", name="coded", meaning="A bond has a code"),)


class ItemCounted(Extension):
    __extends__ = "gate.Item"
    __registry_module__ = "gate_counted"
    fanout = Aggregate(over="links_out", count=True, maintained=True)
    __constraints__ = (Invariant("fanout >= 0", name="counted", meaning="An item counts its links"),)


class ItemLower(Extension):
    __extends__ = "gate.Item"
    __registry_module__ = "gate_lower"
    peers = Relation("gate.Item", cardinality="1..*")


class ItemTyped(Extension):
    __extends__ = "gate.Item"
    __registry_module__ = "gate_typed"
    label = Field(str)


MAPPING = {name: __name__ for name in ("gate_base", "gate_unidentified", "gate_identified", "gate_period",
                                       "gate_keyed", "gate_bond_rule", "gate_counted", "gate_lower", "gate_typed")}
