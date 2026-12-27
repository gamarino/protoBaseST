"""The registry module ``er_rel`` (no dependencies) of the relationship writes of phase 5, Task 10 (the crossed
scenario task10_relationship_writes, tests/interop/rc6_entity_modules/task10_scenario.py). Its Smalltalk version is in
tests/fixtures/modules/entity_fixtures.st, declaration for declaration.

A model the writes of Task 10 reach entirely: relationships with and without identity, a relationship key, a period,
a lineage; no invariant, no rule, no D84 feature, no version binding.

- ``er.Depot``: a required ``name``; the end ``lots`` (the inverse of ``er.Lot.depot``).
- ``er.Good``: a required ``name``; the ends ``lots`` and ``rates``; the maintained aggregate ``stock``, the sum of
  ``qty`` over its lots.
- ``er.Lot``: a relationship without identity (its atoms live in the ends ``er.Good.lots`` and ``er.Depot.lots``),
  roles ``good`` and ``depot``, a field ``qty``, the key ``(good, depot)``; its role ``good`` indexes the end
  ``er.Good.lots`` by the member attribute ``qty`` (``RangeIndex("by_qty", "qty")``, R262; fix round 1 of Task 10).
- ``er.Rate``: an identified relationship (an atom per cell) with a period of dates (``starts``, ``ends``), roles
  ``good`` (inverse ``rates``) and ``depot`` (no inverse), a field ``amount``, the key ``(good, depot)``: unique at
  every instant.
- ``er.Maker``, ``er.Item``, ``er.Bin`` and ``er.Shelf`` (fix round 1 of Task 10: the end-index bytes crossed): a maker
  (a required ``name``) has ``items`` (the inverse ``er.Item.maker``, an optional end: ``0..1-to-many``); a bin's ``items`` (a set, the inverse
  ``er.Item.bin``) and a shelf's ``items`` (ordered, a list, the inverse ``er.Item.shelf``) both hold entry records
  ``{member, key}`` keyed by ``maker.name``, a maintained key: linking an item's maker, or renaming a maker, re-keys
  the entries (a set's by remove and add, a list's in place).
"""
from datetime import date

from proto_db import DBObject
from proto_db.registry import module
from proto_db.semantic import Aggregate, Field, Relation, Relationship, Role, Validity

er_rel = module("er_rel")


class Depot(DBObject):
    __type_name__ = "er.Depot"
    __registry_module__ = "er_rel"
    name = Field(str, required=True)


class Good(DBObject):
    __type_name__ = "er.Good"
    __registry_module__ = "er_rel"
    name = Field(str, required=True)
    stock = Aggregate(over="lots", sum="qty", maintained=True)


class Lot(Relationship):
    __type_name__ = "er.Lot"
    __registry_module__ = "er_rel"
    __key__ = ("good", "depot")
    good = Role("er.Good", inverse="lots", index_by=["qty"])
    depot = Role("er.Depot", inverse="lots")
    qty = Field(int)


class Rate(Relationship):
    __type_name__ = "er.Rate"
    __registry_module__ = "er_rel"
    __identified__ = True
    __key__ = ("good", "depot")
    __validity__ = Validity(start="starts", end="ends", kind="date")
    good = Role("er.Good", inverse="rates")
    depot = Role("er.Depot")
    amount = Field(int)
    starts = Field(date, required=True)
    ends = Field(date)


class Maker(DBObject):
    __type_name__ = "er.Maker"
    __registry_module__ = "er_rel"
    name = Field(str, required=True)
    items = Relation("er.Item", cardinality="0..1-to-many", inverse="maker")


class Item(DBObject):
    __type_name__ = "er.Item"
    __registry_module__ = "er_rel"
    label = Field(str, required=True)


class Bin(DBObject):
    __type_name__ = "er.Bin"
    __registry_module__ = "er_rel"
    name = Field(str, required=True)
    items = Relation("er.Item", cardinality="0..1-to-many", inverse="bin", index_by=["maker.name"])


class Shelf(DBObject):
    __type_name__ = "er.Shelf"
    __registry_module__ = "er_rel"
    name = Field(str, required=True)
    items = Relation("er.Item", cardinality="0..1-to-many", inverse="shelf", ordered=True, index_by=["maker.name"])
