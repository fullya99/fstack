#!/usr/bin/env bash
#
# audit/s08-markers.sh: section 8, markers left in the code.
# Sourced by ctx-audit.sh, in its shell and in order. Not run on its own.

# --- 8. markers left in the code ----------------------------------------------
echo
echo "8. Markers in the code"
SEC=8
MARK="$(grep -rIn --exclude-dir=.git --exclude-dir=node_modules --exclude-dir=archives \
        --exclude-dir=.venv --exclude-dir=dist --exclude-dir=build \
        -E '(TODO|FIXME|HACK|XXX)[:( ]' . 2>/dev/null | grep -vc '^$' || true)"
if [ "${MARK:-0}" -gt 0 ]; then
  info "${MARK} TODO/FIXME/HACK marker(s). The ones that matter must be in TODOS.md"
else
  ok "no marker"
fi


# A part ends on a zero status: under set -e, a last test that fails would stop the audit.
:
