"""The checker of tests/interop/rc6_refusal_map.tsv (phase 5, Task 19, Step 1 and its pre-review round), run by
rc6_refusal_map.sh.

Usage: python3 py_rc6_refusal_map.py <sites.tsv> <cut.tsv> <probes.log> <repository root>
<sites.tsv> is py_rc6_raise_sites.py's output over a git archive of the tag, <cut.tsv> its output with
--cut tests/interop/rc6_read_selectors.txt, <probes.log> py_rc6_refusal_probes.py's output over the same archive.
Checks that the map holds exactly the sites of <sites.tsv> (with their function and exception), and every row's
evidence:
  case         a refusal of tests/fixtures/refusal_cases.json (the crossed set) raised at the site, or re-raised
               there (a traceback frame of the refusal stands at the site's raise line), or quoting an inner
               refusal the site raised in the same step (the site among the step's recorded raise lines, and the
               refusal's text holding the site's message: its literal parts in order, each formatted field any
               text, 12 literal characters at least);
  ported       the checklist row that ports the rc6 test to the protoBaseST test, and the pair (site, rc6 test) of
               the rc6 suite capture tests/fixtures/rc6_suite_capture.tsv (the test raised or re-raised there);
  pinned       a protoBaseST test file that holds that fragment of the site's message;
  shadowed     an earlier check, at the site of column a, refuses every input that would reach the site: column b
               is '<case file> <case>#<step>; probe <name>; <reason>' (a crossed refusal of the set at that site)
               or 'rc6 <rc6 test>; probe <name>; <reason>' (a pair of the capture at that site, the test ported by
               a checklist row), the probe of py_rc6_refusal_probes.py that checks the premise printing 'ok';
  unreachable  column a names a probe of py_rc6_refusal_probes.py that printed 'ok', column b the reason;
  read         the site is reached without the cut and not with it (only through the read selectors), and the
               probe read_selectors printed 'ok';
  n/a          a known category (reraise, python, engine, corrupt, caught: an internal error its own function
               catches on the spot) and a reason;
  unreached    a reason: a row the audit could not settle (docs/not-done.md names each).
Every reason holds six words at least. Prints the counts per rc6 file and status, 'open: <site>' per unreached row;
exit 0 when every check holds, 1 otherwise."""
import collections
import glob
import json
import os
import re
import sys


def template_matches(message, text):
    """Whether text is the message (its literal parts in order, each {} any text), with 12 literal characters at
    least so that a message of formatted fields alone matches nothing."""
    parts = message.split("{}")
    if sum(len(p) for p in parts) < 12:
        return False
    pattern = ".*?".join(re.escape(p) for p in parts)
    return re.search(pattern, text, re.S) is not None


def raised_at(refusal, site):
    """Whether the recorded refusal was raised or re-raised at site (its innermost frame, or a frame of it)."""
    frames = [f.removeprefix("proto_db/") for f in refusal.get("frames", ())]
    return (refusal["site"] or "").removeprefix("proto_db/") == site or site in frames


def quoted_from(refusal, site, message):
    """Whether the refusal quotes an inner refusal the site raised while the step ran: the site is one of the
    step's recorded raise lines ("raised") and the refusal's text holds the site's message (a template)."""
    raised = {f.removeprefix("proto_db/") for f in refusal.get("raised", ())}
    return site in raised and template_matches(message, refusal["text"])


def reason_of(text, failures, site):
    if len(text.split()) < 6:
        failures.append(f"{site}: the reason {text!r} is under six words")


def main():
    sites_path, cut_path, probes_path, repo = sys.argv[1:5]
    derived = {}
    for line in open(sites_path, encoding="utf-8"):
        site, function, exception, message = (line.rstrip("\n").split("\t") + [""])[:4]
        derived[site.removeprefix("proto_db/")] = (function, exception, message)
    cut = {line.split("\t")[0].removeprefix("proto_db/") for line in open(cut_path, encoding="utf-8") if line.strip()}
    probes = {line.split()[1] for line in open(probes_path, encoding="utf-8") if line.startswith("ok ")}
    rows = [line.rstrip("\n").split("\t") for line in open(os.path.join(repo, "tests/interop/rc6_refusal_map.tsv"),
                                                            encoding="utf-8") if line.strip() and line[0] != "#"]
    refusals = json.load(open(os.path.join(repo, "tests/fixtures/refusal_cases.json"), encoding="utf-8"))["refusals"]
    recorded = {(r["file"], f"{r['case']}#{r['step']}"): r for r in refusals}
    capture = {tuple(line.rstrip("\n").split("\t")) for line in
               open(os.path.join(repo, "tests/fixtures/rc6_suite_capture.tsv"), encoding="utf-8") if line.strip()}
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

    def ported_test(rc6_test, site):
        entry = checklist.get(rc6_test)
        if entry is None or entry[0] != "ported" or len(entry) < 2:
            return f"no checklist row ports {rc6_test}"
        if not os.path.exists(os.path.join(repo, entry[1].split("::")[0])):
            return f"{entry[1]} does not exist"
        if (site, rc6_test) not in capture:
            return f"the rc6 suite capture holds no ({site}, {rc6_test})"
        return None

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
            elif not (raised_at(r, site) or quoted_from(r, site, message)):
                failures.append(f"{site}: the refusal {a} {b} is raised at {r['site']}, neither through the site nor "
                                f"quoting a refusal the site raised in the step")
        elif status == "ported":
            problem = ported_test(a, site)
            if problem is None and checklist[a][1] != b:
                problem = f"the checklist ports {a} to {checklist[a][1]}, not {b}"
            if problem:
                failures.append(f"{site}: {problem}")
        elif status == "pinned":
            path = os.path.join(repo, a)
            if b not in message:
                failures.append(f"{site}: {b!r} is no part of the site's message")
            elif not os.path.exists(path) or b not in open(path, encoding="utf-8", errors="replace").read():
                failures.append(f"{site}: {a} does not hold {b!r}")
        elif status == "shadowed":
            evidence, _, rest = b.partition("; ")
            named, _, reason = rest.partition("; ")
            reason_of(reason, failures, site)
            if not named.startswith("probe ") or named.removeprefix("probe ") not in probes:
                failures.append(f"{site}: shadowed with no probe of its premise that printed ok ({named!r})")
            words = evidence.split(" ")
            if len(words) == 2 and words[0] == "rc6":
                problem = ported_test(words[1], a)
                if problem:
                    failures.append(f"{site}: shadowed by {a}: {problem}")
            elif len(words) == 2:
                r = recorded.get((words[0], words[1]))
                if r is None or not raised_at(r, a):
                    failures.append(f"{site}: shadowed by {a}, but {evidence} is no recorded refusal raised there")
            else:
                failures.append(f"{site}: the evidence {evidence!r} names no refusal and no rc6 test")
        elif status == "unreachable":
            reason_of(b, failures, site)
            if a not in probes:
                failures.append(f"{site}: the probe {a!r} did not print ok")
        elif status == "read":
            reason_of(b, failures, site)
            if site in cut or site not in derived:
                failures.append(f"{site}: reached without the read selectors (or not at all)")
            if "read_selectors" not in probes:
                failures.append(f"{site}: the probe read_selectors did not print ok")
        elif status in ("n/a", "unreached"):
            reason_of(b, failures, site)
            if status == "n/a" and a not in ("reraise", "python", "engine", "corrupt", "caught"):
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
    # A 'case' row reached by a probe step (probe-migration, validation-report: rc6's function called over a patched
    # copy of the model, or a report built directly) is no public write: counted apart (fix wave, ledger line 319).
    probe_ops = ("probe-migration", "validation-report")
    by_probe = sum(1 for row in rows if len(row) == 6 and row[3] == "case"
                   and (recorded.get((row[4], row[5])) or {}).get("op") in probe_ops)
    print("statuses: " + ", ".join(f"{k} {v}" + (f" ({by_probe} by a probe step)" if k == "case" else "")
                                   for k, v in sorted(totals.items())) + f"; {len(rows)} sites")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
