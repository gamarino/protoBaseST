"""The pin of an rc6 recording whose text holds random cell names (phase 3, final fix wave, findings C1 and L123):

    python3 -I rc6_pin.py FILE [--jsonl]

prints ``values N sha256 H``: N the count of the leaf values of the recording and H the SHA-256 of its normal form,
which a test compares with its pinned line, so a changed or thinner recording stops the test (the global constraint
that a recording is pinned by count and SHA-256). FILE is one JSON value, or with --jsonl one per line (a list).

The normal form is py_rc6_extent_prefix.py's, applied throughout: every cell name '<type>#<32 hex digits>' becomes
'<type>#<cell>', a statement id likewise, the value of a key "ref" (a version's reference) '<ref>'; then every map
is written as the sorted list of its [key, value] pairs and every list sorted, each by its canonical JSON text,
since the traversal order of an unordered end follows the hash of the random names. The pin is about what was
recorded and how much; the order and the identities are compared by the test itself, against the recording.
"""
import hashlib
import json
import re
import sys

RANDOM = re.compile(r"#[0-9a-f]{32}")


def normal(value, key=None):
    if key == "ref":
        return "<ref>"
    if isinstance(value, dict):
        pairs = [[normal(k), normal(v, k)] for k, v in value.items()]
        return {"map": sorted(pairs, key=lambda pair: json.dumps(pair, sort_keys=True))}
    if isinstance(value, list):
        return sorted((normal(v) for v in value), key=lambda item: json.dumps(item, sort_keys=True))
    if isinstance(value, str):
        return RANDOM.sub("#<cell>", value)
    return value


def leaves(value):
    if isinstance(value, dict):
        return sum(leaves(v) for v in value.values())
    if isinstance(value, list):
        return sum(leaves(v) for v in value)
    return 1


def main():
    path = sys.argv[1]
    with open(path, encoding="utf-8") as f:
        text = f.read()
    value = [json.loads(line) for line in text.split("\n") if line.strip()] if "--jsonl" in sys.argv[2:] \
        else json.loads(text)
    form = json.dumps(normal(value), sort_keys=True, ensure_ascii=False)
    print(f"values {leaves(value)} sha256 {hashlib.sha256(form.encode('utf-8')).hexdigest()}")


main()
