#!/usr/bin/env bash
# The rule map of the precondition model (rc6 parity programme, phase 4; plan
# docs/superpowers/plans/2026-12-23-phase4-preconditions-v7-writes.md, Task 2): every rule of proto_db's
# specification (docs/superpowers/specs/2026-11-24-precondition-concurrency-model-design.md at
# v2.0.0rc6) has one row in precondition_rules.tsv. The rules are R1 to R70, the amendments A-1 to A-7,
# the principles P-A to P-G, one row per row of the tables of its sections 5 and 6 (named as the "rows"
# of its concurrency_scenarios.json: 5.* and 6.*), and the two paths of R22 named apart (R22.cache, which
# does not apply here, and R22.semantic, the reads of a semantic session over a transaction, phase 5 Task 6).
# Columns are tab-separated: rule, status, tests. The status is one of:
#   planned:<task>   a task of the phase-4 plan (a '### Task <n>:' heading, 3..25) maps it; the tests
#                    column names the tests that task writes, or '-'
#   covered          the tests column names, comma-separated, existing test files (repo-relative) or
#                    scenario names of concurrency_scenarios.json
#   deferred <n> <reason>   the task '### Task <n>:' (2..24) of the phase-5 plan
#                    (docs/superpowers/plans/2026-12-27-phase5-semantic-writes.md) maps it; a reason of at
#                    least six words; tests is '-'
#   deferred phase-5 <reason>   not yet routed to a task of that plan; same reason and tests rules
#   n/a <reason>     it does not apply to the port; a reason of at least six words; tests is '-'
# PHASE4_FINAL=1 also refuses "planned:" rows. Phase 4 is closed, so tests/run_tests.sh sets it to 1 by
# default, as it does PHASE2_FINAL and PHASE3_FINAL: a "planned:" row fails the suite. PHASE4_FINAL=0 is a
# developer override (and the default of a run by hand, outside the runner). PHASE5_FINAL=1 (the phase-5
# verification) refuses both deferred forms; it is 0 by default. STRICT is not read. A real map
# error (an unknown task, a malformed row, a missing rule) fails in every mode.
# The checkout is only read; without one at the default path, and none named, the check is skipped
# (exit 77).
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
TAG=v2.0.0rc6
source "$REPO/tests/lib/checklist_rows.sh"
checklist_prepare

SCENARIOS="$(git -C "$PB" show "$TAG:tests/conformance/concurrency_scenarios.json")" \
    || { echo "FAIL: no concurrency_scenarios.json at $TAG"; exit 1; }

exec python3 -I -c '
import json, os, re, sys
repo, plan, strict = sys.argv[1:4]
strict = strict == "1"
data = json.load(sys.stdin)
names = {s["name"] for s in data["scenarios"]}
rules = (["R%d" % n for n in range(1, 71)] + ["A-%d" % n for n in range(1, 8)]
         + ["P-%s" % c for c in "ABCDEFG"] + list(data["rows"]) + ["R22.cache", "R22.semantic"])
tasks = set(re.findall(r"^### Task ([0-9]+):", open(plan, encoding="utf-8").read(), re.M))
table = os.path.join(repo, "tests", "conformance", "precondition_rules.tsv")
errors, rows = [], {}
plan5 = os.path.join(repo, "docs", "superpowers", "plans", "2026-12-27-phase5-semantic-writes.md")
tasks5 = set(re.findall(r"^### Task ([0-9]+):", open(plan5, encoding="utf-8").read(), re.M))
final5 = os.environ.get("PHASE5_FINAL", "0") == "1"
counts = {"planned": 0, "covered": 0, "deferred": 0, "n/a": 0}
by_task = {}
by_task5 = {}
if not os.path.exists(table):
    errors.append("no table: %s" % table)
else:
    for n, line in enumerate(open(table, encoding="utf-8"), 1):
        line = line.rstrip("\n")
        if not line.strip() or line.startswith("#"):
            continue
        cols = line.split("\t")
        if len(cols) != 3 or not all(c.strip() for c in cols):
            errors.append("line %d: not three non-empty tab-separated columns: %r" % (n, line))
            continue
        rule, status, tests = cols
        if rule in rows:
            errors.append("line %d: a second row for %s" % (n, rule))
            continue
        rows[rule] = status
        if rule not in rules:
            errors.append("line %d: %s is not a rule of the map" % (n, rule))
        planned = re.fullmatch(r"planned:([0-9]+)", status)
        if planned:
            task = planned.group(1)
            if not 3 <= int(task) <= 25 or task not in tasks:
                errors.append("line %d: %s: %s is not a task 3..25 of the plan" % (n, rule, status))
                continue
            by_task.setdefault(int(task), []).append(rule)
            if strict:
                errors.append("line %d: %s is still %s (PHASE4_FINAL=1)" % (n, rule, status))
            counts["planned"] += 1
        elif status == "covered":
            for name in [t.strip() for t in tests.split(",")]:
                if name not in names and not os.path.isfile(os.path.join(repo, name)):
                    errors.append("line %d: %s: %r is neither a test file nor a scenario" % (n, rule, name))
            counts["covered"] += 1
        elif status.startswith(("n/a ", "deferred ")):
            head = re.match(r"n/a|deferred (?:phase-5|[0-9]+)", status)
            if not head:
                errors.append("line %d: %s: unknown status %r" % (n, rule, status))
                continue
            kind = head.group(0)
            if len(status[head.end():].split()) < 6 or tests != "-":
                errors.append("line %d: %s: %s needs a reason of six words and tests \"-\"" % (n, rule, kind))
                continue
            if kind != "n/a":
                target = kind.split()[1]
                if target != "phase-5":
                    if not 2 <= int(target) <= 24 or target not in tasks5:
                        errors.append("line %d: %s: %s is not a task 2..24 of the phase-5 plan" % (n, rule, target))
                        continue
                    by_task5.setdefault(int(target), []).append(rule)
                if final5:
                    errors.append("line %d: %s is still %s (PHASE5_FINAL=1)" % (n, rule, kind))
            counts[kind.split()[0]] += 1
        else:
            errors.append("line %d: %s: unknown status %r" % (n, rule, status))
for rule in rules:
    if rule not in rows:
        errors.append("no row for %s" % rule)
for e in errors:
    print("FAIL: " + e)
print("%d rules, %d rows" % (len(rules), len(rows)))
print(", ".join("%s %d" % item for item in counts.items()))
for task in sorted(by_task):
    print("planned for Task %d (%d): %s" % (task, len(by_task[task]), " ".join(by_task[task])))
for task in sorted(by_task5):
    print("deferred to phase-5 Task %d (%d): %s" % (task, len(by_task5[task]), " ".join(by_task5[task])))
if errors:
    print("FAIL: %d rule map errors" % len(errors))
    sys.exit(1)
print("ok")
' "$REPO" "$REPO/$CHECKLIST_PHASE4_PLAN" "${PHASE4_FINAL:-0}" <<<"$SCENARIOS"
