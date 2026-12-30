"""The recorded refusal set of phase 5, Task 19 (Review Focus 1): every step of the semantic write cases that
proto_db v2.0.0rc6 refuses, with the class, the text and the rc6 line that raised it.

Usage (the rc6 venv, as _rc6_entity_writes.sh sets it up; run through tests/interop/record_refusal_cases.sh):
    python py_rc6_refusal_cases.py <tests/fixtures directory> <out.json>
    python py_rc6_refusal_cases.py group <case file> <group>      (one group, JSON lines; what the first form runs)

Every case of the case files of phase 5 that tests/interop/py_rc6_entity_writes.py runs (CASE_FILES, each group
in file order, one process per group, as the tests run them: rc6 declares a registry module once per process)
runs through that interpreter unchanged (its Case class, its seeds, its texts with the labelled cells written
'<label>'). For every step whose outcome is a refusal, the set records
    {"file", "group", "case", "step" (the index of the step in the case's steps), "op", "class", "text", "site",
     "frames", "raised"}
(the text as the case tests compare it: _unordered)
where "site" is 'proto_db/<path>:<line>' of the innermost traceback frame inside proto_db (the `raise` statement,
or the call that a test's patch made raise) and "frames" every traceback frame inside proto_db, outermost first (a
re-raise shows as the frame of its `raise` line: Task 19's pre-review round, the refusal map's re-raise sites), and
"raised" every `raise` statement of the audited files (the refusal map's sites) that raised while the step ran, caught
or not (sys.monitoring RAISE; an inner refusal the final one quotes: Task 19 fix rounds 1 and 2). The output is canonical JSON (sorted keys, two-space indent, in case
file, case and step order), so that its bytes are pinned (count and SHA-256, tests/interop/semantic_refusals_crossed.sh
and record_refusal_cases.sh; decision P5-3). The protoBaseST half runs the same steps (tests/interop/_st_refusals.st)
and checks, at each recorded step, the class, the text (through rc6_refusal_texts.tsv) and that nothing was written.
Exit status 0 when every case ran.
"""
import json
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import py_rc6_entity_writes as writes                      # noqa: E402  (the interpreter, unchanged)
from proto_db.errors import ProtoDBError                    # noqa: E402

#: The case files of phase 5 whose cases py_rc6_entity_writes.py interprets, in task order.
CASE_FILES = ["entity_write_cases.json", "statement_write_cases.json", "rule_report_cases.json",
              "data_type_cases.json", "migration_cases.json", "uml_cases.json", "pending_cases.json", "refusal_audit_cases.json"]


def _frames(error) -> list:
    """'proto_db/<path>:<line>' of every traceback frame inside proto_db, outermost first: the line each frame was
    running when the error left it (a call, or the `raise` that raised or re-raised it)."""
    tb, out = error.__traceback__, []
    while tb is not None:
        name = tb.tb_frame.f_code.co_filename
        i = name.rfind("/proto_db/")
        if i >= 0:
            out.append(f"{name[i + 1:]}:{tb.tb_lineno}")
        tb = tb.tb_next
    return out


def _raise_lines(path: str) -> frozenset:
    """The lines of the `raise` statements of the source file path (where a RAISE event of one is reported)."""
    # A raise over several lines is named by its first line, node.lineno: the line the RAISE event reports for it,
    # since the raising instruction carries the statement's start line (fix wave, ledger line 328).
    import ast
    with open(path, encoding="utf-8") as handle:
        return frozenset(node.lineno for node in ast.walk(ast.parse(handle.read(), path))
                         if isinstance(node, ast.Raise))


class _Raises:
    """The 'proto_db/<path>:<line>' of every `raise` statement of the audited files (the refusal map's sites,
    py_rc6_raise_sites.AUDITED) that raised while a step runs (sys.monitoring RAISE events, caught later or not). A
    refusal that quotes an inner refusal it caught (rc6 wraps a check's error 'from None', or collects a conversion's
    failures as text) is matched by the refusal map against these sites together with the inner message
    (py_rc6_refusal_map.py; Task 19 fix round 1). Nothing else is kept (fix round 2): an exception another line
    raises, or one a C call raises inside an audited file, is no site of the map, and some depend on the run (a
    cache miss of collections/avl.py whose occurrence depends on a tree's shape, which depends on random uuids), so
    keeping them made the recorded bytes vary between runs. A raise statement of an audited file whose occurrence
    depends on the data and that rc6 catches inside could still vary them: record_refusal_cases.sh, which compares
    the recorded bytes with the committed set, would then fail, and the fallback is to keep only the sites of the
    map's 'case' rows (fix wave, ledger line 328)."""
    TOOL = 3

    def __init__(self):
        from py_rc6_raise_sites import AUDITED
        self.audited = {path: None for path in AUDITED}
        self.sites = None
        mon = sys.monitoring
        mon.use_tool_id(self.TOOL, "rc6-refusal-raises")
        mon.register_callback(self.TOOL, mon.events.RAISE, self._raised)
        mon.set_events(self.TOOL, mon.events.RAISE)

    def _raised(self, code, offset, exception):
        if self.sites is None:
            return
        name = code.co_filename
        i = name.rfind("/proto_db/")
        if i < 0:
            return
        path = name[i + 1:]
        if path not in self.audited:
            return
        if self.audited[path] is None:
            self.audited[path] = _raise_lines(name)
        line = next((ln for start, end, ln in code.co_lines() if start <= offset < end), None)
        if line is not None and line in self.audited[path]:
            self.sites.add(f"{path}:{line}")


RAISES = _Raises()


def _site(error):
    frames = _frames(error)
    return frames[-1] if frames else None


def _pending(case, step_):
    """The statements the step's transaction holds pending, a copy (None without an active one)."""
    tr = case.txs.get(step_.get("tx", "main"))
    return list(tr._statements_pending) if tr is not None and tr.is_active else None


def _capturing_step(original):
    """Case.step, recording for a refused step its raise site and, when rc6 itself left statements pending in the
    step's transaction before it refused (a promote proposes, then its acceptance is refused), how many and which."""
    def step(self, step_):
        before = _pending(self, step_)
        outer, RAISES.sites = RAISES.sites, set()
        try:
            return original(self, step_)
        except ProtoDBError as error:
            self.__dict__.setdefault("_refusal_sites", {})[id(step_)] = _site(error)
            self.__dict__.setdefault("_refusal_frames", {})[id(step_)] = _frames(error)
            self.__dict__.setdefault("_refusal_raised", {})[id(step_)] = sorted(RAISES.sites)
            after = _pending(self, step_)
            if before is not None and after is not None and len(after) != len(before):
                # how many, and what: each kept statement's kind, status and subject (fix wave, ledger line 319)
                self.__dict__.setdefault("_refusal_kept", {})[id(step_)] = [
                    [p.get("kind"), p.get("status"), p.get("subject")] for p in after[len(before):]]
            raise
        finally:
            if outer is not None:
                outer |= RAISES.sites
            RAISES.sites = outer
    return step


writes.Case.step = _capturing_step(writes.Case.step)


def _unordered(text: str) -> str:
    """``text`` as tests/unit/_entitycases.st EntityCases _unordered: compares it: every parenthesised list of
    labelled cells, '(<b>, <a>)', in label order (a refusal names them in the order of their uuids, random on either
    side), and the label of check_nothing_left's (first: '<label>') written '<?>' (the first by cell name)."""
    def ordered(match):
        items = match.group(1).split(", ")
        return "(" + ", ".join(sorted(items)) + ")" if all(x.startswith("<") and x.endswith(">") for x in items) \
            else match.group(0)
    text = re.sub(r"\((<[^()]*>)\)", ordered, text)
    return re.sub(r"\(first: '<[^>]*>'\)", "(first: '<?>')", text)


def record_group(path: str, group: str) -> list:
    out = []
    file_name = os.path.basename(path)
    with open(path, encoding="utf-8") as handle:
        cases = [case for case in json.load(handle)["cases"] if case["group"] == group]
    for case in cases:
        runner = writes._seeded(case)
        runner.__dict__["_refusal_sites"] = {}      # the seed's own sites are not the case's
        runner.__dict__["_refusal_kept"] = {}
        runner.__dict__["_refusal_frames"] = {}
        runner.__dict__["_refusal_raised"] = {}
        outcomes = runner.run(case["steps"])
        sites = runner.__dict__["_refusal_sites"]
        kept = runner.__dict__.get("_refusal_kept", {})
        frames = runner.__dict__["_refusal_frames"]
        raised = runner.__dict__["_refusal_raised"]
        for index, (step, outcome) in enumerate(zip(case["steps"], outcomes)):
            if "refusal" in outcome:
                out.append({"file": file_name, "group": case["group"], "case": case["name"], "step": index,
                            "op": step["op"], "class": outcome["refusal"]["class"],
                            "text": _unordered(outcome["refusal"]["text"]), "site": sites.get(id(step)),
                            "frames": frames.get(id(step), []), "raised": raised.get(id(step), []),
                            **({"statements_kept": len(kept[id(step)]), "statements_kept_items": kept[id(step)]}
                               if id(step) in kept else {})})
    return out


def record(fixtures: str) -> list:
    import subprocess
    out = []
    for file_name in CASE_FILES:
        path = os.path.join(fixtures, file_name)
        with open(path, encoding="utf-8") as handle:
            groups = list(dict.fromkeys(case["group"] for case in json.load(handle)["cases"]))
        for group in groups:
            ran = subprocess.run([sys.executable, os.path.abspath(__file__), "group", path, group],
                                 capture_output=True, text=True)
            if ran.returncode != 0:
                raise SystemExit(f"{file_name} {group}: exit {ran.returncode}: {ran.stderr[-2000:]}")
            out += [json.loads(line) for line in ran.stdout.splitlines() if line.strip()]
    return out


def main(fixtures: str, out_path: str) -> int:
    refusals = record(fixtures)
    document = {"about": __doc__.split("\n\n")[0].replace("\n", " "), "refusals": refusals}
    with open(out_path, "w", encoding="utf-8") as handle:
        handle.write(json.dumps(document, sort_keys=True, indent=2, ensure_ascii=False) + "\n")
    return 0


if __name__ == "__main__":
    if len(sys.argv) == 4 and sys.argv[1] == "group":
        for each in record_group(sys.argv[2], sys.argv[3]):
            print(json.dumps(each, sort_keys=True, ensure_ascii=False))
        sys.exit(0)
    if len(sys.argv) != 3:
        print(__doc__, file=sys.stderr)
        sys.exit(2)
    sys.exit(main(sys.argv[1], sys.argv[2]))
