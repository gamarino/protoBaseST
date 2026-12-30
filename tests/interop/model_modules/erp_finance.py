"""The module erp_finance of model chapter M8 in proto_db's spelling: a translation of the Smalltalk declaration
examples/model/08_modules_and_extension_4_install.st makes inside the program (_erp_finance.st beside this file). With
this directory on PYTHONPATH, proto_db v2.0.0rc6 answers the sweeps of the space that program writes
(tests/interop/model_program_spaces.sh; phase 5 fix wave, final review F6)."""
from proto_db.registry import module

finance = module("erp_finance", depends=("erp_model",))


@finance.extends("erp.Opportunity")
class Opportunity:
    currency = "EUR"
