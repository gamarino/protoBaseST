"""The registry modules ``res_model`` and ``res_label``: the Python version of the two modules of
tests/unit/descriptor_resolution.st (phase 3, Task 7 fix round 1), for py_rc6_computed_vectors.py.

res_model declares the type res.Order: the Field ``number`` (int, no default), the Field ``state`` (an Enum, default
'open'), the Field ``note`` (str, default None), the Relation ``customer``, the Computed ``double``
(``number * 2``), ``twice`` (``double + 1``, a computed reading a computed), ``is_open`` (``state == 'open'``, a
field read through its catalogued default), ``loop1`` and ``loop2`` (each reading the other), ``cust_name``
(``customer.name``, a path through a role), the Aggregate ``total`` and the Computed ``with_total`` (``total + 1``,
a computed reading an aggregate). res_label extends it with a Field
``state`` without a default. The Smalltalk test's intent ``confirm`` and its helper methods have no part in a
computed value and are not mirrored.
"""
from proto_db import DBObject
from proto_db.registry import module
from proto_db.semantic import Aggregate, Computed, Enum, Field, Relation

res_model = module("res_model")


class Order(DBObject):
    __type_name__ = "res.Order"
    number = Field(int)
    state = Field(Enum("open", "confirmed"), default="open")
    note = Field(str, default=None)
    customer = Relation("res.Customer", cardinality="many-to-one", inverse="orders")
    double = Computed("number * 2")
    twice = Computed("double + 1")
    is_open = Computed("state == 'open'")
    loop1 = Computed("loop2 + 1")
    loop2 = Computed("loop1 + 1")
    cust_name = Computed("customer.name")
    total = Aggregate(over="lines", sum="amount")
    with_total = Computed("total + 1")
