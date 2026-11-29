#!/usr/bin/env bash
#
# audit/s02-freshness.sh: section 2, freshness of the pillars.
# Sourced by ctx-audit.sh, in its shell and in order. Not run on its own.

# --- 2. freshness -------------------------------------------------------------
echo
echo "2. Freshness"
SEC=2
# The log format comes from the block, otherwise from what the CHANGELOG contains. The
# date of the last entry is read with the pattern of that format, outside code blocks.
CL_FORMAT="$(log_detect CHANGELOG.md)"
CL_DATE=""
if [ -f CHANGELOG.md ] && [ -n "$CL_FORMAT" ]; then
  CL_DATE="$(awk '/^[ \t]*```/{c=!c; next} !c' CHANGELOG.md \
             | grep -E "$(log_pattern "$CL_FORMAT")" | sed -n '1p' \
             | grep -oE '[0-9]{4}-[0-9]{2}-[0-9]{2}' | sed -n '1p' || true)"
  if [ -n "$(conv_log_format)" ]; then
    info "log CHANGELOG.md: format $CL_FORMAT, declared by the block"
  else
    info "log CHANGELOG.md: format $CL_FORMAT, found in the file"
  fi
fi
if [ -n "$CL_DATE" ]; then
  days_since "$CL_DATE"; d="$DAYS"
  if [ -n "$d" ] && [ "$d" -gt 30 ]; then
    warn "last CHANGELOG entry on $CL_DATE, that is $d days"
  else
    ok "last CHANGELOG entry on $CL_DATE"
  fi
else
  warn "no dated entry in CHANGELOG.md (recognized formats: ## YYYY-MM-DD, ## [x] - YYYY-MM-DD, [YYYY-MM-DD] [TYPE])"
fi

# The map date: its update line, outside the contexte:convention block (a path date in
# `exceptions:` is not its own). Without that line, the first date outside the block. A
# dated pitfall line only comes first in that fallback.
CM_DATE=""
if [ -f CODEMAP.md ]; then
  CM_OUTSIDE_BLOCK="$(awk '/<!-- contexte:convention/{b=1} !b{print} b && /-->/{b=0}' CODEMAP.md)"
  CM_DATE="$(printf '%s\n' "$CM_OUTSIDE_BLOCK" \
             | grep -iE '(mise +[^ ]+ +jour|last +updated)' \
             | grep -oE '[0-9]{4}-[0-9]{2}-[0-9]{2}' | sed -n '1p' || true)"
  [ -n "$CM_DATE" ] || CM_DATE="$(printf '%s\n' "$CM_OUTSIDE_BLOCK" \
             | grep -oE '[0-9]{4}-[0-9]{2}-[0-9]{2}' | sed -n '1p' || true)"
fi
[ -n "$CM_DATE" ] && info "CODEMAP dated $CM_DATE" || warn "CODEMAP.md without an update date"

if [ -f TODOS.md ]; then
  # A heading is enough, with the same pattern as section 10: "État de reprise" has no article.
  if grep -qiE "$RE_RESUME" TODOS.md || grep -qiE "^## .*($RE_BLOCK)" TODOS.md; then
    # The block date, from the heading that contains "resume" to the next heading: a date at
    # the top of the file or of a higher section is not the state's.
    TD_DATE="$(awk -v re="$RE_BLOCK" '/^## /{ if (inside) exit; if (tolower($0) ~ re) inside=1 } inside{print}' TODOS.md \
               | grep -oE '[0-9]{4}-[0-9]{2}-[0-9]{2}' | sed -n '1p' || true)"
    days_since "${TD_DATE:-}"; d="$DAYS"
    if [ -n "$d" ] && [ "$d" -gt 14 ]; then
      warn "Resume state block dated $TD_DATE, that is $d days"
    else
      ok "Resume state block present (${TD_DATE:-no date})"
    fi
  else
    warn "TODOS.md has no '$RESUME_LABEL' block, a cold restart would lose the thread"
  fi
fi


# A part ends on a zero status: under set -e, a last test that fails would stop the audit.
:
