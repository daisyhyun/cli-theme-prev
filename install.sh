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

# scaffold-only state
SCAFFOLD_SLUG=""
SCAFFOLD_NAME=""
SCAFFOLD_PALETTE="teal-cyber"
SCAFFOLD_IMAGE=""
SCAFFOLD_GREETINGS=""
SCAFFOLD_FORCE=0

list_presets() {
  local p base
  for p in themes/_presets/*.json; do
    [ -f "$p" ] || continue
    base="$(basename "$p" .json)"
    printf '%s\n' "$base"
  done
}

# normalize_user_path — cleans a Windows/MSYS/quoted path from interactive input.
#   - strips surrounding whitespace
#   - strips surrounding single or double quotes (drag-and-drop often wraps
#     paths with spaces)
#   - converts to MSYS/unix form so `[ -f ]` works
# Prints the normalized path to stdout.
normalize_user_path() {
  local p="${1:-}"
  # trim leading/trailing whitespace
  p="${p#"${p%%[![:space:]]*}"}"
  p="${p%"${p##*[![:space:]]}"}"
  # strip matched surrounding quotes (single or double)
  if [ "${#p}" -ge 2 ]; then
    local first="${p:0:1}" last="${p: -1}"
    if { [ "$first" = '"' ] && [ "$last" = '"' ]; } || { [ "$first" = "'" ] && [ "$last" = "'" ]; }; then
      p="${p:1:${#p}-2}"
    fi
  fi
  [ -z "$p" ] && { printf ''; return 0; }
  # prefer cygpath -u (git-bash ships it) — handles Windows -> MSYS reliably
  if command -v cygpath >/dev/null 2>&1; then
    local out
    if out="$(cygpath -u "$p" 2>/dev/null)" && [ -n "$out" ]; then
      printf '%s' "$out"
      return 0
    fi
  fi
  # manual fallback: C:\foo\bar or C:/foo/bar -> /c/foo/bar
  if [[ "$p" =~ ^([A-Za-z]):[\\/](.*)$ ]]; then
    local drive rest
    drive="$(printf '%s' "${BASH_REMATCH[1]}" | tr '[:upper:]' '[:lower:]')"
    rest="${BASH_REMATCH[2]//\\//}"
    printf '/%s/%s' "$drive" "$rest"
    return 0
  fi
  # already looks MSYS-style or relative — pass through, normalizing backslashes
  printf '%s' "${p//\\//}"
}

usage() {
  local presets
  presets="$(list_presets | paste -sd, - 2>/dev/null || list_presets | tr '\n' ',' | sed 's/,$//')"
  cat <<EOF
cli-theme-kit installer

Usage:
  bash install.sh --theme=<slug>     install the given theme
                                     (missing theme files auto-generated from defaults)
  bash install.sh -t <slug>          same as above
  bash install.sh                    interactive theme picker (includes 'Create new theme' option)
  bash install.sh --list             list available themes
  bash install.sh --help             show this help

  bash install.sh --scaffold=<slug> [--name=<display>] [--palette=<preset>]
                  [--image=<path>] [--greetings=<file|inline>] [--force]
      create a new theme from a palette preset

  Available presets: ${presets:-(none)}
  (run: ls themes/_presets/)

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
    --scaffold=*)
      ACTION="scaffold"
      SCAFFOLD_SLUG="${1#--scaffold=}"
      shift
      ;;
    --name=*)
      SCAFFOLD_NAME="${1#--name=}"
      shift
      ;;
    --palette=*)
      SCAFFOLD_PALETTE="${1#--palette=}"
      shift
      ;;
    --image=*)
      SCAFFOLD_IMAGE="${1#--image=}"
      shift
      ;;
    --greetings=*)
      SCAFFOLD_GREETINGS="${1#--greetings=}"
      shift
      ;;
    --force)
      SCAFFOLD_FORCE=1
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

# ---- scaffold ----------------------------------------------------------
slug_to_title() {
  # my-char -> My Char
  echo "$1" | awk -F- 'BEGIN{OFS=" "} {for(i=1;i<=NF;i++) $i=toupper(substr($i,1,1)) substr($i,2); print}'
}

generate_banner() {
  local name="$1" dest="$2" accent_hex="$3"
  # strip leading #
  accent_hex="${accent_hex#\#}"
  local r g b
  r=$((16#${accent_hex:0:2}))
  g=$((16#${accent_hex:2:2}))
  b=$((16#${accent_hex:4:2}))
  local ansi_on ansi_off esc
  esc=$(printf '\033')
  ansi_on=$(printf '%s[38;2;%d;%d;%dm' "$esc" "$r" "$g" "$b")
  ansi_off=$(printf '%s[0m' "$esc")

  if command -v figlet >/dev/null 2>&1; then
    {
      printf '%s\n' "$ansi_on"
      figlet -f standard "$name" 2>/dev/null || figlet "$name"
      printf '%s\n' "$ansi_off"
    } > "$dest"
  else
    # fallback box
    local width=60
    local line_top name_len lpad rpad
    line_top=$(printf '%*s' "$width" '' | tr ' ' '=')
    name_len=${#name}
    if [ "$name_len" -ge "$width" ]; then
      lpad=0
      rpad=0
    else
      lpad=$(( (width - name_len) / 2 ))
      rpad=$(( width - name_len - lpad ))
    fi
    {
      printf '%s\n' "$ansi_on"
      printf '%s\n' "$line_top"
      printf '%*s%s%*s\n' "$lpad" '' "$name" "$rpad" ''
      printf '%s\n' "$line_top"
      printf '%s\n' "$ansi_off"
    } > "$dest"
  fi
}

write_greetings() {
  local input="$1" dest="$2" fallback_name="$3"
  if [ -z "$input" ]; then
    printf 'Hello from %s!\n' "$fallback_name" > "$dest"
    return
  fi
  if [ -f "$input" ]; then
    cp -f "$input" "$dest"
    if [ ! -s "$dest" ]; then
      printf 'Hello from %s!\n' "$fallback_name" > "$dest"
    fi
    return
  fi
  # inline: split on ; or newline, drop blank lines, ensure trailing newline
  printf '%s\n' "$input" | tr ';' '\n' | sed '/^[[:space:]]*$/d' > "$dest"
  if [ ! -s "$dest" ]; then
    printf 'Hello from %s!\n' "$fallback_name" > "$dest"
  fi
}

render_theme_json() {
  # render_theme_json <preset_path> <dest_file> <slug> <name>
  local preset="$1" dest="$2" slug="$3" name="$4"
  local preset_name
  preset_name="$(jq -r '.presetName // "custom"' "$preset")"
  jq --arg slug "$slug" \
     --arg name "$name" \
     --arg label "> $slug" \
     --arg desc "Scaffolded by cli-theme-kit, palette: $preset_name" \
     '.theme * {
        slug: $slug,
        name: $name,
        description: $desc,
        version: "0.1.0",
        author: "BYOC",
        statusline: (.theme.statusline + {leftLabel: $label})
      }' \
     "$preset" > "$dest"
}

render_scheme_json() {
  # render_scheme_json <preset_path> <dest_file> <name>
  local preset="$1" dest="$2" name="$3"
  jq --arg name "$name" '.scheme * {name: $name}' "$preset" > "$dest"
}

# ensure_theme_files <theme_dir> <slug>
#   For an existing themes/<slug>/ directory, fills in any missing required
#   files using sensible defaults (teal-cyber palette, stock greetings,
#   template slash-command/output-style, generated banner).
#   NEVER overwrites existing files. Logs each auto-generated file to stdout.
ensure_theme_files() {
  local theme_dir="$1" slug="$2"
  local default_preset="$HERE/themes/_presets/teal-cyber.json"
  local derived_name=""
  local generated=0
  # Try to recover name from an existing theme.json; otherwise derive from slug.
  if [ -f "$theme_dir/theme.json" ] && command -v jq >/dev/null 2>&1; then
    derived_name="$(jq -r '.name // empty' "$theme_dir/theme.json" 2>/dev/null || true)"
  fi
  [ -z "$derived_name" ] && derived_name="$(slug_to_title "$slug")"

  if [ ! -f "$theme_dir/theme.json" ]; then
    if ! command -v jq >/dev/null 2>&1; then
      echo "ERROR: jq required to auto-generate theme.json." >&2
      exit 2
    fi
    render_theme_json "$default_preset" "$theme_dir/theme.json" "$slug" "$derived_name"
    echo "auto-generated: themes/$slug/theme.json"
    generated=1
  fi

  if [ ! -f "$theme_dir/scheme.json" ]; then
    if ! command -v jq >/dev/null 2>&1; then
      echo "ERROR: jq required to auto-generate scheme.json." >&2
      exit 2
    fi
    render_scheme_json "$default_preset" "$theme_dir/scheme.json" "$derived_name"
    echo "auto-generated: themes/$slug/scheme.json"
    generated=1
  fi

  if [ ! -f "$theme_dir/banner.txt" ]; then
    local accent="#39C5BB"
    if [ -f "$theme_dir/theme.json" ] && command -v jq >/dev/null 2>&1; then
      local maybe
      maybe="$(jq -r '.palette.accentPrimary // empty' "$theme_dir/theme.json" 2>/dev/null || true)"
      [ -n "$maybe" ] && accent="$maybe"
    fi
    generate_banner "$derived_name" "$theme_dir/banner.txt" "$accent"
    echo "auto-generated: themes/$slug/banner.txt"
    generated=1
  fi

  if [ ! -f "$theme_dir/greetings.txt" ]; then
    if [ -f "$HERE/claude/stock-greetings.txt" ]; then
      cp -f "$HERE/claude/stock-greetings.txt" "$theme_dir/greetings.txt"
    else
      printf 'Hello from %s!\n' "$derived_name" > "$theme_dir/greetings.txt"
    fi
    echo "auto-generated: themes/$slug/greetings.txt"
    generated=1
  fi

  if [ ! -f "$theme_dir/slash-command.md" ]; then
    cp -f "$HERE/themes/_template/slash-command.md" "$theme_dir/slash-command.md"
    echo "auto-generated: themes/$slug/slash-command.md"
    generated=1
  fi

  if [ ! -f "$theme_dir/output-style.md" ]; then
    cp -f "$HERE/themes/_template/output-style.md" "$theme_dir/output-style.md"
    generated=1
    echo "auto-generated: themes/$slug/output-style.md"
  fi

  if [ ! -f "$theme_dir/background.placeholder.md" ]; then
    sed -e "s/{{THEME_SLUG}}/$slug/g" \
        -e "s/{{THEME_NAME}}/$derived_name/g" \
        "$HERE/themes/_template/background.placeholder.md" \
        > "$theme_dir/background.placeholder.md"
    echo "auto-generated: themes/$slug/background.placeholder.md"
    generated=1
  fi

  # Hint for permissive drop: tell the user where to tweak auto-generated values.
  if [ "$generated" -eq 1 ]; then
    echo "Tip: 자동 생성된 값을 바꾸려면 themes/$slug/ 아래 파일을 편집하세요. (edit files under themes/$slug/ to customize defaults)"
    echo "  e.g. themes/$slug/theme.json -> 'display' 필드로 표시 이름 변경 (edit 'display' in theme.json to rename)"
  fi
}

do_scaffold() {
  # 1. slug validation
  if ! [[ "$SCAFFOLD_SLUG" =~ ^[a-z0-9][a-z0-9-]*$ ]]; then
    echo "ERROR: invalid slug '$SCAFFOLD_SLUG'. Must match ^[a-z0-9][a-z0-9-]*$ (kebab-case, lowercase)." >&2
    exit 2
  fi
  case "$SCAFFOLD_SLUG" in _*)
    echo "ERROR: slug cannot start with '_' (reserved for internal resources)." >&2
    exit 2
    ;;
  esac

  # 2. collision
  local DEST="$HERE/themes/$SCAFFOLD_SLUG"
  if [ -d "$DEST" ]; then
    if [ "$SCAFFOLD_FORCE" -ne 1 ]; then
      echo "ERROR: themes/$SCAFFOLD_SLUG already exists. Use --force to overwrite." >&2
      exit 1
    fi
    rm -rf "$DEST"
  fi

  # 3. preset
  local PRESET="$HERE/themes/_presets/$SCAFFOLD_PALETTE.json"
  if [ ! -f "$PRESET" ]; then
    echo "ERROR: preset not found: $SCAFFOLD_PALETTE" >&2
    echo "Available presets:" >&2
    list_presets | sed 's/^/  /' >&2
    exit 2
  fi

  # 4. image
  local IMG_EXT=""
  if [ -n "$SCAFFOLD_IMAGE" ]; then
    SCAFFOLD_IMAGE="$(normalize_user_path "$SCAFFOLD_IMAGE")"
    if [ ! -f "$SCAFFOLD_IMAGE" ]; then
      echo "ERROR: --image file not found: $SCAFFOLD_IMAGE" >&2
      exit 2
    fi
    local lower
    lower="$(echo "$SCAFFOLD_IMAGE" | awk '{print tolower($0)}')"
    case "$lower" in
      *.jpg)  IMG_EXT="jpg"  ;;
      *.jpeg) IMG_EXT="jpeg" ;;
      *.png)  IMG_EXT="png"  ;;
      *.webp) IMG_EXT="webp" ;;
      *.gif)  IMG_EXT="gif"  ;;
      *.bmp)  IMG_EXT="bmp"  ;;
      *.tif)  IMG_EXT="tif"  ;;
      *.tiff) IMG_EXT="tiff" ;;
      *)
        echo "ERROR: unsupported image extension. Allowed: jpg jpeg png webp gif bmp tif tiff" >&2
        exit 2
        ;;
    esac
  fi

  # 5. name inference
  if [ -z "$SCAFFOLD_NAME" ]; then
    SCAFFOLD_NAME="$(slug_to_title "$SCAFFOLD_SLUG")"
  fi

  # 6. jq required
  if ! command -v jq >/dev/null 2>&1; then
    echo "ERROR: jq is required for --scaffold. Install via 'choco install jq' / 'scoop install jq' / 'winget install jqlang.jq'." >&2
    exit 2
  fi

  # 7. create
  mkdir -p "$DEST"

  local PRESET_NAME
  PRESET_NAME="$(jq -r '.presetName // "custom"' "$PRESET")"

  # theme.json / scheme.json via shared renderers
  render_theme_json "$PRESET" "$DEST/theme.json" "$SCAFFOLD_SLUG" "$SCAFFOLD_NAME"
  render_scheme_json "$PRESET" "$DEST/scheme.json" "$SCAFFOLD_NAME"

  # banner.txt
  local ACCENT
  ACCENT="$(jq -r '.theme.palette.accentPrimary' "$PRESET")"
  generate_banner "$SCAFFOLD_NAME" "$DEST/banner.txt" "$ACCENT"

  # greetings.txt
  write_greetings "$SCAFFOLD_GREETINGS" "$DEST/greetings.txt" "$SCAFFOLD_NAME"

  # templates: copy as-is (render-claude-assets.sh handles placeholders at install time)
  cp -f "$HERE/themes/_template/slash-command.md" "$DEST/slash-command.md"
  cp -f "$HERE/themes/_template/output-style.md"  "$DEST/output-style.md"

  # background.placeholder.md: inline-substitute {{THEME_SLUG}} so the file reads right
  # without waiting for render step (render only touches commands/output-styles).
  sed -e "s/{{THEME_SLUG}}/$SCAFFOLD_SLUG/g" \
      -e "s/{{THEME_NAME}}/$SCAFFOLD_NAME/g" \
      "$HERE/themes/_template/background.placeholder.md" \
      > "$DEST/background.placeholder.md"

  # optional image
  if [ -n "$SCAFFOLD_IMAGE" ] && [ -n "$IMG_EXT" ]; then
    cp -f "$SCAFFOLD_IMAGE" "$DEST/background.$IMG_EXT"
  fi

  # validate generated JSON
  if ! jq empty "$DEST/theme.json" 2>/dev/null; then
    echo "ERROR: generated theme.json is invalid." >&2
    exit 1
  fi
  if ! jq empty "$DEST/scheme.json" 2>/dev/null; then
    echo "ERROR: generated scheme.json is invalid." >&2
    exit 1
  fi

  # summary
  local G_LINES
  G_LINES="$(wc -l < "$DEST/greetings.txt" | tr -d ' ')"
  echo "OK themes/$SCAFFOLD_SLUG/ created"
  echo "  - theme.json    (palette: $PRESET_NAME)"
  echo "  - scheme.json"
  if command -v figlet >/dev/null 2>&1; then
    echo "  - banner.txt    (figlet)"
  else
    echo "  - banner.txt    (fallback-box; install 'figlet' for ASCII art)"
  fi
  echo "  - greetings.txt ($G_LINES line(s))"
  echo "  - slash-command.md"
  echo "  - output-style.md"
  echo "  - background.placeholder.md"
  if [ -n "$IMG_EXT" ]; then
    echo "  - background.$IMG_EXT"
  fi
  echo
  echo "Next:"
  echo "  bash install.sh --theme=$SCAFFOLD_SLUG"
  echo
  echo "Customize later:"
  echo "  themes/$SCAFFOLD_SLUG/theme.json      - palette, statusline labels"
  echo "  themes/$SCAFFOLD_SLUG/banner.txt      - ASCII art / ANSI colors"
  echo "  themes/$SCAFFOLD_SLUG/greetings.txt   - one line per greeting"
  echo "  themes/$SCAFFOLD_SLUG/output-style.md - Claude tone"
  echo "See docs/THEMING.md for full field reference."
}

next_default_slug() {
  local i=1
  while [ -d "$HERE/themes/my-theme-$i" ]; do
    i=$((i + 1))
  done
  printf 'my-theme-%d' "$i"
}

# do_interactive_scaffold — TTY-driven scaffold: collects slug/name/image/
# palette/greetings from prompts, then invokes do_scaffold. On Ctrl+C any
# partially created theme directory is removed.
# After success, exports THEME_SLUG so the caller continues into install.
do_interactive_scaffold() {
  local INTERACTIVE_DIR=""
  local INTERACTIVE_TMP=""
  # shellcheck disable=SC2064
  trap 'if [ -n "$INTERACTIVE_TMP" ] && [ -f "$INTERACTIVE_TMP" ]; then rm -f "$INTERACTIVE_TMP"; fi; if [ -n "$INTERACTIVE_DIR" ] && [ -d "$INTERACTIVE_DIR" ]; then rm -rf "$INTERACTIVE_DIR"; fi; echo; echo "aborted."; exit 130' INT

  echo
  echo "== Create new theme =="
  echo "(press Enter at any prompt to accept the default shown in [brackets])"
  echo

  # 1) slug
  local default_slug
  default_slug="$(next_default_slug)"
  local slug="" attempts=0
  while [ "$attempts" -lt 3 ]; do
    printf 'Slug (kebab-case) [%s]: ' "$default_slug"
    read -r slug || slug=""
    # trim
    slug="${slug#"${slug%%[![:space:]]*}"}"
    slug="${slug%"${slug##*[![:space:]]}"}"
    [ -z "$slug" ] && slug="$default_slug"
    if [[ "$slug" =~ ^[a-z0-9][a-z0-9-]*$ ]] && [[ "$slug" != _* ]]; then
      break
    fi
    echo "  invalid slug. must match ^[a-z0-9][a-z0-9-]*$"
    attempts=$((attempts + 1))
    slug=""
  done
  if [ -z "$slug" ]; then
    echo "ERROR: too many invalid slug inputs." >&2
    exit 2
  fi
  if [ -d "$HERE/themes/$slug" ]; then
    echo "ERROR: themes/$slug already exists. Pick another slug or delete it first." >&2
    exit 1
  fi

  # 2) display name
  local default_name name
  default_name="$(slug_to_title "$slug")"
  printf 'Display name [%s]: ' "$default_name"
  read -r name || name=""
  name="${name#"${name%%[![:space:]]*}"}"
  name="${name%"${name##*[![:space:]]}"}"
  [ -z "$name" ] && name="$default_name"

  # 3) image path (optional)
  local img=""
  printf 'Image path (optional, drag-drop OK) []: '
  read -r img || img=""
  if [ -n "$img" ]; then
    img="$(normalize_user_path "$img")"
    if [ -n "$img" ] && [ ! -f "$img" ]; then
      echo "  warning: image not found — skipping."
      img=""
    fi
  fi

  # 4) palette
  echo "Palettes:"
  local -a PRESET_NAMES=()
  local idx=0 p
  while IFS= read -r p; do
    [ -z "$p" ] && continue
    idx=$((idx + 1))
    PRESET_NAMES+=("$p")
    if [ "$p" = "teal-cyber" ]; then
      printf '  %d) %s  (default)\n' "$idx" "$p"
    else
      printf '  %d) %s\n' "$idx" "$p"
    fi
  done < <(list_presets)
  local palette_in palette="teal-cyber"
  local pal_attempts=0
  while [ "$pal_attempts" -lt 2 ]; do
    printf 'Palette [teal-cyber]: '
    read -r palette_in || palette_in=""
    palette_in="${palette_in#"${palette_in%%[![:space:]]*}"}"
    palette_in="${palette_in%"${palette_in##*[![:space:]]}"}"
    if [ -z "$palette_in" ]; then
      palette="teal-cyber"
      break
    fi
    if [[ "$palette_in" =~ ^[0-9]+$ ]]; then
      if [ "$palette_in" -ge 1 ] && [ "$palette_in" -le "${#PRESET_NAMES[@]}" ]; then
        palette="${PRESET_NAMES[$((palette_in - 1))]}"
        break
      fi
    elif [ -f "$HERE/themes/_presets/$palette_in.json" ]; then
      palette="$palette_in"
      break
    fi
    pal_attempts=$((pal_attempts + 1))
    if [ "$pal_attempts" -lt 2 ]; then
      echo "  invalid palette. try again, or Enter for default."
    else
      echo "  invalid palette. falling back to teal-cyber."
      palette="teal-cyber"
    fi
  done

  # 5) greetings
  echo "Greetings (one per line, empty line to finish; press Enter to use stock defaults):"
  local tmp_greet
  tmp_greet="$(mktemp -t cli-theme-greet.XXXXXX)"
  INTERACTIVE_TMP="$tmp_greet"  # tracked for trap cleanup
  local line
  local first=1
  while IFS= read -r line; do
    # trim
    line="${line#"${line%%[![:space:]]*}"}"
    line="${line%"${line##*[![:space:]]}"}"
    [ -z "$line" ] && break
    printf '%s\n' "$line" >> "$tmp_greet"
    first=0
  done
  local greetings_arg=""
  if [ "$first" -eq 0 ] && [ -s "$tmp_greet" ]; then
    greetings_arg="$tmp_greet"
  elif [ -f "$HERE/claude/stock-greetings.txt" ]; then
    greetings_arg="$HERE/claude/stock-greetings.txt"
  fi

  # wire into do_scaffold
  SCAFFOLD_SLUG="$slug"
  SCAFFOLD_NAME="$name"
  SCAFFOLD_PALETTE="$palette"
  SCAFFOLD_IMAGE="$img"
  SCAFFOLD_GREETINGS="$greetings_arg"
  SCAFFOLD_FORCE=0

  INTERACTIVE_DIR="$HERE/themes/$slug"
  echo
  echo "Creating theme '$slug' and installing..."
  do_scaffold
  # success -> disarm cleanup
  rm -f "$tmp_greet" 2>/dev/null || true
  INTERACTIVE_TMP=""
  INTERACTIVE_DIR=""
  trap - INT

  # hand off to install flow
  THEME_SLUG="$slug"
}

if [ "$ACTION" = "scaffold" ]; then
  do_scaffold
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
    echo "(no themes under themes/ yet — pick 'n' to create one.)"
  fi
  echo "  n) Create new theme"
  echo "  q) Quit"
  if [ "$i" -ge 1 ]; then
    VALID_RANGE="1-$i / n / q"
  else
    VALID_RANGE="n / q"
  fi
  pick_attempts=0
  while [ "$pick_attempts" -lt 3 ]; do
    printf 'Pick a theme [%s]: ' "$VALID_RANGE"
    if ! read -r pick; then
      pick=""
    fi
    case "$pick" in
      q|Q)
        exit 0
        ;;
      n|N)
        do_interactive_scaffold
        break
        ;;
      *)
        if [[ "$pick" =~ ^[0-9]+$ ]] && [ "$pick" -ge 1 ] && [ "$pick" -le "$i" ]; then
          THEME_SLUG="${SLUGS[$((pick - 1))]}"
          echo "Selected: $THEME_SLUG"
          break
        fi
        pick_attempts=$((pick_attempts + 1))
        if [ "$pick_attempts" -lt 3 ]; then
          echo "  Invalid choice. Please enter $VALID_RANGE" >&2
        fi
        ;;
    esac
  done
  if [ -z "$THEME_SLUG" ]; then
    echo "ERROR: too many invalid selections." >&2
    exit 2
  fi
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

# permissive mode: auto-fill any missing required files from defaults.
ensure_theme_files "$THEME_DIR" "$THEME_SLUG"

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
