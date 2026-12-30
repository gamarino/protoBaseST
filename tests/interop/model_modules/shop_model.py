"""The module shop_model of model chapter M7 in proto_db's spelling: a translation, field for field, of the Smalltalk
declaration examples/model/07_declaring_a_model_1_simple.st and 07_declaring_a_model_exercises.st make inside the
program (_shop_model.st beside this file). With this directory on PYTHONPATH, proto_db v2.0.0rc6 answers the sweeps of
the spaces those programs write (tests/interop/model_program_spaces.sh; phase 5 fix wave, final review F6)."""
from proto_db import DBObject
from proto_db.registry import module
from proto_db.semantic import Field
from datetime import date

shop = module("shop_model")


class Customer(DBObject):
    __type_name__ = "shop.Customer"
    __meaning__ = "Somebody who has bought from the shop at least once"
    __label__ = "Customer"
    __synonyms__ = ["client"]
    name = Field(str, required=True, label="Name", sensitivity="personal")
    since = Field(date, meaning="The day of the first purchase")
