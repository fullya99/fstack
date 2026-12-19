#!/usr/bin/env bash
#
# audit/s12-harness.sh: section 12, the harness around the instructions.
# Sourced by ctx-audit.sh, in its shell and in order. Not run on its own.

# --- 12. harness ----------------------------------------------------------------
# What enforces a rule instead of asking the model to remember it: deny rules, a Stop hook,
# the project's own check script, a CI job, CODEOWNERS, REVIEW.md, a verify skill. The section
# reads the project's own files only and writes information lines, never a warning: a project
# is free to hold none of these. A setting is counted, never printed.
echo
echo "12. Harness"
SEC=12

# The number a jq filter returns for a settings file. S12_N holds it. Code 1 when the file
# cannot be read as JSON, when jq is missing or when the filter does not give a number.
S12_N=""
S12_NOJQ=0
s12_count() { # <file> <jq filter>
  local out
  S12_N=""
  command -v jq >/dev/null 2>&1 || { S12_NOJQ=1; return 1; }
  out="$(jq -r "$2" "$1" 2>/dev/null)" || return 1
  case "$out" in ''|*[!0-9]*) return 1 ;; esac
  S12_N="$out"
  return 0
}

S12_ABSENT=""
s12_absent() { S12_ABSENT="${S12_ABSENT:+$S12_ABSENT, }$1"; return 0; }

# Deny rules and Stop hook, from .claude/settings.json.
if [ -f .claude/settings.json ]; then
  if s12_count .claude/settings.json '(.permissions.deny // []) | length'; then
    if [ "$S12_N" -gt 0 ]; then
      info ".claude/settings.json: $S12_N deny rule(s), counted and not listed"
    else
      s12_absent "deny rules"
    fi
    if s12_count .claude/settings.json '(.hooks.Stop // []) | length' && [ "$S12_N" -gt 0 ]; then
      info ".claude/settings.json: Stop hook declared ($S12_N entry(ies))"
    else
      s12_absent "Stop hook"
    fi
  elif [ "$S12_NOJQ" -eq 1 ]; then
    info ".claude/settings.json: present, not read (jq is missing)"
  else
    info ".claude/settings.json: present, not read (not valid JSON)"
  fi
else
  s12_absent "deny rules"
  s12_absent "Stop hook"
fi

# The project's own check script, a CI job, CODEOWNERS, REVIEW.md, a verify skill.
if [ -f scripts/check.sh ]; then
  info "scripts/check.sh present"
else
  s12_absent "scripts/check.sh"
fi

s12_ci=0
if [ -d .github/workflows ]; then
  s12_ci="$(find .github/workflows -maxdepth 1 -type f \( -name '*.yml' -o -name '*.yaml' \) 2>/dev/null | wc -l | tr -d ' ')"
fi
if [ "${s12_ci:-0}" -gt 0 ]; then
  info "CI: $s12_ci workflow file(s) in .github/workflows"
elif [ -f .gitlab-ci.yml ]; then
  info "CI: .gitlab-ci.yml present"
else
  s12_absent "CI job"
fi

s12_co=""
for s12_f in CODEOWNERS .github/CODEOWNERS docs/CODEOWNERS; do
  if [ -f "$s12_f" ]; then s12_co="$s12_f"; break; fi
done
if [ -n "$s12_co" ]; then
  info "CODEOWNERS present ($s12_co)"
else
  s12_absent "CODEOWNERS"
fi

if [ -f REVIEW.md ]; then
  info "REVIEW.md present"
else
  s12_absent "REVIEW.md"
fi

if [ -f .claude/skills/verify/SKILL.md ] || [ -f .claude/commands/verify.md ]; then
  info "verify skill present"
else
  s12_absent "verify skill"
fi

# A broad allow rule in the local settings: counted, never copied.
if [ -f .claude/settings.local.json ]; then
  if s12_count .claude/settings.local.json '["Bash","Bash(*)","Bash(:*)","Bash(git push *)","Bash(git push:*)","Bash(git push*)","Bash(git push)"] as $w | [(.permissions.allow // [])[] | select(. as $r | any($w[]; . == $r))] | length'; then
    if [ "$S12_N" -gt 0 ]; then
      info ".claude/settings.local.json: $S12_N broad allow rule(s) (any Bash command, or git push), counted and not listed"
    fi
  elif [ "$S12_NOJQ" -eq 1 ]; then
    info ".claude/settings.local.json: present, not read (jq is missing)"
  else
    info ".claude/settings.local.json: present, not read (not valid JSON)"
  fi
fi

if [ -n "$S12_ABSENT" ]; then
  info "not in place: $S12_ABSENT. A rule that must hold without condition needs one of them, see references/HARD-RULES.md"
fi

# A part ends on a zero status: under set -e, a last test that fails would stop the audit.
:
