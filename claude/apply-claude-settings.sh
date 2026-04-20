#!/usr/bin/env bash
# Merge statusLine into ~/.claude/settings.json.
#
# Strategy:
#   1. Copy the template statusline.sh to ~/.claude/cli-theme-kit/<slug>/statusline.sh
#      so the workspace can be moved/deleted without breaking Claude.
#   2. Substitute __THEME_DIR_PLACEHOLDER__ with the theme install dir
#      (~/.claude/cli-theme-kit/<slug>).
#   3. Also copy theme.json / banner.txt / greetings.txt into the same dir so
#      statusline.sh has its data, and render-claude-assets.sh can refer to
#      stable paths.
#   4. Merge {statusLine: {type: command, command: <that copy>}} into
#      ~/.claude/settings.json via jq, with UTF-8 validation + atomic mv.
#
# Required env: THEME_DIR, THEME_SLUG (exported by install.sh).

set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
# shellcheck disable=SC1091
. "$HERE/lib/path-utils.sh"

: "${THEME_DIR:?THEME_DIR env required}"
: "${THEME_SLUG:?THEME_SLUG env required}"

SETTINGS="$HOME/.claude/settings.json"
INSTALL_DIR="$HOME/.claude/cli-theme-kit/$THEME_SLUG"
TEMPLATE_STATUSLINE="$HERE/statusline.sh"

if ! command -v jq >/dev/null 2>&1; then
  echo "ERROR: jq is required. Install via 'choco install jq' / 'scoop install jq' / 'winget install jqlang.jq'." >&2
  exit 2
fi

if [ ! -f "$TEMPLATE_STATUSLINE" ]; then
  echo "ERROR: statusline template missing: $TEMPLATE_STATUSLINE" >&2
  exit 1
fi

# ---- 1. materialize per-theme install dir -----------------------------
mkdir -p "$INSTALL_DIR"

# Copy theme data
cp -f "$THEME_DIR/theme.json"     "$INSTALL_DIR/theme.json"
cp -f "$THEME_DIR/banner.txt"     "$INSTALL_DIR/banner.txt"
cp -f "$THEME_DIR/greetings.txt"  "$INSTALL_DIR/greetings.txt"

# ---- 2. render statusline.sh with THEME_DIR baked in ------------------
# Use install dir (not source theme dir) so workspace mobility is preserved.
# STATUSLINE_OUT_FS is the unix-style path we write to; STATUSLINE_OUT (and
# INSTALL_DIR_WIN baked into the script) use Windows drive-letter form so that
# both ~/.claude/settings.json and any path grep shows consistent C:/... format.
STATUSLINE_OUT_FS="$INSTALL_DIR/statusline.sh"
STATUSLINE_OUT="$(to_windows_path "$STATUSLINE_OUT_FS")"
INSTALL_DIR_WIN="$(to_windows_path "$INSTALL_DIR")"
awk -v dir="$INSTALL_DIR_WIN" '
  { gsub(/__THEME_DIR_PLACEHOLDER__/, dir); print }
' "$TEMPLATE_STATUSLINE" > "$STATUSLINE_OUT_FS"
chmod +x "$STATUSLINE_OUT_FS"

echo "installed: $STATUSLINE_OUT_FS"

# ---- 3. merge settings.json -------------------------------------------
mkdir -p "$(dirname "$SETTINGS")"

# Empty or missing file -> init to {}
if [ ! -s "$SETTINGS" ]; then
  echo '{}' > "$SETTINGS"
fi

stamp="$(date +%Y%m%d-%H%M)"
backup="${SETTINGS}.bak.${stamp}"
cp "$SETTINGS" "$backup"
echo "backup: $backup"

# UTF-8 validation — Windows PowerShell tools occasionally write CP949.
# If detected, abort rather than propagate mojibake.
if command -v iconv >/dev/null 2>&1; then
  if ! iconv -f UTF-8 -t UTF-8 "$SETTINGS" >/dev/null 2>&1; then
    echo "ERROR: $SETTINGS is not valid UTF-8 (ANSI/CP949 suspected)." >&2
    echo "  Restore a clean backup or re-save the file as UTF-8 (no BOM)." >&2
    echo "  Backup just taken: $backup" >&2
    exit 4
  fi
else
  if LC_ALL=C grep -q '[^[:print:][:space:]]' "$SETTINGS"; then
    echo "WARN: iconv not found, UTF-8 validation skipped. Non-ASCII bytes detected." >&2
  fi
fi

tmp="$(mktemp)"
jq --arg cmd "$STATUSLINE_OUT" \
   '. + {statusLine: {type: "command", command: $cmd}}' \
   "$SETTINGS" > "$tmp"

if ! jq empty "$tmp" >/dev/null 2>&1; then
  echo "ERROR: merged result is not valid JSON. Backup: $backup" >&2
  rm -f "$tmp"
  exit 3
fi

if command -v iconv >/dev/null 2>&1; then
  if ! iconv -f UTF-8 -t UTF-8 "$tmp" >/dev/null 2>&1; then
    echo "ERROR: merged result is not UTF-8. Backup: $backup" >&2
    rm -f "$tmp"
    exit 5
  fi
fi

mv "$tmp" "$SETTINGS"
echo "applied: $SETTINGS"
echo "statusLine.command = $STATUSLINE_OUT"
