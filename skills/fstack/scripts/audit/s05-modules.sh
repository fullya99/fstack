#!/usr/bin/env bash
#
# audit/s05-modules.sh: section 5, modules without a page.
# Sourced by ctx-audit.sh, in its shell and in order. Not run on its own.

# --- 5. modules without a page ------------------------------------------------
echo
echo "5. Modules without a page"
SEC=5
SRC=""
for d in src lib app packages apps internal cmd services; do [ -d "$d" ] && SRC="$SRC $d"; done
if [ -n "$SRC" ]; then
  found=0
  for base in $SRC; do
    for m in $(find "$base" -mindepth 1 -maxdepth 1 -type d 2>/dev/null | sort); do
      name="$(basename "$m")"
      case "$name" in .*|__pycache__|node_modules|test|tests) continue ;; esac
      # A subproject that carries its own kit is not a module of the parent. Asking it for
      # a page here would push to duplicate its docs, which the convention forbids. It is
      # reported in section 1b as a separate level. A zone that carries its map is already
      # documented by it.
      [ -f "$m/CODEMAP.md" ] && continue
      if [ ! -f "${DOCS_DIR:-docs}/modules/$name.md" ]; then
        info "$m: no page ${DOCS_DIR:-docs}/modules/$name.md"
        found=$((found + 1))
      fi
    done
  done
  [ "$found" -eq 0 ] && ok "each top-level module has its page or its zone map"
  [ "$found" -gt 0 ] && info "not all deserve a page, see references/DOCS-SYSTEM.md"
else
  # No standard directory: a project made of scripts at the root has them as its modules.
  ROOT_SCRIPTS="$(find . -maxdepth 1 -type f \( -name '*.ps1' -o -name '*.psm1' -o -name '*.sh' -o -name '*.py' -o -name '*.rb' -o -name '*.pl' \) 2>/dev/null | sed 's|^\./||' | sort)"
  NB_RS=0
  [ -n "$ROOT_SCRIPTS" ] && NB_RS="$(printf '%s\n' "$ROOT_SCRIPTS" | wc -l | tr -d ' ')"
  if [ "$NB_RS" -ge 3 ]; then
    if [ -f CODEMAP.md ]; then
      CM_TXT="$(cat CODEMAP.md)"
      found=0
      while IFS= read -r s; do
        if ! cited_by_name "$CM_TXT" "$s"; then
          info "$s: root script not cited in CODEMAP.md"
          found=$((found + 1))
        fi
      done <<EOT
$ROOT_SCRIPTS
EOT
      if [ "$found" -eq 0 ]; then
        ok "no standard source directory, the $NB_RS root scripts are the modules and each is cited in CODEMAP.md"
      else
        info "no standard source directory, the $NB_RS root scripts are the modules, $found not cited in CODEMAP.md"
      fi
    else
      info "no standard source directory, the $NB_RS root scripts are the modules of the project"
    fi
  else
    info "no standard source directory detected"
  fi
fi


# A part ends on a zero status: under set -e, a last test that fails would stop the audit.
:
