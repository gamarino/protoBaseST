"""A pytest plugin (phase 5, Task 19; -p py_rc6_suite_capture), the evidence of the refusal map's 'ported' rows
(tests/interop/rc6_refusal_map.tsv; recorded by tests/fixtures/record_rc6_suite_capture.sh into
tests/fixtures/rc6_suite_capture.tsv): every exception a frame of rc6's test code catches (an except clause, a
pytest.raises block, a with-statement that suppresses it), whose origin is inside proto_db: the raise site (the
innermost traceback frame in proto_db), appended as a JSON line to $RC6_CAPTURE_OUT. Uses sys.monitoring
EXCEPTION_HANDLED (Python 3.12+). A handled exception that is a copy of its __cause__ (same class and text: a re-raise of
an error another thread raised, as transactions.py:1741 shares one) records the cause's raise site too."""
import json
import os
import sys

import pytest

_CURRENT = {"test": None}
_OUT = os.environ["RC6_CAPTURE_OUT"]
_TESTS = os.environ["RC6_TESTS_ROOT"].rstrip("/") + "/tests/"
_TOOL = sys.monitoring.DEBUGGER_ID if hasattr(sys.monitoring, "DEBUGGER_ID") else 0
_seen = set()


def _frames(tb) -> list:
    """'proto_db/<path>:<line>' of every traceback frame inside proto_db, outermost first (a re-raise shows as the
    frame of its `raise` line)."""
    out = []
    while tb is not None:
        f = tb.tb_frame.f_code.co_filename
        i = f.rfind("/proto_db/")
        if i >= 0:
            out.append(f"{f[i + 1:]}:{tb.tb_lineno}")
        tb = tb.tb_next
    return out


def _handled(code, offset, exc):
    if not code.co_filename.startswith(_TESTS):
        return
    _record(code, exc)
    cause = exc.__cause__
    if cause is not None and type(cause) is type(exc) and str(cause) == str(exc):
        _record(code, cause)    # a shared re-raise (a copy of the error another thread raised): the original's site too


def _record(code, exc):
    frames = _frames(exc.__traceback__)
    if not frames:
        return
    site = frames[-1]
    key = (site, type(exc).__name__, str(exc)[:300])
    if key in _seen:
        return
    _seen.add(key)
    with open(_OUT, "a", encoding="utf-8") as handle:
        handle.write(json.dumps({"test": _CURRENT["test"], "site": site, "class": type(exc).__name__,
                                 "text": str(exc)[:300], "frames": frames,
                                 "catcher": code.co_filename[len(_TESTS):] + ":" + code.co_name},
                                sort_keys=True) + "\n")


sys.monitoring.use_tool_id(_TOOL, "py_rc6_suite_capture")
sys.monitoring.register_callback(_TOOL, sys.monitoring.events.EXCEPTION_HANDLED, _handled)
sys.monitoring.set_events(_TOOL, sys.monitoring.events.EXCEPTION_HANDLED)


@pytest.hookimpl(tryfirst=True)
def pytest_runtest_setup(item):
    _CURRENT["test"] = item.nodeid
    _seen.clear()
