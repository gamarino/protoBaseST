"""The registry module ``ew_base`` (no dependencies) of the entity-write tests of phase 5, Task 9
(tests/unit/entity_writes.st, tests/unit/entity_writes_concurrency.st, run by py_rc6_entity_writes.py). Its Smalltalk
version is in tests/fixtures/modules/entity_fixtures.st, declaration for declaration.

A model the writes of Task 9 reach entirely: no invariant, no rule, no D84 feature (no bound, enumeration, lifecycle,
abstract, complete or disjoint type), no key, no end index, no period, no identity, no version binding.

- ``ew.Region``: a required ``name``; the end ``shops`` (one-to-many, inverse ``region``); the maintained aggregate
  ``stock``, the sum of its shops' ``stock`` (an aggregate over an aggregate: a change propagates two steps).
- ``ew.Shop``: a required ``name``, a ``city``; the end ``region`` (many-to-one); the ordered end ``items``
  (one-to-many, inverse ``shop``; both ends ordered); the maintained aggregates ``stock`` (the sum of ``qty`` over the active items) and
  ``count`` (the number of items).
- ``ew.Item``: a required ``label``, ``qty`` (an int, default 0), ``price`` (a decimal), ``weight`` (a float),
  ``active`` (a bool, default true), ``since`` (a date), ``note`` (a text that declares ``unknown_allowed``); the end
  ``shop`` (many-to-one, inverse ``items``) and the end ``maker`` (``1..*-to-0..1``, inverse ``made``).
- ``ew.Maker``: a required ``name``; the end ``made`` (``0..1-to-1..*``: a maker has at least one item); the
  maintained aggregate ``total`` (the sum of ``qty`` over its items).
- ``ew.Tag``: a required ``name`` and an optional ``code`` (an int); no end.
"""
from datetime import date
from decimal import Decimal

from proto_db import DBObject
from proto_db.registry import module
from proto_db.semantic import Aggregate, Field, Relation

ew_base = module("ew_base")


class Region(DBObject):
    __type_name__ = "ew.Region"
    __registry_module__ = "ew_base"
    name = Field(str, required=True)
    shops = Relation("ew.Shop", cardinality="one-to-many", inverse="region")
    stock = Aggregate(over="shops", sum="stock", maintained=True)


class Shop(DBObject):
    __type_name__ = "ew.Shop"
    __registry_module__ = "ew_base"
    name = Field(str, required=True)
    city = Field(str)
    region = Relation("ew.Region", cardinality="many-to-one", inverse="shops")
    items = Relation("ew.Item", cardinality="one-to-many", inverse="shop", ordered=True)
    stock = Aggregate(over="items", sum="qty", where="active", maintained=True)
    count = Aggregate(over="items", count=True, maintained=True)


class Item(DBObject):
    __type_name__ = "ew.Item"
    __registry_module__ = "ew_base"
    label = Field(str, required=True)
    qty = Field(int, default=0)
    price = Field(Decimal)
    weight = Field(float)
    active = Field(bool, default=True)
    since = Field(date)
    note = Field(str, unknown_allowed=True)
    shop = Relation("ew.Shop", cardinality="many-to-one", inverse="items", ordered=True)
    maker = Relation("ew.Maker", cardinality="1..*-to-0..1", inverse="made")


class Maker(DBObject):
    __type_name__ = "ew.Maker"
    __registry_module__ = "ew_base"
    name = Field(str, required=True)
    made = Relation("ew.Item", cardinality="0..1-to-1..*", inverse="maker")
    total = Aggregate(over="made", sum="qty", maintained=True)


class Tag(DBObject):
    __type_name__ = "ew.Tag"
    __registry_module__ = "ew_base"
    name = Field(str, required=True)
    code = Field(int)
