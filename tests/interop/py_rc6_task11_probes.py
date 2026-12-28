"""The rc6 half of tests/unit/semantic_rows_probed.st (phase 5, Task 11, the deferred-rows round).

Each probe runs the body of one rc6 test (tests/unit or tests/concurrency of proto_db v2.0.0rc6, named in its docstring)
over rc6's own modules and answers what that test asserts, as data: a JSON object of observations. protoBaseST
computes the same object over its own session, and the two are compared whole. A probe is used where the test's
observation is no step of the entity-write case language (py_rc6_entity_writes.py): a cell name's shape, a
snapshot's session, an operation object kept across a commit, a hook inside an operation, db.run's retries, raw
access to cells, an undo log, a registry build, threads.

Usage (through _rc6_entity_writes.sh, which sets the rc6 venv and the paths):
    _rc6_entity_writes.sh probe NAME [WORKDIR]
prints one JSON line, {"name": NAME, "observed": {...}}. WORKDIR is an empty directory for the probes that need a
file space.
"""
import json
import re
import sys
import threading
from datetime import date
from decimal import Decimal

from proto_db import FileStorage, ObjectSpace
from proto_db.errors import ProtoConstraintError, ProtoDBError
from proto_db.semantic import semantic
from proto_db.semantic.diagnostics import diagnose
from proto_db.storage.memory import MemoryStorage

from py_rc6_entity_writes import _load_rc6_module

ORDER, CUSTOMER, PRODUCT, LINE = "acme.sales.Order", "acme.sales.Customer", "acme.catalog.Product", \
    "acme.sales.OrderLine"


def _space(storage=None, *sources):
    mapping = _load_rc6_module(["kit:acme_sales", *sources])
    return ObjectSpace(storage or MemoryStorage(), modules_mapping=mapping)


def _db(space, *modules):
    db = space.new_database("db")
    db.run(lambda tr: [tr.install_module(name) for name in ("acme_sales",) + modules])
    return db


def _world(s, limit="1000"):
    company = s.create("acme.core.Company", name="ACME")
    customer = s.create(CUSTOMER, name="Bob", credit_limit=Decimal(limit), company=company)
    product = s.create(PRODUCT, name="widget", list_price=Decimal("10"), company=company)
    return company, customer, product


def _order(s, company, customer, number, day=date(2026, 6, 10)):
    return s.create(ORDER, number=number, date=day, company=company, customer=customer)


def _read(db, fn):
    tr = db.new_transaction()
    try:
        return fn(semantic(tr), tr)
    finally:
        tr.abort()


def _refusal(fn):
    try:
        fn()
    except ProtoDBError as error:
        return [type(error).__name__, str(error)]
    return None


def create_names_the_cell_by_type_and_uuid(_):
    """test_semantic_relations.py::test_create_names_the_cell_by_type_and_uuid."""
    space = _space()
    db = _db(space)
    tr = db.new_transaction()
    s = semantic(tr)
    company, customer, product = _world(s)
    order = _order(s, company, customer, 1)
    other = _order(s, company, customer, 2)
    record = tr.get_mutable(order.name)
    version = s.get(order)
    out = {"order_name": bool(re.fullmatch(r"acme\.sales\.Order#[0-9a-f]{32}", order.name)),
           "distinct": order.name != other.name,
           "company_name": bool(re.fullmatch(r"acme\.core\.Company#[0-9a-f]{32}", company.name)),
           "record_type": type(record).__type_name__, "record_number": record.number,
           "version_record": version.record is record, "version_entity": version.entity == order,
           "number": version.number, "state": version.state}
    tr.commit()
    out["stored_number"] = _read(db, lambda s, t: s.get(order).number)
    space.close()
    return out


def writes_on_a_snapshot_session_are_refused(_):
    """test_semantic_relations.py::test_writes_on_a_snapshot_session_are_refused."""
    space = _space()
    db = _db(space)
    handles = db.run(lambda tr: _world(semantic(tr)))
    tr = db.new_transaction()
    snapshot = db.snapshot_at(tr.snapshot_ref)
    tr.abort()
    s = semantic(snapshot)
    answer = s.query({"from": ["via", ["cell", handles[0].name], "customers"]})
    out = {"name": s.get(handles[1]).name,
           "rows": [v.entity == handles[1] for v in answer["rows"]],
           "version": answer["version"]["number"] == snapshot.version,
           "create": _refusal(lambda: s.create("acme.core.Company", name="Other")),
           "update": _refusal(lambda: s.update(handles[2], list_price=Decimal(1))),
           "relate": _refusal(lambda: s.relate(LINE, order=handles[0], product=handles[2], quantity=Decimal(1),
                                               price=Decimal(1)))}
    space.close()
    return out


def _order_and_product(db):
    def build(tr):
        s = semantic(tr)
        company, customer, product = _world(s)
        return _order(s, company, customer, 1), product
    return db.run(build)


def an_operation_after_a_commit_fails_before_its_body(_):
    """test_semantic_relations.py::test_an_operation_after_a_commit_fails_before_its_body."""
    space = _space()
    db = _db(space)
    order, product = _order_and_product(db)
    tr = db.new_transaction()
    operations = semantic(tr)._operations()
    tr.commit()
    out = {"relate": _refusal(lambda: operations.relate(LINE, {"order": order}))}
    space.close()
    return out


def commit_or_abort_inside_a_semantic_operation_is_refused(_):
    """test_semantic_relations.py::test_a_commit_or_abort_inside_a_semantic_operation_is_refused, for both ends: the
    end is called from inside the operation that relates a line (rc6 patches Operations._write)."""
    from proto_db.semantic import entities
    out = {}
    for end in ("commit", "abort"):
        space = _space()
        db = _db(space)
        order, product = _order_and_product(db)
        tr = db.new_transaction()
        original, outcome = entities.Operations._write, []

        def write(self, handle, old, new):
            original(self, handle, old, new)
            if not outcome:
                outcome.append(_refusal(getattr(tr, end)))
        entities.Operations._write = write
        try:
            semantic(tr).relate(LINE, order=order, product=product, quantity=Decimal("1"), price=Decimal("10"))
        finally:
            entities.Operations._write = original
        active = tr.is_active
        tr.commit()
        published = _read(db, lambda s, t: [len(s.navigate(order, "lines")), len(s.navigate(product, "order_lines"))])
        out[end] = {"refusal": outcome[0], "active": active, "published": published}
        space.close()
    return out


def constraint_error_is_not_retried_by_run(_):
    """test_semantic_constraints.py::test_constraint_error_is_not_retried_by_run."""
    space = _space()
    db = _db(space)

    def build(tr):
        s = semantic(tr)
        company = s.create("acme.core.Company", name="ACME")
        world = {"company": company,
                 "bob": s.create(CUSTOMER, name="Bob", credit_limit=Decimal("100"), company=company),
                 "product": s.create(PRODUCT, name="widget", list_price=Decimal("10"), company=company)}
        first = _order(s, company, world["bob"], 1)
        s.get(first).add_line(world["product"], Decimal("1"), Decimal("20"))
        return world
    world = db.run(build)

    def order(s, number, amount):
        made = _order(s, world["company"], world["bob"], number)
        s.get(made).add_line(world["product"], Decimal("1"), Decimal(amount))
        return made
    calls = []

    def fn(tr):
        calls.append(tr)
        made = order(semantic(tr), 3, "60")
        if len(calls) == 1:
            db.run(lambda other: order(semantic(other), 2, "30"))
        return made
    constraint = None
    try:
        db.run(fn)
    except ProtoConstraintError as error:
        constraint = error.constraint
    out = {"calls": len(calls), "constraint": constraint,
           "committed": str(_read(db, lambda s, t: s.get(world["bob"]).committed)),
           "orders": _read(db, lambda s, t: len(s.get(world["bob"]).orders))}
    space.close()
    return out


def a_session_read_allocates_no_undo_log(_):
    """test_semantic_constraints.py::test_a_session_read_allocates_no_undo_log: whether the reads made an undo log,
    and whether the write did (rc6 counts _SemanticUndo instances)."""
    from proto_db import transactions as T
    space = _space()
    db = _db(space)
    company, customer, product = db.run(lambda tr: _world(semantic(tr), "100"))
    made, original = [], T._SemanticUndo

    class Counting(original):
        __slots__ = ()

        def __init__(self):
            made.append(1)
            super().__init__()
    T._SemanticUndo = Counting
    try:
        tr = db.new_transaction()
        s = semantic(tr)
        s.get(customer).committed
        s.query({"from": ["via", ["cell", company.name], "customers"]})
        reads = bool(made)
        s.update(customer, credit_limit=Decimal("200"))
        write = bool(made)
        tr.abort()
    finally:
        T._SemanticUndo = original
    space.close()
    return {"reads_make_an_undo_log": reads, "a_write_makes_one": write}


def session_writes_the_plain_workloads_bytes(_):
    """test_semantic_intents.py::test_the_session_writes_the_plain_workloads_bytes, its session half: a raw write of a
    cell a session operation wrote is allowed, and no __intentLog root is written."""
    space = _space()
    db = _db(space)
    company, customer, product = db.run(lambda tr: _world(semantic(tr)))
    tr = db.new_transaction()
    order = _order(semantic(tr), company, customer, 1)
    tr.set_mutable(order.name, tr.get_mutable(order.name).with_(number=2))
    tr.commit()
    out = {"number": _read(db, lambda s, t: s.get(order).number),
           "intent_log": _read(db, lambda s, t: t.get_root_object("__intentLog") is not None)}
    space.close()
    return out


def raw_access_to_a_cell_the_session_touched_is_allowed(_):
    """test_semantic_intents.py::test_raw_access_to_a_cell_the_session_touched_is_allowed."""
    space = _space()
    db = _db(space)
    company, customer, product = db.run(lambda tr: _world(semantic(tr)))
    spare = db.run(lambda tr: tr.new_mutable("spare", 7))
    tr = db.new_transaction()
    s = semantic(tr)
    order = _order(s, company, customer, 1)
    s.get(order).add_line(product, Decimal("2"), Decimal("10"))
    out = {"present": [tr.get_mutable(h.name) is not None for h in (order, customer, company, product)],
           "order_snapshot": tr.snapshot_mutable(order.name) is not None,
           "customer_snapshot": tr.snapshot_mutable(customer.name) is not None,
           "spare": tr.get_mutable(spare.name),
           "names": [order.name in tr.mutable_names(), spare.name in tr.mutable_names()]}
    tr.new_mutable("audit", 0)
    tr.commit()
    out["after"] = _read(db, lambda s, t: [t.get_mutable("audit"), str(s.get(customer).committed)])
    space.close()
    return out


def member_iteration_never_sees_a_failing_operation(_):
    """test_semantic_intents.py::test_member_iteration_waits_for_an_operation_in_progress: an iteration of the members
    begun before another thread's operation reads the rest of them entirely after it (the dates it saw: never the
    write of the operation, which then fails), and the operation leaves nothing. rc6's member reads wait for the
    operation (its lock); protoBaseST's are refused while it runs and read again after it (P5-32)."""
    from proto_db.semantic import entities as entities_module
    space = _space()
    db = _db(space)
    company, customer, _ = db.run(lambda tr: _world(semantic(tr)))
    orders = db.run(lambda tr: [_order(semantic(tr), company, customer, n, date(2026, 6, 1)) for n in (1, 2, 3)])
    tr = db.new_transaction()
    s = semantic(tr)
    it = iter(s.get(customer).orders)
    first = next(it)
    inside, done, seen = threading.Event(), threading.Event(), []
    original = entities_module.Operations._propagate

    def hold(self, old, new):
        inside.set()
        done.wait(60)
        raise RuntimeError("the operation fails after its writes")
    entities_module.Operations._propagate = hold

    def a():
        try:
            s.update(next(o for o in orders if o != first.entity), date=date(2030, 1, 1))
        except RuntimeError:
            pass

    def b():
        try:
            seen.extend(str(version._record.date) for version in it)
        finally:
            done.set()
    thread_a = threading.Thread(target=a)
    thread_a.start()
    inside.wait(60)
    thread_b = threading.Thread(target=b)
    thread_b.start()
    done.wait(60)
    thread_a.join(60)
    thread_b.join(60)
    entities_module.Operations._propagate = original
    out = {"seen": seen, "after": [str(v.date) for v in s.get(customer).orders]}
    tr.abort()
    space.close()
    return out


def first_registry_build_holds_no_transaction_lock(_):
    """test_semantic_intents.py::test_the_first_registry_build_of_a_transaction_holds_no_transaction_lock."""
    from proto_db.transactions import Transaction
    space = _space()
    db = _db(space)
    company, customer, _ = db.run(lambda tr: _world(semantic(tr)))
    original = Transaction._resolution_registry
    held = []

    def watched(self):
        if self._registry_memo is None:
            held.append(self._lock._is_owned())
        return original(self)
    Transaction._resolution_registry = watched
    tr = db.new_transaction()
    try:
        semantic(tr).update(customer, credit_limit=Decimal("10"))
    finally:
        tr.abort()
        Transaction._resolution_registry = original
    space.close()
    return {"built": bool(held), "held_while_building": any(held)}


def every_committed_count_is_the_count_of_its_own_version(_):
    """test_semantic_extent_concurrency.py::test_every_committed_count_is_the_count_of_its_own_version_under_any_schedule
    (2 and 8 creators): in every version a counter's commit produced, the stored count equals the number of orders of
    that version."""
    out = {}
    for creators in (2, 8):
        space = _space(None, "acme_rush")
        db = _db(space, "acme_rush")
        cells = _load(db)
        count = {"from": ["extent", ORDER], "aggregate": ["count"]}

        def record_count(tr):
            s = semantic(tr)
            n = s.query(count)["rows"][0]["count"]
            s.update(cells["widget"], list_price=Decimal(n))
            return n
        start = threading.Barrier(creators * 2)
        errors = []

        def run(work):
            try:
                start.wait()
                work()
            except BaseException as error:      # noqa: BLE001 - reported below
                errors.append(repr(error))

        def create(number):
            db.run(lambda tr: semantic(tr).create(ORDER, number=number, company=cells["company"],
                                                  customer=cells["bob"]))
        threads = [threading.Thread(target=run, args=(lambda n=100 + i: create(n),)) for i in range(creators)]
        threads += [threading.Thread(target=run, args=(lambda: db.run(record_count),)) for _ in range(creators)]
        for thread in threads:
            thread.start()
        for thread in threads:
            thread.join()
        counted, consistent, previous = 0, True, None
        for entry in reversed(db.history()):
            s = semantic(db.snapshot_at(entry))
            record = entry.get_mutable(cells["widget"].name)
            price = None if record is None else record._own_probe("list_price")
            if previous is not None and price != previous:
                consistent = consistent and price == Decimal(s.query(count)["rows"][0]["count"])
                counted += 1
            previous = price
        out[str(creators)] = {"errors": errors, "consistent": consistent, "counted": counted >= 1,
                              "final": db.run(lambda tr: semantic(tr).query(count)["rows"][0]["count"])}
        space.close()
    return out


def _load(db):
    """test_agent_operations.py _load(db, rush=True): a company, two customers, two products, four orders and a rush
    order, one commit."""
    def build(tr):
        s = semantic(tr)
        company = s.create("acme.core.Company", name="ACME")
        bob = s.create(CUSTOMER, name="Bob", credit_limit=Decimal("1000"), company=company)
        ann = s.create(CUSTOMER, name="Ann", credit_limit=Decimal("100"), company=company)
        widget = s.create(PRODUCT, name="widget", list_price=Decimal("10"), company=company)
        gadget = s.create(PRODUCT, name="gadget", list_price=Decimal("25"), company=company)
        plan = [(1, bob, date(2026, 6, 3), [(widget, "2", "10"), (gadget, "1", "25")]),
                (2, ann, date(2026, 6, 20), [(widget, "5", "9")]),
                (3, bob, date(2026, 7, 1), [(widget, "7", "10")]),
                (4, ann, date(2026, 5, 31), [(gadget, "1", "25")])]
        for number, customer, day, lines in plan:
            order = s.create(ORDER, number=number, date=day, company=company, customer=customer)
            for product, quantity, price in lines:
                s.relate(LINE, order=order, product=product, quantity=Decimal(quantity), price=Decimal(price))
        s.create("acme.sales.RushOrder", number=5, date=date(2026, 6, 9), company=company, customer=bob, priority=1)
        return {"company": company, "bob": bob, "widget": widget}
    return db.run(build)


def diagnose_records_no_reads_in_a_transaction(_):
    """test_semantic_diagnostics.py::test_diagnose_records_no_reads_in_a_transaction (Task 11 fix round 1): a diagnosis
    over a transaction's session runs its probe (the finding mixed_units) and records no precondition."""
    space = _space(None, "acme_rush")
    db = _db(space, "acme_rush")
    cells = _load(db)
    tr = db.new_transaction()
    before = len(tr._read_log._preconditions)
    found = diagnose(semantic(tr), {"from": ["via", ["cell", cells["widget"].name], "order_lines"],
                                    "aggregate": ["sum", ["attr", "amount"]],
                                    "group_by": [["attr", "order", "company"]]})
    out = {"codes": [d["code"] for d in found], "before": before, "after": len(tr._read_log._preconditions)}
    tr.abort()
    space.close()
    return out


THREADS, ORDERS = 4, 24


def orders_of_one_company_all_commit_through_run(workdir):
    """test_semantic_intents_concurrency.py::test_orders_of_one_company_all_commit_through_run, with 4 threads and 24
    orders (rc6's own 8 and 200 are a load test; the assertions are the same)."""
    path = f"{workdir}/space"
    space = _space(FileStorage(path))
    db = _db(space)

    def world(tr):
        s = semantic(tr)
        company = s.create("acme.core.Company", name="ACME")
        product = s.create(PRODUCT, name="widget", list_price=Decimal("10"), company=company)
        customers = [s.create(CUSTOMER, name=f"customer {i}", credit_limit=Decimal("100000"), company=company)
                     for i in range(THREADS)]
        return company, product, customers
    company, product, customers = db.run(world)
    created = [[] for _ in range(THREADS)]

    def worker(i):
        for k in range(ORDERS // THREADS):
            number = i * (ORDERS // THREADS) + k + 1

            def place(tr):
                s = semantic(tr)
                order = s.create(ORDER, number=number, date=date(2026, 6, 1 + number % 28), company=company,
                                 customer=customers[i])
                s.get(order).add_line(product, Decimal("1"), Decimal(number))
                return order
            created[i].append((db.run(place, retries=100_000, backoff=(0.0, 0.002)), number))
    threads = [threading.Thread(target=worker, args=(i,)) for i in range(THREADS)]
    for thread in threads:
        thread.start()
    for thread in threads:
        thread.join()
    everything = [pair for orders in created for pair in orders]
    tr = db.new_transaction()
    s = semantic(tr)
    members = [v.entity for v in s.get(company).orders]
    out = {"orders": len(everything),
           "members": len(members) == ORDERS and set(members) == {order for order, _ in everything},
           "customers": all(sorted(v.entity.name for v in s.get(c).orders) == sorted(o.name for o, _ in created[i])
                            and s.get(c).committed == sum(Decimal(n) for _, n in created[i])
                            for i, c in enumerate(customers)),
           "lines": len(s.get(product).order_lines),
           "totals": all(s.get(order).total == Decimal(n) for order, n in everything),
           "history": len(db.history())}
    tr.abort()
    space.close()
    reopened = _space(FileStorage(path))
    tr = reopened.open_database("db").new_transaction()
    s = semantic(tr)
    out["reopened"] = [len(s.get(company).orders), len(s.get(product).order_lines),
                       str(sum(s.get(c).committed for c in customers))]
    tr.abort()
    reopened.close()
    return out


PROBES = {name: fn for name, fn in globals().items() if callable(fn) and not name.startswith("_")
          and fn.__module__ == __name__ and fn.__doc__ and name not in ("PROBES",)}


def main(name: str, workdir: str = None) -> int:
    print(json.dumps({"name": name, "observed": PROBES[name](workdir)}, sort_keys=True, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    sys.exit(main(*sys.argv[1:]))
