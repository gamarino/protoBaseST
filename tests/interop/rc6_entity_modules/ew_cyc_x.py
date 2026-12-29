"""The registry module ``ew_cyc_x`` (no dependencies) of the refusal audit of phase 5, Task 19 (fix round 1), as
rc6's ``reg7_cyc_x``: ``ew.CycX`` has the registry-name parent ``ew.CycY``. Each of ``ew_cyc_x`` and ``ew_cyc_y`` is
a valid registry alone; together their parents form a cycle. Its Smalltalk version is in
tests/fixtures/modules/entity_fixtures.st."""
from proto_db.registry import module

ew_cyc_x = module("ew_cyc_x")


@ew_cyc_x.extends("ew.CycX", parents=("ew.CycY",))
class CycX:
    side = "x"
