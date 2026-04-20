#!/usr/bin/env bash
# cli-theme-kit installer
#
# Usage:
#   bash install.sh --theme=<slug>
#   bash install.sh -t <slug>
#   bash install.sh --list
#   bash install.sh --help
#   bash install.sh                   # interactive theme picker
#
# Effects (all idempotent):
#   - Renders $HOME/.claude/commands/<slug>.md and output-styles/<slug>.md from
#     themes/<slug>/slash-command.md / output-style.md
#   - Copies banner/greetings/statusline/theme.json into ~/.claude/cli-theme-kit/<slug>/
#   - Merges statusLine into ~/.claude/settings.json
#   - Patches Windows Terminal settings.json (colorScheme, profiles.defaults)
#   - Detects optional themes/<slug>/background.* and wires it into Terminal

set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
cd "$HERE"

# ---- arg parsing -------------------------------------------------------
THEME_SLUG=""
ACTION="install"

usage() {
  cat <<EOF
cli-theme-kit installer

Usage:
  bash install.sh --theme=<slug>     install the given theme
  bash install.sh -t <slug>          same as above
  bash install.sh                    interactive theme picker
  bash install.sh --list             list available themes
  bash install.sh --help             show this help

Themes live under themes/<slug>/. See docs/THEMING.md for authoring guide.
EOF
}

while [ $# -gt 0 ]; do
  case "$1" in
    --theme=*)
      THEME_SLUG="${1#--theme=}"
      shift
      ;;
    -t)
      THEME_SLUG="${2:-}"
      shift 2 || { echo "ERROR: -t requires a slug" >&2; exit 2; }
      ;;
    --list)
      ACTION="list"
      shift
      ;;
    --help|-h)
      ACTION="help"
      shift
      ;;
    *)
      echo "ERROR: unknown argument: $1" >&2
      usage >&2
      exit 2
      ;;
  esac
done

if [ "$ACTION" = "help" ]; then
  usage
  exit 0
fi

# ---- theme discovery ---------------------------------------------------
list_themes() {
  local d
  for d in themes/*/; do
    [ -d "$d" ] || continue
    local base
    base="$(basename "$d")"
    case "$base" in _*) continue;; esac
    [ -f "$d/theme.json" ] || continue
    local slug name
    slug="$base"
    if command -v jq >/dev/null 2>&1; then
      name="$(jq -r '.name // .slug' "$d/theme.json" 2>/dev/null || echo "$slug")"
    else
      name="$slug"
    fi
    printf '%s\t%s\n' "$slug" "$name"
  done
}

if [ "$ACTION" = "list" ]; then
  list_themes
  exit 0
fi

# interactive picker
if [ -z "$THEME_SLUG" ]; then
  echo "Available themes:"
  i=0
  SLUGS=()
  while IFS=$'\t' read -r slug name; do
    i=$((i + 1))
    SLUGS+=("$slug")
    printf '  %d) %s — %s\n' "$i" "$slug" "$name"
  done < <(list_themes)
  if [ "$i" -eq 0 ]; then
    echo "ERROR: no themes found under themes/" >&2
    exit 1
  fi
  printf 'Pick a theme [1-%d]: ' "$i"
  read -r pick
  if ! [[ "$pick" =~ ^[0-9]+$ ]] || [ "$pick" -lt 1 ] || [ "$pick" -gt "$i" ]; then
    echo "ERROR: invalid selection: $pick" >&2
    exit 2
  fi
  THEME_SLUG="${SLUGS[$((pick - 1))]}"
  echo "Selected: $THEME_SLUG"
fi

# ---- validation --------------------------------------------------------
THEME_DIR="$HERE/themes/$THEME_SLUG"

if [ ! -d "$THEME_DIR" ]; then
  echo "ERROR: theme directory not found: themes/$THEME_SLUG" >&2
  exit 1
fi

if ! command -v jq >/dev/null 2>&1; then
  echo "ERROR: jq is required. Install via 'choco install jq' / 'scoop install jq' / 'winget install jqlang.jq'." >&2
  exit 2
fi

required_files=(theme.json scheme.json banner.txt greetings.txt slash-command.md output-style.md)
missing=0
for f in "${required_files[@]}"; do
  if [ ! -f "$THEME_DIR/$f" ]; then
    echo "MISSING: themes/$THEME_SLUG/$f" >&2
    missing=1
  fi
done
[ "$missing" -eq 0 ] || { echo "ERROR: required theme files missing." >&2; exit 1; }

if ! jq empty "$THEME_DIR/theme.json" 2>/dev/null; then
  echo "ERROR: themes/$THEME_SLUG/theme.json is not valid JSON." >&2
  exit 1
fi
if ! jq empty "$THEME_DIR/scheme.json" 2>/dev/null; then
  echo "ERROR: themes/$THEME_SLUG/scheme.json is not valid JSON." >&2
  exit 1
fi

SLUG_IN_MANIFEST="$(jq -r '.slug // empty' "$THEME_DIR/theme.json")"
if [ "$SLUG_IN_MANIFEST" != "$THEME_SLUG" ]; then
  echo "ERROR: theme.json slug ('$SLUG_IN_MANIFEST') does not match directory name ('$THEME_SLUG')." >&2
  exit 1
fi

THEME_NAME="$(jq -r '.name // .slug' "$THEME_DIR/theme.json")"
SCHEME_NAME="$(jq -r '.name // empty' "$THEME_DIR/scheme.json")"
if [ -z "$SCHEME_NAME" ]; then
  echo "ERROR: scheme.json has no .name field." >&2
  exit 1
fi
if [ "$SCHEME_NAME" != "$THEME_NAME" ]; then
  echo "WARN: scheme.json.name ('$SCHEME_NAME') differs from theme.json.name ('$THEME_NAME'). Terminal will use scheme.json.name." >&2
fi

echo "== cli-theme-kit installer =="
echo "workspace : $HERE"
echo "theme dir : $THEME_DIR"
echo "slug      : $THEME_SLUG"
echo "name      : $THEME_NAME"
echo

export THEME_DIR THEME_SLUG THEME_NAME

# ---- warn counter ------------------------------------------------------
WARN_COUNT=0
warn() {
  WARN_COUNT=$((WARN_COUNT + 1))
  echo "WARN: $*" >&2
}

# ---- permissions -------------------------------------------------------
chmod +x claude/statusline.sh claude/apply-claude-settings.sh claude/render-claude-assets.sh 2>/dev/null || true

# ---- 1. render claude assets (commands + output-styles + copy statics) -
if ! bash claude/render-claude-assets.sh; then
  warn "render-claude-assets.sh failed. slash command / output style may be missing."
fi

# ---- 2. merge statusLine into ~/.claude/settings.json ------------------
if ! bash claude/apply-claude-settings.sh; then
  warn "apply-claude-settings.sh failed. ~/.claude/settings.json statusLine not applied."
fi

# ---- 3. Windows Terminal patch -----------------------------------------
WT_LOCAL="$LOCALAPPDATA/Packages/Microsoft.WindowsTerminal_8wekyb3d8bbwe/LocalState"
if command -v powershell >/dev/null 2>&1; then
  # convert to Windows-style path for PowerShell -File arg reliability
  PS_SCRIPT="$HERE/terminal/apply-terminal.ps1"
  if ! powershell -NoProfile -ExecutionPolicy Bypass -File "$PS_SCRIPT" -ThemeDir "$THEME_DIR" -ThemeSlug "$THEME_SLUG"; then
    warn "Windows Terminal patch failed."
    echo "  Check backups: ls \"$WT_LOCAL\"/settings.json.bak.*" >&2
    echo "  If settings.json got mojibake, restore a clean backup and retry." >&2
  fi
else
  warn "powershell not found on PATH. Windows Terminal patch skipped."
fi

# ---- 4. background image check -----------------------------------------
BG_MATCH=""
for ext in jpg jpeg png webp gif bmp tif tiff; do
  f="$THEME_DIR/background.$ext"
  if [ -f "$f" ]; then BG_MATCH="$f"; break; fi
done
if [ -n "$BG_MATCH" ]; then
  echo "background image : found ($BG_MATCH)"
else
  echo "background image : none (optional). Drop a file at $THEME_DIR/background.<ext> and rerun to enable."
fi

# ---- 5. summary --------------------------------------------------------
echo
echo "== done =="
if [ "$WARN_COUNT" -gt 0 ]; then
  echo "WARNINGS : $WARN_COUNT (see log above)"
fi
echo "- output-style : ~/.claude/output-styles/$THEME_SLUG.md"
echo "- slash cmd    : ~/.claude/commands/$THEME_SLUG.md    (run: /$THEME_SLUG)"
echo "- statusline   : ~/.claude/cli-theme-kit/$THEME_SLUG/statusline.sh"
echo "- terminal     : scheme '$SCHEME_NAME' applied"
echo
echo "Next steps to activate:"
echo "  1) Close ALL Windows Terminal tabs and reopen — confirms the new scheme and background."
echo "  2) Start a fresh Claude Code session. Inside Claude, run '/config' -> Output styles -> select '$THEME_SLUG'."
echo "  3) In the chat, type '/$THEME_SLUG' — the banner and a greeting line should render."
echo
echo "Tip: statusline reads theme.json live. Edit themes/$THEME_SLUG/theme.json and rerun install.sh to re-bake the copied theme."
