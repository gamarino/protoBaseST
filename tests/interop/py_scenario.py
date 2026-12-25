"""proto_db v2.0.0rc6's side of the concurrency scenarios across runtimes (phase 4, Task 18; rc6 spec R60 and R61),
run by concurrency_scenarios_crossed.sh and by _st_scenario.st.

It runs under the rc6 interop venv (env_rc6.sh) with rc6's tests/ extracted by the phase's recipe on its path: the
scenario notation is rc6's own runner, tests/conformance/test_concurrency_scenarios.py, imported, never ported
(build, seed, run_op, state, _unit, _normal, _text), and the database is made by rc6's new_database_once.

Usage: python py_scenario.py verify <scenarios.json>
       python py_scenario.py setup <scenario> <directory>
       python py_scenario.py a     <scenario> <directory>
       python py_scenario.py b     <scenario> <directory>
       python py_scenario.py state <directory>
       python py_scenario.py check <scenario> <directory> <output of a>

The scenario is read by name from the file $SCENARIOS_FILE (the vendored scenarios.json, or the harness's seam copy).

verify  exit 0 when the file is byte for byte the scenario file rc6's runner reads (the one its module loaded)
setup   creates the space, the database 'db' (new_database_once) and the scenario's base (seed), in rc6
a       transaction A, the side that commits second (every scenario's order is B then A): opens A and runs its
        operations; runs protoBaseST's B to completion ($PROTOST _st_scenario.st b), then rc6's state of the space
        after that first commit (py_scenario.py state), then commits A. Prints 'B=<outcome>', then 'A=committed' or
        'A=conflict', 'unit=<rc6's _text of the unit notation>' and 'database=<name>', then 'after_first=<state>'
b       transaction B, the side that commits first, one shot: opens B, runs its operations, commits; prints
        'B=committed' (exit 0), or 'B=<error class>: <message>' (exit 1)
state   rc6's state of the space's database 'db', as rc6's exact JSON text (_text)
check   checks the output of an 'a' run (either runtime's) against the scenario's expectation with rc6's own notation:
        the first commit published; a conflict names the expected fields of the unit (as exact JSON text: 10 is not
        10.0) and the database 'db', and the state rc6 reads now is the one after the first commit; an expected
        state is the state rc6 reads now, as exact JSON text. Prints 'ok <scenario>' (exit 0) or the difference
        (exit 1)
"""
import json
import os
import subprocess
import sys
from pathlib import Path

import tests.conformance.test_concurrency_scenarios as rc6
from proto_db import FileStorage, ObjectSpace
from proto_db.errors import ProtoConflictError, ProtoDBError
from tests.conformance.test_concurrency_scenarios import _normal, _text, _unit, build, run_op, seed, state  # noqa: F401
from tests.support.outcomes import new_database_once

HERE = Path(__file__).resolve().parent
DATABASE = "db"


def scenario(name):
    data = json.loads(Path(os.environ["SCENARIOS_FILE"]).read_text())
    for each in data["scenarios"]:
        if each["name"] == name:
            return each
    raise SystemExit(f"py_scenario.py: no scenario {name!r} in {os.environ['SCENARIOS_FILE']}")


def with_space(directory, action):
    space = ObjectSpace(FileStorage(directory))
    try:
        return action(space)
    finally:
        space.close()


def verify(path):
    ours = Path(path).read_bytes()
    theirs = (Path(rc6.__file__).resolve().parent / "concurrency_scenarios.json").read_bytes()
    if ours != theirs:
        raise SystemExit(f"py_scenario.py: {path} is not the scenario file rc6's runner reads")
    print(f"ok {len(rc6.SCENARIOS['scenarios'])} scenarios")


def setup(s, directory):
    def make(space):
        seed(new_database_once(space, DATABASE), s["base"])
    with_space(directory, make)


def run(program):
    """Runs a program to completion: its trimmed output, or the run fails."""
    done = subprocess.run(program, cwd=HERE, capture_output=True, text=True)
    out = done.stdout.strip()
    if done.returncode != 0:
        raise SystemExit(f"py_scenario.py: {program[1:]} exited {done.returncode}: {done.stdout}{done.stderr}")
    return out


def as_a(s, directory):
    def side(space):
        tr = space.open_database(DATABASE).new_transaction()
        for op in s["a"]:
            run_op(tr, op)
        first = run([os.environ["PROTOST"], "_st_scenario.st", "b", s["name"], directory])
        if first != "B=committed":
            raise SystemExit(f"py_scenario.py: protoBaseST's B did not commit: {first}")
        after = run([sys.executable, str(HERE / "py_scenario.py"), "state", directory])
        lines = [first]
        try:
            tr.commit()
            lines.append("A=committed")
        except ProtoConflictError as e:
            lines += ["A=conflict", "unit=" + _text(_normal(_unit(e.unit))), "database=" + str(e.database)]
        lines.append("after_first=" + after)
        print("\n".join(lines))
    with_space(directory, side)


def as_b(s, directory):
    def side(space):
        tr = space.open_database(DATABASE).new_transaction()
        for op in s["b"]:
            run_op(tr, op)
        try:
            tr.commit()
        except ProtoDBError as e:
            print(f"B={type(e).__name__}: {e}")
            return 1
        print("B=committed")
        return 0
    return with_space(directory, side)


def read_state(directory):
    print(with_space(directory, lambda space: _text(state(space.open_database(DATABASE)))))


def check(s, directory, output):
    lines = Path(output).read_text().splitlines()
    fields = {}
    for line in lines:
        key, sep, value = line.partition("=")
        if not sep or key in fields:
            return fail(s, f"a malformed output line {line!r}", lines)
        fields[key] = value
    if fields.get("B") != "committed":
        return fail(s, "the first commit (B) did not publish", lines)
    if "after_first" not in fields:
        return fail(s, "no state after the first commit", lines)
    now = with_space(directory, lambda space: _text(state(space.open_database(DATABASE))))
    expect = s["expect"]
    if "conflict" in expect:
        if fields.get("A") != "conflict":
            return fail(s, f"A={fields.get('A')}; a conflict was expected", lines)
        got = json.loads(fields.get("unit", "null"))
        if not isinstance(got, dict):
            return fail(s, "the conflict names no unit", lines)
        wanted = expect["conflict"]
        picked = {k: got.get(k) for k in wanted}
        if _text(picked) != _text(wanted):
            return fail(s, f"the conflict unit is {_text(got)}, expected {_text(wanted)}", lines)
        if fields.get("database") != DATABASE:
            return fail(s, f"the conflict names the database {fields.get('database')!r}, not {DATABASE!r}", lines)
        if now != fields["after_first"]:
            return fail(s, f"the failed commit changed the state: {now}, after the first commit {fields['after_first']}",
                        lines)
    elif fields.get("A") != "committed":
        return fail(s, f"A={fields.get('A')}; the second commit was expected to publish", lines)
    if "state" in expect and now != _text(expect["state"]):
        return fail(s, f"the state is {now}, expected {_text(expect['state'])}", lines)
    print(f"ok {s['name']}")
    return 0


def fail(s, reason, lines):
    print(f"FAIL {s['name']}: {reason}")
    for line in lines:
        print(f"    {line}")
    return 1


def main(argv):
    mode = argv[0] if argv else ""
    if mode == "verify" and len(argv) == 2:
        return verify(argv[1])
    if mode == "state" and len(argv) == 2:
        return read_state(argv[1])
    if mode in ("setup", "a", "b") and len(argv) == 3:
        return {"setup": setup, "a": as_a, "b": as_b}[mode](scenario(argv[1]), argv[2])
    if mode == "check" and len(argv) == 4:
        return check(scenario(argv[1]), argv[2], argv[3])
    raise SystemExit(f"py_scenario.py: usage: verify FILE | setup|a|b NAME DIR | state DIR | check NAME DIR OUTPUT; "
                     f"got {argv!r}")


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]) or 0)
