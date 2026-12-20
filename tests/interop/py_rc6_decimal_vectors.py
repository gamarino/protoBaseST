"""Python's answers for the Decimal arithmetic of proto_db v2.0.0rc6's semantic layer: the Decimal vectors.

Usage: python py_rc6_decimal_vectors.py OUTDIR    (the rc6 venv: PY_RC6, PYTHONPATH_RC6)

Writes OUTDIR/cases.json, a JSON list of cases, and nothing else (tests/conformance/fetch_decimal_vectors.sh
writes the SHA-256 beside it). The oracle is Python's ``decimal`` module through the very context objects rc6
evaluates with (plan phase 3, Task 6; decision P3-1):

- ``add``, ``subtract``, ``multiply``: ``proto_db.semantic.expressions._EXACT`` (precision MAX_PREC, Emax
  MAX_EMAX, Emin MIN_EMIN, traps InvalidOperation, Overflow, Inexact and Rounded): exact, or a trap;
- ``divide``: ``proto_db.semantic.expressions._DIVIDE`` (28 digits, ROUND_HALF_EVEN, Emax MAX_EMAX, Emin
  MIN_EMIN, traps InvalidOperation, Overflow and Underflow). DivisionByZero is not trapped there, so a non-zero
  dividend over a zero divisor answers an infinity; ``0/0`` traps (DivisionUndefined);
- ``negate``: ``Context.minus`` in Python's default context (28 digits, ROUND_HALF_EVEN, Emax 999999, Emin
  -999999, traps InvalidOperation, DivisionByZero and Overflow), which is what ``-x`` does for a constant of
  an expression text (``PBExpressionText _negated:``): a zero is made positive, then the value is rounded;
- ``fixed``: ``Context.create_decimal`` in the default context: the value rounded into it as it is, its sign
  kept (the General Decimal Arithmetic's finalisation, CPython's ``_fix``), Etiny = -1000026 included.

A few hand-picked results have about a million digits (exact sums whose operands' exponents are far apart);
their str() is recorded as runs of equal characters (``result_runs``), which keeps cases.json small and lets the
reader rebuild the value without scanning a million characters. The cases are the hand-picked ones below (ids ``hand-<op>-<n>``), then a random batch drawn with
``random.Random(20261220)``: 500 cases for each of add, subtract, multiply, divide and negate (ids
``seed-<op>-<n>``), coefficients of 1 to 60 digits, mixed exponents, a few zeros and a few exponents near the
limits of each context. A case is::

    {"id": str, "op": "add" | "subtract" | "multiply" | "divide" | "negate" | "fixed",
     "a": str, "b": str or null,              the operands as Python's str(); b is null for negate and fixed
     "result": str}                           str() of the answer, or, for a text of more than
                                              LONG characters,
     "result_runs": [[str, int], ...]}        str() of the answer as runs of one character: the text
                                              is the characters repeated, in order, or
     "trap": {"kind": str, "text": str}       the exception raised: kind is its class name with a lower-case
                                              first letter (inexact, rounded, overflow, underflow,
                                              invalidOperation, divisionByZero), text is str() of it

The recording is deterministic: the same interpreter and seed give the same bytes.
"""
from __future__ import annotations

import itertools
import json
import os
import random
import sys
from decimal import ROUND_HALF_EVEN, Context, Decimal, DecimalException, DivisionByZero, InvalidOperation, \
    Overflow

from proto_db.semantic.expressions import _DIVIDE, _EXACT

SEED = 20261220
#: The longest str() recorded as such; a longer one is recorded as runs.
LONG = 4096
PER_OPERATION = 500

#: Python's default decimal context, spelled out so that no thread's current context leaks in.
DEFAULT = Context(prec=28, rounding=ROUND_HALF_EVEN, Emin=-999999, Emax=999999, capitals=1, clamp=0,
                  traps=[InvalidOperation, DivisionByZero, Overflow])

OPERATIONS = {
    "add": lambda a, b: _EXACT.add(a, b),
    "subtract": lambda a, b: _EXACT.subtract(a, b),
    "multiply": lambda a, b: _EXACT.multiply(a, b),
    "divide": lambda a, b: _DIVIDE.divide(a, b),
    "negate": lambda a, b: DEFAULT.minus(a),
    "fixed": lambda a, b: DEFAULT.create_decimal(a),
}

BIG = "12345678901234567890.123456789012345678901"
SIXTY = "987654321098765432109876543210987654321098765432109876543210"
MAXE = "999999999999999999"

HAND = {
    "add": [
        ("2.00", "1"), ("1", "1.50"), ("1E+1", "2"), ("1E+1", "1E+2"), (BIG, "1"),
        (SIXTY, "0." + SIXTY), ("-" + SIXTY, SIXTY), ("1.5", "-1.50"), ("-0", "-0.0"), ("-0", "0.0"),
        ("0", "1E+1"), ("0.000", "-7"), ("1E+30", "1E-30"), ("-1.1", "-2.22"),
        ("9E+" + MAXE, "1E+" + MAXE),                                  # overflow
        ("0E+" + MAXE, "0E+" + MAXE),
        ("1E+1000001", "1"),                                           # a wide gap: 1000002 digits
        ("-1E+1000001", "1E-5"),                                       # a wide gap, negative, 1000007 digits
    ],
    "subtract": [
        ("0.10", "0.10"), ("2", "2"), ("-0", "0"), ("0", "0"), ("-0", "-0"), ("1", "0.001"),
        (BIG, BIG + "0"), ("1E+5", "1E-5"), (SIXTY, "-" + SIXTY),
        ("-9E+" + MAXE, "1E+" + MAXE),                                 # overflow, negative
        ("1E+1000001", "1"),                                           # a wide gap: 1000001 nines
    ],
    "multiply": [
        ("771.00", "0.5"), ("1.50", "7"), ("1E+1", "1E+1"), ("0.1", "3"), (BIG, BIG), (SIXTY, SIXTY),
        ("1000000000000000000000000000000", "1000000000000000000000000000000"), ("-0", "5"), ("-2", "-0.0"),
        ("-1.5", "2.0"), ("0E+" + MAXE, "1E+10"),
        ("9E+" + MAXE, "10"),                                          # overflow
        ("1E-" + MAXE, "1E-" + MAXE),                                  # inexact (below Etiny)
        ("10E-" + MAXE, "1E-" + MAXE),                                 # rounded only (a zero dropped)
        ("1E-" + MAXE, "1E-999999999999999998"),                       # subnormal and exact
        ("1E+1000001", "3E-1000001"),                                  # large exponents that cancel
        ("12345E+499999999999999990", "6E+499999999999999990"),        # large exponents, just below Emax
        # 2000-digit coefficients 1000 digits below Etiny: a non-zero last digit (inexact), a power of two
        # (2000 trailing zero bits, still inexact), and 1000 trailing zero digits (rounded only)
        ("9" * 1999 + "3E-" + MAXE, "1E-1000000000000000998"),
        (str(2 ** 6640) + "E-" + MAXE, "1E-1000000000000000998"),
        ("9" * 999 + "3" + "0" * 1000 + "E-" + MAXE, "1E-1000000000000000998"),
        # every digit dropped below Etiny, far below it: inexact, whatever the gap
        ("10E-1000000000000000000", "1E-1000009999999999997"),
        ("10E-1500000000000000000", "10E-1500000000000000000"),
        # the edges of the range Python constructs (MIN_ETINY and MAX_EMAX), held
        ("9.9E+999999999999999999", "1"),
        ("1E-1999999999999999997", "1"),
    ],
    "divide": [
        ("29", "3"), ("6", "3"), ("1", "8"), ("5", "2"), ("1", "3"), ("2", "3"), ("100", "4"), ("1.20", "2"),
        ("7E+3", "2"), ("1E+2", "1E-2"), ("2", "0.5"), ("-1", "3"),
        ("1.00000000000000000000000000005", "1"),                      # rc6's test_division_rounds_half_even
        ("1.0000000000000000000000000005", "1"),                       # a tie, rounded to even (down)
        ("1.0000000000000000000000000015", "1"),                       # a tie, rounded to even (up)
        ("1.00000000000000000000000000051", "1"),                      # above the tie
        ("9.9999999999999999999999999999999", "1"),                    # a carry into a new digit
        (SIXTY, "7"), (BIG, "0.003"),
        ("1234.5", "0"), ("-1", "0"), ("1", "-0"), ("1234.5", "0.00"),  # division by zero, untrapped
        ("0", "0"), ("0.00", "-0"),                                    # 0/0 traps
        ("0", "5"), ("0.00", "1E+5"), ("-0", "3"),
        ("1E-" + MAXE, "1E+" + MAXE),                                  # underflow
        ("1E+" + MAXE, "1E-" + MAXE),                                  # overflow
        ("1E-" + MAXE, "10"),                                          # subnormal and exact
        ("1E-" + MAXE, "3"),                                           # subnormal and inexact: underflow
    ],
    "negate": [
        ("1.5", None), ("-1.5", None), ("0", None), ("-0", None), ("0.00", None), ("-0E+5", None),
        (SIXTY, None), ("-" + BIG, None),
        ("1.0000000000000000000000000005", None),                      # a tie, to even (down)
        ("1.0000000000000000000000000015", None),                      # a tie, to even (up)
        ("9.9999999999999999999999999995", None),                      # a carry into a new digit
        ("9.999999999999999999999999999E+999999", None),               # the largest finite value
        ("9.9999999999999999999999999995E+999999", None),              # a carry past Emax: overflow
        ("1E+1000000", None),                                          # overflow
        ("1E-999999", None), ("1E-1000026", None),                     # Emin and Etiny
        ("1E-1000030", None), ("5E-1000027", None), ("15E-1000027", None), ("25E-1000027", None),
        ("0E-2000000", None), ("-0E+2000000", None),
    ],
    "fixed": [
        ("1.5", None), ("-0", None), ("-0.00", None), (SIXTY, None), ("-" + BIG, None),
        ("1.0000000000000000000000000005", None), ("9.9999999999999999999999999995", None),
        ("9.999999999999999999999999999E+999999", None), ("9.9999999999999999999999999995E+999999", None),
        ("-1E+1000000", None), ("1E-1000026", None), ("1E-1000030", None), ("-5E-1000027", None),
        ("15E-1000027", None), ("-0E-2000000", None), ("0E+2000000", None),
        ("123456789012345678901234567890E+999970", None),             # rounded, adjusted exponent at Emax
    ],
}


def answer(op: str, a: str, b: str | None) -> dict:
    """The case for op over the operand texts a and b."""
    case = {"op": op, "a": str(Decimal(a)), "b": None if b is None else str(Decimal(b))}
    try:
        result = OPERATIONS[op](Decimal(a), None if b is None else Decimal(b))
    except DecimalException as e:
        name = type(e).__name__
        case["trap"] = {"kind": name[:1].lower() + name[1:], "text": str(e)}
    else:
        text = str(result)
        if len(text) <= LONG:
            case["result"] = text
        else:
            runs = [[ch, len(list(group))] for ch, group in itertools.groupby(text)]
            assert "".join(ch * n for ch, n in runs) == text
            case["result_runs"] = runs
    return case


def operand(rng: random.Random, low: int, high: int, zeros: bool = True) -> str:
    """A random operand: a sign, a coefficient of 1 to 60 digits (now and then zero) and an exponent
    in [low, high], lowered when needed so that the adjusted exponent is at most MAX_EMAX."""
    sign = "-" if rng.random() < 0.5 else ""
    if zeros and rng.random() < 0.03:
        digits = "0" * rng.randint(1, 3)
    else:
        n = rng.randint(1, 60)
        digits = str(rng.randint(1, 9)) + "".join(str(rng.randint(0, 9)) for _ in range(n - 1))
    exponent = min(rng.randint(low, high), int(MAXE) - len(digits) + 1)    # Decimal() refuses an adjusted one above
    return "%s%sE%d" % (sign, digits, exponent)


def batch(rng: random.Random, op: str) -> list:
    """PER_OPERATION random cases of op: exponents mostly in [-40, 40]; about one in twenty is placed near
    a limit of the context the operation works in."""
    max_emax = int(MAXE)
    cases = []
    for _ in range(PER_OPERATION):
        far = rng.random() < 0.05
        if op in ("add", "subtract"):
            if far:
                top = rng.randint(max_emax - 70, max_emax)
                a, b = operand(rng, top - 60, top), operand(rng, top - 60, top)
            else:
                a, b = operand(rng, -40, 40), operand(rng, -40, 40)
        elif op == "multiply":
            if far:
                half = (max_emax // 2) * rng.choice((1, -1))
                a, b = operand(rng, half - 60, half + 60), operand(rng, half - 60, half + 60)
            else:
                a, b = operand(rng, -40, 40), operand(rng, -40, 40)
        elif op == "divide":
            if far:
                ea = rng.choice((1, -1)) * (max_emax // 2 + rng.randint(-60, 60))
                eb = rng.choice((1, -1)) * (max_emax // 2 + rng.randint(-60, 60))
                a, b = operand(rng, ea, ea), operand(rng, eb, eb, zeros=False)
            else:
                a, b = operand(rng, -40, 40), operand(rng, -40, 40, zeros=False)
        else:
            a = operand(rng, -1000090, -999990) if far and rng.random() < 0.5 else \
                operand(rng, 999930, 1000000) if far else operand(rng, -60, 40)
            b = None
        cases.append(answer(op, a, b))
    return cases


def main(outdir: str) -> int:
    cases = []
    for op, pairs in HAND.items():
        for n, (a, b) in enumerate(pairs, 1):
            cases.append(dict(id="hand-%s-%d" % (op, n), **answer(op, a, b)))
    rng = random.Random(SEED)
    for op in ("add", "subtract", "multiply", "divide", "negate"):
        for n, case in enumerate(batch(rng, op), 1):
            cases.append(dict(id="seed-%s-%d" % (op, n), **case))
    with open(os.path.join(outdir, "cases.json"), "w", encoding="utf-8") as out:
        out.write("[\n" + ",\n".join(json.dumps(case, ensure_ascii=True) for case in cases) + "\n]\n")
    return 0


if __name__ == "__main__":
    if len(sys.argv) != 2:
        print(__doc__.splitlines()[2], file=sys.stderr)
        sys.exit(2)
    sys.exit(main(sys.argv[1]))
