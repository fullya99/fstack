#!/usr/bin/env bash
#
# scripts/fstack-gate.sh: runs fstack's checks (the audit and the claim check) in a fresh clone,
# a CI job or a Stop hook, where the fstack plugin is not installed.
#
# Usage:
#   bash scripts/fstack-gate.sh --ci          # exit 1 on a blocker or a false claim
#   bash scripts/fstack-gate.sh --hook        # for a Stop hook, exit 0 or 2, never 1
#
# It looks for the fstack skill folder, the one that holds scripts/ctx-gate.sh, in this order:
#   1. FSTACK_SKILL, a path you set
#   2. the plugin cache of this machine, the highest version
#   3. a shallow clone of FSTACK_REPO at FSTACK_REF, kept under ${TMPDIR:-/tmp}
# Then it passes its arguments to ctx-gate.sh. Found nothing: it says so on standard error and
# exits 0 with --hook, 1 with --ci.
#
# FSTACK_REF pins the clone to a tag. Setup writes it from the installed version. Without a pin
# no clone is tried: an unpinned clone drifts.
# No set -e: a hook must not die on an unexpected status.
set -u

FSTACK_REPO="${FSTACK_REPO:-https://github.com/fullya99/fstack.git}"
FSTACK_REF="${FSTACK_REF:-}"
[ -n "$FSTACK_REF" ] || FSTACK_REF='{{FSTACK_REF}}'   # setup replaces the placeholder

HOOK=0
for arg in "$@"; do
  case "$arg" in --hook) HOOK=1 ;; esac
done

# The exit when nothing is found, or when the checks cannot start.
not_found() {
  echo "fstack-gate: $1" >&2
  if [ "$HOOK" -eq 1 ]; then exit 0; fi
  exit 1
}

has_gate() { [ -f "$1/scripts/ctx-gate.sh" ]; }

find_skill() {
  local d
  # 1. a path you set
  if [ -n "${FSTACK_SKILL:-}" ] && has_gate "$FSTACK_SKILL"; then
    echo "$FSTACK_SKILL"; return 0
  fi
  # 2. the plugin cache, highest version first. Each number of the version directory is padded
  #    so that 1.0.10 comes after 1.0.9, and a pre-release after the plain version below it.
  for d in $(find "$HOME/.claude/plugins/cache" -maxdepth 5 -type d -path '*/skills/fstack' 2>/dev/null \
      | awk -F/ '{n=split($(NF-2),a,/[.-]/); printf "%08d%08d%08d%d%08d\t%s\n",a[1],a[2],a[3],(n>3?0:1),a[5],$0}' \
      | sort -r | cut -f2-); do
    if has_gate "$d"; then echo "$d"; return 0; fi
  done
  # 3. a shallow clone at the pinned tag
  case "$FSTACK_REF" in ''|'{{'*) return 1 ;; esac
  local tmp key dest
  tmp="${TMPDIR:-/tmp}"
  [ -d "$tmp" ] || tmp=/tmp
  key="$(printf '%s@%s' "$FSTACK_REPO" "$FSTACK_REF" | cksum | cut -d' ' -f1)"
  dest="$tmp/fstack-skill-$key"
  # On a shared machine another account can plant this folder, and the hook would run its
  # ctx-gate.sh. Only a folder of the current user is reused. Another one is not removed
  # either: it is treated as not found.
  if [ -e "$dest" ] || [ -L "$dest" ]; then
    if [ ! -O "$dest" ]; then
      echo "fstack-gate: $dest is not owned by the current user, not used." >&2
      return 1
    fi
  fi
  if has_gate "$dest/skills/fstack"; then echo "$dest/skills/fstack"; return 0; fi
  command -v git >/dev/null 2>&1 || return 1
  rm -rf "$dest.part"
  if GIT_TERMINAL_PROMPT=0 git clone -q --depth 1 --branch "$FSTACK_REF" "$FSTACK_REPO" "$dest.part" >/dev/null 2>&1 \
     && has_gate "$dest.part/skills/fstack"; then
    rm -rf "$dest"
    mv "$dest.part" "$dest" 2>/dev/null || return 1
    echo "$dest/skills/fstack"; return 0
  fi
  rm -rf "$dest.part"
  return 1
}

SKILL_DIR="$(find_skill)" || not_found "fstack not found. Set FSTACK_SKILL, install the plugin, or set FSTACK_REPO and FSTACK_REF."

bash "$SKILL_DIR/scripts/ctx-gate.sh" "$@"
rc=$?
if [ "$HOOK" -eq 1 ]; then
  case "$rc" in 0|2) exit "$rc" ;; *) exit 0 ;; esac
fi
exit "$rc"
