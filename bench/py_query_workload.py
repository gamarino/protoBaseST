"""The Python side of bench/query_workload.st: the same workloads on proto_db (the interop venv),
the same data, the same WORK and TIME lines (impl=py). See query_workload.st for the workloads,
the units and the checksums; bench/run_query.sh runs both, each unit in a process of its own,
verifies the work and prints the timings.

Usage: python py_query_workload.py [units...]     (a unit is <id>:<size>:<plan>, or a bare id)
"""
import itertools
import os
import sys
import time
from pathlib import Path

from proto_db import FileStorage, ObjectSpace
from proto_db.collections import avl
from proto_db.collections.dictionaries import Dictionary
from proto_db.core.dbobject import DBObject
from proto_db.collections.lists import List
from proto_db.indexing import EqualityIndex, KeySpec, RangeIndex, register_extractor
from proto_db.query.expressions import Expression
from proto_db.query.linq import F, from_collection
from proto_db.query.planner import plan_query
from proto_db.query.plans import Filter, Intersect

P = (1 << 61) - 1
ALL = ["M1", "M2", "M3", "P1", "P2", "P3", "Q1", "Q2", "Q3", "Q4", "Q5"]
Q1_SIZES = [int(n) for n in os.environ.get("QUERY_Q1_SIZES", "100 1000 10000").split()]
Q5_SIZES = [int(n) for n in os.environ.get("QUERY_Q5_SIZES", "2000 10000").split()]
Q5_PLANS = ["page-rank", "page-mat", "page-skip", "count-index", "count-scan"]
SIZES = [int(n) for n in os.environ.get("QUERY_M2_SIZES", "100 1000 10000 100000").split()]
COMMITS = int(os.environ.get("QUERY_M1_COMMITS", "200"))
BLIND_COMMITS = int(os.environ.get("QUERY_M3_COMMITS", "120"))
CITIES = ["Oslo", "Rome", "Paris", "Lima", "Kyiv", "Quito"]


def emit(id_, n, rows, queries, plan, checksum, us):
    print(f"WORK id={id_} impl=py size={n} rows={rows} queries={queries} plan={plan} checksum={checksum}")
    print(f"TIME id={id_} impl=py size={n} plan={plan} us={us}")


def report(index):
    g = total = 0
    for _, (members, _n) in avl.key_iter(index.groups):
        g += 1
        for _, (e, k) in avl.key_iter(members):
            total = (total + g * e.id * k) % P
    g += 1
    for _, (e, k) in avl.key_iter(index.side[0]):
        total = (total + g * e.id * k) % P
    return index.total_count, 0 if index.groups is None else index.groups.count, total


def m1(n, plan, id_="M1", count=COMMITS, blind=False):
    """M1, or M3 when blind: each transaction commits a new dictionary holding change j alone,
    never reading the root, so the commit merges it onto the current version."""
    def person(id_, name, i, years):
        return DBObject(id=id_, name=name, city=CITIES[i % 6], age=years)

    data = os.environ.get("QUERY_DATA")
    if not data:
        raise SystemExit(f"{id_} needs QUERY_DATA, a new directory for its space")
    data = Path(data) / plan
    data.mkdir(parents=True, exist_ok=True)
    register_extractor("bench.m1.name_length", lambda r: len(r.name), version="1")
    if plan == "idx0":
        indexes = []
    elif plan == "idx1":
        indexes = [EqualityIndex("by_city", KeySpec.path("city"))]
    elif plan == "idx3":
        indexes = [EqualityIndex("by_city", KeySpec.path("city")), RangeIndex("by_age", KeySpec.path("age")),
                   RangeIndex("by_name_length", KeySpec.extractor("bench.m1.name_length"))]
    else:
        raise SystemExit(f"M1: unknown plan {plan}")
    space = ObjectSpace(FileStorage(str(data)))
    try:
        db = space.new_database("bench")
        people = Dictionary()
        for i in range(n):
            people = people.set_at(i, person(i, f"p{i}", i, 18 + (7 * i % 23) + (0.5 if i % 5 == 0 else 0)))
        for index in indexes:
            people = people.add_index(index)
        tx = db.new_transaction()
        tx.set_root_object("people", people)
        tx.commit()
        t0 = time.perf_counter_ns()
        for j in range(count):
            t = db.new_transaction()
            # M3 is M1's read-modify-write since protoBaseST's phase 4, Task 8 retired the blind-write
            # merge (bench/query_workload.st, M3); blind names the unit only.
            base = t.get_root_object("people")
            t.set_root_object("people", base.set_at(
                7919 * j % n, person(n + j, f"q{j}", j, 18 + (11 * j % 23))))
            t.commit()
        us = (time.perf_counter_ns() - t0) // 1000
        tx = db.new_transaction()
        people = tx.get_root_object("people")
        people.validate()
        check = 0
        for k, v in people.items():
            check = (check + (k + 1) * v.id) % P
        for name in people.index_names():
            check = (check * 31 + report(people.get_index(name))[2]) % P
        rows = people.count
        tx.abort()
    finally:
        space.close()
    emit(id_, n, rows, count, plan, check, us)


def records(n):
    out = []
    for i in range(n):
        attrs = {"id": i}
        if i % 17 != 0:
            if i % 19 == 0:
                attrs["age"] = None
            else:
                attrs["age"] = (i * 7919) % (n // 4 + 1) + (0.5 if i % 5 == 0 else 0)
        out.append(DBObject(**attrs))
    return out


def m2(n, plans):
    data = records(n)
    empty = EqualityIndex("by_age", "age")
    results = []
    for plan in plans:
        t0 = time.perf_counter_ns()
        if plan == "build":
            index = empty.build(data)
        elif plan == "fold":
            index = empty
            for e in data:
                index = index.with_added(e)
        else:
            raise SystemExit(f"M2: unknown plan {plan}")
        results.append((plan, report(index), (time.perf_counter_ns() - t0) // 1000))
    for plan, r, _ in results:
        if r != results[0][1] or r[0] != n:
            raise SystemExit(f"M2 {n}: {plan} answers {r}, {results[0][0]} {results[0][1]}")
    for plan, r, us in results:
        emit("M2", n, r[0], 1, plan, r[2], us)


# The planner workloads P1, P2 and P3: bench/_query_bench.st PlannerBench states the data and
# the work; each answers (rows, queries, plan, checksum, us, model, model_line).
P1_UNITS = [("P1", c, k) for c in (1, 8, 32) for k in ("idx0", "idx2", "idx8")]
P2_UNITS = [("P2", 2000, f"{point}-{forced}")
            for point in ("r0001", "r0010", "r0100", "r0500", "r0900", "r0990", "r1000", "ne-few", "ne-many")
            for forced in ("index", "scan")]
P3_UNITS = [("P3", 2000, "intersect"), ("P3", 2000, "filter")]


def shape(info):
    out = [info["plan"]]
    for child in info["children"]:
        out.append(shape(child))
    return "/".join(out)


def fold(checksum, info):
    nodes = indexes = 0

    def walk(node):
        nonlocal nodes, indexes
        nodes += 1
        if "index" in node:
            indexes += int(node["index"]["index"][1:]) + 1
        for child in node["children"]:
            walk(child)
    walk(info)
    return (checksum * 31 + 64 * nodes + indexes) % P


def p1(c, plan):
    k = int(plan[3:])
    coll = List()
    for i in range(1000):
        coll = coll.append_last(DBObject(id=i, **{f"f{f}": i * (2 * f + 3) * 7919 % 50 for f in range(8)}))
    for m in range(k):
        index = RangeIndex if m % 2 == 0 else EqualityIndex
        coll = coll.add_index(index(f"i{m}", KeySpec.path(f"f{m}")))
    conditions = []
    for q in range(200):
        tokens = []
        for j in range(c):
            tokens.append(f"f{j % 8}")
            tokens += ["<", (7 * q + 13 * j) % 50] if j % 2 == 0 else ["==", (3 * q + j) % 50]
        conditions.append(Expression.compile(tokens))
    t0 = time.perf_counter_ns()
    explains = [plan_query(coll, each).explain() for each in conditions]
    us = (time.perf_counter_ns() - t0) // 1000
    check = 0
    for info in explains:
        check = fold(check, info)
    return 1000, 200, plan, check, us, shape(explains[-1]), None


def planner_records(n):
    coll = List()
    for i in range(n):
        coll = coll.append_last(DBObject(id=i, r=i, few=i % 4, many=i, x=i % 10, y=i % 7))
    return coll


def run(plan):
    t0 = time.perf_counter_ns()
    for _ in range(5):
        rows = list(plan.execute())
    us = (time.perf_counter_ns() - t0) // 1000
    return len(rows), sum(e.id + 1 for e in rows) % P, us


def p2(n, plan):
    coll = (planner_records(n).add_index(RangeIndex("by_r", KeySpec.path("r")))
            .add_index(EqualityIndex("by_few", KeySpec.path("few")))
            .add_index(EqualityIndex("by_many", KeySpec.path("many"))))
    forced = "index" if plan.endswith("-index") else "scan"
    point = plan[:len(plan) - len(forced) - 1]
    if point.startswith("r"):
        term, index = Expression.compile(["r", "<", n * int(point[1:]) // 1000]), "by_r"
    else:
        index = "by_few" if point == "ne-few" else "by_many"
        term = Expression.compile([index[3:], "!=", 0])
    index_plan = coll.get_index(index).plan(term)
    scan_plan = Filter(coll.as_query_plan(), term)
    chosen = plan_query(coll, term)
    rows, check, us = run(index_plan if forced == "index" else scan_plan)
    return (rows, 5, plan, check, us, shape(chosen.explain()),
            f"index_cost={round(index_plan.estimate().cost * 1000)} scan_cost={round(scan_plan.estimate().cost * 1000)}")


def p3(n, plan):
    coll = (planner_records(n).add_index(EqualityIndex("by_x", KeySpec.path("x")))
            .add_index(RangeIndex("by_y", KeySpec.path("y"))))
    hand = Intersect(coll.get_index("by_x").plan(Expression.compile(["x", "==", 3])),
                     coll.get_index("by_y").plan(Expression.compile(["y", "==", 2])))
    chosen = plan_query(coll, ["x", "==", 3, "y", "==", 2])
    if plan not in ("intersect", "filter"):
        raise SystemExit(f"P3: unknown plan {plan}")
    rows, check, us = run(hand if plan == "intersect" else chosen)
    return (rows, 5, plan, check, us, shape(chosen.explain()),
            f"intersect_cost={round(hand.estimate().cost * 1000)} filter_cost={round(chosen.estimate().cost * 1000)}")


def q_units(id_):
    points = {"Q2": ["in1", "in10", "in100", "r0001", "r0010", "r0100", "r0500"],
              "Q3": ["and", "or2", "ormix", "not"], "Q4": ["all", "sel", "unsel"]}
    if id_ == "Q1":
        return [("Q1", n, p) for n in Q1_SIZES for p in ("index", "scan")]
    if id_ == "Q5":
        return [("Q5", n, p) for n in Q5_SIZES for p in Q5_PLANS]
    return [(id_, 2000, f"{p}-{f}") for p in points[id_] for f in ("index", "scan")]


def q_plain(n):
    groups = max(n // 10, 1)
    coll = List()
    for i in range(n):
        coll = coll.append_last(DBObject(id=i, g=i % groups, r=i, few=i % 4, x=i % 10))
    return coll


def q_records(n, indexed):
    coll = q_plain(n)
    if not indexed:
        return coll
    return (coll.add_index(EqualityIndex("by_g", KeySpec.path("g")))
            .add_index(RangeIndex("by_r", KeySpec.path("r")))
            .add_index(EqualityIndex("by_few", KeySpec.path("few"))))


def q_run(query, coll, plan, ordered):
    t0 = time.perf_counter_ns()
    answers = [query(from_collection(coll), q).to_list() for q in range(20)]
    us = (time.perf_counter_ns() - t0) // 1000
    rows = check = 0
    for q, answer in enumerate(answers, 1):
        rows += len(answer)
        for pos, e in enumerate(answer, 1):
            check = (check + q * (pos if ordered else 1) * (e.id + 1)) % P
    return rows, 20, plan, check, us, shape(query(from_collection(coll), 19).explain()), None


def q_split(plan):
    forced = "scan" if plan == "scan" or plan.endswith("-scan") else "index"
    return forced, plan[:len(plan) - len(forced) - 1]


def q1(n, plan):
    if plan not in ("index", "scan"):
        raise SystemExit(f"Q1: unknown plan {plan}")
    coll, groups = q_plain(n), max(n // 10, 1)
    if plan == "index":
        coll = coll.add_index(EqualityIndex("by_g", KeySpec.path("g")))
    return q_run(lambda query, q: query.where(F.g == 37 * q % groups), coll, plan, False)


def q2(n, plan):
    forced, point = q_split(plan)
    coll = q_records(n, forced == "index")
    if point.startswith("in"):
        k = int(point[2:])
        query = lambda query, q: query.where(F.g.in_([(7 * j + q) % 200 for j in range(k)]))
    else:
        w = max(n * int(point[1:]) // 1000, 1)
        query = lambda query, q: query.where(F.r.between_right_open(q, q + w))
    return q_run(query, coll, plan, False)


def q3(n, plan):
    forced, point = q_split(plan)
    coll = q_records(n, forced == "index")
    cond = {"and": lambda q: (F.g == 13 * q % 200) & (F.x < 5),
            "or2": lambda q: (F.g == 13 * q % 200) | (F.few == q % 4),
            "ormix": lambda q: (F.g == 13 * q % 200) | (F.x == 3),
            "not": lambda q: ~(F.few == q % 4)}.get(point)
    if cond is None:
        raise SystemExit(f"Q3: unknown plan {plan}")
    return q_run(lambda query, q: query.where(cond(q)), coll, plan, False)


def q4(n, plan):
    forced, point = q_split(plan)
    coll = q_records(n, forced == "index")
    if point == "all":
        return q_run(lambda query, q: query.order_by("r", descending=True).take(5), coll, plan, True)
    cond = {"sel": lambda q: F.g == 13 * q % 200, "unsel": lambda q: F.few == q % 4}.get(point)
    if cond is None:
        raise SystemExit(f"Q4: unknown plan {plan}")
    return q_run(lambda query, q: query.where(cond(q)).order_by("r", descending=True).take(5), coll, plan, True)


def q5(n, plan):
    """Paging (query_workload.st's header): pages of 50 ordered by r, or 20 counts."""
    if plan not in Q5_PLANS:
        raise SystemExit(f"Q5: unknown plan {plan}")
    if plan.startswith("count"):
        query = from_collection(q_records(n, plan == "count-index"))
        if any(query.where(F.r >= n * (q + 1) // 21).explain_count().get("by_rank", False) != (plan == "count-index")
               for q in range(20)):
            raise SystemExit(f"Q5 {plan}: a count is not answered as planned")
        t0 = time.perf_counter_ns()
        counts = [query.where(F.r >= n * (q + 1) // 21).count() for q in range(20)]
        us = (time.perf_counter_ns() - t0) // 1000
        check = sum((q + 1) * c for q, c in enumerate(counts)) % P
        return sum(counts), 20, plan, check, us, shape(query.where(F.r >= n * 19 // 20).explain_count()), None
    query = from_collection(q_records(n, plan != "page-mat")).order_by("r")
    t0 = time.perf_counter_ns()
    if plan == "page-skip":
        # The obvious way: each page read by skipping its offset, stopping after the page.
        pages = [list(itertools.islice(iter(query), 50 * k, 50 * k + 50)) for k in range(-(-n // 50))]
        model = shape(query.explain())
    else:
        pager = query.pager(50)
        pages = [pager.page(k) for k in range(pager.pages)]
    us = (time.perf_counter_ns() - t0) // 1000
    if plan != "page-skip":
        if pager.by_rank != (plan == "page-rank"):
            raise SystemExit(f"Q5 {plan}: by_rank is {pager.by_rank}")
        model = shape(pager.plan.explain())
    rows = check = 0
    for page in pages:
        for e in page:
            rows += 1
            check = (check + rows * (e.id + 1)) % P
    return rows, len(pages), plan, check, us, model, None


def planner_unit(id_, n, plan):
    rows, queries, plan, check, us, model, line = {"P1": p1, "P2": p2, "P3": p3,
                                                   "Q1": q1, "Q2": q2, "Q3": q3, "Q4": q4, "Q5": q5}[id_](n, plan)
    print(f"WORK id={id_} impl=py size={n} rows={rows} queries={queries} plan={plan} checksum={check} model={model}")
    print(f"TIME id={id_} impl=py size={n} plan={plan} us={us}")
    if line is not None:
        print(f"MODEL id={id_} impl=py size={n} plan={plan} {line}")


def main():
    units = []
    for arg in sys.argv[1:] or ALL:
        parts = arg.split(":")
        if parts[0] not in ALL:
            raise SystemExit(f"py_query_workload: unknown workload {arg}")
        if len(parts) == 1:
            if parts[0] in ("M1", "M3"):
                units += [(parts[0], 600, plan) for plan in ("idx0", "idx1", "idx3")]
            elif parts[0] == "M2":
                units += [("M2", n, None) for n in SIZES]
            elif parts[0].startswith("Q"):
                units += q_units(parts[0])
            else:
                units += {"P1": P1_UNITS, "P2": P2_UNITS, "P3": P3_UNITS}[parts[0]]
        elif len(parts) == 3:
            units.append((parts[0], int(parts[1]), parts[2]))
        else:
            raise SystemExit(f"py_query_workload: a unit is <id>:<size>:<plan>, not {arg}")
    for id_, n, plan in units:
        if id_ == "M1":
            m1(n, plan)
        elif id_ == "M3":
            m1(n, plan, "M3", BLIND_COMMITS, True)
        elif id_[0] in "PQ":
            planner_unit(id_, n, plan)
        else:
            m2(n, ["build", "fold"] if plan is None else [plan])
    print("query_workload ok")


if __name__ == "__main__":
    main()
