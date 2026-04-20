#!/usr/bin/env bash
# Render theme's slash-command.md and output-style.md into
# ~/.claude/commands/<slug>.md and ~/.claude/output-styles/<slug>.md,
# substituting the placeholder variables.
#
# Substitutions:
#   {{THEME_SLUG}}     -> env $THEME_SLUG
#   {{THEME_NAME}}     -> env $THEME_NAME
#   {{BANNER_PATH}}    -> $HOME/.claude/cli-theme-kit/<slug>/banner.txt
#   {{GREETINGS_PATH}} -> $HOME/.claude/cli-theme-kit/<slug>/greetings.txt
#
# Required env: THEME_DIR, THEME_SLUG, THEME_NAME
#
# Note: banner/greetings copies into the install dir are made by
# apply-claude-settings.sh (so that statusline + assets live side-by-side).
# This script only handles the two markdown templates + path substitution.

set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
# shellcheck disable=SC1091
. "$HERE/lib/path-utils.sh"

: "${THEME_DIR:?THEME_DIR env required}"
: "${THEME_SLUG:?THEME_SLUG env required}"
: "${THEME_NAME:?THEME_NAME env required}"

COMMANDS_DIR="$HOME/.claude/commands"
STYLES_DIR="$HOME/.claude/output-styles"
INSTALL_DIR="$HOME/.claude/cli-theme-kit/$THEME_SLUG"

mkdir -p "$COMMANDS_DIR" "$STYLES_DIR" "$INSTALL_DIR"

SRC_CMD="$THEME_DIR/slash-command.md"
SRC_STYLE="$THEME_DIR/output-style.md"

for f in "$SRC_CMD" "$SRC_STYLE"; do
  if [ ! -f "$f" ]; then
    echo "ERROR: missing template: $f" >&2
    exit 1
  fi
done

BANNER_PATH_FS="$INSTALL_DIR/banner.txt"
GREETINGS_PATH_FS="$INSTALL_DIR/greetings.txt"

# Ensure banner/greetings copies exist so slash command references resolve even
# if apply-claude-settings.sh hasn't run yet in this session.
cp -f "$THEME_DIR/banner.txt"    "$BANNER_PATH_FS"
cp -f "$THEME_DIR/greetings.txt" "$GREETINGS_PATH_FS"

# Normalize to Windows drive-letter form (C:/Users/...) for embedding in the
# rendered slash-command markdown. Claude Code on Windows resolves @-references
# against native Windows paths; MSYS-style (/c/Users/...) paths do not resolve.
BANNER_PATH="$(to_windows_path "$BANNER_PATH_FS")"
GREETINGS_PATH="$(to_windows_path "$GREETINGS_PATH_FS")"

render() {
  # $1 = source file, $2 = destination file
  local src="$1" dst="$2"

  if [ -f "$dst" ]; then
    local stamp
    stamp="$(date +%Y%m%d-%H%M)"
    cp -f "$dst" "${dst}.bak.${stamp}"
    echo "backup: ${dst}.bak.${stamp}"
  fi

  # awk handles multi-placeholder substitution in one pass without sed's
  # delimiter headaches when paths contain slashes.
  awk \
    -v slug="$THEME_SLUG" \
    -v name="$THEME_NAME" \
    -v banner="$BANNER_PATH" \
    -v greet="$GREETINGS_PATH" \
    '{
       gsub(/\{\{THEME_SLUG\}\}/, slug);
       gsub(/\{\{THEME_NAME\}\}/, name);
       gsub(/\{\{BANNER_PATH\}\}/, banner);
       gsub(/\{\{GREETINGS_PATH\}\}/, greet);
       print;
     }' \
    "$src" > "$dst"

  echo "rendered: $dst"
}

render "$SRC_CMD"   "$COMMANDS_DIR/$THEME_SLUG.md"
render "$SRC_STYLE" "$STYLES_DIR/$THEME_SLUG.md"
