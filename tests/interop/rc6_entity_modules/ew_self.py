"""The registry module ``ew_self`` (no dependencies) of the refusal audit of phase 5, Task 19 (fix round 1): an end
that is its own inverse. Its Smalltalk version is in tests/fixtures/modules/entity_fixtures.st.

- ``ew.Person``: a required ``name``; the ordered end ``friends`` (many-to-many), whose inverse is ``friends``
  itself: a link of a person to a person writes the end on both, and a link of a person to herself writes the one
  end twice (rc6 ``entities.py:1466``; an unlink, ``:1473``).
"""
from proto_db import DBObject
from proto_db.registry import module
from proto_db.semantic import Field, Relation

ew_self = module("ew_self")


class Person(DBObject):
    __type_name__ = "ew.Person"
    __registry_module__ = "ew_self"
    name = Field(str, required=True)
    friends = Relation("ew.Person", cardinality="many-to-many", inverse="friends", ordered=True)
