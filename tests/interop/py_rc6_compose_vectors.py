"""Records what proto_db v2.0.0rc6's composition answers while rc6's own tests run (plan phase 3, Task 8).

    py_rc6_compose_vectors.py ROOT TESTS OUTDIR

ROOT is a directory holding rc6's tests/, docs/ and examples/, extracted with the extraction recipe (git archive of
the pinned rc6 commit); TESTS a file of one 'file::function' per line (the rows of the semantic and declarations
checklists Task 8 owns, file relative to rc6's tests/). Each test function is run, with every parametrization, by
a minimal stand-in for pytest (the rc6 venv has none: fixtures with yield, of the test module or of
tests/unit/conftest.py, parametrize, raises, monkeypatch and tmp_path, the features these tests use), and every outermost call the test makes into the composition is recorded
with what rc6 answered:

    compose_modules(modules)        the canonical form of the composed model ({sha256, size}), or the refusal
    check_enforceable(entities)     null, or the refusal
    check_model(model)              null, or the refusal
    canonical_form(model)           the canonical form ({sha256, size} of its bytes), or the refusal
    describe(model, type_name)      the description, or the refusal (calls with notes or conflicts are Task 9's
                                    and are counted, not recorded)
    describe_enumeration(model, name), linearization(model, type_name), subtypes(model, type_name),
    is_a(model, type_name, supertype), index_paths(model, type_name, role)
                                    the answer, or the refusal

Only the test's body is recorded, not its fixtures (a fixture that builds a database composes on the way, and
the semantic corpus covers those catalogs). An identical call (the same function and arguments) is recorded once.
A call is outermost when no recorded call is running (compose calls compose_modules and check_enforceable; a
composition calls check_model). Arguments and answers are written in a typed JSON form that keeps what Python
distinguishes: {"@map": [[key, value], ...]} a dict in its order, {"@tup": [...]} a tuple, {"@set": [...]} a
frozenset or set (sorted by repr), a list as a JSON array, str, int, bool and None as themselves, and any other
value as {"@codec": hex}, the msgpack bytes of codec.encode_value's wire form. A call's args are indices into
"values", where each distinct typed argument is written once (a model is passed to many calls); the argument of
compose_modules is {"@modules": [[name, index], ...]}, its Module items shared the same way, and a model equal
(in its typed form, the order of its maps aside) to what a recorded compose_modules call answered is written {"@composed": the call's index}:
the replay composes it. A call whose arguments hold a value the codec cannot
encode is counted as untransportable and not recorded, and so is a call whose arguments hold an element a
statement contributed (provenance 'stmt#<random id>': the statements are Task 9's, and their ids differ per
run). A refusal is {"class": rc6's class name, "text": str(e)}.

OUTDIR/cases.json is a JSON object: "tests", one entry per test function in the order of TESTS ({id, outcome:
"passed" or the failure, calls: [index...], skipped: counts by reason}); "calls", the recorded calls ({fn, args,
answer or refusal}); "values", the arguments. The recording is deterministic: no time, no randomness, no paths.
"""
import contextlib
import hashlib
import importlib
import inspect
import json
import os
import re
import shutil
import sys
import tempfile
import types

import msgpack

ROOT, TESTS, OUTDIR = sys.argv[1:4]


# --- a minimal pytest ----------------------------------------------------------------------------------------

class _Raises:
    def __init__(self, expected, match=None):
        self.expected, self.match, self.value = expected, match, None

    def __enter__(self):
        return self

    def __exit__(self, kind, value, tb):
        if kind is None:
            raise AssertionError(f"DID NOT RAISE {self.expected}")
        if not issubclass(kind, self.expected):
            return False
        if self.match is not None and not re.search(self.match, str(value)):
            raise AssertionError(f"Regex pattern did not match: {self.match!r} in {str(value)!r}")
        self.value = value
        return True


class _MonkeyPatch:
    _absent = object()

    def __init__(self):
        self._undo = []

    def setattr(self, target, name, value=_absent, raising=True):
        if value is self._absent:
            module, _, attr = target.rpartition(".")
            target, name, value = importlib.import_module(module), attr, name
        old = getattr(target, name, self._absent)
        if old is self._absent and raising:
            raise AttributeError(name)
        self._undo.append(lambda: delattr(target, name) if old is self._absent else setattr(target, name, old))
        setattr(target, name, value)

    def delattr(self, target, name, raising=True):
        old = getattr(target, name, self._absent)
        if old is self._absent:
            if raising:
                raise AttributeError(name)
            return
        self._undo.append(lambda: setattr(target, name, old))
        delattr(target, name)

    def setitem(self, mapping, key, value):
        old = mapping.get(key, self._absent)
        self._undo.append(lambda: mapping.pop(key, None) if old is self._absent else mapping.__setitem__(key, old))
        mapping[key] = value

    def delitem(self, mapping, key, raising=True):
        if key not in mapping:
            if raising:
                raise KeyError(key)
            return
        old = mapping[key]
        self._undo.append(lambda: mapping.__setitem__(key, old))
        del mapping[key]

    def setenv(self, name, value, prepend=None):
        self.setitem(os.environ, name, str(value))

    @contextlib.contextmanager
    def context(self):
        inner = _MonkeyPatch()
        try:
            yield inner
        finally:
            inner.undo()

    def undo(self):
        while self._undo:
            self._undo.pop()()


class _Mark:
    def parametrize(self, names, values, ids=None, **_):
        def mark(fn):
            fn.__dict__.setdefault("_params", []).insert(0, (names, list(values)))
            return fn
        return mark

    def __getattr__(self, name):
        return lambda *a, **k: (lambda fn: fn)


class _Skipped(Exception):
    pass


def _fixture(fn=None, *, autouse=False, scope="function", **_):
    def mark(f):
        f._fixture = True
        f._autouse = autouse
        return f
    return mark(fn) if fn is not None else mark


pytest = types.ModuleType("pytest")
pytest.raises = lambda expected, match=None: _Raises(expected, match)
pytest.fixture = _fixture
pytest.mark = _Mark()
pytest.skip = lambda reason="", **_: (_ for _ in ()).throw(_Skipped(reason))
pytest.fail = lambda reason="", **_: (_ for _ in ()).throw(AssertionError(reason))
pytest.ExitCode = types.SimpleNamespace(TESTS_FAILED=1)
sys.modules["pytest"] = pytest

sys.path.insert(0, ROOT)

from proto_db.core import codec  # noqa: E402
from proto_db.catalog import model as model_module  # noqa: E402
from proto_db.semantic import compose as compose_module  # noqa: E402
from proto_db.semantic import constraints as constraints_module  # noqa: E402
import proto_db  # noqa: E402


# --- the typed JSON form ----------------------------------------------------------------------------------------

class _Untransportable(Exception):
    pass


def typed(value):
    if value is None or isinstance(value, (bool, str)):
        return value
    if type(value) is int:
        return value
    if isinstance(value, dict):
        return {"@map": [[typed(k), typed(v)] for k, v in value.items()]}
    if isinstance(value, tuple):
        return {"@tup": [typed(v) for v in value]}
    if isinstance(value, list):
        return [typed(v) for v in value]
    if isinstance(value, (set, frozenset)):
        return {"@set": [typed(v) for v in sorted(value, key=repr)]}
    try:
        return {"@codec": msgpack.packb(codec.encode_value(value, _no_atoms), use_bin_type=True).hex()}
    except Exception as e:  # a value the codec refuses: a callable, an atom, an object of the test
        raise _Untransportable(type(value).__name__) from e


def _no_atoms(atom):
    raise _Untransportable(type(atom).__name__)


VALUES = []
VALUE_INDEX = {}


class Modules:
    """compose_modules' argument: written as {"@modules": [[name, index of the item], ...]}, each Module item shared
    (a test that installs modules one by one composes growing sets of the same items)."""

    def __init__(self, modules):
        self.modules = modules


def shared(value):
    """The index of value's typed form in the table of argument values (each distinct form written once)."""
    if isinstance(value, Modules):
        form = {"@modules": [[name, shared(item)] for name, item in value.modules.items()]}
    else:
        form = typed(value)
        if isinstance(value, dict) and unordered(value) in COMPOSED:
            form = {"@composed": COMPOSED[unordered(value)]}
    text = json.dumps(form, ensure_ascii=False, sort_keys=True)
    if '"stmt#' in text:
        raise _Skip("a statement's element (Task 9)")
    if text not in VALUE_INDEX:
        VALUE_INDEX[text] = len(VALUES)
        VALUES.append(json.loads(text))
    return VALUE_INDEX[text]


def refusal(e):
    return {"class": type(e).__name__, "text": str(e)}


# --- the recorded calls ----------------------------------------------------------------------------------------

CALLS = []
CURRENT = {"test": None, "depth": 0}
ORIGINAL = {}


CALL_INDEX = {}


def add(test, call):
    key = json.dumps([call["fn"], call["args"]])
    if key not in CALL_INDEX:
        CALL_INDEX[key] = len(CALLS)
        CALLS.append(call)
    elif CALLS[CALL_INDEX[key]] != call:
        raise AssertionError(f"one call answered two ways: {key}")
    if PENDING:
        COMPOSED.setdefault(PENDING.pop(), CALL_INDEX[key])
    if CALL_INDEX[key] not in test["calls"]:
        test["calls"].append(CALL_INDEX[key])


def recorder(name, fn, answer_of, args_of):
    def wrapper(*args, **kwargs):
        if CURRENT["depth"] or CURRENT["test"] is None:
            return fn(*args, **kwargs)
        test = CURRENT["test"]
        try:
            arguments = args_of(*args, **kwargs)
            recorded = [shared(a) for a in arguments] if arguments is not None else None
        except _Untransportable as e:
            test["skipped"][f"{name}: untransportable {e}"] = test["skipped"].get(f"{name}: untransportable {e}", 0) + 1
            recorded = None
        except _Skip as e:
            test["skipped"][f"{name}: {e}"] = test["skipped"].get(f"{name}: {e}", 0) + 1
            recorded = None
        CURRENT["depth"] += 1
        try:
            result = fn(*args, **kwargs)
        except Exception as e:
            CURRENT["depth"] -= 1
            if recorded is not None and type(e).__module__.startswith("proto_db"):
                add(test, {"fn": name, "args": recorded, "refusal": refusal(e)})
            raise
        CURRENT["depth"] -= 1
        if recorded is not None:
            CURRENT["depth"] += 1
            try:
                answer = answer_of(result)
            finally:
                CURRENT["depth"] -= 1
            add(test, {"fn": name, "args": recorded, "answer": answer})
        return result
    wrapper.__wrapped_recorder__ = fn
    return wrapper


class _Skip(Exception):
    pass


def _describe_args(model, type_name, *, notes=None, conflicts=None):
    if notes or conflicts:
        raise _Skip("notes or conflicts (Task 9)")
    return [model, type_name]


canonical = model_module.canonical_form


COMPOSED = {}     # the typed text of a model compose_modules answered -> the index of that call
PENDING = []      # the typed text of the model the running compose_modules call answers


def unordered(value):
    """The typed text of value with every map's pairs sorted: equal for two dicts that differ only in key order."""
    def sort(form):
        if isinstance(form, dict) and "@map" in form:
            return {"@map": sorted(([sort(k), sort(v)] for k, v in form["@map"]), key=json.dumps)}
        if isinstance(form, dict):
            return {k: sort(v) for k, v in form.items()}
        if isinstance(form, list):
            return [sort(v) for v in form]
        return form
    return json.dumps(sort(typed(value)), ensure_ascii=False, sort_keys=True)


def composed_answer(model):
    PENDING.append(unordered(model))
    return digest(canonical(model))


def digest(data):
    return {"sha256": hashlib.sha256(data).hexdigest(), "size": len(data)}

SPECS = [
    (compose_module, "compose_modules", composed_answer, lambda modules: [Modules(modules)]),
    (constraints_module, "check_enforceable", lambda r: None, lambda entities: [entities]),
    (model_module, "check_model", lambda r: None, lambda model: [model]),
    (model_module, "canonical_form", digest, lambda model: [model]),
    (compose_module, "describe", typed, _describe_args),
    (compose_module, "describe_enumeration", typed, lambda model, name: [model, name]),
    (compose_module, "linearization", typed, lambda model, type_name: [model, type_name]),
    (compose_module, "subtypes", typed, lambda model, type_name: [model, type_name]),
    (compose_module, "is_a", typed, lambda model, type_name, supertype: [model, type_name, supertype]),
    (compose_module, "index_paths", typed, lambda model, type_name, role: [model, type_name, role]),
]
for module, name, answer_of, args_of in SPECS:
    ORIGINAL[name] = (getattr(module, name), recorder(name, getattr(module, name), answer_of, args_of))


def patch_all():
    """Replace every binding of a recorded function, in every loaded module, by its recorder."""
    for module in list(sys.modules.values()):
        if module is None:
            continue
        names = getattr(module, "__dict__", {})
        for attr, value in list(names.items()):
            for original, wrapper in ORIGINAL.values():
                if value is original:
                    setattr(module, attr, wrapper)


import proto_db.semantic.store  # noqa: E402,F401  (the modules that bind the functions at import)
import proto_db.semantic.session  # noqa: E402,F401
patch_all()


# --- running the tests ----------------------------------------------------------------------------------------

def run(fn, module, test):
    params = [[]]
    for names, values in getattr(fn, "_params", []):
        keys = [n.strip() for n in names.split(",")] if isinstance(names, str) else list(names)
        params = [p + list(zip(keys, v if len(keys) > 1 else (v,))) for p in params for v in values]
    autouse = [f for f in vars(module).values() if getattr(f, "_fixture", False) and f._autouse]
    for chosen in params:
        given = dict(chosen)
        with contextlib.ExitStack() as stack:
            cache = {}
            tmp = tempfile.mkdtemp()
            stack.callback(shutil.rmtree, tmp, True)
            monkeypatch = _MonkeyPatch()
            stack.callback(monkeypatch.undo)

            def resolve(name):
                if name in given:
                    return given[name]
                if name in cache:
                    return cache[name]
                if name == "tmp_path":
                    from pathlib import Path
                    value = Path(tmp)
                elif name == "monkeypatch":
                    value = monkeypatch
                else:
                    factory = getattr(module, name, None) or getattr(importlib.import_module("tests.unit.conftest"), name)
                    value = call(factory)
                cache[name] = value
                return value

            def call(factory):
                kwargs = {p: resolve(p) for p in inspect.signature(factory).parameters}
                if inspect.isgeneratorfunction(factory):
                    gen = factory(**kwargs)
                    value = next(gen)
                    stack.callback(lambda: next(gen, None))
                    return value
                return factory(**kwargs)

            for f in autouse:
                call(f)
            arguments = {p: resolve(p) for p in inspect.signature(fn).parameters}
            CURRENT["test"] = test
            try:
                fn(**arguments)
            finally:
                CURRENT["test"] = None


tests = []
for line in open(TESTS, encoding="utf-8"):
    line = line.strip()
    if not line:
        continue
    path, function = line.split("::")
    module = importlib.import_module("tests." + path[:-3].replace("/", "."))
    patch_all()
    test = {"id": line, "calls": [], "skipped": {}}
    try:
        run(getattr(module, function), module, test)
        test["outcome"] = "passed"
    except _Skipped as e:
        test["outcome"] = f"skipped: {e}"
    except BaseException as e:  # noqa: BLE001  (the failure is recorded, and fails the fetch)
        test["outcome"] = f"failed: {type(e).__name__}: {e}"
    tests.append(test)

with open(os.path.join(OUTDIR, "cases.json"), "w", encoding="utf-8") as f:
    json.dump({"tests": tests, "calls": CALLS, "values": VALUES}, f, ensure_ascii=False, sort_keys=True)
    f.write("\n")
failed = [t["id"] + " " + t["outcome"] for t in tests if t["outcome"] != "passed"]
print(f"{len(tests)} tests, {len(CALLS)} calls, {len(failed)} not passed")
for line in failed:
    print(line)
