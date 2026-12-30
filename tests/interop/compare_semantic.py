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

The ranks count each kind apart, and they never follow the ids' values (fix round 1 of Task 2: a dump lists the
mutables, the statements root's items and every set's elements in the order of the ids or of their hashes). Each id
is first given a colour by refinement over the file (``IdCanon``: its kind, then, for a fixed number of rounds, the
digests of the containers around each of its places with the ids in them replaced by their colours), and the file is
then walked in a canonical order, an object's members by their keys and values with the ids coloured, and the items
of the unordered lists in the order of their digests. The unordered lists are known by their place, never by their
shape (fix round 2): the ``elements`` of a ``proto_db.collections.Set``, the ``items`` of a
``proto_db.collections.Dictionary`` (key-ordered in rc6: its order follows its keys, which may be ids), and in a
verifier dump each database's ``mutables``; every other list keeps its order, which is data (a
``proto_db.collections.List`` of ``[id, value]`` pairs, or rows, in another order differ). The ids are ranked by
first appearance in that walk. Ids that no colour tells apart (a symmetric structure) are told apart by
individualisation and refinement, the mapping being the least of the walks that every such choice gives
(``IdCanon``; bounded by ``MAX_LEAVES`` leaves and ``MAX_REFINES`` refinements, past which a NOTE says a DIFF may
come from the mapping). Nothing else is
mapped: a commit time, which P5-3 names, appears neither in the recorder's answers nor in the verifier's dump of the
write scenarios (measured in Task 2), so a datetime is data and is compared as it is. ``--map-ids`` is for two runs
of one scenario; the replay of one space never takes it (its ids are the same on both sides).

``--labels FILE`` holds one label per EXPECTED entry (one per line) that names it in the messages (the replay
driver gives the space, the source and the call of each record).

Prints ``DIFF entry N [label]: <path>: <what differs>`` for the first difference of each differing entry, the path
from ``$`` (``$.answer.rows[0].values.price``), then ``compare_semantic: N entries, D differ`` and exits 0 when
D is 0 and the counts match, 1 otherwise. Exit 2: a usage error, a file that is not JSON, or a malformed
refusal-text file or error map.
"""
from __future__ import annotations

import argparse
import hashlib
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

ID_KEYS = {"ref": "ref", "origin": "origin"}


#: The collections a dump lists in an order that is no data, each with the member that lists them: a set's
#: ``elements`` (walked by their hashes, which follow the ids) and a dictionary's ``items`` (rc6's ``Dictionary`` is
#: key-ordered: its order is a function of its keys, which may be ids, as the statements root's and the notes' are).
UNORDERED_COLLECTIONS = {"proto_db.collections.Set": "elements", "proto_db.collections.Dictionary": "items"}


def unordered_lists(entries: list) -> set:
    """The lists of ``entries`` (as ``id()`` of each) whose order is no data, found by their place and never by their
    shape (fix round 2): the members ``UNORDERED_COLLECTIONS`` names, and in a verifier dump (an entry with
    ``databases``) each database's ``mutables`` (listed by cell name). Every other list keeps its order, which is data
    (a ``proto_db.collections.List``, a tuple, the rows of an answer)."""
    found: set = set()

    def walk(value) -> None:
        if isinstance(value, dict):
            member = UNORDERED_COLLECTIONS.get(value.get("collection"))
            if member is not None and isinstance(value.get(member), list):
                found.add(id(value[member]))
            for item in value.values():
                walk(item)
        elif isinstance(value, list):
            for item in value:
                walk(item)

    for entry in entries:
        walk(entry)
        databases = entry.get("databases") if isinstance(entry, dict) else None
        if isinstance(databases, dict):
            for database in databases.values():
                if isinstance(database, dict) and isinstance(database.get("mutables"), list):
                    found.add(id(database["mutables"]))
    return found


TOKEN = re.compile(r"stmt#[0-9a-f]{32}|[A-Za-z_][A-Za-z0-9_.]*#[0-9a-f]{32}")
#: The rounds of colour refinement, always all of them (each round lets an id's colour see one more step of what
#: surrounds it).
ROUNDS = 4
#: The most leaves the search over tied ids visits in one file; past it the mapping keeps the least form found and
#: says so (a NOTE): still a bijection, so an EQUAL stays sound, but a DIFF may then come from the mapping.
MAX_LEAVES = 256
#: The most refinements the search makes in one file (each costs a pass over every place of every id), past which it
#: stops as at MAX_LEAVES: the leaves bound the answers compared, this bounds the work between them, so a large and
#: very symmetric file ends in bounded time with the same NOTE (a count, never a clock: the answer does not depend on
#: the machine).
MAX_REFINES = 20000


def _kind(token: str) -> str:
    """The kind of an id: its rank counts apart (``stmt``, ``cell`` with its type name kept, ``ref``, ``origin``)."""
    if token.startswith("\x00"):
        return token[1:token.index("\x00", 1)]
    return "stmt" if token.startswith("stmt#") else "cell " + token.split("#", 1)[0]


def _digest(*parts: str) -> str:
    return hashlib.sha1("\x1f".join(parts).encode("utf-8")).hexdigest()[:20]


class IdCanon:
    """The ids of one file, each replaced by a rank that does not depend on the ids' values (see the module docstring,
    "The id mapping").

    Each id gets a colour by refinement: first its kind; then, round after round, its colour and the digests of the
    two containers around each place it stands (a cell's definition, ``[name, record]``, is the container of the
    container of its name; a statement's, ``[{"str": id}, record]``, likewise), each digest computed with the ids in
    it replaced by their colours and the items of an unordered list (``unordered_lists``) in the order of their
    digests, for ROUNDS rounds (always all: colours of two files compare only after as many rounds).

    Ids that no colour tells apart (a symmetric structure) are told apart by individualisation and refinement: the
    least tied colour is chosen, each of its ids in turn is given a colour of its own, the colours are refined again,
    and so on until every id has its own colour (a leaf). At a leaf the file is walked, an object's members by key and
    the items of an unordered list in the order of their digests, and the ids are ranked by first appearance in that
    walk; the mapping is the leaf whose rewritten file serializes least. Every choice depends only on colours, so the
    set of leaves, and the least of them, is the same for two files equal but for their ids. Ids whose exchange
    leaves the file as it is (interchangeable ids, found once by trying the exchange) give equal leaves, so one of
    them is tried for all; past MAX_LEAVES leaves or MAX_REFINES refinements the search stops with the least leaf so
    far (``exhausted``)."""

    def __init__(self, entries: list):
        self.entries = entries
        self.unordered = unordered_lists(entries)
        self.places: dict = {}                  # token -> [(parent, grandparent)] of each place it stands
        stack: list = []
        for entry in entries:
            self._collect(entry, None, stack)
        self.leaves = 0
        self.refines = 0
        self.exhausted = False
        self.ranks: dict = {}
        colour = self._refine({token: _kind(token) for token in self.places})
        self.same = self._interchangeable(colour)
        self.form, self.result = self._search(colour)

    # -- tokens ----------------------------------------------------------------------------------------------------

    @staticmethod
    def _id_value(key, value) -> str:
        return f"\x00{ID_KEYS[key]}\x00{json.dumps(value, sort_keys=True)}"

    def _place(self, token: str, stack: list) -> None:
        parent = stack[-1] if stack else None
        grand = stack[-2] if len(stack) > 1 else None
        self.places.setdefault(token, []).append((parent, grand))

    def _collect(self, value, key, stack: list) -> None:
        """Every place of every id; ``stack`` holds the containers around, each as ``_node`` takes it."""
        if key in ID_KEYS and value is not None:
            self._place(self._id_value(key, value), stack)
            return
        if isinstance(value, str):
            for match in TOKEN.finditer(value):
                self._place(match.group(0), stack)
            return
        if isinstance(value, (list, dict)):
            stack.append((value, None))
            if isinstance(value, list):
                for item in value:
                    self._collect(item, None, stack)
            else:
                for k, item in value.items():
                    for match in TOKEN.finditer(k):
                        self._place(match.group(0), stack)
                    self._collect(item, k, stack)
            stack.pop()

    # -- colours -----------------------------------------------------------------------------------------------------

    def _refine(self, colour: dict) -> dict:
        for _ in range(ROUNDS):             # always ROUNDS: colours of two files are comparable only after as many
            self.colour, self._memo = colour, {}
            colour = {}
            for token, places in self.places.items():
                around = sorted(self._node(*parent) + "/" + (self._node(*grand) if grand is not None else "")
                                for parent, grand in places)
                colour[token] = _digest(self.colour[token], *around)
        self.colour, self._memo = colour, {}
        return colour

    def _text(self, value: str) -> str:
        return TOKEN.sub(lambda m: "\x01" + self.colour[m.group(0)] + "\x01", value)

    def _node(self, value, key=None) -> str:
        """The digest of ``value`` with the current colours."""
        memo = (id(value), key in ID_KEYS)
        found = self._memo.get(memo)
        if found is not None:
            return found[1]
        if key in ID_KEYS and value is not None:
            digest = _digest("id", self.colour[self._id_value(key, value)])
        elif isinstance(value, str):
            digest = _digest("s", self._text(value))
        elif isinstance(value, list):
            items = [self._node(item) for item in value]
            if id(value) in self.unordered:
                items.sort()
            digest = _digest("l", *items)
        elif isinstance(value, dict):
            digest = _digest("d", *sorted(_digest(self._text(k), self._node(v, k)) for k, v in value.items()))
        else:
            digest = _digest("v", json.dumps(value))
        self._memo[memo] = (value, digest)      # the node is kept alive, so its id is not reused meanwhile
        return digest

    @staticmethod
    def _cells(colour: dict) -> dict:
        cells: dict = {}
        for token, c in colour.items():
            cells.setdefault(c, []).append(token)
        return {c: tokens for c, tokens in cells.items() if len(tokens) > 1}

    # -- interchangeable ids ---------------------------------------------------------------------------------------

    def _raw(self, value, swap: dict, key=None) -> str:
        """``value`` serialized with the ids exchanged by ``swap`` and the unordered lists sorted: equal for two
        files that are the same but for the order of those lists."""
        if key in ID_KEYS and value is not None:
            token = self._id_value(key, value)
            return "#" + json.dumps(swap.get(token, token))
        if isinstance(value, str):
            return json.dumps(TOKEN.sub(lambda m: swap.get(m.group(0), m.group(0)), value))
        if isinstance(value, list):
            items = [self._raw(item, swap) for item in value]
            if id(value) in self.unordered:
                items.sort()
            return "[" + ",".join(items) + "]"
        if isinstance(value, dict):
            return "{" + ",".join(sorted(self._raw(k, swap) + ":" + self._raw(v, swap, k)
                                         for k, v in value.items())) + "}"
        return json.dumps(value)

    def _interchangeable(self, colour: dict) -> dict:
        """token -> the first id found that it can exchange with (itself if none), over the tied ids. Exchanging two
        ids is an automorphism or not; being one is an equivalence (the exchange of a and c is that of a and b
        conjugated by that of b and c), so the classes found do not depend on the order they are tried in, and an
        exchange of two ids that are not individualised keeps every individualised id, so it holds in every branch."""
        same: dict = {}
        cells = self._cells(colour)
        if not cells:
            return same
        whole = self._raw(self.entries, {})
        for c in sorted(cells):
            firsts: list = []
            for token in cells[c]:
                for first in firsts:
                    if self._raw(self.entries, {first: token, token: first}) == whole:
                        same[token] = first
                        break
                else:
                    firsts.append(token)
                    same[token] = token
        return same

    # -- the search over tied ids ------------------------------------------------------------------------------------

    def _enter(self, colour: dict, stack: list):
        """Starts the search of colour: at a leaf, the leaf's (form, result); else None, with a frame pushed on stack
        for the ids of the least tied colour (a colour: the same choice in two files equal but for their ids)."""
        cells = self._cells(colour)
        if not cells:
            self.leaves += 1
            self.colour, self._memo, self.ranks = colour, {}, {}
            result = [self.mapped(entry) for entry in self.entries]
            return json.dumps(result, sort_keys=True), result
        # [colour, the tied ids, the next of them to try, the classes of interchangeable ids tried, the least leaf]
        stack.append([colour, cells[min(cells)], 0, set(), None])
        return None

    def _search(self, colour: dict):
        """The least leaf under colour, depth first, each tied id of a level individualised in turn. An explicit stack
        (ledger line 37): a recursion per individualised id would end in RecursionError past about a thousand tied ids,
        which exits 1 as a real DIFF does. Bounded by MAX_LEAVES leaves and MAX_REFINES refinements (ledger line 38:
        a count of the work done, never a clock, so that the same files give the same answer on any machine)."""
        stack: list = []
        found = self._enter(colour, stack)
        while stack:
            frame = stack[-1]
            if found is not None:               # the answer of the child just searched
                if frame[4] is None or found[0] < frame[4][0]:
                    frame[4] = found
                found = None
            child = None
            while frame[2] < len(frame[1]):
                token = frame[1][frame[2]]
                frame[2] += 1
                if self.same.get(token, token) in frame[3]:
                    continue                    # interchangeable with one tried: the same leaves
                frame[3].add(self.same.get(token, token))
                if frame[4] is not None and (self.leaves >= MAX_LEAVES or self.refines >= MAX_REFINES):
                    self.exhausted = True
                    frame[2] = len(frame[1])
                    break
                alone = dict(frame[0])
                alone[token] = _digest(frame[0][token], "individualised")
                self.refines += 1
                child = self._refine(alone)
                break
            if child is None:
                stack.pop()
                found = frame[4]
            else:
                found = self._enter(child, stack)
        return found

    # -- the canonical walk ------------------------------------------------------------------------------------------

    def rank(self, token: str) -> int:
        seen = self.ranks.setdefault(_kind(token), {})
        return seen.setdefault(token, len(seen) + 1)

    def text(self, value: str) -> str:
        def ranked(m):
            token = m.group(0)
            if token.startswith("stmt#"):
                return f"stmt#<{self.rank(token)}>"
            return f"{token.split('#', 1)[0]}#<{self.rank(token)}>"
        return TOKEN.sub(ranked, value)

    def mapped(self, value, key=None):
        if key in ID_KEYS and value is not None:
            return f"<{ID_KEYS[key]} {self.rank(self._id_value(key, value))}>"
        if isinstance(value, str):
            return self.text(value)
        if isinstance(value, list):
            items = value
            if id(value) in self.unordered:     # in the order of the items' digests, never of the ids
                items = sorted(value, key=self._node)
            return [self.mapped(item) for item in items]
        if isinstance(value, dict):
            order = sorted(value, key=lambda k: (self._text(k), self._node(value[k], k)))
            out = {}
            for k in order:                 # distinct keys stay distinct: each id has its own rank
                out[self.text(k)] = self.mapped(value[k], k)
            return out
        return value


def map_ids(entries: list) -> tuple:
    """The entries with their ids mapped, and whether the search over tied ids stopped at MAX_LEAVES or MAX_REFINES."""
    canon = IdCanon(entries)
    return canon.result, canon.exhausted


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
                (expected, cut_e), (actual, cut_a) = map_ids(expected), map_ids(actual)
                print("NOTE: ids mapped by first appearance (--map-ids)")
                for side, cut in (("EXPECTED", cut_e), ("ACTUAL", cut_a)):
                    if cut:
                        print(f"NOTE: --map-ids: the search over the tied ids of {side} stopped at {MAX_LEAVES} "
                              f"leaves or {MAX_REFINES} refinements: a DIFF may come from the mapping")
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
