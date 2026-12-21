"""Cases of protoBaseST's own for the migration vectors (plan phase 3, Task 10), in rc6's test style.

py_rc6_compose_vectors.py's migrations set runs them with proto_db v2.0.0rc6 like the rc6 tests migration_tests.txt
lists (the lines 'interop/rc6_migration_cases.py::...'), and records every call they make into the migrations of
proto_db/semantic/migrations.py with rc6's answer; tests/unit/migrations_read.st replays them.

rc6's tests/property/test_semantic_migration_property.py::test_read_time_conversion_equals_backfill draws its rows
with hypothesis, which the rc6 interop venv does not hold, and a drawn example is not reproducible from one recording
to the next. The case below runs the property's own body over fixed examples instead (negative, zero and large
quantities, empty and non-ASCII labels, records updated once, twice or not at all, one row and many), so every
conversion it makes is recorded deterministically. The assertions are the property's; the expected values are what
rc6 answers, as recorded.

The other cases reach the paths of a conversion no rc6 test reaches, so the replay compares them with what rc6 answers
there, whole refusal texts included: an operation no conversion is built for; an attribute_to_role conversion that
gives a cell of another type, and one that gives a cell the version does not hold; a change_type conversion that gives
no value; a relation_to_relationship whose relationship has no class in the process, and one whose end holds an
embedded record; and records that carry persisted parents and a legacy with_parents field through a conversion. Each
calls migrations.convert directly, over the migrations rc6's session finds for the type, on records built in memory.
Not a test of the runner: it runs only under the recorder, which stands in for pytest.
"""
from decimal import Decimal

import pytest

from proto_db.collections.sets import Set
from proto_db.core.dbobject import DBObject
from proto_db.errors import ProtoNotSupportedError, ProtoValidationError
from proto_db.semantic import migrations, semantic
from proto_db.semantic.migrations import ConversionReader
from proto_db.storage.memory import MemoryStorage
from proto_db.transactions import ObjectSpace
from tests.support.semantic_statements import ann, renamed
from tests.unit.semantic_modules import MAPPING
from tests.unit.test_agent_operations import _load
from tests.unit.test_semantic_backfill import liked, relationship_migrated, role_migrated

ITEM = "acme.inv.Item"

#: (rows, updated) examples: rows of (qty, label), and the indexes of the items written again after the migrations.
EXAMPLES = [
    ([(3, "first")], []),
    ([(0, "")], [0]),
    ([(-7, "ünïcode"), (10 ** 6, "x"), (-(10 ** 6), "a b")], [0, 0, 2]),
    ([(i - 4, f"row {i}") for i in range(9)], [1, 3, 5, 7, 8]),
    ([(1, "only")], [0, 0, 0]),
]


def _fresh_items(rows):
    """A new database with acme_qty and one item per (qty, label) row: (database, handles)."""
    space = ObjectSpace(MemoryStorage(), modules_mapping=MAPPING)
    db = space.new_database("db")
    db.run(lambda tr: tr.install_module("acme_qty"))
    items = db.run(lambda tr: [semantic(tr).create(ITEM, qty=qty, label=label) for qty, label in rows])
    return db, items


def _renamed_and_changed(db):
    """Rename label to title, then change qty from int to decimal (times 1.000), as the property does."""
    renamed(db, "acme.inv.Item.label", "title")
    proposal = db.run(lambda tr: semantic(tr).declare_migration(
        "change_type", "acme.inv.Item.qty", to={"value_type": "decimal"},
        conversion=["*", ["attr", "qty"], ["const", Decimal("1.000")]]), attribution=ann)
    db.run(lambda tr: semantic(tr).accept(proposal), attribution=ann)


def _last_migration(db):
    return [item["id"] for item in semantic(db.new_transaction()).statements(kind="migration", status="accepted")][-1]


def _values_of(version):
    return version.title, version.qty


def test_read_time_conversion_equals_backfill_over_fixed_examples():
    for rows, updated in EXAMPLES:
        db, items = _fresh_items(rows)
        try:
            _renamed_and_changed(db)
            for i in updated:
                db.run(lambda tr, h=items[i]: semantic(tr).update(h, title="u"))
            read = [_values_of(semantic(db.new_transaction()).get(h)) for h in items]
            migrations.backfill(db, _last_migration(db), attribution=ann, batch=7)
            assert [_values_of(semantic(db.new_transaction()).get(h)) for h in items] == read
            tr = db.new_transaction()
            stored = [tr.get_mutable(h.name) for h in items]
            tr.abort()
            assert not any(r.has_defined_attr("qty") or r.has_defined_attr("label") for r in stored)
        finally:
            db.space.close()


def _database(*modules):
    """A new database with the modules installed: (space, database)."""
    space = ObjectSpace(MemoryStorage(), modules_mapping=MAPPING)
    db = space.new_database("db")
    for name in modules:
        db.run(lambda tr, name=name: tr.install_module(name))
    return space, db


def _found(db, type_name):
    """The composed catalog and the migrations rc6's session finds for type_name: (model, migrations)."""
    s = semantic(db.new_transaction())
    model = s._verified()
    return model, s._migrations(type_name, model)


def test_an_operation_no_conversion_is_built_for_is_refused():
    merge = {"op": "merge", "state": "declared", "from": {"name": "a"}, "to": {"name": "b"}}
    with pytest.raises(ProtoNotSupportedError, match="built by a later phase"):
        migrations.convert(DBObject(a=1), [merge], ConversionReader())


def test_an_attribute_to_role_conversion_to_a_cell_of_another_type_or_no_cell_is_refused():
    space, db = _database("acme_sales", "acme_qty", "acme_migrate")
    try:
        cells = _load(db)
        role_migrated(db, "acme.inv.Item.owner_name", to={"name": "owner", "target": "acme.sales.Customer"},
                      conversion=["attr", "owner_name"])
        model, found = _found(db, ITEM)
        with pytest.raises(ProtoValidationError, match="which is not a cell of acme.sales.Customer"):
            migrations.convert(DBObject(qty=1, owner_name="acme.inv.Item#elsewhere"), found,
                               ConversionReader(model=model))
        with pytest.raises(ProtoValidationError, match="which does not exist in this version"):
            migrations.convert(DBObject(qty=1, owner_name="acme.sales.Customer#absent"), found,
                               ConversionReader(model=model, exists=lambda cell: cell == cells["bob"].name))
        migrations.convert(DBObject(qty=1, owner_name=cells["bob"].name), found,
                           ConversionReader(model=model, exists=lambda cell: cell == cells["bob"].name))
    finally:
        space.close()


def test_a_change_of_type_whose_conversion_gives_no_value_is_refused():
    space, db = _database("acme_sales", "acme_qty")
    try:
        proposal = db.run(lambda tr: semantic(tr).declare_migration(
            "change_type", "acme.inv.Item.qty", to={"value_type": "decimal"},
            conversion=["*", ["attr", "qty"], ["const", Decimal("1")]]), attribution=ann)
        db.run(lambda tr: semantic(tr).accept(proposal), attribution=ann)
        model, found = _found(db, ITEM)
        # A declared conversion reads the attribute it converts and constants only, so it always gives a value or
        # nil; one that reads another attribute (a record that lacks it) is the only way to no value, and is built
        # here from the accepted migration, past the statement's check, to reach the refusal convert makes.
        [migration] = found
        reads_another = {**migration, "conversion": {**migration["conversion"], "ast": ["attr", "label"]}}
        with pytest.raises(ProtoValidationError, match="gives no value"):
            migrations.convert(DBObject(qty=3), [reads_another], ConversionReader(model=model))
    finally:
        space.close()


def test_a_relation_to_relationship_without_its_class_or_over_an_embedded_record_is_refused():
    space, db = _database("acme_sales", "acme_qty", "acme_migrate")
    try:
        cells = _load(db)
        liked(db, cells)
        relationship_migrated(db)
        model, found = _found(db, "acme.sales.Customer")
        [migration] = [m for m in found if m["op"] == "relation_to_relationship"]
        targets = Set().add(cells["widget"]).add(cells["gadget"])
        unknown = {**migration, "to": {**migration["to"], "target": "acme.sales.Unclassed"}}
        with pytest.raises(ProtoNotSupportedError, match="has no Python class in this process"):
            migrations.convert(DBObject(name="Bob", liked=targets), [unknown], ConversionReader(model=model))
        embedded = Set().add(cells["widget"]).add(DBObject(name="left by a raw write"))
        with pytest.raises(ProtoValidationError, match="reads a member that is neither an entity handle"):
            migrations.convert(DBObject(name="Bob", liked=embedded), [migration], ConversionReader(model=model))
    finally:
        space.close()


def test_a_conversion_keeps_the_parents_and_the_legacy_fields_of_the_record():
    space, db = _database("acme_sales", "acme_qty")
    try:
        renamed(db, "acme.inv.Item.label", "title")
        model, found = _found(db, ITEM)
        parented = DBObject(qty=3, label="first").with_parents("acme_qty", DBObject(kind="parent"))
        migrations.convert(parented, found, ConversionReader(model=model))
        legacy = DBObject(label="second", qty=5)._carry({"with_parents": "a field of rc4"})
        migrations.convert(legacy, found, ConversionReader(model=model))
    finally:
        space.close()
