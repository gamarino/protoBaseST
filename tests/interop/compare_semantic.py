"""The one strict comparator of the semantic layer (plan phase 3, Task 2b; Review Focus 4).

Usage: python3 -I compare_semantic.py EXPECTED ACTUAL --strict [--keys k1,k2] [--call KIND | --calls FILE]
                                     [--refusal-texts TSV] [--labels FILE] [--allow-empty] [--map-ids]

EXPECTED and ACTUAL each hold a sequence of JSON values (one per line, or any JSON whitespace between them):
EXPECTED what proto_db v2.0.0rc6 answered (tests/interop/py_rc6_semantic_record.py's forms), ACTUAL what
protoBaseST answered (written through PBSemanticJson). Entry i of one is compared with entry i of the other, and
the two must hold as many entries, and at least one unless ``--allow-empty`` is given (two empty files never pass
vacuously). ``--strict`` is required: there is no other mode.

**An entry** is either an outcome, an object holding ``answer`` or ``refusal`` (with ``members``, as a record of
answers.jsonl keeps them), or a bare value (an answer itself). The comparison is of decoded data and is strict:

- objects have the same keys: a key missing from ACTUAL fails, and so does an extra one (``null`` is a value, not
  an absent key); a duplicate key in either file fails, it is never dropped;
- values have the same JSON type: ``1`` is not ``1.0``, ``true`` is not ``1``; floats are equal when their
  ``repr`` is (so ``-0.0`` is not ``0.0``); nothing is rounded or normalised;
- arrays have the same length and the same order: rows are never sorted;
- ``explain`` and ``terms``, keys of the answer object of a ``query`` call (an outcome's ``answer``, or a bare
  value), are checked for presence only: the handoff (docs/kit/semantic/protoBaseST-handoff.md, "The step-6
  queries", at v2.0.0rc6) has them as Python's own output, neither written nor compared (plan, Not-confirmed item
  4); in rc6 only a query answer carries them (entities.py:2443, operations.py:1819). An entry is a query's when
  ``--call query`` is given, or when its line of ``--calls FILE`` (one call kind per EXPECTED entry) says
  ``query``. Nowhere else is a key exempt: without either option, ``explain`` and ``terms`` are compared as any key;
- a refusal is ``{"class", "text"}`` on both sides (no other key). Its class is compared through the error map:
  the rc6 class must be the counterpart of protoBaseST's class, as src/protobase/errors.st's class comments name
  it ("Counterpart of ProtoBase ProtoValidationError" for PBValidationError). The map is one-to-one (decision
  P3-5): an rc6 class with no counterpart fails, and so does a protoBaseST class with none or with two. Its text is compared exactly, unless the refusal-text file has a row for the rc6 text (plan,
  Not-confirmed item 5): then protoBaseST's text must be that row's text.

``--keys k1,k2`` limits the comparison to those keys of the answer object (a layer task compares only what its layer
produces); it stays strict on them: a named key missing from either side fails, and each is compared as above.
A refusal is still compared whole.

**The refusal-text file** (``--refusal-texts``; default ``rc6_refusal_texts.tsv`` beside this script, created by
Task 11 (pre-flight F23)). While the file does not exist, refusal texts are compared exactly, with no mapping. It is
tab-separated, ``#`` lines and empty lines ignored, its first line the header
``rc6_text<TAB>protobasest_text<TAB>ruling``, then one row per rc6 text that protoBaseST words differently:

- ``rc6_text``: the text rc6 gives; ``${1}`` to ``${9}``, each at most once, stand for any non-empty text on one
  line (a ref, a cell name, a type name). The row matches the whole rc6 text, never a part of it;
- ``protobasest_text``: the text protoBaseST must give, with every placeholder of ``rc6_text`` (each at most once):
  a placeholder there is the text its namesake matched, so whatever a placeholder matches is still compared. A
  text that drops a detail rc6 gives needs a row of its own with that detail literal;
- ``ruling``: the decision that allows the difference (``P0-1`` for existing API, or the ``P3-n`` row of the task
  that introduced the Smalltalk name).

These are errors of the file (exit 2), never a pass (decision P3-5): a row whose two texts are equal; a row without
a ruling; two rows with the same rc6 text; an rc6 placeholder the protoBaseST text lacks, or a protoBaseST
placeholder the rc6 text lacks; a placeholder given twice in one text; two placeholders side by side in the rc6
text (``${1}${2}``, which split the text ambiguously); an rc6 text with no literal text beside its placeholders
(``${1}``, which matches every text); and an rc6 text that two rows match.

**The id mapping** (``--map-ids``; plan phase 5, decision P5-3, accepted as G10, P5-22). A Python run and a
Smalltalk run of one write scenario draw their random ids independently: rc6's ids cannot be made those protoBaseST
draws (decision P5-25). With ``--map-ids`` each file is first rewritten on its own, the ids replaced by their order of
first appearance in that file, and the rewritten files are then compared strictly as above, so that an id of
EXPECTED must stand, everywhere, where the id of the same rank stands in ACTUAL (a bijection: two ids of one side
that the other has as one, or the reverse, are a difference). The ids are:

- a statement id, ``stmt#`` and 32 lowercase hexadecimal digits, anywhere in a string (key or value), becomes
  ``stmt#<n>``;
- a cell name, a type name, ``#`` and 32 lowercase hexadecimal digits, anywhere in a string, becomes
  ``<type name>#<n>`` (the type name is kept and compared);
- the value of a key ``ref`` (a version reference: its base64 names the database's origin and a segment) becomes
  ``<ref n>``, and the value of a key ``origin`` (a database's random origin, a string or ``{"bytes": text}``)
  becomes ``<origin n>``.

The ranks count each kind apart. Entries are walked in order and an object's members in the order of their keys
with the ids masked (keys that differ only by their ids in their file order). Nothing else is mapped: a commit
time, which P5-3 names, appears neither in the recorder's answers nor in the verifier's dump of the write scenarios
(measured in Task 2), so a datetime is data and is compared as it is. ``--map-ids`` is for two runs of one scenario;
the replay of one space never takes it (its ids are the same on both sides).

``--labels FILE`` holds one label per EXPECTED entry (one per line) that names it in the messages (the replay
driver gives the space, the source and the call of each record).

Prints ``DIFF entry N [label]: <path>: <what differs>`` for the first difference of each differing entry, the path
from ``$`` (``$.answer.rows[0].values.price``), then ``compare_semantic: N entries, D differ`` and exits 0 when
D is 0 and the counts match, 1 otherwise. Exit 2: a usage error, a file that is not JSON, or a malformed
refusal-text file or error map.
"""
from __future__ import annotations

import argparse
import json
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ERRORS_ST = os.path.join(HERE, "..", "..", "src", "protobase", "errors.st")
DEFAULT_TEXTS = os.path.join(HERE, "rc6_refusal_texts.tsv")
PRESENCE_ONLY = ("explain", "terms")
TEXTS_HEADER = ["rc6_text", "protobasest_text", "ruling"]
PLACEHOLDER = re.compile(r"\$\{([1-9])\}")
ADJACENT = re.compile(r"\$\{[1-9]\}\$\{[1-9]\}")
RULING = re.compile(r"^P\d+-\d+$")
IDENTIFIER = re.compile(r"^[A-Za-z_][A-Za-z0-9_]*$")


class InputError(Exception):
    """A usage or input error: the comparison cannot be made (exit 2)."""


class Difference(Exception):
    def __init__(self, path: str, message: str):
        super().__init__(f"{path}: {message}")


class DuplicateKey(Exception):
    pass


# -- reading -------------------------------------------------------------------------------------------------------

def _pairs(pairs):
    out = {}
    for key, value in pairs:
        if key in out:
            raise DuplicateKey(key)
        out[key] = value
    return out


def _constant(name):
    raise InputError(f"{name} is not JSON")


def load_entries(path: str, side: str) -> list:
    """The JSON values of ``path``, in order. A duplicate key is a difference, reported as entry N of ``side``."""
    try:
        with open(path, encoding="utf-8") as f:
            text = f.read()
    except OSError as e:
        raise InputError(f"{side}: {e}") from e
    decoder = json.JSONDecoder(object_pairs_hook=_pairs, parse_constant=_constant)
    entries, position = [], 0
    while True:
        while position < len(text) and text[position] in " \t\r\n":
            position += 1
        if position >= len(text):
            return entries
        try:
            value, position = decoder.raw_decode(text, position)
        except DuplicateKey as e:
            raise Difference(f"{side} entry {len(entries) + 1}", f"duplicate key {json.dumps(e.args[0])}") from e
        except json.JSONDecodeError as e:
            raise InputError(f"{side} is not a sequence of JSON values: {e}") from e
        entries.append(value)


def error_map(path: str = ERRORS_ST) -> dict:
    """rc6 class name -> protoBaseST class name, from the class comments of errors.st."""
    try:
        with open(path, encoding="utf-8") as f:
            source = f.read()
    except OSError as e:
        raise InputError(f"the error map: {e}") from e
    declared = re.findall(r"subclass: #(PB\w+)", source)
    counterparts = re.findall(r"^(PB\w+) comment: '.*Counterpart of (?:ProtoBase|proto_db) (\w+)\b[^']*'", source, re.M)
    mapping = {}
    for st_name, rc6_name in counterparts:
        if rc6_name in mapping:
            raise InputError(f"the error map: {rc6_name} is the counterpart of two classes")
        mapping[rc6_name] = st_name
    if sorted(declared) != sorted(mapping.values()):
        raise InputError("the error map: every class of src/protobase/errors.st must name its counterpart once")
    return mapping


class RefusalTexts:
    """The rows of the refusal-text file; none when the file does not exist."""

    def __init__(self, path: str):
        self.path = path
        self.rows = []                      # (pattern, rc6 text, protoBaseST text)
        if not os.path.exists(path):
            return
        seen = set()
        with open(path, encoding="utf-8") as f:
            lines = f.read().split("\n")
        header = None
        for number, line in enumerate(lines, 1):
            if not line or line.startswith("#"):
                continue
            fields = line.split("\t")
            if header is None:
                if fields != TEXTS_HEADER:
                    self._bad(number, f"the header must be {chr(9).join(TEXTS_HEADER)!r}")
                header = fields
                continue
            if len(fields) != 3:
                self._bad(number, "a row has three tab-separated fields")
            rc6, st, ruling = fields
            if not rc6 or not st:
                self._bad(number, "both texts are non-empty")
            if rc6 == st:
                self._bad(number, "the two texts are equal: a row is a text that differs")
            if not RULING.match(ruling):
                self._bad(number, f"the ruling must be a decision row such as P0-1 or P3-n, not {ruling!r}")
            if rc6 in seen:
                self._bad(number, "the rc6 text has two rows")
            seen.add(rc6)
            given, used = PLACEHOLDER.findall(rc6), PLACEHOLDER.findall(st)
            if len(given) != len(set(given)) or len(used) != len(set(used)):
                self._bad(number, "a placeholder appears twice in one text")
            if set(used) != set(given):
                self._bad(number, "the two texts must hold the same placeholders: whatever a placeholder matches "
                                  "is compared (a text that drops a detail needs a row of its own)")
            if ADJACENT.search(rc6):
                self._bad(number, "two placeholders side by side in the rc6 text split it ambiguously")
            pieces = PLACEHOLDER.split(rc6)
            if not "".join(pieces[0::2]).strip():
                self._bad(number, "the rc6 text has no literal text beside its placeholders: it would match "
                                  "every text")
            pattern = "".join(re.escape(piece) if i % 2 == 0 else f"(?P<p{piece}>[^\\n]+?)"
                              for i, piece in enumerate(pieces))
            self.rows.append((re.compile(r"\A" + pattern + r"\Z"), rc6, st))
        if header is None:
            self._bad(0, "the file has no header")

    def _bad(self, number: int, message: str):
        raise InputError(f"{os.path.basename(self.path)}:{number}: {message}")

    def expected(self, rc6_text: str) -> str:
        """The text protoBaseST must give for ``rc6_text``."""
        found = [(match, st) for pattern, _, st in self.rows for match in [pattern.fullmatch(rc6_text)] if match]
        if not found:
            return rc6_text
        if len(found) > 1:
            raise InputError(f"{os.path.basename(self.path)}: two rows match the rc6 text {rc6_text!r}")
        match, st = found[0]
        return PLACEHOLDER.sub(lambda m: match.group(f"p{m.group(1)}"), st)


# -- comparing -----------------------------------------------------------------------------------------------------

def _shown(value) -> str:
    text = json.dumps(value, ensure_ascii=False, sort_keys=True)
    if len(text) > 160:
        text = text[:157] + "..."
    kind = {bool: "boolean", int: "integer", float: "float", str: "string", list: "array", dict: "object",
            type(None): "null"}[type(value)]
    return f"{text} ({kind})"


def _member(path: str, key: str) -> str:
    return f"{path}.{key}" if IDENTIFIER.match(key) else f"{path}[{json.dumps(key, ensure_ascii=False)}]"


def _same_keys(expected: dict, actual: dict, path: str) -> None:
    for key in expected:
        if key not in actual:
            raise Difference(path, f"missing key {json.dumps(key, ensure_ascii=False)}")
    for key in actual:
        if key not in expected:
            raise Difference(path, f"unexpected key {json.dumps(key, ensure_ascii=False)}")


def _same_type(expected, actual, path: str) -> None:
    if type(expected) is not type(actual):
        raise Difference(path, f"expected {_shown(expected)}, actual {_shown(actual)}")


def compare(expected, actual, path: str) -> None:
    """Strict equality of two decoded JSON values, with an explicit stack (any depth)."""
    stack = [(expected, actual, path)]
    while stack:
        e, a, p = stack.pop()
        _same_type(e, a, p)
        if isinstance(e, dict):
            _same_keys(e, a, p)
            stack.extend(reversed([(e[k], a[k], _member(p, k)) for k in e]))
        elif isinstance(e, list):
            if len(e) != len(a):
                raise Difference(p, f"{len(e)} items expected, {len(a)}")
            stack.extend(reversed([(x, y, f"{p}[{i}]") for i, (x, y) in enumerate(zip(e, a))]))
        elif isinstance(e, float):
            if repr(e) != repr(a):
                raise Difference(p, f"expected {_shown(e)}, actual {_shown(a)}")
        elif e != a:
            raise Difference(p, f"expected {_shown(e)}, actual {_shown(a)}")


def compare_answer(expected, actual, path: str, keys, query: bool) -> None:
    """``query``: whether the answer is a query's, whose ``explain`` and ``terms`` are checked for presence only."""
    exempt = PRESENCE_ONLY if query else ()
    if keys is not None:
        _same_type(expected, actual, path)
        if not isinstance(expected, dict):
            raise Difference(path, f"--keys needs an object, not {_shown(expected)}")
        for key in keys:
            for side, value in (("expected", expected), ("actual", actual)):
                if key not in value:
                    raise Difference(path, f"missing key {json.dumps(key)}" + (" in EXPECTED" if side == "expected" else ""))
            if key not in exempt:
                compare(expected[key], actual[key], _member(path, key))
        return
    if isinstance(expected, dict) and isinstance(actual, dict):
        _same_keys(expected, actual, path)
        for key in expected:
            if key not in exempt:
                compare(expected[key], actual[key], _member(path, key))
        return
    compare(expected, actual, path)


def compare_refusal(expected, actual, path: str, errors: dict, texts: RefusalTexts) -> None:
    _same_type(expected, actual, path)
    if not isinstance(expected, dict) or set(expected) != {"class", "text"}:
        raise Difference(path, f"the recorded refusal is not {{class, text}}: {_shown(expected)}")
    _same_keys(expected, actual, path)
    for key in ("class", "text"):
        _same_type(expected[key], actual[key], _member(path, key))
    counterpart = errors.get(expected["class"])
    if counterpart is None:
        raise Difference(f"{path}.class", f"the rc6 class {expected['class']} has no counterpart in "
                                          f"src/protobase/errors.st (actual {actual['class']})")
    if actual["class"] != counterpart:
        raise Difference(f"{path}.class", f"expected {counterpart} (rc6 {expected['class']}), actual {actual['class']}")
    wanted = texts.expected(expected["text"])
    if actual["text"] != wanted:
        mapped = "" if wanted == expected["text"] else f" (rc6 {json.dumps(expected['text'], ensure_ascii=False)})"
        raise Difference(f"{path}.text", f"expected {json.dumps(wanted, ensure_ascii=False)}{mapped}, "
                                         f"actual {json.dumps(actual['text'], ensure_ascii=False)}")


def is_outcome(value) -> bool:
    return isinstance(value, dict) and ("answer" in value or "refusal" in value)


def compare_entry(expected, actual, keys, errors: dict, texts: RefusalTexts, query: bool) -> None:
    if not is_outcome(expected):
        compare_answer(expected, actual, "$", keys, query)
        return
    _same_type(expected, actual, "$")
    _same_keys(expected, actual, "$")
    for key in expected:
        if key == "answer":
            compare_answer(expected[key], actual[key], "$.answer", keys, query)
        elif key == "refusal":
            compare_refusal(expected[key], actual[key], "$.refusal", errors, texts)
        else:
            compare(expected[key], actual[key], _member("$", key))


def _lines(path: str) -> list:
    """The lines of ``path``, without the final newline's empty line."""
    try:
        with open(path, encoding="utf-8") as f:
            lines = f.read().split("\n")
    except OSError as e:
        raise InputError(str(e)) from e
    if lines and lines[-1] == "":
        lines.pop()
    return lines


# -- the id mapping (--map-ids) -------------------------------------------------------------------------------------

STATEMENT_ID = re.compile(r"stmt#[0-9a-f]{32}")
CELL_NAME = re.compile(r"([A-Za-z_][A-Za-z0-9_.]*)#([0-9a-f]{32})")
ID_KEYS = {"ref": "ref", "origin": "origin"}


class IdRanks:
    """The ids of one file, each replaced by its rank of first appearance in that file (per kind)."""

    def __init__(self):
        self.ranks: dict = {}

    def rank(self, kind: str, token: str) -> int:
        seen = self.ranks.setdefault(kind, {})
        return seen.setdefault(token, len(seen) + 1)

    def text(self, value: str) -> str:
        value = STATEMENT_ID.sub(lambda m: f"stmt#<{self.rank('stmt', m.group(0))}>", value)
        return CELL_NAME.sub(lambda m: f"{m.group(1)}#<{self.rank('cell', m.group(0))}>", value)

    def mapped(self, value, key=None):
        if key in ID_KEYS and value is not None:
            return f"<{ID_KEYS[key]} {self.rank(ID_KEYS[key], json.dumps(value, sort_keys=True))}>"
        if isinstance(value, str):
            return self.text(value)
        if isinstance(value, list):
            return [self.mapped(item) for item in value]
        if isinstance(value, dict):
            order = sorted(value, key=lambda k: STATEMENT_ID.sub("stmt#", CELL_NAME.sub(r"\1#", k)))
            out = {}
            for k in order:                 # distinct keys stay distinct: each id has its own rank
                new_key = self.text(k)
                out[new_key] = self.mapped(value[k], k)
            return out
        return value


def map_ids(entries: list) -> list:
    ranks = IdRanks()
    return [ranks.mapped(entry) for entry in entries]


# -- main ------------------------------------------------------------------------------------------------------------

def main(argv: list) -> int:
    parser = argparse.ArgumentParser(prog="compare_semantic.py", description="The strict semantic comparator.")
    parser.add_argument("expected")
    parser.add_argument("actual")
    parser.add_argument("--strict", action="store_true", help="required: the only mode")
    parser.add_argument("--keys", default=None, help="compare only these keys of the answer object (comma-separated)")
    parser.add_argument("--refusal-texts", default=DEFAULT_TEXTS)
    parser.add_argument("--labels", default=None)
    calls = parser.add_mutually_exclusive_group()
    calls.add_argument("--call", default=None, help="the call kind of every entry")
    calls.add_argument("--calls", default=None, help="a file of one call kind per EXPECTED entry")
    parser.add_argument("--allow-empty", action="store_true", help="two files of no entries pass")
    parser.add_argument("--map-ids", action="store_true",
                        help="map statement ids, cell names, refs and origins by first appearance (two runs)")
    args = parser.parse_args(argv)
    if not args.strict:
        parser.print_usage(sys.stderr)
        print("compare_semantic.py: --strict is required (there is no loose mode)", file=sys.stderr)
        return 2
    keys = None
    if args.keys is not None:
        keys = args.keys.split(",")
        if not all(keys) or len(set(keys)) != len(keys):
            print(f"compare_semantic.py: --keys {args.keys!r} is not a list of distinct keys", file=sys.stderr)
            return 2
    try:
        errors = error_map()
        texts = RefusalTexts(args.refusal_texts)
        if not texts.rows:
            print("NOTE: no refusal-text mapping (" + ("file absent" if not os.path.exists(args.refusal_texts)
                                                      else "no rows") + "): refusal texts compared exactly")
        labels = _lines(args.labels) if args.labels is not None else None
        kinds = _lines(args.calls) if args.calls is not None else None
        try:
            expected = load_entries(args.expected, "EXPECTED")
            actual = load_entries(args.actual, "ACTUAL")
            if args.map_ids:
                expected, actual = map_ids(expected), map_ids(actual)
                print("NOTE: ids mapped by first appearance (--map-ids)")
        except Difference as d:
            print(f"DIFF {d}")
            print("compare_semantic: a file holds a duplicate key")
            return 1
        if labels is not None and len(labels) != len(expected):
            raise InputError(f"--labels holds {len(labels)} labels for {len(expected)} entries")
        if kinds is not None and len(kinds) != len(expected):
            raise InputError(f"--calls holds {len(kinds)} call kinds for {len(expected)} entries")
        if not expected and not actual and not args.allow_empty:
            print("DIFF no entries to compare (give --allow-empty when none is expected)")
            return 1
        differ = 0
        for number, (e, a) in enumerate(zip(expected, actual), 1):
            try:
                kind = args.call if kinds is None else kinds[number - 1]
                compare_entry(e, a, keys, errors, texts, kind == "query")
            except Difference as d:
                differ += 1
                label = f" [{labels[number - 1]}]" if labels is not None else ""
                print(f"DIFF entry {number}{label}: {d}")
    except InputError as e:
        print(f"compare_semantic.py: {e}", file=sys.stderr)
        return 2
    print(f"compare_semantic: {len(expected)} entries, {differ} differ")
    if len(expected) != len(actual):
        print(f"DIFF {len(expected)} entries expected, {len(actual)}")
        return 1
    return 0 if differ == 0 else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
