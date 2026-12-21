"""Records what proto_db v2.0.0rc6's composition answers while rc6's own tests run (plan phase 3, Tasks 8 and 9).

    py_rc6_compose_vectors.py ROOT TESTS OUTDIR [compose|statements|migrations|store]

The last argument names the set of functions recorded: compose (the default; Task 8, described first below),
statements (Task 9, "The statements set"), migrations (Task 10, "The migrations set") or store (Task 11, "The store
set"), the last two at the end.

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
    describe(model, type_name)      the description, or the refusal; describe(model, type_name, notes, conflicts)
                                    when the test passes notes or conflicts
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
(in its typed form, the order of its maps included) to what a recorded compose_modules call answered is written
{"@composed": the call's index}: the replay composes it. In check_model's argument a value the codec refuses (a
DBObject) is {"@pytype": its type's name}. A call whose arguments hold a value the codec cannot encode is counted as
untransportable and not recorded. A statement's id is numbered per test instead of random (see STATEMENT_IDS), so
the calls that hold a statement's elements are recorded like the others. A call that raises an exception not of
proto_db is counted and fails the recording. A refusal is {"class": rc6's class name, "text": str(e)}.

Every refusal a test's pytest.raises catches is recorded in the test's "raises", in order: the declarations a test
refuses before anything is composed (catalog_declarations.st compares its own refusals to them whole). A line
'interop/<file>::<function>' of TESTS names a case of protoBaseST's own in rc6's test style beside this recorder
(rc6_compose_cases.py), recorded the same way.

The statements set (Task 9, fetch_statement_vectors.sh) records, the same way, the outermost calls into the
functions of proto_db/semantic/statements.py the composition of statements and its views read through:

    statement_items(root)           the items, or the refusal; root (a __semanticStatements value) is written by
                                    typed_root: {"@dictionary": [[key, value], ...]} the Dictionary in its items'
                                    order, {"@record": type name, "fields": [[name, value], ...]} a catalog record by
                                    its stored state, so the replay builds the same root of records
    check_supersessions(items)      null, or the refusal
    in_force(items), qualified_concepts(items), applicable(items, qualifiers), view(items, qualifiers, code_model),
    compose_statements(code_model, items, qualifiers), same_value(one, other)
                                    the answer, or the refusal
    describe(model, type_name, notes, conflicts)
                                    as above (the session describes with the notes and conflicts view answers)
    verified_queries(items, type_name)
                                    SemanticSession.verified_queries, recorded with the statement items it reads
                                    (stored and its transaction's own) in place of the session

An iterator of items (rc6's tests pass reversed(chain)) is read into a list, which the call is then made with.
Each answer is {"@value": the index of its typed form in "values"}, so a composed model many calls answer is written
once. An entity's cell name ('<type>#' and a random UUID's hexadecimal digits) is numbered per test as the
statement ids are, since a rule_exception's value names one.

OUTDIR/cases.json is a JSON object: "tests", one entry per test function in the order of TESTS ({id, calls:
[index...], skipped: counts by reason, raises: [refusal...], outcome: "passed" or the failure}); "calls", the
recorded calls ({fn, args, answer or refusal}); "values", the arguments. It is written one test, call or value per
line, each dict in the order it was built (no sorted keys). The recording is deterministic: no time, no
randomness, no paths (a test's temporary directory is written <tmp> in a text).

The store set (Task 11, fetch_store_vectors.sh) records the loading rule and the session's data form:

    verified_model(stored, listed, statements, code)
                                    null (it answers the stored model, or the equal one it memoized), or the
                                    refusal; code is {"@code": [[module, {"item": index} or {"refusal": ...}], ...]},
                                    module_contributions' answer for each module of the stored module_set, read as
                                    the call reads it (a test may patch it)
    session_describe(model, items, migration items, reports, write_reports, type_name, qualifiers)
                                    SemanticSession.describe, with what the session read: its verified catalog,
                                    its statement items (stored and own), its migration items, its reports
    list_entities(model, filter), session_verified_queries(model, items, type_name)
                                    the session's list_entities and verified_queries over what they read
    reports(root), write_reports(root)
                                    the session's report readers over the root (typed_root, a List as {"@list"})
    effective_level(constraint), rule_name(type_name, constraint)
    semantic_catalog_value(value)   a root of the wrong type only (typed_root, a DBObject as a record)

A session call verifies the session's catalog first, as an outermost call, so verified_model is recorded with its
answer or refusal; a call whose catalog is refused is not recorded itself (the verified_model call holds the
refusal). A test that starts a child process ('python -c CODE ARGS' through its module's subprocess.run) runs it
with this recorder in its child mode (--child, decision P3-17): the child records CODE's calls, numbering ids on from
the parent's counters, and the parent adds them to the test's calls. Any other start of a process during the store
set (a Popen however imported, os.system, os.fork, os.posix_spawn, multiprocessing) raises and fails the recording.
"""
import contextlib
import hashlib
import importlib
import importlib.util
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
# The set of functions recorded: "compose" (Task 8, the default) or "statements" (Task 9; see STATEMENT_SPECS).
RECORDED_SET = sys.argv[4] if len(sys.argv) > 4 else "compose"
# The store set's child process (see _run_in_child): 'OUT - - store --child CODE ARGS...'.
CHILD = sys.argv[5:6] == ["--child"] and RECORDED_SET == "store"
if RECORDED_SET not in ("compose", "statements", "migrations", "store") or (len(sys.argv) > 5 and not CHILD):
    sys.exit(f"usage: py_rc6_compose_vectors.py ROOT TESTS OUTDIR [compose|statements|migrations|store], not {sys.argv[1:]}")
HERE = os.path.dirname(os.path.abspath(__file__))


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
        if CURRENT["test"] is not None:
            CURRENT["test"]["raises"].append(refusal(value))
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

    def timeout(self, *_, **__):
        return lambda fn: fn                # no time limit here: the fetch runs under its own

    def __getattr__(self, name):
        # Only parametrize and timeout are stood in for: any other mark (skipif, xfail, usefixtures, ...) changes
        # what a test runs, and passing it through silently would record another test.
        raise AssertionError(f"the pytest stand-in has no mark {name!r}: support it before recording such a test")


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
from proto_db.semantic import statements as statements_module  # noqa: E402
import proto_db  # noqa: E402

# A statement id is 'stmt#' and a random UUID's 32 hexadecimal digits (statements.py new_statement_id, which every
# statement the session writes takes through the module attribute). The recording numbers them instead, from 1 in
# each test function ('stmt#' and the number in 32 hexadecimal digits): the same form, so a statement's elements
# compose, check and describe as rc6's do, and the same ids in every run.
STATEMENT_IDS = {"next": 0}


def _statement_id():
    STATEMENT_IDS["next"] += 1
    return "stmt#%032x" % STATEMENT_IDS["next"]


statements_module.new_statement_id = _statement_id


# --- the typed JSON form ----------------------------------------------------------------------------------------

class _Untransportable(Exception):
    pass


def typed(value, opaque=False):
    """The typed form of value; with opaque, a value the codec refuses is {"@pytype": its type's name} instead of
    untransportable (check_model's argument: the check reads nothing of such a value but its type)."""
    if value is None or isinstance(value, (bool, str)):
        return value
    if type(value) is int:
        return value
    if isinstance(value, dict):
        return {"@map": [[typed(k, opaque), typed(v, opaque)] for k, v in value.items()]}
    if isinstance(value, tuple):
        return {"@tup": [typed(v, opaque) for v in value]}
    if isinstance(value, list):
        return [typed(v, opaque) for v in value]
    if isinstance(value, (set, frozenset)):
        return {"@set": [typed(v, opaque) for v in sorted(value, key=repr)]}
    try:
        return {"@codec": msgpack.packb(codec.encode_value(value, _no_atoms), use_bin_type=True).hex()}
    except Exception as e:  # a value the codec refuses: a callable, an atom, an object of the test
        if opaque:
            return {"@pytype": type(value).__name__}
        raise _Untransportable(type(value).__name__) from e


def _no_atoms(atom):
    raise _Untransportable(type(atom).__name__)


VALUES = []
VALUE_INDEX = {}


class Opaque:
    """check_model's argument: typed with opaque (a value the codec refuses, a DBObject say, is {"@pytype": its
    type's name}; the replay builds a value of the counterpart type)."""

    def __init__(self, value):
        self.value = value


class Modules:
    """compose_modules' argument: written as {"@modules": [[name, index of the item], ...]}, each Module item shared
    (a test that installs modules one by one composes growing sets of the same items)."""

    def __init__(self, modules):
        self.modules = modules


class Root:
    """statement_items' argument, a ``__semanticStatements`` value (a proto_db Dictionary) or None: written by
    typed_root, so the replay builds the same Dictionary of records."""

    def __init__(self, root):
        self.root = root


def typed_root(value):
    """The typed form of a value read from a statements root, records included: {"@dictionary": [[key, value],
    ...]} a proto_db Dictionary in its items' order, {"@record": type name, "fields": [[name, value], ...]} a catalog
    record by its stored state in its order, {"@tup": [...]} a tuple that holds a record; any other value its typed
    form (a value without records, a frozen map or list included, as {"@codec": ...}, so its stored type is kept)."""
    from proto_db.collections.dictionaries import Dictionary
    from proto_db.collections.lists import List
    from proto_db.core.atom import Atom
    if value is None:
        return None
    if type(value) is Dictionary:
        return {"@dictionary": [[typed_root(k), typed_root(v)] for k, v in value.items()]}
    if RECORDED_SET == "store" and isinstance(value, List):
        # The store set's roots of the wrong type (a report root that is a List; Task 11).
        return {"@list": [typed_root(member) for member in value.elements()]}
    if isinstance(value, Atom):
        name = getattr(type(value), "__type_name__", "")
        if not (name.startswith("proto_db.catalog.")
                or (RECORDED_SET == "store" and name == "proto_db.core.dbobject.DBObject")):
            raise _Untransportable(type(value).__name__)
        return {"@record": name, "fields": [[k, typed_root(v)] for k, v in value._state().items()]}
    if isinstance(value, tuple) and any(isinstance(v, Atom) for v in value):
        return {"@tup": [typed_root(v) for v in value]}
    if isinstance(value, (bool, str, int)) and not isinstance(value, Atom):
        return typed(value)
    try:
        return {"@codec": msgpack.packb(codec.encode_value(value, _no_atoms), use_bin_type=True).hex()}
    except Exception as e:  # noqa: BLE001
        raise _Untransportable(type(value).__name__) from e


def shared(value):
    """The index of value's typed form in the table of argument values (each distinct form written once)."""
    if isinstance(value, Modules):
        form = {"@modules": [[name, shared(item)] for name, item in value.modules.items()]}
    elif isinstance(value, Root):
        form = typed_root(value.root)
    elif isinstance(value, Opaque):
        form = typed(value.value, opaque=True)
    else:
        form = typed(value)
        if isinstance(value, dict) and typed_text(value) in COMPOSED:
            form = {"@composed": COMPOSED[typed_text(value)]}
    return intern(form)


def intern(form):
    """The index of the typed form form in the table of values (each distinct form written once)."""
    text = json.dumps(form, ensure_ascii=False, sort_keys=True)
    if text not in VALUE_INDEX:
        VALUE_INDEX[text] = len(VALUES)
        VALUES.append(form)
    return VALUE_INDEX[text]


def interned_answer(result):
    """The statements set's answer: {"@value": the index of its typed form in the table of values}, so an answer
    many calls give (a composed model) is written once."""
    return {"@value": intern(typed(result))}


def refusal(e):
    """{class, text} of the exception e, the test's temporary directory in its text written <tmp>."""
    text = str(e)
    if CURRENT.get("tmp"):
        text = text.replace(CURRENT["tmp"], "<tmp>")
    return {"class": type(e).__name__, "text": text}


# --- the recorded calls ----------------------------------------------------------------------------------------

CALLS = []
CURRENT = {"test": None, "depth": 0, "tmp": None}
FOREIGN = []      # calls that raised an exception that is not proto_db's: counted, and they fail the recording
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


def recorder(name, fn, answer_of, args_of, normalize=None):
    """The recording wrapper of fn. normalize, when given, turns the arguments of a recorded call into the ones the
    call is recorded with and made with (an iterator of items read once into a list)."""
    def wrapper(*args, **kwargs):
        if CURRENT["depth"] or CURRENT["test"] is None:
            return fn(*args, **kwargs)
        test = CURRENT["test"]
        if normalize is not None:
            args, kwargs = normalize(*args, **kwargs)
        try:
            arguments = args_of(*args, **kwargs)
            recorded = [shared(a) for a in arguments] if arguments is not None else None
        except _Untransportable as e:
            test["skipped"][f"{name}: untransportable {e}"] = test["skipped"].get(f"{name}: untransportable {e}", 0) + 1
            recorded = None
        CURRENT["depth"] += 1
        try:
            result = fn(*args, **kwargs)
        except Exception as e:
            CURRENT["depth"] -= 1
            if not type(e).__module__.startswith("proto_db"):
                reason = f"{name}: an exception not of proto_db, {type(e).__name__}"
                test["skipped"][reason] = test["skipped"].get(reason, 0) + 1
                FOREIGN.append(f"{test['id']}: {reason}: {e}")
            elif recorded is not None:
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


def _describe_args(model, type_name, *, notes=None, conflicts=None):
    if notes is None and conflicts is None:
        return [model, type_name]
    return [model, type_name, notes, conflicts]


canonical = model_module.canonical_form


COMPOSED = {}     # the typed text of a model compose_modules answered -> the index of that call
PENDING = []      # the typed text of the model the running compose_modules call answers


def typed_text(value):
    """The typed text of value: equal for two values Python tells apart in no way the composition reads (a dict's
    order included)."""
    return json.dumps(typed(value), ensure_ascii=False, sort_keys=True)


def composed_answer(model):
    PENDING.append(typed_text(model))
    return digest(canonical(model))


def digest(data):
    return {"sha256": hashlib.sha256(data).hexdigest(), "size": len(data)}

SPECS = [
    (compose_module, "compose_modules", composed_answer, lambda modules: [Modules(modules)]),
    (constraints_module, "check_enforceable", lambda r: None, lambda entities: [entities]),
    (model_module, "check_model", lambda r: None, lambda model: [Opaque(model)]),
    (model_module, "canonical_form", digest, lambda model: [model]),
    (compose_module, "describe", typed, _describe_args),
    (compose_module, "describe_enumeration", typed, lambda model, name: [model, name]),
    (compose_module, "linearization", typed, lambda model, type_name: [model, type_name]),
    (compose_module, "subtypes", typed, lambda model, type_name: [model, type_name]),
    (compose_module, "is_a", typed, lambda model, type_name, supertype: [model, type_name, supertype]),
    (compose_module, "index_paths", typed, lambda model, type_name, role: [model, type_name, role]),
]


def _items_first(items, *args, **kwargs):
    """The arguments with the statement items read into a list (rc6's tests pass an iterator: reversed(chain))."""
    return (list(items), *args), kwargs


def _items_second(code_model, items, *args, **kwargs):
    return (code_model, list(items), *args), kwargs


def _session_items(session):
    """stored + own: the statement items a session's verified_queries reads (its _verified_items), read outside
    the recording (the reads it makes are part of this call, not calls of their own)."""
    CURRENT["depth"] += 1
    try:
        stored, own = session._statement_items()
    finally:
        CURRENT["depth"] -= 1
    return stored + own


# The statements set (Task 9): the functions of proto_db/semantic/statements.py the composition of statements and
# the views read through, describe with the statements' notes and conflicts, and the session's verified_queries
# over the items it reads (PBStatements verifiedQueriesOf:in:). Each entry: module, name, answer, arguments, and
# the normalization of the arguments.
STATEMENT_SPECS = [
    (statements_module, "statement_items", interned_answer, lambda root: [Root(root)], None),
    (statements_module, "check_supersessions", lambda r: None, lambda items: [items], _items_first),
    (statements_module, "in_force", interned_answer, lambda items: [items], _items_first),
    (statements_module, "qualified_concepts", interned_answer, lambda items: [items], _items_first),
    (statements_module, "applicable", interned_answer, lambda items, qualifiers=None: [items, qualifiers],
     _items_first),
    (statements_module, "view", interned_answer,
     lambda items, qualifiers=None, *, code_model=None: [items, qualifiers, code_model], _items_first),
    (statements_module, "compose_statements", interned_answer,
     lambda code_model, items, *, qualifiers=None: [code_model, items, qualifiers], _items_second),
    (statements_module, "same_value", interned_answer, lambda one, other: [one, other], None),
    (compose_module, "describe", interned_answer, _describe_args, None),
]
if RECORDED_SET == "compose":
    for module, name, answer_of, args_of in SPECS:
        ORIGINAL[name] = (getattr(module, name), recorder(name, getattr(module, name), answer_of, args_of))
elif RECORDED_SET == "statements":
    for module, name, answer_of, args_of, normalize in STATEMENT_SPECS:
        ORIGINAL[name] = (getattr(module, name),
                          recorder(name, getattr(module, name), answer_of, args_of, normalize))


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
if RECORDED_SET in ("statements", "migrations", "store"):
    from proto_db.semantic.session import SemanticSession  # noqa: E402

    # An entity's cell name is '<type>#' and a random UUID's 32 hexadecimal digits (session.py _new_cell, R260); a
    # rule_exception's value names one. The recording numbers them per test function as it numbers the statement
    # ids, in the same form, so the same calls are recorded in every run.
    def _new_cell(self, type_name):
        STATEMENT_IDS["cells"] = STATEMENT_IDS.get("cells", 0) + 1
        return "%s#%032x" % (type_name, STATEMENT_IDS["cells"])

    SemanticSession._new_cell = _new_cell
if RECORDED_SET == "statements":
    SemanticSession.verified_queries = recorder(
        "verified_queries", SemanticSession.verified_queries, interned_answer,
        lambda session, type_name: [_session_items(session), type_name])


# --- the migrations set (Task 10) -------------------------------------------------------------------------------

def typed_record(value):
    """The typed form of a stored record and of what it holds: {"@record": its type name, "fields": [[name, value],
    ...]} a record (an Atom of a class with a type name, never one of proto_db's catalog or collection classes) by
    its state in its order, {"@list": [...]} and {"@set": [...]} a proto_db List or Set by its members in iteration
    order (a relation_to_relationship end), any other value its typed form. A record with persisted parents carries
    them too, "parents": [...] (each a record's or a registry name's typed form), in their order."""
    from proto_db.collections.lists import List
    from proto_db.collections.sets import Set
    from proto_db.core.atom import Atom
    if isinstance(value, List):
        return {"@list": [typed_record(member) for member in value.elements()]}
    if isinstance(value, Set):
        return {"@pset": [typed_record(member) for member in value.elements()]}
    if isinstance(value, Atom):
        name = getattr(type(value), "__type_name__", None)
        if not name or (name.startswith("proto_db.") and name != "proto_db.core.dbobject.DBObject"):
            raise _Untransportable(type(value).__name__)
        form = {"@record": name, "fields": [[k, typed_record(v)] for k, v in value._state().items()]}
        parents = value._persisted_parents()
        if parents:
            form["parents"] = [typed_record(parent) for parent in parents]
        return form
    return typed(value)


def _logged_reader(reader):
    """A ConversionReader that answers as ``reader`` does and logs what a conversion asks it: the cells whose
    existence it asks ([[cell name, answer], ...], or None when ``reader`` gives no exists) and the entity's notes
    ({"@notes": typed notes} once read; {"@uncalled": true} when given and never read; None when not given)."""
    if type(reader) is not migrations_module.ConversionReader:
        raise _Untransportable(type(reader).__name__)
    log = {"exists": None if reader.exists is None else [],
           "notes": None if reader.notes is None else {"@uncalled": True}}
    exists = notes = None
    if reader.exists is not None:
        def exists(name, inner=reader.exists):
            answer = inner(name)
            log["exists"].append([name, bool(answer)])
            return answer
    if reader.notes is not None:
        def notes(inner=reader.notes):
            answer = inner()
            log["notes"] = {"@notes": typed(dict(answer))}
            return answer
    logged = migrations_module.ConversionReader(reader._moved, entity=reader.entity, model=reader.model,
                                                exists=exists, notes=notes)
    return logged, log


def _has_class(type_name):
    """Whether this process has the semantic class of the relationship type_name (_relationship_class answers)."""
    try:
        migrations_module._relationship_class(type_name)
    except Exception:
        return False
    return True


def _reader_form(reader, log, migrations):
    """The typed form of a conversion's reader: {"entity": the handle or None, "model": the index of the composed
    catalog or None, "moved": [name, key] or None, "exists": ..., "notes": ... (see _logged_reader), "classes":
    [[relationship type name, whether the process has its class], ...]} for the relationship each
    relation_to_relationship migration of the call reads, in order (what rc6 finds in its class registry, which a
    replay's reader answers as its record builder)."""
    targets = []
    for item in migrations:
        if item.get("op") == "relation_to_relationship":
            target = item["to"]["target"]
            if target not in [pair[0] for pair in targets]:
                targets.append([target, _has_class(target)])
    return {"entity": typed(reader.entity), "model": None if reader.model is None else shared(reader.model),
            "moved": None if reader._moved is None else list(reader._moved), "exists": log["exists"],
            "notes": log["notes"], "classes": targets}


def _skip(test, reason):
    test["skipped"][reason] = test["skipped"].get(reason, 0) + 1


def _reading_recorder(name, fn, answer_of):
    """The recording wrapper of convert(record, migrations, reader) or applies(migration, record, reader): the reader
    is logged while the call runs, and the call is recorded with what it asked (args: the record, the migrations or
    the migration, the reader's form)."""
    def call(record, migrations, reader):
        return fn(record, migrations, reader) if name == "convert" else fn(migrations, record, reader)

    def wrapper(first, second, reader):
        record, migrations = (first, second) if name == "convert" else (second, first)
        if CURRENT["depth"] or CURRENT["test"] is None:
            return call(record, migrations, reader)
        test = CURRENT["test"]
        try:
            form = typed_record(record)
            given = list(migrations) if name == "convert" else migrations
            logged, log = _logged_reader(reader)
        except _Untransportable as e:
            _skip(test, f"{name}: untransportable {e}")
            return call(record, migrations, reader)
        CURRENT["depth"] += 1
        try:
            result = call(record, given, logged)
        except Exception as e:
            CURRENT["depth"] -= 1
            if not type(e).__module__.startswith("proto_db"):
                _skip(test, f"{name}: an exception not of proto_db, {type(e).__name__}")
                FOREIGN.append(f"{test['id']}: {name}: {type(e).__name__}: {e}")
            else:
                add(test, {"fn": name, "args": [intern(form), shared(given), intern(_reader_form(reader, log, given if name == "convert" else [given]))],
                           "refusal": refusal(e)})
            raise
        try:
            answer = answer_of(result, record)
            args = [intern(form), shared(given), intern(_reader_form(reader, log, given if name == "convert" else [given]))]
        except _Untransportable as e:
            _skip(test, f"{name}: untransportable {e}")
            return result
        finally:
            CURRENT["depth"] -= 1
        add(test, {"fn": name, "args": args, "answer": answer})
        return result
    wrapper.__wrapped_recorder__ = fn
    return wrapper


def _session_migration_items(session):
    """The migration items in force a session reads (its _migration_items), read outside the recording."""
    CURRENT["depth"] += 1
    try:
        return session._migration_items()
    finally:
        CURRENT["depth"] -= 1


def _session_model(session, model=None, qualifiers=None):
    """The composed catalog a session's _migrations reads (its verified catalog, or the one the caller gives), or the
    model of the view describe reads (with qualifiers), read outside the recording."""
    CURRENT["depth"] += 1
    try:
        if model is not None:
            return model
        return session._view(qualifiers)[0] if qualifiers else session._verified()
    finally:
        CURRENT["depth"] -= 1


if RECORDED_SET in ("migrations", "store"):
    import uuid  # noqa: E402
    from proto_db.semantic import migrations as migrations_module  # noqa: E402

    # An atom's oid is a random UUID (core/atom.py), and a query or an index reads relationship atoms in an order
    # their oids decide: the conversions a test makes would be recorded in another order in every run. The
    # migrations set draws every UUID from one counter instead (the SHA-256 of its number, so every digit varies as a
    # random UUID's do), never restarted: a segment's UUID names its atoms' pointers, which rc6's process-wide
    # statement cache (D104) keys by, so a UUID drawn twice in one run would read another test's statements. The tests
    # run in the order of TESTS, so the same calls are recorded in the same order in every run.
    def _uuid4():
        STATEMENT_IDS["uuids"] = STATEMENT_IDS.get("uuids", 0) + 1
        digest = hashlib.sha256(b"protoBaseST migration vectors %d" % STATEMENT_IDS["uuids"]).digest()
        return uuid.UUID(bytes=digest[:16], version=4)

    uuid.uuid4 = _uuid4

if RECORDED_SET == "migrations":
    MIGRATION_SPECS = [
        (statements_module, "stored_migrations", interned_answer, lambda root: [Root(root)], None),
        (migrations_module, "type_migrations", interned_answer,
         lambda model, items, type_name: [model, items, type_name], _items_second),
        (migrations_module, "subject_type", interned_answer, lambda entities, subject: [entities, subject], None),
        (migrations_module, "is_retired", interned_answer, lambda item: [item], None),
    ]
    for module, name, answer_of, args_of, normalize in MIGRATION_SPECS:
        ORIGINAL[name] = (getattr(module, name),
                          recorder(name, getattr(module, name), answer_of, args_of, normalize))
    ORIGINAL["convert"] = (migrations_module.convert, _reading_recorder(
        "convert", migrations_module.convert,
        lambda result, record: {"record": intern(typed_record(result)), "same": result is record}))
    ORIGINAL["applies"] = (migrations_module.applies, _reading_recorder(
        "applies", migrations_module.applies, lambda result, record: {"@value": intern(typed(result))}))
    patch_all()

    _original_migrations = SemanticSession._migrations

    def _session_migrations(session, type_name, model=None):
        """SemanticSession._migrations, recorded as session_migrations(migration items, composed catalog, type
        name): the migrations that convert a stored record of the type, over the items the session read."""
        if CURRENT["depth"] or CURRENT["test"] is None:
            return _original_migrations(session, type_name, model)
        test = CURRENT["test"]
        args = [_session_migration_items(session), _session_model(session, model), type_name]
        CURRENT["depth"] += 1
        try:
            result = _original_migrations(session, type_name, model)
        finally:
            CURRENT["depth"] -= 1
        try:
            add(test, {"fn": "session_migrations", "args": [shared(a) for a in args],
                       "answer": interned_answer(result)})
        except _Untransportable as e:
            _skip(test, f"session_migrations: untransportable {e}")
        return result

    SemanticSession._migrations = _session_migrations
    _original_describe = SemanticSession.describe

    def _session_describe(session, type_name, *, qualifiers=None):
        """SemanticSession.describe, its migrations key recorded as described_migrations(migration items, the
        view's composed catalog, type name): the list it holds, [] when describe leaves the key out."""
        if CURRENT["depth"] or CURRENT["test"] is None:
            return _original_describe(session, type_name, qualifiers=qualifiers)
        test = CURRENT["test"]
        CURRENT["depth"] += 1
        try:
            described = _original_describe(session, type_name, qualifiers=qualifiers)
        finally:
            CURRENT["depth"] -= 1
        args = [_session_migration_items(session), _session_model(session, qualifiers=qualifiers), type_name]
        try:
            add(test, {"fn": "described_migrations", "args": [shared(a) for a in args],
                       "answer": interned_answer(described.get("migrations", []))})
        except _Untransportable as e:
            _skip(test, f"described_migrations: untransportable {e}")
        return described

    SemanticSession.describe = _session_describe


# --- the store set (Task 11) ------------------------------------------------------------------------------------

if RECORDED_SET == "store":
    from proto_db.semantic import store as store_module  # noqa: E402
    from proto_db.semantic import rules as rules_module  # noqa: E402
    from proto_db.semantic.session import REPORTS_ROOT, WRITE_REPORTS_ROOT  # noqa: E402

    class Code:
        """verified_model's code: {"@code": [[module name, {"item": the index of module_contributions' answer}
        or {"refusal": {class, text}}], ...]} for each module of the stored catalog's module_set, in its order,
        read through the store module's module_contributions as the call would read it (a test may patch it)."""

        def __init__(self, registry, stored):
            self.items = []
            for name in ([] if stored is None else list(stored.get("module_set", ()))):
                try:
                    self.items.append([name, {"item": shared(store_module.module_contributions(registry, name))}])
                except _Untransportable:
                    raise
                except Exception as e:  # noqa: BLE001  (the replay signals it only if the rule asks this module)
                    self.items.append([name, {"refusal": refusal(e)}])

    def _store_shared(value):
        if isinstance(value, Code):
            return intern({"@code": value.items})
        return shared(value)

    def _at_depth(fn):
        CURRENT["depth"] += 1
        try:
            return fn()
        finally:
            CURRENT["depth"] -= 1

    def _store_recorder(name, fn, args_of, answer_of, verifies=False):
        """The recording wrapper of fn: args_of(*args, **kwargs) gives the arguments recorded (read outside the
        recording, before the call; None: the call is not recorded, its inputs being refused, which another
        recorded call holds), answer_of(result, *args) the answer. With verifies (a session call that reads the
        verified catalog), the session's catalog is verified first as an outermost call, so verified_model is
        recorded with its answer or refusal (the session keeps the model it answers, never a refusal)."""
        def wrapper(*args, **kwargs):
            if CURRENT["depth"] or CURRENT["test"] is None:
                return fn(*args, **kwargs)
            test = CURRENT["test"]
            if verifies:
                _verified_or_none(args[0])
            try:
                arguments = _at_depth(lambda: args_of(*args, **kwargs))
                recorded = None if arguments is None else [_store_shared(a) for a in arguments]
            except _Untransportable as e:
                _skip(test, f"{name}: untransportable {e}")
                recorded = None
            CURRENT["depth"] += 1
            try:
                result = fn(*args, **kwargs)
            except Exception as e:
                CURRENT["depth"] -= 1
                if not type(e).__module__.startswith("proto_db"):
                    _skip(test, f"{name}: an exception not of proto_db, {type(e).__name__}")
                    FOREIGN.append(f"{test['id']}: {name}: {type(e).__name__}: {e}")
                elif recorded is not None:
                    add(test, {"fn": name, "args": recorded, "refusal": refusal(e)})
                raise
            try:
                if recorded is not None:
                    add(test, {"fn": name, "args": recorded, "answer": answer_of(result, *args, **kwargs)})
            except _Untransportable as e:
                _skip(test, f"{name}: untransportable {e}")
            finally:
                CURRENT["depth"] -= 1
            return result
        wrapper.__wrapped_recorder__ = fn
        return wrapper

    def _verified_or_none(session, qualifiers=None):
        """The model a session call reads (its verified catalog, or its view's with qualifiers), or None when the
        session refuses it (the verified_model call that refuses is recorded)."""
        try:
            return session._view(qualifiers)[0] if qualifiers else session._verified()
        except Exception as e:  # noqa: BLE001
            if type(e).__module__.startswith("proto_db"):
                return None
            raise

    def _session_inputs(session, qualifiers=None):
        """What a session's describe reads besides its arguments: [verified catalog, statement items (stored and
        its transaction's own), migration items in force, reports, write_reports], or None when the catalog is
        refused. reports and write_reports are their answers: the session reads them on every describe."""
        model = _verified_or_none(session)
        if model is None:
            return None
        stored, own = session._statement_items()
        try:
            reports = session.reports(), session.write_reports()
        except Exception as e:  # noqa: BLE001  (a corrupt report root: the reports call that refuses is recorded)
            if type(e).__module__.startswith("proto_db"):
                return None
            raise
        return [model, stored + own, session._migration_items(), *reports]

    def _verified_answer(result, stored, registry, listed, **kwargs):
        """null: verified_model answers the stored model (or the equal one it memoized for the same records)."""
        if result is not stored and typed_text(result) != typed_text(stored):
            raise _Untransportable("verified_model answered another model than the stored one")
        return None

    ORIGINAL["verified_model"] = (store_module.verified_model, _store_recorder(
        "verified_model", store_module.verified_model,
        lambda stored, registry, listed, *, key=None, statements=None: [
            stored, tuple(listed), list(statements or ()), Code(registry, stored)],
        _verified_answer))
    ORIGINAL["effective_level"] = (rules_module.effective_level, _store_recorder(
        "effective_level", rules_module.effective_level, lambda constraint: [constraint],
        lambda result, *a: {"@value": intern(typed(result))}))
    ORIGINAL["rule_name"] = (rules_module.rule_name, _store_recorder(
        "rule_name", rules_module.rule_name, lambda type_name, constraint: [type_name, constraint],
        lambda result, *a: {"@value": intern(typed(result))}))
    for _name, _root in (("reports", REPORTS_ROOT), ("write_reports", WRITE_REPORTS_ROOT)):
        setattr(SemanticSession, _name, _store_recorder(
            _name, getattr(SemanticSession, _name),
            lambda session, _root=_root: [Root(session._version_root(_root))],
            lambda result, *a: {"@value": intern(typed(result))}))

    def _describe_args(session, type_name, *, qualifiers=None):
        inputs = _session_inputs(session)
        return None if inputs is None else [*inputs, type_name, qualifiers]

    SemanticSession.describe = _store_recorder(
        "session_describe", SemanticSession.describe, _describe_args,
        lambda result, *a, **k: {"@value": intern(typed(result))}, verifies=True)

    def _list_args(session, filter=None):
        if filter is not None and not isinstance(filter, str):
            return [None, filter]            # refused before the catalog is read
        model = _verified_or_none(session)
        return None if model is None else [model, filter]

    SemanticSession.list_entities = _store_recorder(
        "list_entities", SemanticSession.list_entities, _list_args,
        lambda result, *a, **k: {"@value": intern(typed(result))}, verifies=True)

    def _queries_args(session, type_name):
        model = _verified_or_none(session)
        if model is None:
            return None
        stored, own = session._statement_items()
        return [model, stored + own, type_name]

    from proto_db.catalog import atoms as atoms_module  # noqa: E402

    def _catalog_value_args(value):
        """Only a value of the wrong type is recorded (a catalog record would be the whole catalog's records; every
        stored catalog the tests read reaches verified_model, which is recorded)."""
        from proto_db.catalog.atoms import SemanticCatalog
        return None if value is None or isinstance(value, SemanticCatalog) else [Root(value)]

    ORIGINAL["semantic_catalog_value"] = (atoms_module.semantic_catalog_value, _store_recorder(
        "semantic_catalog_value", atoms_module.semantic_catalog_value, _catalog_value_args,
        lambda result, *a: None))
    SemanticSession.verified_queries = _store_recorder(
        "session_verified_queries", SemanticSession.verified_queries, _queries_args,
        lambda result, *a, **k: {"@value": intern(typed(result))}, verifies=True)
    patch_all()

    import subprocess  # noqa: E402

    def _run_in_child(args, cwd=None, capture_output=False, text=False, timeout=None, env=None, check=False, **_):
        """subprocess.run of 'python [-X ...] -c CODE ARGS...', the store set's stand-in for a test's child process
        (a reopen with an edited module file, which only a new process can declare): the same child runs this
        recorder in its child mode (--child), which records the calls CODE makes into the store set's functions,
        as a test's, and writes them to a file; they are added to the running test's calls here. The child's
        PYTHONPATH is the test's followed by this process's (where proto_db is)."""
        at = args.index("-c")
        out = os.path.join(CURRENT["tmp"], "child-%d.json" % len(os.listdir(CURRENT["tmp"])))
        child = [args[0], *args[1:at], os.path.abspath(__file__), out, "-", "-", "store", "--child", *args[at + 1:]]
        environment = dict(os.environ if env is None else env)
        environment["PYTHONPATH"] = os.pathsep.join(
            p for p in (environment.get("PYTHONPATH"), os.environ.get("PYTHONPATH")) if p)
        environment["PBST_RECORD_TMP"] = CURRENT["tmp"]
        environment["PBST_RECORD_IDS"] = json.dumps(STATEMENT_IDS)     # the child numbers on from here
        CHILD_ALLOWED[0] = True
        try:
            done = subprocess.run(child, cwd=cwd, capture_output=capture_output, text=text, timeout=timeout,
                                  env=environment)
        finally:
            CHILD_ALLOWED[0] = False
        test = CURRENT["test"]
        if os.path.exists(out):
            with open(out, encoding="utf-8") as f:
                recorded = json.load(f)
            values = recorded["values"]

            def index(i):
                form = values[i]
                if isinstance(form, dict) and "@code" in form:
                    form = {"@code": [[name, {"item": index(entry["item"])} if "item" in entry else entry]
                                      for name, entry in form["@code"]]}
                return intern(form)
            for call in recorded["calls"]:
                moved = {"fn": call["fn"], "args": [index(i) for i in call["args"]]}
                if "refusal" in call:
                    moved["refusal"] = call["refusal"]
                else:
                    answer = call["answer"]
                    moved["answer"] = {"@value": index(answer["@value"])} if isinstance(answer, dict) else answer
                add(test, moved)
            for reason, n in recorded["skipped"].items():
                test["skipped"][reason] = test["skipped"].get(reason, 0) + n
            FOREIGN.extend(recorded["foreign"])
            STATEMENT_IDS.update(recorded["ids"])
        else:
            _skip(test, "a child process wrote no record")
        if check and done.returncode:
            raise subprocess.CalledProcessError(done.returncode, args, done.stdout, done.stderr)
        return done

    IN_CHILD = types.SimpleNamespace(**{k: v for k, v in vars(subprocess).items() if not k.startswith("__")})
    IN_CHILD.run = _run_in_child

    # Every other way a test could start a process fails the recording (a child whose calls would go unrecorded):
    # a Popen however it was imported ('from subprocess import run', Popen, os.popen), os.system, os.fork (the
    # fork start method of multiprocessing), os.posix_spawn and _posixsubprocess.fork_exec (multiprocessing's
    # spawn and forkserver). Only _run_in_child's own run is let through. UNRECORDED_CHILDREN fails the fetch even
    # when a test swallows the error.
    CHILD_ALLOWED = [False]
    UNRECORDED_CHILDREN = []

    class _UnrecordedChild(BaseException):
        """A test started a process the store set cannot record (BaseException: an 'except Exception' in a test
        does not swallow it)."""

    def _guarded(name, fn):
        def guard(*args, **kwargs):
            if not CHILD_ALLOWED[0]:
                where = CURRENT["test"]["id"] if CURRENT.get("test") else "?"
                UNRECORDED_CHILDREN.append(f"{where}: {name}")
                raise _UnrecordedChild(f"{name}: a child process the store set cannot record (decision P3-17)")
            return fn(*args, **kwargs)
        return guard

    import _posixsubprocess  # noqa: E402
    subprocess.Popen._execute_child = _guarded("subprocess.Popen", subprocess.Popen._execute_child)
    for _name in ("system", "fork", "forkpty", "posix_spawn", "posix_spawnp"):
        if hasattr(os, _name):
            setattr(os, _name, _guarded("os." + _name, getattr(os, _name)))
    _posixsubprocess.fork_exec = _guarded("_posixsubprocess.fork_exec", _posixsubprocess.fork_exec)

    if CHILD:
        # The child mode: run CODE with sys.argv ['-c', ARGS...] as a test's body, then write what it recorded to
        # OUT (ROOT's place): its calls, the values they index, the skipped counts and the exceptions not of
        # proto_db. Its exit status is CODE's.
        child_test = {"id": "child", "calls": [], "skipped": {}, "raises": []}
        CURRENT["test"], CURRENT["tmp"] = child_test, os.environ.get("PBST_RECORD_TMP")
        STATEMENT_IDS.update(json.loads(os.environ.get("PBST_RECORD_IDS", "{}")))
        code = sys.argv[6]
        sys.argv = ["-c", *sys.argv[7:]]
        status = 0
        try:
            exec(compile(code, "<child>", "exec"), {"__name__": "__main__"})
        except SystemExit as e:
            status = e.code if isinstance(e.code, int) else (0 if e.code is None else 1)
        finally:
            CURRENT["test"] = None
            with open(ROOT, "w", encoding="utf-8") as f:
                json.dump({"calls": [CALLS[i] for i in child_test["calls"]], "values": VALUES,
                           "skipped": child_test["skipped"], "foreign": FOREIGN, "ids": STATEMENT_IDS}, f)
        sys.exit(status)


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
            CURRENT["test"], CURRENT["tmp"] = test, tmp
            try:
                fn(**arguments)
            finally:
                CURRENT["test"], CURRENT["tmp"] = None, None


tests = []
for line in open(TESTS, encoding="utf-8"):
    line = line.strip()
    if not line:
        continue
    path, function = line.split("::")
    if path.startswith("interop/"):
        # A case of protoBaseST's own, in rc6's test style, beside this recorder (rc6_compose_cases.py): a
        # behaviour no rc6 test reaches whose answer is still rc6's.
        spec = importlib.util.spec_from_file_location("rc6_cases_" + function, os.path.join(HERE, path[8:]))
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
    else:
        module = importlib.import_module("tests." + path[:-3].replace("/", "."))
    patch_all()
    if RECORDED_SET == "store" and getattr(module, "subprocess", None) is not None:
        module.subprocess = IN_CHILD
    STATEMENT_IDS["next"] = 0
    STATEMENT_IDS["cells"] = 0
    test = {"id": line, "calls": [], "skipped": {}, "raises": []}
    try:
        run(getattr(module, function), module, test)
        test["outcome"] = "passed"
    except _Skipped as e:
        test["outcome"] = f"skipped: {e}"
    except BaseException as e:  # noqa: BLE001  (the failure is recorded, and fails the fetch)
        test["outcome"] = f"failed: {type(e).__name__}: {e}"
    tests.append(test)

def _lines(name, items, last=False):
    """One JSON member of the output: a list written one item per line."""
    body = ",\n".join(json.dumps(item, ensure_ascii=False) for item in items)
    return f'"{name}": [\n{body}\n]' + ("" if last else ",\n")


# Written without sort_keys: every dict here is built in a fixed order, and a dict of an answer is an "@map" of
# pairs in rc6's order. One test, call or value per line.
with open(os.path.join(OUTDIR, "cases.json"), "w", encoding="utf-8") as f:
    f.write("{\n" + _lines("tests", tests) + _lines("calls", CALLS) + _lines("values", VALUES, last=True) + "\n}\n")
failed = [t["id"] + " " + t["outcome"] for t in tests if t["outcome"] != "passed"]
print(f"{len(tests)} tests, {len(CALLS)} calls, {len(failed)} not passed, {len(FOREIGN)} exceptions not of proto_db")
for line in failed + FOREIGN:
    print(line)
if RECORDED_SET == "store" and UNRECORDED_CHILDREN:
    print("child processes the store set cannot record (decision P3-17):")
    for line in UNRECORDED_CHILDREN:
        print(line)
    sys.exit(1)
if FOREIGN:
    sys.exit(1)
