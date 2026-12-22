#!/usr/bin/env bash
# The test of model chapters M0 to M3: runs examples/model/run_with_erp_database.sh for chapters 00 01 02 03 (one of the two
# runner entries of that script, finding L248 of the phase-3 final review; see its header).
exec "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/run_with_erp_database.sh" 00 01 02 03
