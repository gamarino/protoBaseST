"""rc6's history verifier and reconciliation over the spaces protoBaseST wrote (phase 5, Task 18; the crossed half
of tests/unit/semantic_history_verifier.st, run by semantic_history_crossed.sh).

Usage: python py_rc6_history_verifier.py <directory> <rc6 tree>

<rc6 tree> holds proto_db v2.0.0rc6's benchmarks/ (git archive at the tag): its benchmarks/semantic/history_verifier.py
is the oracle and benchmarks/semantic/credit_experiment.py the reconciliation, both run unchanged.

For every <name>.st-report.json in <directory> (a history tests/unit/_semantic_serial_model.st wrote, and the report
protoBaseST's port of the verifier answers for it), rc6's verify_history walks the space <directory>/<name> (the
database 'acme', the demo's acme_sales mapped as rc6's experiment maps it) and its report, every value as Python's
str, must equal protoBaseST's exactly. For every exp-<path>.json (an experiment protoBaseST ran in that commit path),
rc6's verify_history walks <directory>/exp-<path>/space and must agree with the result's verifier section, and rc6
reads the final state itself (credit_experiment._final_state, the customers' cells from the result's ledger) and
runs reconcile over the plan, limits and outcomes protoBaseST recorded: it must find no problem, and the versions the
orders published must be those protoBaseST counted. Prints 'ok: ...' or 'FAIL: ...' per check; exit 0 when none
failed, 1 otherwise.
"""
import json
import os
import sys
from decimal import Decimal


def main(directory, rc6_tree):
    sys.path.insert(0, rc6_tree)
    import importlib
    from benchmarks.semantic import credit_experiment as experiment
    # The demo's model, imported as rc6's install_module imports it: its classes resolve the records (rc6's own
    # test installs the module in the process before it verifies).
    for path in experiment.MAPPING.values():
        importlib.import_module(path)
    from benchmarks.semantic.history_verifier import verify_history
    from proto_db import FileStorage, ObjectSpace

    failed = 0

    def check(label, ok, detail=""):
        nonlocal failed
        print(("ok: " if ok else "FAIL: ") + label + ("" if ok else ": " + detail))
        failed += 0 if ok else 1

    def report_of(space_dir):
        space = ObjectSpace(FileStorage(space_dir), modules_mapping=experiment.MAPPING)
        try:
            db = space.open_database(experiment.DATABASE)
            report = verify_history(db)
            return db, space, {"versions": report.versions,
                               "violations": [list(map(str, v)) for v in report.violations],
                               "aggregate_mismatches": [list(map(str, m)) for m in report.aggregate_mismatches]}
        except BaseException:
            space.close()
            raise

    names = sorted(f[:-len(".st-report.json")] for f in os.listdir(directory) if f.endswith(".st-report.json"))
    check("the histories were written", len(names) == 5, str(names))
    for name in names:
        with open(os.path.join(directory, name + ".st-report.json"), encoding="utf-8") as f:
            mine = json.load(f)
        _, space, theirs = report_of(os.path.join(directory, name))
        space.close()
        check(f"{name}: rc6's verify_history answers protoBaseST's report ({theirs['versions']} versions, "
              f"{len(theirs['violations'])} violations, {len(theirs['aggregate_mismatches'])} mismatches)",
              theirs == mine, f"rc6 {theirs}, protoBaseST {mine}")

    runs = sorted(f[:-len(".json")] for f in os.listdir(directory)
                  if f.startswith("exp-") and f.endswith(".json") and not f.endswith(".st-dump.json"))
    check("the experiments were run", runs == ["exp-cluster", "exp-group", "exp-standalone"], str(runs))
    for run in runs:
        with open(os.path.join(directory, run + ".json"), encoding="utf-8") as f:
            result = json.load(f)
        ledger = result["ledger"]
        db, space, theirs = report_of(os.path.join(directory, run, "space"))
        try:
            mine = {"versions": result["verifier"]["versions"], "violations": result["verifier"]["violations"],
                    "aggregate_mismatches": result["verifier"]["aggregate_mismatches"]}
            check(f"{run}: rc6's verify_history answers protoBaseST's verifier ({theirs['versions']} versions)",
                  theirs == mine, f"rc6 {theirs}, protoBaseST {mine}")
            check(f"{run}: the history holds no violation and no mismatch for rc6",
                  not theirs["violations"] and not theirs["aggregate_mismatches"], str(theirs))

            class Cell:
                def __init__(self, name):
                    self.name = name
            world = (None, [Cell(n) for n in ledger["customers"]], None)
            final = experiment._final_state(db, world)
            final.versions_added = len(db.history()) - ledger["versions_before"]
            plan = [experiment.PlannedOrder(n, k, tuple((p, Decimal(q), Decimal(pr)) for p, q, pr in lines))
                    for n, k, lines in ledger["plan"]]
            limits = {int(k): Decimal(v) for k, v in result["limits"].items()}
            outcomes = {int(n): experiment.Outcome(o["status"], o["attempts"], o["conflicts"], o["error"])
                        for n, o in ledger["outcomes"].items()}
            problems = experiment.reconcile(plan, limits, outcomes, final, retries=result["retries"])
            check(f"{run}: rc6's reconcile over the outcomes protoBaseST recorded and the final state rc6 reads finds "
                  f"no problem ({result['commits']} committed, {result['rejected_by_constraint']} refused by the rule, "
                  f"{result['conflicts']} conflicts retried)", problems == [], str(problems))
            check(f"{run}: the orders published {final.versions_added} versions, as protoBaseST counted",
                  final.versions_added == result["versions_added"],
                  f"rc6 {final.versions_added}, protoBaseST {result['versions_added']}")
            check(f"{run}: protoBaseST's own run was verified", result["verified"] is True and result["reconciliation"] == [],
                  str(result["reconciliation"]))
        finally:
            space.close()
    print(f"py_rc6_history_verifier: {failed} failed")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1], sys.argv[2]))
