"""The checker of tests/interop/rc6_refusal_map.tsv (phase 5, Task 19, Step 1), run by rc6_refusal_map.sh.

Usage: python3 py_rc6_refusal_map.py <sites.tsv> <repository root>
<sites.tsv> is py_rc6_raise_sites.py's output over a git archive of the tag. Checks that the map holds exactly
those sites (with their function and exception), and every row's evidence: a 'case' row names a recorded refusal
of tests/fixtures/refusal_cases.json at the site or quoting its message; a 'ported' row a checklist row that ports
the rc6 test to an existing protoBaseST test; a 'pinned' row a test file holding a fragment of the message; every
other row a reason of six words or more. Prints the counts per rc6 file and status, and 'open: <site>' per
unreached row; exit 0 when every check holds, 1 otherwise."""
import collections
import glob
import json
import os
import re
import sys


def fragments(message):
    parts = [x.strip(" :;,.()") for x in re.split(r"\{\}|['\"]", message)]
    return sorted([x for x in parts if len(x) >= 20], key=len, reverse=True)


def main():
    sites_path, repo = sys.argv[1], sys.argv[2]
    derived = {}
    for line in open(sites_path, encoding="utf-8"):
        site, function, exception, message = (line.rstrip("\n").split("\t") + [""])[:4]
        derived[site.removeprefix("proto_db/")] = (function, exception, message)
    rows = [line.rstrip("\n").split("\t") for line in open(os.path.join(repo, "tests/interop/rc6_refusal_map.tsv"),
                                                            encoding="utf-8") if line.strip() and line[0] != "#"]
    refusals = json.load(open(os.path.join(repo, "tests/fixtures/refusal_cases.json"), encoding="utf-8"))["refusals"]
    recorded = {(r["file"], f"{r['case']}#{r['step']}"): r for r in refusals}
    checklist = {}
    for path in glob.glob(os.path.join(repo, "tests/unit/*_checklist.tsv")):
        for line in open(path, encoding="utf-8"):
            if line.strip() and line[0] != "#":
                p = line.rstrip("\n").split("\t")
                checklist[p[0]] = p[1:]
    failures = []
    mapped = [row[0] for row in rows]
    if len(set(mapped)) != len(mapped):
        failures.append("a site is mapped twice")
    for site in sorted(set(derived) - set(mapped)):
        failures.append(f"{site}: an rc6 raise the writes reach that the map does not hold")
    for site in sorted(set(mapped) - set(derived)):
        failures.append(f"{site}: mapped, but the writes no longer reach it")
    counts = collections.Counter()
    for row in rows:
        if len(row) != 6:
            failures.append(f"{row[0]}: {len(row)} columns, not 6")
            continue
        site, function, exception, status, a, b = row
        if site in derived and derived[site][:2] != (function, exception):
            failures.append(f"{site}: the map says {function} {exception}, rc6 {derived[site][:2]}")
        message = derived.get(site, ("", "", ""))[2]
        counts[(site.split(":")[0], status)] += 1
        if status == "case":
            r = recorded.get((a, b))
            if r is None:
                failures.append(f"{site}: no recorded refusal {a} {b}")
            elif r["site"].removeprefix("proto_db/") != site and not any(x in r["text"] for x in fragments(message)[:1]):
                failures.append(f"{site}: the refusal {a} {b} is raised at {r['site']} and quotes no part of the site's message")
        elif status == "ported":
            entry = checklist.get(a)
            if entry is None or entry[0] != "ported" or len(entry) < 2 or entry[1] != b:
                failures.append(f"{site}: no checklist row ports {a} to {b}")
            elif not os.path.exists(os.path.join(repo, b.split("::")[0])):
                failures.append(f"{site}: {b} does not exist")
        elif status == "pinned":
            path = os.path.join(repo, a)
            if b not in message:
                failures.append(f"{site}: {b!r} is no part of the site's message")
            elif not os.path.exists(path) or b not in open(path, encoding="utf-8", errors="replace").read():
                failures.append(f"{site}: {a} does not hold {b!r}")
        elif status in ("n/a", "read", "unreachable", "unreached"):
            if len(b.split()) < 6:
                failures.append(f"{site}: the reason {b!r} is under six words")
            if status == "n/a" and a not in ("reraise", "python", "engine", "corrupt"):
                failures.append(f"{site}: n/a of no known category {a!r}")
        else:
            failures.append(f"{site}: unknown status {status!r}")
    for (path, status), n in sorted(counts.items()):
        print(f"{path}\t{status}\t{n}")
    for row in rows:
        if len(row) == 6 and row[3] == "unreached":
            print(f"open: {row[0]} {row[1]}")
    for f in failures:
        print(f"FAIL: {f}")
    totals = collections.Counter(row[3] for row in rows if len(row) == 6)
    print("statuses: " + ", ".join(f"{k} {v}" for k, v in sorted(totals.items())) + f"; {len(rows)} sites")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
