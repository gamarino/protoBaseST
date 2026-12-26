#!/usr/bin/env bash
# rc6_sections.sh: every section of the rc6 manifest has exactly one row per phase in
# rc6_sections.tsv (section, phase, checked by). A phase-1 row names the test that checks it; a
# section with sub-parts (statements, migrations, uml, keys_lifecycles, promote_note,
# data_extensions, cluster) has one row per sub-part: a record, 'canonical', or each cluster
# member. The tests of later tasks of phase 1 do not exist yet when this file is written: their
# rows read "planned:<path>" and the check requires the file only for a row without the prefix.
# STRICT=1 refuses "planned:" rows (the check of the last task of a phase); STRICT=0 or unset does not, and
# tests/run_tests.sh sets STRICT=1 unless its caller sets it. A phase-2 row (the registry
# read side: the resolution of the parents vector, the registry vector read) follows the rules of a
# phase-1 row; a section may have one row per phase. A plain section whose manifest entry holds a
# 'canonical' vector (catalog_database) has a '<section>.canonical' sub-part too. A phase-3 row (the
# semantic read side, plan docs/superpowers/plans/2026-12-20-phase3-semantic-read.md) names its test as a
# phase-1 row does, or reads "planned:<task id>", a task the phase-3 plan has a '### Task <id>:' heading
# for (STRICT=1 refuses it too). So the 'planned:' prefix has two grammars, chosen by the phase column:
# a test path in phases 1 and 2, a task id in phase 3. STRICT=1 is red during phase 3 by design, until
# the phase's last task (plan Task 22) names a test in every phase-3 row; to check phases 1 and 2 alone
# meanwhile, read its output for errors on rows of those phases. A phase-4 row (the preconditions and
# version-7 writes, plan docs/superpowers/plans/2026-12-23-phase4-preconditions-v7-writes.md) follows the rules of
# a phase-1 row; its verification (plan Task 24) named a test in each.
# Exit 77 when rc6/manifest.json is absent and PROTOBASE_REPO was not given.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
if [[ ! -f "$HERE/rc6/manifest.json" && -z "${PROTOBASE_REPO:-}" ]]; then
  echo "SKIP: rc6/manifest.json is absent (run tests/conformance/fetch_vectors.sh rc6)"
  exit 77
fi
exec python3 -I - "$HERE" "$REPO" "${STRICT:-}" <<'PY'
import json, os, re, sys
here, repo, strict = sys.argv[1:4]
strict = strict not in ("", "0")
manifest = json.load(open(os.path.join(here, "rc6", "manifest.json")))
sections = {"statements": ("record_value",), "migrations": ("record",), "uml": ("record",),
            "keys_lifecycles": ("record",), "promote_note": (), "data_extensions": ()}
cluster = ["segment", "roots_log", "roots_log_v5", "roots_log_torn", "ranges_log", "segments_log", "messages"]
expected = set()  # (section, phase) pairs that must exist, phase None = any single phase
want = []
for key in manifest:
    if key in ("about", "versions", "builtin_type_aliases"):
        continue
    if key == "cluster":
        assert sorted(manifest[key]) == sorted(cluster), "cluster members changed: " + str(sorted(manifest[key]))
        want += ["cluster." + k for k in cluster]
    elif key in sections:
        want += [key + "." + k for k in sections[key]] + [key + ".canonical"]
    elif isinstance(manifest[key], dict) and "canonical" in manifest[key]:
        want += [key, key + ".canonical"]
    else:
        want.append(key)
want += ["concurrency_scenarios.json", "frozen/v6-catalog"]
plan3 = os.path.join(repo, "docs", "superpowers", "plans", "2026-12-20-phase3-semantic-read.md")
phase3_tasks = set(re.findall(r"^### Task ([0-9]+[a-z]?):", open(plan3).read(), re.M)) if os.path.isfile(plan3) else set()
rows = {}
errors = []
lines = open(os.path.join(here, "rc6_sections.tsv")).read().splitlines()
assert lines[0] == "section\tphase\tchecked by", "bad header"
for n, line in enumerate(lines[1:], 2):
    parts = line.split("\t")
    if len(parts) != 3:
        errors.append("line %d: not three columns" % n); continue
    s, p, c = parts
    if (s, p) in rows:
        errors.append("line %d: %s phase %s twice" % (n, s, p))
    rows[(s, p)] = c
for s in want:
    if not any(k[0] == s for k in rows):
        errors.append("no row for " + s)
for (s, p), c in rows.items():
    if s not in want:
        errors.append("row for unknown section " + s)
    if p not in ("1", "2", "3", "4"):
        errors.append("%s: phase %s" % (s, p))
    if p == "3" and c.startswith("planned:"):
        if strict:
            errors.append("%s: still %s (STRICT)" % (s, c)); continue
        if c[len("planned:"):] not in phase3_tasks:
            errors.append("%s: phase 3 row names no task of the phase-3 plan: %s" % (s, c))
        continue
    if p in ("1", "2", "3", "4"):
        planned = c.startswith("planned:")
        if planned and strict:
            errors.append("%s: still %s (STRICT)" % (s, c)); continue
        path = c[len("planned:"):] if planned else c
        if not path.endswith((".st", ".sh")):
            errors.append("%s: phase %s row names no test file: %s" % (s, p, c)); continue
        if planned:
            continue
        full = os.path.join(repo, path)
        if not os.path.isfile(full):
            errors.append("%s: %s does not exist" % (s, path))
        elif s.split(".")[-1] not in open(full).read() and s.split("/")[-1] not in open(full).read():
            errors.append("%s: %s does not contain the section name" % (s, path))
    elif c != "-":
        errors.append("%s: phase %s row must read '-'" % (s, p))
if errors:
    print("\n".join(errors)); sys.exit(1)
print("rc6 sections: %d rows, %d sections covered" % (len(rows), len(want)))
PY
