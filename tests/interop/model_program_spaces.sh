#!/usr/bin/env bash
# The spaces of the model programs whose modules exist only inside the program, answered on both sides (phase 5 fix
# wave, final review F6; acceptance item 2 of the phase: st_semantic_to_py.sh over every space a Smalltalk program
# wrote, with identical answers).
#
# examples/model/07_declaring_a_model_1_simple.st (m07_1) and 07_declaring_a_model_exercises.st (m07_x) declare the
# module shop_model inside the program, and 08_modules_and_extension_4_install.st (m08_4) the modules erp_finance and
# erp_export. No module file of proto_db or of src/ holds them, so neither side could answer the spaces those programs
# write: rc6 has no Python module of those names, and _st_rc6_semantic_replay.st imported a fixed list of files.
# tests/interop/model_modules/ holds both halves: the Smalltalk declarations copied verbatim from the programs
# (_shop_model.st, _erp_finance.st, _erp_export.st) and their Python translations (shop_model.py, erp_finance.py,
# erp_export.py).
#
# The test:
#   1. checks that each Smalltalk copy is, line for line, the declaration in every program it names (a copy that
#      drifted from its program fails here, before anything runs);
#   2. runs the three programs with TMPDIR in its work directory, so the spaces they leave (FileSystem temp /
#      pbst-model-<label>-...) are its own, and checks each one's EXPECT line;
#   3. runs st_semantic_to_py.sh --written over each space, with model_modules and rc6's examples/tutorial (erp_model)
#      on PYTHONPATH and the Smalltalk copies in ST_EXTRA_MODULES: rc6's verifier and identical dumps (1), rc6's sweeps
#      answered alike by protoBaseST (2) and the recomposed catalog (3), "3 checks, 0 failed" for each space.
# Exit 0 when all pass, 1 otherwise; 77 without the rc6 venv. The work directory is a new mktemp -d under
# $WORK/scratch when WORK is set, else under tests/interop/out; it is kept.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
# shellcheck source=env_rc6.sh
source "$HERE/env_rc6.sh"
PROTOST="${PROTOST:-protost}"
MODS="$HERE/model_modules"
MODEL="$REPO/examples/model"
fail=0
bad() { echo "FAIL: $*"; fail=1; }

# 1. The copies are the programs' declarations.
"$PY_RC6" -I - "$MODS" "$MODEL" <<'PY' || fail=1
import sys, os
mods, model = sys.argv[1], sys.argv[2]
copies = {"_shop_model.st": ["07_declaring_a_model_1_simple.st", "07_declaring_a_model_exercises.st"],
          "_erp_finance.st": ["08_modules_and_extension_4_install.st", "08_modules_and_extension_1_simple.st"],
          "_erp_export.st": ["08_modules_and_extension_4_install.st", "08_modules_and_extension_1_simple.st"]}
bad = 0
for copy, programs in copies.items():
    lines = open(os.path.join(mods, copy), encoding="utf-8").read().split("\n")
    start = next(i for i, l in enumerate(lines) if l.startswith("PBModule subclass:"))
    block = [l for l in lines[start:] if l.strip()]
    for program in programs:
        text = [l for l in open(os.path.join(model, program), encoding="utf-8").read().split("\n")]
        found = any(text[i:i + len(block)] == block for i in range(len(text)))
        if not found:
            print(f"FAIL: 1 {copy} is not the declaration of {program} (copy it again, verbatim)")
            bad = 1
if not bad:
    print(f"ok: 1 the {len(copies)} module copies are their programs' declarations, line for line")
sys.exit(bad)
PY

if [[ -n "${WORK:-}" ]]; then mkdir -p "$WORK/scratch"; work="$(mktemp -d "$WORK/scratch/model-program-spaces.XXXXXX")"
else mkdir -p "$HERE/out"; work="$(mktemp -d "$HERE/out/model-program-spaces.XXXXXX")"; fi
mkdir -p "$work/tmp"

# 2. The programs, and their spaces.
declare -A PROGRAM=([m07_1]=07_declaring_a_model_1_simple.st [m07_x]=07_declaring_a_model_exercises.st
                    [m08_4]=08_modules_and_extension_4_install.st)
declare -A EXTRA=([m07_1]="$MODS/_shop_model.st" [m07_x]="$MODS/_shop_model.st"
                  [m08_4]="$MODS/_erp_finance.st,$MODS/_erp_export.st")
for label in m07_1 m07_x m08_4; do
    program="${PROGRAM[$label]}"
    want="$(head -n 1 "$MODEL/$program" | sed -n 's/^"EXPECT: \(.*\)"$/\1/p')"
    got="$(cd "$MODEL" && TMPDIR="$work/tmp" STPATH="$REPO/src" "$PROTOST" "$program" 2> "$work/$label.err" \
        | sed '/^[[:space:]]*$/d' | tail -n 1)"
    if [[ "$got" != "$want" ]]; then bad "2 $program printed '$got', not '$want' ($(tail -n 2 "$work/$label.err" | cut -c1-200))"; continue; fi
    spaces=( "$work"/tmp/pbst-model-"$label"-* )
    if [[ ${#spaces[@]} -ne 1 || ! -d "${spaces[0]}" ]]; then bad "2 $program left ${#spaces[@]} spaces named pbst-model-$label-*"; continue; fi
    echo "ok: 2 $program: '$got', its space ${spaces[0]##*/}"
    # 3. Both sides over the space.
    res="$(cd "$REPO" && PYTHONPATH="$MODS:$HERE/.venv-rc6/protobase/examples/tutorial" ST_EXTRA_MODULES="${EXTRA[$label]}" \
        bash "$HERE/st_semantic_to_py.sh" --written "${spaces[0]}" "$label" 2>&1)"
    summary="$(printf '%s\n' "$res" | grep '^st_semantic_to_py:' | tail -n 1)"
    if [[ "$summary" == *": 3 checks, 0 failed"* ]]; then
        echo "ok: 3 $label: st_semantic_to_py.sh --written: rc6's verifier, identical dumps, rc6's sweeps answered alike, the catalog recomposed"
    else
        printf '%s\n' "$res" | grep '^FAIL' | cut -c1-300
        bad "3 $label: st_semantic_to_py.sh --written did not pass: ${summary:-no summary}"
    fi
done
[[ $fail -eq 0 ]] && echo "model_program_spaces: the spaces of m07_1, m07_x and m08_4 answered alike on both sides (files in $work)"
exit $fail
