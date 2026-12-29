"""The registry module ``ew_cyc_y`` (no dependencies) of the refusal audit of phase 5, Task 19 (fix round 1), as
rc6's ``reg7_cyc_y``: ``ew.CycY`` has the registry-name parent ``ew.CycX`` (see ``ew_cyc_x``). Its Smalltalk version
is in tests/fixtures/modules/entity_fixtures.st."""
from proto_db.registry import module

ew_cyc_y = module("ew_cyc_y")


@ew_cyc_y.extends("ew.CycY", parents=("ew.CycX",))
class CycY:
    side = "y"
