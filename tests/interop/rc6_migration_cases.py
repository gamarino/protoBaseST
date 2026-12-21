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
Not a test of the runner: it runs only under the recorder, which stands in for pytest.
"""
from decimal import Decimal

from proto_db.semantic import migrations, semantic
from proto_db.storage.memory import MemoryStorage
from proto_db.transactions import ObjectSpace
from tests.support.semantic_statements import ann, renamed
from tests.unit.semantic_modules import MAPPING

ITEM = "acme.inv.Item"

#: (rows, updated) examples: rows of (qty, label), and the indexes of the items written again after the migrations.
EXAMPLES = [
    ([(3, "first")], []),
    ([(0, "")], [0]),
    ([(-7, "ünïcode"), (10 ** 6, "x"), (-(10 ** 6), "a b")], [0, 0, 2]),
    ([(i - 4, f"row {i}") for i in range(9)], [1, 3, 5, 7, 8, 29]),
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
                if i < len(items):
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
