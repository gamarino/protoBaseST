"""The registry module ``ew_late`` (depends on ``ew_base``) of the entity-write tests of phase 5, Task 9 (fix round
1): it adds maintained aggregates to types that already have entities when it is installed, as rc6's
``acme_late_count`` does for its final-review test I1 (test_a_maintained_aggregate_added_to_existing_entities_is_
computed_then_maintained). Its Smalltalk version is in tests/fixtures/modules/entity_fixtures.st.

- ``ew.Shop.active_count``: the number of the shop's active items (a count with a where);
- ``ew.Maker.made_count``: the number of the maker's items.
"""
from proto_db.registry import module
from proto_db.semantic import Aggregate, Extension

ew_late = module("ew_late", depends=("ew_base",))


class ShopActiveCount(Extension):
    __extends__ = "ew.Shop"

    active_count = Aggregate(over="items", where="active", count=True, maintained=True)


class MakerMadeCount(Extension):
    __extends__ = "ew.Maker"

    made_count = Aggregate(over="made", count=True, maintained=True)
