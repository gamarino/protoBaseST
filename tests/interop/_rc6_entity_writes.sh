#!/usr/bin/env bash
# Helper (never run as a test): the rc6 half of the entity-write tests of phase 5, Task 9.
#   _rc6_entity_writes.sh run CASES GROUP   proto_db v2.0.0rc6 runs the cases of GROUP in the case file CASES
#                                           (py_rc6_entity_writes.py run), the module ew_base on its path
#                                           (rc6_entity_modules), and rc6's tests/unit/semantic_modules
#                                           read from the tag (../ProtoBase, read only); prints one JSON
#                                           line per case.
# Exit 77 without the rc6 venv (env_rc6.sh); otherwise the script's exit status.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=env_rc6.sh
source "$HERE/env_rc6.sh"
export PYTHONDONTWRITEBYTECODE=1
# A case may install a module of rc6's tests/unit/semantic_modules: the script imports its file from the tag.
RC6_REPO="${PROTOBASE_REPO:-$HERE/../../../ProtoBase}"
RC6_TAG_COMMIT="$(sed -n 's/^TAG_COMMIT="\(.*\)"$/\1/p' "$HERE/setup_venv_rc6.sh")"
export RC6_REPO RC6_TAG_COMMIT
PYTHONPATH="$PYTHONPATH_RC6:$HERE/rc6_entity_modules" "$PY_RC6" "$HERE/py_rc6_entity_writes.py" "$@"
