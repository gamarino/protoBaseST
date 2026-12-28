"""The pending scenario of the rc6 semantic corpus (plan phase 5, Task 17; decisions P3-31, P5-10 and P5-44): every
case of tests/fixtures/pending_cases.json run through proto_db v2.0.0rc6's semantic session, as
tests/interop/py_rc6_entity_writes.py runs it, in the process of the corpus generator (py_rc6_corpus.py --run-script,
group ``pending``) or of a write recording (py_rc6_semantic_writes.py task17_pending_calls).

Each case writes its own space (rc6 runs a case in a MemoryStorage, which the corpus generator keeps on disk as
``mem-<n>``, in case order). Under the semantic recorder (py_rc6_semantic_record.py), each probe step is the one call
the recorder records for it, labelled ``"<case>#<step>"`` (``Recorder.probing``; ``<step>`` its index in the case's
steps), and every other step runs quietly (``Recorder.quiet``: its own session calls are the case interpreter's, not
the scenario's). The recorder then marks a probe ``pending_writes`` when its outcome differs from the same call on
the version its transaction started from. Every transaction a case leaves open stays open until the process ends:
the staged writes are never committed. Without a recorder (a plain run) the steps run as py_rc6_entity_writes.py runs
them. The script prints one line per case: its name and the number of probes.
"""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
INTEROP = os.path.dirname(HERE)
REPO = os.path.dirname(os.path.dirname(INTEROP))
CASES = os.path.join(REPO, "tests", "fixtures", "pending_cases.json")
GROUP = "task17_pending"


def _environment() -> None:
    """The case interpreter imports rc6's tests/unit/semantic_modules from the tag (git show, no file written), as
    _rc6_entity_writes.sh sets it up: RC6_REPO the reference checkout, RC6_TAG_COMMIT the commit setup_venv_rc6.sh
    pins."""
    if INTEROP not in sys.path:
        sys.path.insert(0, INTEROP)
    os.environ.setdefault("RC6_REPO", os.environ.get("PROTOBASE_REPO") or os.path.join(REPO, os.pardir, "ProtoBase"))
    if "RC6_TAG_COMMIT" not in os.environ:
        with open(os.path.join(INTEROP, "setup_venv_rc6.sh"), encoding="utf-8") as f:
            for line in f:
                if line.startswith('TAG_COMMIT="'):
                    os.environ["RC6_TAG_COMMIT"] = line.strip()[len('TAG_COMMIT="'):-1]
    if "RC6_TAG_COMMIT" not in os.environ:
        raise SystemExit("task17_scenario: setup_venv_rc6.sh names no TAG_COMMIT")


def main() -> None:
    _environment()
    import py_rc6_entity_writes as writes
    import py_rc6_semantic_record as record
    with open(CASES, encoding="utf-8") as f:
        cases = [case for case in json.load(f)["cases"] if case["group"] == GROUP]
    recorder = record.ACTIVE
    for case in cases:
        runner = writes.Case(case["name"], case.get("module", "ew_base"), case.get("database", "ew"),
                             case.get("source"), case.get("earlier"), case.get("policy"))
        probes = 0
        for index, step in enumerate(case["steps"]):
            if recorder is None:
                outcome = runner.run([step])[0]
            elif step["op"] == "probe":
                outcome = recorder.probing(f"{case['name']}#{index}", runner.run, [step])[0]
                probes += 1
            else:
                outcome = recorder.quiet(runner.run, [step])[0]
            if step["op"] != "probe" and "refusal" in outcome:
                raise SystemExit(f"task17_scenario: {case['name']} step {index} ({step['op']}) was refused: {outcome}")
        print(f"{case['name']}: {probes} probes")


main()
