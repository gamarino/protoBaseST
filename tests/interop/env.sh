# Sourced by interop tests. Sets PY, PYTHONPATH and PROTOST for proto_db v2.0.0rc6, the interop reference
# since phase 4 Task 17 (decision P4-92; P4-20), or skips (exit 77) without the rc6 venv; a venv that holds
# another proto_db than setup_venv_rc6.sh pins fails (exit 1). The checks are env_rc6.sh's. A harness kept on
# v2.0.0rc4 as a legacy read sources env_rc4.sh instead (the same exports, for the rc4 venv).
_env_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=env_rc6.sh
source "$_env_dir/env_rc6.sh"
unset _env_dir
export PY="$PY_RC6"
export PYTHONPATH="$PYTHONPATH_RC6"
