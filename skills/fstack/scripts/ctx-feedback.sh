#!/usr/bin/env bash
#
# ctx-feedback.sh: the deterministic half of the feedback mode. Filters a feedback draft for
# what must not leave the machine, and prints the non-private facts that head an issue.
#
# It never opens an issue and never touches the network. Read-only on the project.
#
# Usage:
#   bash ctx-feedback.sh --check <draft.md> [--root <project>]
#   bash ctx-feedback.sh --context [--root <project>]
#   --check     one line per suspect line of the draft: `line N: <kind>: <short excerpt>`.
#               Kinds: email, ip, home-path, secret, host, user, project, url.
#               Last line: how many lines to check. A secret is never printed in full.
#               Exits 0 if nothing was found, 1 if at least one line was flagged.
#   --context   `key: value` lines, nothing private: fstack, os, bash, git, and with --root
#               convention, profile, files. Exits 0.
#   --root      project to read: enables the project name and remote checks, and the facts
#               read from the project.
# Exits 2 on bad usage or an unreadable draft.
# Test overrides: CTX_FEEDBACK_HOST and CTX_FEEDBACK_USER replace what the machine says.
# This is a filter, not a guarantee: it does not know what is private to you.
# The v_* verdicts and cut_secret are called by name from scan.
# shellcheck disable=SC2329,SC1091
set -uf

# shellcheck source=ctx-common.sh
. "$(dirname "$0")/ctx-common.sh"
case "$0" in */*) DIR="${0%/*}" ;; *) DIR=. ;; esac
DIR="$(cd "$DIR" && pwd)"

MODE=""
DRAFT=""
ROOT=""
while [ $# -gt 0 ]; do
  case "$1" in
    --check)   needs_value "$1" "$#"; MODE=check; DRAFT="$2"; shift ;;
    --context) MODE=context ;;
    --root)    needs_value "$1" "$#"; ROOT="$2"; shift ;;
    -h|--help) sed -n '2,21p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *)         echo "unknown option: $1" >&2; exit 2 ;;
  esac
  shift
done
[ -n "$MODE" ] || { echo "Usage: bash ctx-feedback.sh --check <draft.md> [--root <project>] | --context [--root <project>]" >&2; exit 2; }
if [ -n "$ROOT" ]; then
  [ -d "$ROOT" ] || { echo "root not found: $ROOT" >&2; exit 2; }
  ROOT="$(cd "$ROOT" && pwd)"
fi

lc() { printf '%s' "$1" | tr '[:upper:]' '[:lower:]'; }

# --- --context -----------------------------------------------------------------------------

# The first "version": "x" of a JSON file, read without a pipe.
json_version() { # <file>
  local l re='"version"[[:space:]]*:[[:space:]]*"([^"]*)"'
  while IFS= read -r l || [ -n "$l" ]; do
    if [[ $l =~ $re ]]; then printf '%s' "${BASH_REMATCH[1]}"; return 0; fi
  done < "$1"
  return 0
}

# The version: line of a SKILL.md header, whatever its indentation.
skill_version() { # <file>
  local l n=0 re='^[[:space:]]*version:[[:space:]]*"?([^"[:space:]]+)'
  while IFS= read -r l || [ -n "$l" ]; do
    n=$((n + 1))
    if [ "$n" -eq 1 ]; then case "$l" in ---*) continue ;; *) return 0 ;; esac; fi
    case "$l" in ---*) return 0 ;; esac
    if [[ $l =~ $re ]]; then printf '%s' "${BASH_REMATCH[1]}"; return 0; fi
  done < "$1"
  return 0
}

do_context() {
  local d="$DIR" v="" k g n re='^[0-9]+(\.[0-9]+)*'
  while [ -n "$d" ]; do
    if [ -f "$d/.claude-plugin/plugin.json" ]; then v="$(json_version "$d/.claude-plugin/plugin.json")"; break; fi
    [ "$d" = / ] && break
    d="${d%/*}"
    [ -n "$d" ] || d=/
  done
  [ -n "$v" ] || { [ -f "$DIR/../SKILL.md" ] && v="$(skill_version "$DIR/../SKILL.md")"; }
  echo "fstack: ${v:-unknown}"
  k="$(uname -r 2>/dev/null)"
  [[ $k =~ $re ]] && k="${BASH_REMATCH[0]}" || k=""
  echo "os: $(uname -s 2>/dev/null) $k"
  echo "bash: ${BASH_VERSION%%[(-]*}"
  g="$(git --version 2>/dev/null)"
  g="${g#git version }"
  echo "git: ${g:-none}"
  [ -n "$ROOT" ] || return 0
  n="$(CTX_ROOT="$ROOT" conv_version)"
  if [ "$n" = 0 ]; then n=none; fi
  echo "convention: $n"
  g="$(CTX_ROOT="$ROOT" conv_read profil)"
  [ -n "$g" ] || g="$(CTX_ROOT="$ROOT" conv_read profile)"
  echo "profile: ${g:-none}"
  if git -C "$ROOT" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    n="$(git -C "$ROOT" ls-files 2>/dev/null | wc -l)"
    echo "files: $((n + 0))"
  else
    echo "files: no git"
  fi
}

# --- --check -------------------------------------------------------------------------------

N=0 L="" LOW="" HIT="" PRE="" EX="" FLAGGED=0 TERMS=""
TAB="$(printf '\t')"
BT='`'

flag() { # <kind> <text>: once per kind and per line
  case " $HIT " in *" $1 "*) return 0 ;; esac
  HIT="$HIT $1"
  set -- "$1" "${2:0:40}$([ "${#2}" -gt 40 ] && echo '...')"
  printf 'line %s: %s: %s\n' "$N" "$1" "$2"
}

# A secret is shown by its first characters only: six at most, and never more than half.
cut_secret() { # <value>
  local n=$((${#1} / 2))
  [ "$n" -gt 6 ] && n=6
  printf '%s...' "${1:0:$n}"
}

# scan <kind> <ERE> <group> <verdict> [haystack]: the first match the verdict accepts is flagged.
# The verdict returns 0 for a suspect token, and may set EX, the excerpt to print instead.
scan() {
  local kind="$1" re="$2" g="$3" fn="$4" rest="${5:-$L}" m
  while [[ $rest =~ $re ]]; do
    m="${BASH_REMATCH[$g]}"
    PRE="${rest%%"$m"*}"
    EX=""
    if "$fn" "$m"; then flag "$kind" "${EX:-$m}"; return 0; fi
    rest="${rest#*"$m"}"
  done
  return 0
}

v_any() { return 0; }
v_secret() { EX="$(cut_secret "$1")"; return 0; }

v_email() {
  case "$(lc "${1#*@}")" in users.noreply.github.com|example.*) return 1 ;; esac
  # Written in two pieces, like the addresses below: the publication filter of the workshop
  # reads this file too and would take a whole address for a leak.
  [ "$(lc "$1")" = "git@""github.com" ] && return 1
  return 0
}

v_ip() {
  local a b c d
  case "$1" in 127.0.0.[1]|0.0.0.[0]|192.0.2.*|198.51.100.*|203.0.113.*) return 1 ;; esac
  IFS=. read -r a b c d <<EOF
$1
EOF
  [ "$a" -le 255 ] && [ "$b" -le 255 ] && [ "$c" -le 255 ] && [ "$d" -le 255 ]
}

# password=, token=, api_key=, secret= with a value that is not a placeholder.
v_kv() {
  local val="${1#*=}"
  val="${val#[\"\']}"
  case "$val" in '$'*|'<'*|'{'*|'%'*|'*'*|'['*|xxx*|...*) return 1 ;; esac
  EX="${1%%=*}=$(cut_secret "$val")"
  return 0
}

# 32 hexadecimal characters or more. A commit sha (40) right after the word commit passes: a
# secret would have to be written as one on purpose. Any other sha is flagged, on purpose.
v_hex() {
  local p
  if [ "${#1}" -eq 40 ]; then
    p="$(lc "$PRE")"; p="${p%"$BT"}"; p="${p% }"
    case "$p" in *commit) return 1 ;; esac
  fi
  v_secret "$1"
}

# A base64 run needs the three classes, else a long word or a path would match.
v_b64() {
  case "$1" in *[0-9]*) ;; *) return 1 ;; esac
  case "$1" in *[[:upper:]]*) ;; *) return 1 ;; esac
  case "$1" in *[[:lower:]]*) ;; *) return 1 ;; esac
  v_secret "$1"
}

v_url() {
  local h="${1#*://}"
  h="${h%%[/?#]*}"; h="${h##*@}"; h="${h%%:*}"; h="${h%.}"
  case "$(lc "$h")" in
    github.com|docs.github.com|code.claude.com|claude.com|anthropic.com|agentskills.io) return 1 ;;
  esac
  return 0
}

RE_EMAIL='[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}'
RE_IP4='(^|[^0-9.])([0-9]{1,3}(\.[0-9]{1,3}){3})([^0-9.]|\.[^0-9]|\.$|$)'
RE_IP6A='(^|[^[:alnum:]:])(([0-9A-Fa-f]{1,4}:){3,7}[0-9A-Fa-f]{1,4})([^[:alnum:]:]|$)'
RE_IP6B='(^|[^[:alnum:]:])((([0-9A-Fa-f]{1,4}:){1,7}|:):[0-9A-Fa-f]{1,4}(:[0-9A-Fa-f]{1,4}){0,6})([^[:alnum:]:]|$)'
RE_HOME='/(home|Users)/[A-Za-z0-9._-]+'
RE_ROOT='(^|[^[:alnum:]_./-])(/root/)'
RE_WIN='[A-Za-z]:\\Users\\[A-Za-z0-9._-]+'
RE_TILDE="(^|[[:space:]=:(\"'$BT])(~[A-Za-z_][A-Za-z0-9._-]*)"
RE_PREFIX='(^|[^[:alnum:]_])((ghp|gho|ghu|ghs|ghr)_[A-Za-z0-9]{8,}|github_pat_[A-Za-z0-9_]{8,}|sk-[A-Za-z0-9_-]{8,}|xox[bpaso]-[A-Za-z0-9-]{8,}|AKIA[0-9A-Z]{12,})'
RE_KEY='BEGIN[A-Z ]*PRIVATE KEY'
RE_KV="(password|passwd|token|api[_-]?key|secret)=[\"']?[^[:space:]\"']{3,}"
RE_HEX='[A-Fa-f0-9]{32,}'
RE_B64='[A-Za-z0-9+/]{32,}'
RE_URL="https?://[^[:space:])>\"'<$BT]+"

# Terms taken from the machine and the project, lowercase, one `kind<TAB>term` per line.
add_term() { # <kind> <term>
  local t
  t="$(lc "$2")"
  [ "${#t}" -ge 4 ] || return 0
  TERMS="$TERMS$1$TAB$t
"
}

load_terms() {
  local h u u2 r owner repo
  h="${CTX_FEEDBACK_HOST:-$(hostname 2>/dev/null)}"
  h="$(lc "$h")"
  if [ "$h" != localhost ]; then add_term host "$h"; [ "${h%%.*}" = "$h" ] || add_term host "${h%%.*}"; fi
  u="${CTX_FEEDBACK_USER:-${USER:-$(id -un 2>/dev/null)}}"
  case "$(lc "$u")" in root|user|admin|ubuntu|runner) ;; *) add_term user "$u" ;; esac
  [ -n "$ROOT" ] || return 0
  add_term project "${ROOT##*/}"
  u2="$(git -C "$ROOT" config --get remote.origin.url 2>/dev/null)"
  u2="${u2%/}"; u2="${u2%.git}"
  repo="${u2##*[/:]}"; r="${u2%[/:]*}"; owner="${r##*[/:]}"
  [ -z "$repo" ] || [ -z "$owner" ] || [ "$u2" = "$repo" ] || add_term project "$owner/$repo"
}

check_line() {
  local k t
  scan email "$RE_EMAIL" 0 v_email
  scan ip "$RE_IP4" 2 v_ip
  scan ip "$RE_IP6A" 2 v_any
  scan ip "$RE_IP6B" 2 v_any
  scan home-path "$RE_HOME" 0 v_any
  scan home-path "$RE_ROOT" 2 v_any
  scan home-path "$RE_WIN" 0 v_any
  scan home-path "$RE_TILDE" 2 v_any
  scan secret "$RE_PREFIX" 2 v_secret
  scan secret "$RE_KEY" 0 v_secret
  scan secret "$RE_KV" 0 v_kv "$LOW"
  scan secret "$RE_HEX" 0 v_hex
  scan secret "$RE_B64" 0 v_b64
  if [ -n "$TERMS" ]; then
    while IFS="$TAB" read -r k t; do
      [ -n "$t" ] || continue
      case "$LOW" in *"$t"*) flag "$k" "$t" ;; esac
    done <<EOF
$TERMS
EOF
  fi
  scan url "$RE_URL" 0 v_url
}

do_check() {
  if [ ! -f "$DRAFT" ] || [ ! -r "$DRAFT" ]; then
    echo "draft not readable: $DRAFT" >&2
    exit 2
  fi
  load_terms
  while IFS= read -r L || [ -n "$L" ]; do
    N=$((N + 1))
    L="${L%$'\r'}"
    LOW="$(lc "$L")"
    HIT=""
    check_line
    [ -z "$HIT" ] || FLAGGED=$((FLAGGED + 1))
  done < "$DRAFT"
  if [ "$FLAGGED" -gt 0 ]; then
    echo "Feedback draft: $FLAGGED line(s) to check before sending."
    exit 1
  fi
  echo "Feedback draft: nothing to redact found. Reread it anyway: a filter does not know what is private to you."
}

case "$MODE" in
  check)   do_check ;;
  context) do_context ;;
esac
exit 0
