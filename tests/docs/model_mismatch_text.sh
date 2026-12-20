#!/usr/bin/env bash
# Model chapter M8 (docs/tutorial/model/08-modules-and-extension.md) quotes, in its section "When another program
# installs a module", the mismatch of the space binding for its own database: 'erp' bound to the modules
# ('base' 'erp_model' 'erp_labels') while the database lists ('base' 'erp_model' 'erp_labels' 'erp_crm'). This
# guard builds that error with PBSpaceRegistries class >> mismatch:bound:listed: (the one place protoBaseST writes
# the text, decision P2-12) from those lists and checks that its messageText is the section's ```text block,
# exactly, so a change of the text fails here until the chapter follows. It needs no Python venv;
# examples/model/run_with_modules_database.sh checks the same text against a real second writer, with the venv.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$HERE/../.." && pwd)"
PROTOST="${PROTOST:-protost}"
command -v python3 >/dev/null 2>&1 || { echo "FAIL: python3 not found, the documentation guard cannot run"; exit 1; }
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
text="$(python3 -I - "$REPO/docs/tutorial/model/08-modules-and-extension.md" <<'PY'
import re, sys
body = open(sys.argv[1], encoding="utf-8").read()
section = body.split("### When another program installs a module", 1)
m = re.search(r"```text\n(.*?)\n```", section[1], re.S) if len(section) == 2 else None
print(m.group(1) if m else "")
PY
)"
[[ -n "$text" ]] || { echo "FAIL: M8 has no text block in its section 'When another program installs a module'"; exit 1; }
cat > "$WORK/mismatch.st" <<'ST'
Import from: 'protobase'.
[PBSpaceRegistries mismatch: 'erp' bound: #('base' 'erp_model' 'erp_labels')
    listed: #('base' 'erp_model' 'erp_labels' 'erp_crm')]
  on: PBValidationError do: [:e | e messageText displayNl].
ST
built="$(STPATH="$REPO/src${STPATH:+:$STPATH}" "$PROTOST" "$WORK/mismatch.st" 2>&1)"
if [[ "$built" != "$text" ]]; then
    echo "FAIL: M8's mismatch text is not what PBSpaceRegistries builds"
    echo "  chapter: $text"
    echo "  built:   $built"
    exit 1
fi
echo "M8's mismatch text is the one PBSpaceRegistries mismatch:bound:listed: builds"
