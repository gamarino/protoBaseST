"""proto_db v2.0.0rc6's dump of one space of the rc6 corpus (tests/interop/rc6_corpus_dumps.sh).

Usage: python py_rc6_dump.py <space directory> <out.json> [--extractor NAME=VERSION]... [--allow FORMAT3_MISFILED]
                             [--validate-history]

The dump is ``proto_db.tools.verify.verify(directory)``, keeping its ``databases`` and ``opaque_types``: the
dump path of design brief Task 11, Step 1. The verifier was run over the kit database
(``docs/kit/semantic/semantic_demo.build_database``) and reported no ``FAILED describing database``: it opens
the space without a modules mapping, so every record of an application type this process has no class for is
an opaque atom (D59), as it is to protoBaseST, and the databases are described all the same. The other path,
``ObjectSpace(FileStorage(dir), modules_mapping=...)`` and ``db.run(notation.describe_database)``, was not
needed. Any ``FAILED`` line of the verifier is printed and fails this script (exit 1), dump or not, but for
the one named rule below.

``--extractor NAME=VERSION`` registers, before the verifier runs, the key extractor a chapter script registered
under that name and version (py_rc6_corpus.py lists them in corpus.json): the verifier validates an index over
a registered extractor only in a process that registered it, and fails it otherwise ("No key extractor is
registered under ..."). EXTRACTORS holds each one, copied verbatim from the chapter that registers it; a name
or version it does not hold fails (exit 1), so a new chapter extractor cannot go unvalidated.

Which collections the verifier validates. The verifier decodes every atom of every version and checks the canonical
encoding of every record, and validates (``IndexedCollection.validate``) every collection it reaches, those of every
older version included. With ``--validate-history`` it runs unchanged. Without it, ``validate`` runs only on the
collections of the current versions: those reachable from the space root without following a history link (the
fields a class lists in ``_history_links``: ``DatabaseRoot.previous``, ``SpaceRoot.cluster_previous``); every atom of
every version is still decoded and checked for its canonical encoding, and the dumps compared are of the current
versions. The default keeps the corpus test inside the test runner's 600-second limit (decision CC14's rule: the
default run is sized to fit, a variable raises it): the space of 200 versions of 5000 indexed records that
``queries/07_performance_pitfalls.py`` writes takes the verifier about 18 minutes to validate in full, almost all of
it re-validating older versions. ``rc6_corpus_dumps.sh`` passes ``--validate-history`` when PBST_RC6_CORPUS_FULL=1.
The script prints how many collections it validated and how many of older versions it did not.

``--allow FORMAT3_MISFILED`` (docs/deviations.md, 'The rc6 read corpus'; the legacy conformance space only):
the space holds collections that format 3 misfiled on purpose, which the verifier's validation reports as
``ProtoMisfiledError``. Exactly one such line for each of the six roots MISFILED_ROOTS is expected; every other
FAILED line still fails.
"""
import re
import sys

from proto_db import FileStorage, ObjectSpace, register_extractor
from proto_db.collections.base import IndexedCollection
from proto_db.tools import verify
from proto_db.transactions import _SpaceContext

#: name -> (version, function), verbatim from the chapter scripts of examples/tutorial at v2.0.0rc6.
EXTRACTORS = {
    # queries/03_indexes_and_the_planner.py:142
    "amount_band": ("1", lambda deal: deal.amount // 1000),
    # queries/05_range_vector_and_custom_indexes.py:134
    "stage_and_band": ("1", lambda deal: (deal.stage, deal.amount // 1000)),
}
FORMAT3_MISFILED = "FORMAT3_MISFILED"
#: The six roots of the legacy conformance space that format 3 misfiled on purpose.
MISFILED_ROOTS = {"misfiled_counted_set", "misfiled_dictionary", "misfiled_hash_dictionary", "misfiled_list",
                  "misfiled_repeated_keys", "misfiled_set"}
_MISFILED = re.compile(r"^FAILED validating \S+ at .* \(root '(misfiled_\w+)' of database 'db'\): ProtoMisfiledError: ")


def current_collections(directory: str) -> set:
    """The pointers of the collections reachable from the space root of ``directory`` without following a history
    link: the collections of the current version of every database (and of the space root)."""
    found, seen = set(), set()
    space = ObjectSpace(FileStorage(directory))
    try:
        top = space._current_space(_SpaceContext(space.storage))
        stack = [top] if top is not None else []
        while stack:
            atom = stack.pop()
            ptr = atom.atom_pointer
            if ptr is None or ptr in seen:
                continue
            seen.add(ptr)
            state = atom._state()
            if isinstance(atom, IndexedCollection):
                found.add(ptr)
            links = set(getattr(type(atom), "_history_links", ()))
            children: list = []
            for name, value in state.items():
                if name not in links:
                    verify._children(value, children)
            if type(atom)._parented:
                parents = atom._probe("_parents")
                if parents is not verify._ABSENT:
                    verify._children(parents, children)
            stack.extend(children)
    finally:
        space.close()
    return found


def main(directory: str, out: str, extractors: list, allow: set, history: bool) -> int:
    for name, version in extractors:
        if EXTRACTORS.get(name, (None,))[0] != version:
            print(f"py_rc6_dump: no definition of the key extractor {name!r} at version {version!r} (EXTRACTORS)")
            return 1
        register_extractor(name, EXTRACTORS[name][1], version=version)
    counts = {"validated": 0, "older": 0}
    validate = IndexedCollection.validate
    if not history:
        current = current_collections(directory)

        def validate_current(self):
            if self.atom_pointer in current:
                counts["validated"] += 1
                return validate(self)
            counts["older"] += 1
            return None

        IndexedCollection.validate = validate_current
    try:
        report, failures = verify.verify(directory)
    finally:
        IndexedCollection.validate = validate
    if history:
        print(f"py_rc6_dump: validated {report['collections']} collections, every version")
    else:
        print(f"py_rc6_dump: validated {counts['validated']} collections of current versions, "
              f"{counts['older']} of older versions not validated")
    if FORMAT3_MISFILED in allow:
        misfiled = [f for f in failures if _MISFILED.match(f)]
        roots = sorted(_MISFILED.match(f).group(1) for f in misfiled)
        failures = [f for f in failures if f not in misfiled]
        if roots != sorted(MISFILED_ROOTS):
            failures.append(f"FAILED --allow {FORMAT3_MISFILED}: the verifier reported the misfiled roots {roots}, "
                            f"not exactly {sorted(MISFILED_ROOTS)}")
        print(f"py_rc6_dump: {len(misfiled)} misfiled collections reported, as {FORMAT3_MISFILED} expects")
    for failure in failures:
        print(failure)
    dump = {"databases": report["databases"], "opaque_types": report["opaque_types"]}
    with open(out, "w", encoding="utf-8") as f:
        f.write(verify.dump_text(dump) + "\n")
    return 1 if failures else 0


if __name__ == "__main__":
    args, extractors, allow, rest, history = sys.argv[1:], [], set(), [], False
    while args:
        a = args.pop(0)
        if a == "--validate-history":
            history = True
        elif a == "--extractor" and args and "=" in args[0]:
            extractors.append(tuple(args.pop(0).split("=", 1)))
        elif a == "--allow" and args and args[0] == FORMAT3_MISFILED:
            allow.add(args.pop(0))
        else:
            rest.append(a)
    if len(rest) != 2 or any(r.startswith("--") for r in rest):
        print("usage: py_rc6_dump.py <space directory> <out.json> [--extractor NAME=VERSION]... "
              f"[--allow {FORMAT3_MISFILED}] [--validate-history]")
        sys.exit(2)
    sys.exit(main(rest[0], rest[1], extractors, allow, history))
