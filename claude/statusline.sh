#!/usr/bin/env bash
# Claude Code statusline — theme-driven, runtime-loaded.
#
# At install time, __THEME_DIR_PLACEHOLDER__ below is replaced with the absolute
# path to ~/.claude/cli-theme-kit/<slug>/ (see apply-claude-settings.sh). At
# runtime this script reads palette + labels from that dir's theme.json each
# invocation — so editing theme.json updates the statusline instantly without
# reinstalling.
#
# stdin: Claude Code runtime JSON.
#   model.display_name
#   workspace.current_dir / cwd
#   workspace.git_worktree
#   context_window.used_percentage
#   output_style.name
#
# stdout: single line, ANSI 24bit color.

set -u

# ---- THEME DIR (installer substitutes the placeholder) -----------------
THEME_DIR="__THEME_DIR_PLACEHOLDER__"

input="$(cat)"

# ---- jq-based JSON helpers --------------------------------------------
have_jq() { command -v jq >/dev/null 2>&1; }

parse_stdin() {
  # $1 = jq path, $2 = default
  local path="$1" default="$2" v
  if have_jq; then
    v="$(printf '%s' "$input" | jq -r "$path // empty" 2>/dev/null)"
    if [ -z "$v" ] || [ "$v" = "null" ]; then
      printf '%s' "$default"
    else
      printf '%s' "$v"
    fi
  else
    printf '%s' "$default"
  fi
}

parse_theme() {
  # $1 = jq path, $2 = default
  local path="$1" default="$2" v
  if have_jq && [ -f "$THEME_DIR/theme.json" ]; then
    v="$(jq -r "$path // empty" "$THEME_DIR/theme.json" 2>/dev/null)"
    if [ -z "$v" ] || [ "$v" = "null" ]; then
      printf '%s' "$default"
    else
      printf '%s' "$v"
    fi
  else
    printf '%s' "$default"
  fi
}

# ---- runtime JSON inputs ----------------------------------------------
MODEL="$(parse_stdin '.model.display_name' 'Claude')"
CWD="$(parse_stdin '.workspace.current_dir' "$(parse_stdin '.cwd' '.')")"
GIT_WT="$(parse_stdin '.workspace.git_worktree' '')"
PCT_RAW="$(parse_stdin '.context_window.used_percentage' '0')"
STYLE="$(parse_stdin '.output_style.name' '')"

DIR_BASE="$(basename "$CWD" 2>/dev/null || printf '%s' "$CWD")"
[ -z "$DIR_BASE" ] && DIR_BASE="."

BRANCH=""
GIT_TARGET="${GIT_WT:-$CWD}"
if [ -n "$GIT_TARGET" ] && [ -d "$GIT_TARGET" ]; then
  BRANCH="$(git -C "$GIT_TARGET" rev-parse --abbrev-ref HEAD 2>/dev/null || true)"
fi
[ -z "$BRANCH" ] && BRANCH="-"

PCT="$(printf '%s' "$PCT_RAW" | awk '{ printf "%d", ($1+0) }')"

# ---- theme palette + labels -------------------------------------------
# Fallback (neutral) palette kicks in when jq is missing or theme.json is absent.
HEX_FG="$(parse_theme '.palette.foreground' '#CCCCCC')"
HEX_PRI="$(parse_theme '.palette.accentPrimary' '#6EC1D6')"
HEX_SEC="$(parse_theme '.palette.accentSecondary' '#9BB3C9')"
HEX_TER="$(parse_theme '.palette.accentTertiary' '#E5C07B')"
HEX_DIM="$(parse_theme '.palette.accentDim' '#7FB69B')"

LEFT_LABEL="$(parse_theme '.statusline.leftLabel' '> theme')"
SEP="$(parse_theme '.statusline.separator' '  ')"
SUFFIX="$(parse_theme '.statusline.rightSuffix' '')"

# ---- hex -> 24bit ANSI -------------------------------------------------
# Convert "#RRGGBB" to "\033[38;2;R;G;Bm".
#
# Validation: if input is not a strict `#RRGGBB` (6 hex digits, optional #)
# we swap in a neutral fallback and emit a single warning to stderr per call.
# This prevents bash arithmetic errors (`16#zz: value too great for base`)
# from polluting Claude Code's statusline subprocess stderr when a theme author
# mistypes a palette value.
HEX_FALLBACK="#CCCCCC"
hex_fg() {
  local hex="$1"
  if ! [[ "$hex" =~ ^#?[0-9A-Fa-f]{6}$ ]]; then
    printf 'statusline: invalid hex %q, using fallback %s\n' "$hex" "$HEX_FALLBACK" >&2
    hex="$HEX_FALLBACK"
  fi
  hex="${hex#\#}"
  local r g b
  r=$((16#${hex:0:2}))
  g=$((16#${hex:2:2}))
  b=$((16#${hex:4:2}))
  printf '\033[38;2;%d;%d;%dm' "$r" "$g" "$b"
}

RESET=$'\033[0m'
C_FG="$(hex_fg "$HEX_FG")"
C_PRI="$(hex_fg "$HEX_PRI")"
C_SEC="$(hex_fg "$HEX_SEC")"
C_TER="$(hex_fg "$HEX_TER")"
C_DIM="$(hex_fg "$HEX_DIM")"

# ---- segments ----------------------------------------------------------
LEFT_SEG="${C_PRI}${LEFT_LABEL}${RESET}"
DIR_SEG="${C_SEC}${DIR_BASE}${RESET}"
MODEL_SEG="${C_TER}[${MODEL}]${RESET}"
BRANCH_SEG="${C_DIM}${BRANCH}${RESET}"
PCT_SEG="${C_FG}${PCT}%${RESET}"

if [ -n "$STYLE" ] && [ "$STYLE" != "null" ]; then
  STYLE_SEG="${SEP}${C_FG}(${STYLE})${RESET}"
else
  STYLE_SEG=""
fi

printf '%s%s%s%s%s%s%s%s%s%s%s\n' \
  "$LEFT_SEG" "$SEP" \
  "$DIR_SEG" "$SEP" \
  "$MODEL_SEG" "$SEP" \
  "$BRANCH_SEG" "$SEP" \
  "$PCT_SEG" "$STYLE_SEG" "$SUFFIX"
