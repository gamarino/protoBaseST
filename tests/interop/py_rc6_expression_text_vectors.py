"""proto_db v2.0.0rc6's answers about expression texts and trees: the expression text vectors of phase 2.

Usage: python py_rc6_expression_text_vectors.py OUTDIR    (the rc6 venv: PY_RC6, PYTHONPATH_RC6)

Writes OUTDIR/cases.json, a JSON list of cases, and nothing else (tests/conformance/fetch_expression_text_vectors.sh
writes the SHA-256 beside it). The sources at the tag are read from the protoBase checkout (PROTOBASE_REPO,
default ../ProtoBase beside this repository) with ``git show v2.0.0rc6:<path>``; nothing is evaluated, since
evaluation is phase 3. The cases are:

- **the corpus**: every expression text of the corpus modules and fixtures (``examples/tutorial/erp_*.py``,
  ``docs/kit/semantic/acme_*.py``, ``tests/conformance/catalog_fixture.py``), found with Python's ``ast`` over the
  sources at the tag: the first argument of a call of ``Computed`` or ``Invariant``, the keyword ``where=`` of
  ``Aggregate`` and ``requires=`` of ``intent``, when it is a str literal. The source is ``<path>:<line>``;
- **the parse tests** of ``tests/unit/test_semantic_expressions.py`` (``test_parse_the_briefs_texts``,
  ``test_parse_refuses_in_and_calls``, ``test_parse_takes_ascii_digits_only``, ``test_parse_depth_limit``,
  ``test_parse_divides_with_the_precedence_of_times``): their texts, copied below; each literal one is checked
  to be a str constant of its test function at the tag (a text the test builds, such as ``"(" * n + ...``, is
  built here the same way). The source is ``<rc6 test file>::<function>``;
- **the static checks** of that file that need no evaluation: the trees ``check_ast`` and ``dependencies`` are
  called with (copied below; every str a copied tree holds must be one its function, an assignment it names or a
  helper writes at the tag, so a drifted copy fails the recording), the source as above;
- **protoBaseST's own cases** (source ``protobasest:<topic>``, no ``::``): texts that pin what protoBaseST had
  to reproduce beyond the tests, a ``-`` before a decimal (Python's unary minus rounds to the default
  context's 28 digits, half even, exact ties included, and makes a zero positive), refusals that quote a
  number or string literal with ``repr``, and the Unicode classes of the tokenizer (``str.isalpha``,
  ``isalnum``, ``isspace``, ``isidentifier``, ``repr``'s escapes; src/protobase/unicodeclasses.st).

A case is::

    {"id": str, "source": str,
     "text": str or null,                    a text parsed with parse(text); null for a tree checked as given
     "tree": description,                    the tree parse answers, or the tree given; absent when parse refuses
     "error": {"class", "text"},             parse's refusal; absent when it answers
     "check": null or {"class", "text"},     check_ast(tree): null when it passes
     "check_in_query": null or {...},        check_ast(tree, in_query=True)
     "dependencies": [str...] or null,       dependencies(tree), sorted; null when check_in_query refuses
     "invariant_name": str or null}          descriptors.invariant_name(tree); null without a tree

Values are in ``PBNotation``'s JSON form (``proto_db.tools.notation.describe``). An error's ``class`` is the
first of ProtoValidationError, ProtoNotSupportedError the raised class derives from. The output is
deterministic: two runs write the same bytes.
"""
from __future__ import annotations

import ast
import json
import os
import subprocess
import sys
from decimal import Decimal

sys.dont_write_bytecode = True

from proto_db.semantic.descriptors import invariant_name  # noqa: E402
from proto_db.semantic.expressions import MAX_EXPRESSION_DEPTH, check_ast, dependencies, parse  # noqa: E402
from proto_db.tools.notation import describe  # noqa: E402

REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
PB = os.environ.get("PROTOBASE_REPO") or os.path.join(os.path.dirname(REPO), "ProtoBase")
TAG = "v2.0.0rc6"
TESTS = "tests/unit/test_semantic_expressions.py"
ERROR_CLASSES = ("ProtoValidationError", "ProtoNotSupportedError")
CORPUS_PATTERNS = (("examples/tutorial/", "erp_"), ("docs/kit/semantic/", "acme_"),
                   ("tests/conformance/", "catalog_fixture"))
N = MAX_EXPRESSION_DEPTH


def git(*args) -> str:
    return subprocess.run(["git", "-C", PB, *args], check=True, capture_output=True, text=True).stdout


def error_class(error) -> str:
    for cls in type(error).__mro__:
        if cls.__name__ in ERROR_CLASSES:
            return cls.__name__
    raise AssertionError("unexpected error class %s: %s" % (type(error).__name__, error))


def refusal(call):
    try:
        call()
    except Exception as error:             # noqa: BLE001 -- every refusal is recorded, by class
        return {"class": error_class(error), "text": str(error)}
    return None


def answers(ident, source, text=None, tree=None) -> dict:
    case = {"id": ident, "source": source, "text": text}
    if text is not None:
        try:
            tree = parse(text)
        except Exception as error:         # noqa: BLE001
            case["error"] = {"class": error_class(error), "text": str(error)}
            case.update({"check": None, "check_in_query": None, "dependencies": None, "invariant_name": None})
            return case
    case["tree"] = describe(tree)
    case["check"] = refusal(lambda: check_ast(tree))
    case["check_in_query"] = refusal(lambda: check_ast(tree, in_query=True))
    case["dependencies"] = None if case["check_in_query"] else sorted(dependencies(tree))
    case["invariant_name"] = invariant_name(tree)
    return case


# -- the corpus -----------------------------------------------------------------------------------------------

def _callee(node) -> str | None:
    if isinstance(node, ast.Name):
        return node.id
    if isinstance(node, ast.Attribute):
        return node.attr
    return None


def corpus_texts():
    """(path, line, text) of every expression text of the corpus modules, in path then source order."""
    paths = [p for p in git("ls-tree", "-r", "--name-only", TAG).splitlines()
             if p.endswith(".py") and any(p.startswith(d) and os.path.basename(p).startswith(stem)
                                          for d, stem in CORPUS_PATTERNS) and p.count("/") == d_depth(p)]
    found = []
    for path in sorted(paths):
        tree = ast.parse(git("show", "%s:%s" % (TAG, path)), filename=path)
        for node in ast.walk(tree):
            if not isinstance(node, ast.Call):
                continue
            name = _callee(node.func)
            values = []
            if name in ("Computed", "Invariant") and node.args:
                values.append(node.args[0])
            for keyword in node.keywords:
                if (name, keyword.arg) in (("Aggregate", "where"), ("intent", "requires")):
                    values.append(keyword.value)
            for value in values:
                if isinstance(value, ast.Constant) and isinstance(value.value, str):
                    found.append((path, value.lineno, value.col_offset, value.value))
    found.sort()
    return [(path, line, text) for path, line, _, text in found]


def d_depth(path: str) -> int:
    """The directory depth a corpus file has (files directly in the listed directories only)."""
    for directory, _ in CORPUS_PATTERNS:
        if path.startswith(directory):
            return directory.count("/")
    return -1


# -- the tests ------------------------------------------------------------------------------------------------

def attr(*names):
    return ["attr", *names]


def const(value):
    return ["const", value]


def nested(op: str, depth: int) -> list:
    """test_semantic_expressions.py's _nested."""
    tree = attr("flag")
    for _ in range(depth - 1):
        tree = [op, tree] if op == "not" else [op, tree, const(True)]
    return tree


#: (function, [text...], literal): the parse tests' texts; literal ones are checked against the test source.
PARSE_TESTS = (
    ("test_parse_the_briefs_texts", [
        "committed <= credit_limit", "state == 'open'", "quantity * price", "state != 'cancelled'",
        "order.date >= 2", "a + b * c - 1.50", "(a + b) * -2", "not a < 1 and b or c == \"x\"", "a and b and c",
        "'it\\'s'", "not a < 1 and b or c == 'x'"], True),
    ("test_parse_refuses_in_and_calls", [
        "state in ('open','confirmed')", "sum(lines)", "a // b", "a < b < c", "1.5e3", "a ** 2", "x == None",
        "a is b", "a == ", "'open", "a.", "1_000", "a b", "lambda: 1", "a[0]", "", ".5", "-a"], True),
    ("test_parse_takes_ascii_digits_only", ["x == \u0663", "\u00b2", "1\u0663"], True),
    ("test_parse_divides_with_the_precedence_of_times", [
        "a / b", "a + b / c * d", "a - b / c", "a in b", "is_missing(a)"], True),
    ("test_parse_depth_limit", [
        "(" * N + "a" + ")" * N, "not " * (N - 1) + "a", " + ".join(["i"] * N),
        "(" * (N + 1) + "a" + ")" * (N + 1), "not " * N + "a", " + ".join(["i"] * (N + 2))], False),
)

#: (function, [tree...]): the trees the static checks are called with (check_ast, dependencies).
CHECK_TESTS = (
    ("test_float_is_refused_and_unknown_division_like_operators_are_invalid", [
        ["//", attr("i"), const(2)], ["%", attr("i"), const(2)]]),
    ("test_root_and_cell_only_in_queries", [
        ["count", ["via", ["root", "orders"], "lines"]],
        ["count", ["via", ["cell", "acme.Customer#" + "0" * 32], "lines"]],
        ["count", ["via", ["self"], "lines"]]]),
    ("test_reserved_operators_are_not_supported_and_unknown_ones_invalid", [
        ["exists", attr("x")], ["all", attr("x")], ["reach", attr("x")],
        ["frobnicate", 1], [], "attr", ["attr"], ["attr", ""], ["+", const(1)], ["not", 1, 2], ["sum", "lines"],
        ["count"], ["via", ["self"]], ["via", ["here"], "x"], ("const", 1), ["const", 1, 2], ["and"]]),
    ("test_dependencies_of_sum_over_a_role", [
        ["sum", "lines", attr("amount")], ["<=", attr("committed"), attr("credit_limit")],
        ["count", ["via", ["self"], "orders", "lines"], ["==", attr("x"), const(1)]],
        ["count", ["via", ["root", "orders"], "lines"]], ["*", attr("quantity"), attr("product", "price")]]),
    ("test_root_origin_is_deduplicated_and_a_bare_root_is_an_expression", [
        ["count", ["root", "orders"]], ["cell", "x"]]),
    ("test_expression_depth_limit", [
        nested(op, depth) for op in ("not", "and", "or") for depth in (N, N + 1)]),
    ("test_sum_of_terms_depth_limit", [
        ["sum", "lines", nested("not", N - 1)], ["sum", "lines", nested("not", N)]]),
    ("test_min_max_avg_arity_and_dependencies", [
        tree for op in ("min", "max", "avg") for tree in (
            [op, "lines", attr("price")], [op, "lines", attr("price"), const(True)], [op, "lines"],
            [op, "lines", attr("price"), const(True), const(True)])] + [
        ["in", attr("a"), attr("b")], ["is_missing", attr("a")], ["/", attr("a"), attr("b")]]),
    ("test_is_unknown_and_has_no_value_take_one_operand_and_read_its_names", [
        tree for op in ("is_unknown", "has_no_value") for tree in ([op], [op, attr("a"), attr("b")], [op, attr("a")])]),
    ("test_each_operator", [
        const(5), attr("s"), attr("nope"), ["+", attr("i"), attr("j")], ["-", attr("j"), attr("i")],
        ["*", attr("i"), attr("j")], ["==", attr("s"), const("open")], ["!=", attr("s"), const("open")],
        ["<", attr("j"), attr("i")], ["<=", attr("i"), const(7)], [">", attr("j"), attr("i")],
        [">=", attr("d"), const(Decimal("1.5"))], ["and", attr("flag"), ["<", attr("j"), attr("i")]],
        ["or", attr("b"), ["==", attr("i"), const(8)]], ["not", attr("b")], ["==", attr("nil"), const(None)]]),
)

#: protoBaseST's own texts (topic, [text...]).
OWN = (
    ("negation", [
        "-0.0", "-0", "-1.50", "-1.2345678901234567890123456789012", "-99999999999999999999999999999.5",
        "-0.00000001", "1.2345678901234567890123456789012", "- 2", "-(2)", "--2", "a--2", "x == -0.000",
        "-123456789012345678901234567890", "-0.000000000000000000000000000000000000000000000005",
        "-9999999999999999999999999999.95", "-1.00000000000000000000000000005", "-2.50000000000000000000000000005",
        "-1.000000000000000000000000000050", "0.000001", "0.0000001", "100000000000000000000.0",
        # exact ties at the 28th digit: half even rounds down to an even digit, up from an odd one
        "-1.0000000000000000000000000005", "-1.0000000000000000000000000015", "-2.0000000000000000000000000025",
        "-9.9999999999999999999999999995", "-1.00000000000000000000000000050", "-3.00000000000000000000000000350"]),
    ("unicode", [
        "caf\u00e9 == 1", "\u03c0 * r", "a\u00b2", "\u00b2a", "x\u3000== 1", "x\u00a0== 1", "\u0663", "a\u0663 > 1",
        "\u2160 + 1", "\u00aa == 1", "a == '\u200b'", "a \u200b", "a == '\u00e9\U0001F600'", "\U0001F600",
        "_ == 1", "\u2118x", "a\u00b7b", "\u1885", "x\x1c== 1", "x\x0b== 1", "a == '\\n'", "a == 'tab\there'",
        "a\u0300 == 1", "\u0300a", "\u00b5 + \u00ba", "a.\u03c0", "\u0130 == 1"]),
    ("tokens", [
        "a == b == c", "a <= b != c", "not not a", "a and not b", "a == not b", "not (a or b) and c",
        "(a and b) and c", "a and (b and c)", "a or b and c or d", "(a)", "((a + b))", "a.b.c == 'x'",
        "a.not", "a.1", "1.", "1.a", "1.5.6", "0012", "007.50", "'a\\\\b'", "\"a\\\"b\"", "'a\\x'", "'a\\",
        "a ! b", "a = b", "a % b", "a @ b", "None", "True", "a if b else c", "a +", "(a", "a)", "()",
        "(a + b", "a + (b * (c - d)", "-", "- a", "2 - -2", "2 * -0.5", "\"\"", "''", "a < 'b' + 'c'",
        "x and", "and x", "a.b(", "f()", "a.b.c(1)", "not", "a not b", "a <> b", "a\tor\nb", "class", "a.class",
        # "found <literal>": the token quoted with Python's repr (an int, a Decimal, a str in either quote)
        "a 2", "a 1.50", "a 0.0000001", "a 123456789012345678901234567890", "a 'x'", "a \"it's\"",
        "(a 2.5", "a 'tab\there'"]),
)


#: The strings a CHECK_TESTS tree may hold that the test function does not write itself: the helpers'
#: (attr, const, and _nested's "flag").
HELPER_STRS = {"attr", "const", "flag"}


def scope_strs(source: str, function: str) -> set:
    """The str constants of the test function and of the module-level assignments it names (test_each_operator
    reads OPERATORS), decorators included."""
    tree = ast.parse(source)
    found = literal_strs(source, function)
    node = next(n for n in ast.walk(tree) if isinstance(n, ast.FunctionDef) and n.name == function)
    named = {n.id for n in ast.walk(node) if isinstance(n, ast.Name)}
    for top in tree.body:
        if isinstance(top, ast.Assign) and any(isinstance(t, ast.Name) and t.id in named for t in top.targets):
            found |= {n.value for n in ast.walk(top) if isinstance(n, ast.Constant) and isinstance(n.value, str)}
    return found


def tree_strs(value):
    if isinstance(value, str):
        yield value
    elif isinstance(value, (list, tuple)):
        for item in value:
            yield from tree_strs(item)


def literal_strs(source: str, function: str) -> set:
    tree = ast.parse(source)
    for node in ast.walk(tree):
        if isinstance(node, ast.FunctionDef) and node.name == function:
            return {n.value for n in ast.walk(node) if isinstance(n, ast.Constant) and isinstance(n.value, str)}
    raise AssertionError("%s has no function %s at %s" % (TESTS, function, TAG))


def main(outdir: str) -> int:
    os.makedirs(outdir, exist_ok=True)
    cases = []
    for path, line, text in corpus_texts():
        source = "%s:%d" % (path, line)
        cases.append(answers("%s#%d" % (source, sum(1 for c in cases if c["source"] == source)), source, text=text))
    tests_source = git("show", "%s:%s" % (TAG, TESTS))
    for function, texts, literal in PARSE_TESTS:
        if literal:
            known = literal_strs(tests_source, function)
            missing = [t for t in texts if t not in known]
            assert not missing, "%s::%s has no str constant %r" % (TESTS, function, missing)
        for n, text in enumerate(texts):
            cases.append(answers("%s#%d" % (function, n), "%s::%s" % (TESTS, function), text=text))
    for function, trees in CHECK_TESTS:
        # The trees are copied by hand: every str they hold must be one the function (or an assignment it
        # names, or a helper) writes, or extend one it writes ("acme.Customer#" + "0" * 32), so a copy that
        # drifts from the tag fails the recording.
        known = scope_strs(tests_source, function) | HELPER_STRS
        strays = sorted({t for tree in trees for t in tree_strs(tree)
                         if t not in known and not any(len(k) >= 4 and t.startswith(k) for k in known)})
        assert not strays, "%s::%s writes no str %r" % (TESTS, function, strays)
        for n, tree in enumerate(trees):
            cases.append(answers("%s#check%d" % (function, n), "%s::%s" % (TESTS, function), tree=tree))
    for topic, texts in OWN:
        for n, text in enumerate(texts):
            cases.append(answers("protobasest:%s#%d" % (topic, n), "protobasest:%s" % topic, text=text))
    ids = [case["id"] for case in cases]
    assert len(ids) == len(set(ids)), "two cases of one id"
    with open(os.path.join(outdir, "cases.json"), "w", encoding="utf-8") as out:
        # One case per line: the deep trees of the depth tests would indent a pretty-printed file by hundreds
        # of columns per line.
        out.write("[\n" + ",\n".join(json.dumps(case, ensure_ascii=True) for case in cases) + "\n]\n")
    print("expression text vectors: %d cases" % len(cases))
    return 0


if __name__ == "__main__":
    if len(sys.argv) != 2:
        print(__doc__.splitlines()[2], file=sys.stderr)
        sys.exit(2)
    sys.exit(main(sys.argv[1]))
