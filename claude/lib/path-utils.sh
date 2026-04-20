#!/usr/bin/env bash
# path-utils.sh — path format helpers for cross-tool consistency.
#
# On Git Bash (MSYS/MinGW), absolute unix paths like /c/Users/... are opaque to
# native Windows processes (Claude Code, jq-written settings, etc.). This helper
# converts such paths to drive-letter form (C:/Users/...) which both MSYS and
# Windows-native tools accept.
#
# Usage:
#   source "$(dirname "$0")/lib/path-utils.sh"
#   win_path="$(to_windows_path "/c/Users/foo/bar")"   # -> C:/Users/foo/bar
#
# Contract:
#   - If input starts with /<letter>/... (MSYS mounted drive), output becomes
#     <LETTER>:/... (uppercase drive letter + colon, forward slashes preserved).
#   - If input already starts with <letter>:/... or <letter>:\\..., it is
#     normalized to forward slashes and returned as-is (drive uppercased).
#   - Anything else (relative path, empty, etc.) is returned unchanged.
#   - Prefers `cygpath -m` when available (git-bash ships it), which handles
#     edge cases (unc paths, symlinks) more robustly.

to_windows_path() {
  local p="${1:-}"
  if [ -z "$p" ]; then
    printf '%s' ""
    return 0
  fi

  # Prefer cygpath -m when available. It emits mixed-style (C:/Users/...).
  if command -v cygpath >/dev/null 2>&1; then
    local out
    if out="$(cygpath -m "$p" 2>/dev/null)" && [ -n "$out" ]; then
      printf '%s' "$out"
      return 0
    fi
  fi

  # Already drive-letter form? Normalize backslashes to forward slashes + upper drive.
  if [[ "$p" =~ ^([A-Za-z]):[\\/](.*)$ ]]; then
    local drive="${BASH_REMATCH[1]}"
    local rest="${BASH_REMATCH[2]//\\//}"
    # Uppercase drive letter
    drive="$(printf '%s' "$drive" | tr '[:lower:]' '[:upper:]')"
    printf '%s:/%s' "$drive" "$rest"
    return 0
  fi

  # MSYS mounted drive: /c/Users/... -> C:/Users/...
  if [[ "$p" =~ ^/([A-Za-z])/(.*)$ ]]; then
    local drive="${BASH_REMATCH[1]}"
    local rest="${BASH_REMATCH[2]}"
    drive="$(printf '%s' "$drive" | tr '[:lower:]' '[:upper:]')"
    printf '%s:/%s' "$drive" "$rest"
    return 0
  fi

  # /<letter> (no trailing slash) form: /c -> C:/
  if [[ "$p" =~ ^/([A-Za-z])$ ]]; then
    local drive="${BASH_REMATCH[1]}"
    drive="$(printf '%s' "$drive" | tr '[:lower:]' '[:upper:]')"
    printf '%s:/' "$drive"
    return 0
  fi

  # No known prefix; return as-is.
  printf '%s' "$p"
}
