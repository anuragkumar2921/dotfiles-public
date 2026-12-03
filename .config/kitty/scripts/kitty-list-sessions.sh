#!/usr/bin/env bash

# Shows open kitty sessions in fzf and switches to the picked one
# - type to filter, ctrl-j/k or ctrl-n/p move, enter opens
# - alt-x closes the session under the cursor (list reloads in place)
# - esc quits

set -euo pipefail

# kitty keybinds run with a minimal GUI PATH; make sure homebrew is on it
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"

kitty_bin="/Applications/kitty.app/Contents/MacOS/kitty"

# Requirements
if ! command -v fzf >/dev/null 2>&1; then
  echo "fzf is not installed or not in PATH."
  echo "Install (brew): brew install fzf"
  exit 1
fi

if ! command -v jq >/dev/null 2>&1; then
  echo "jq is not installed or not in PATH."
  echo "Install (brew): brew install jq"
  exit 1
fi

if [[ ! -x "$kitty_bin" ]]; then
  echo "kitty binary not found at: $kitty_bin"
  exit 1
fi

# Prefer KITTY_LISTEN_ON (set by kitty), else fall back to the newest /tmp/kitty-* socket
sock="${KITTY_LISTEN_ON:-}"
if [[ -z "$sock" ]]; then
  latest_sock="$(ls -t /tmp/kitty-* 2>/dev/null | head -n1 || true)"
  if [[ -n "$latest_sock" && -S "$latest_sock" ]]; then
    sock="unix:${latest_sock}"
  fi
fi
if [[ -z "$sock" ]] || ! "$kitty_bin" @ --to "$sock" ls >/dev/null 2>&1; then
  echo "No kitty socket found (kitty not running, or remote control not available)."
  exit 1
fi

build_menu_lines() {
  local sessions_tsv=""
  sessions_tsv="$(
    "$kitty_bin" @ --to "${sock}" ls 2>/dev/null | jq -r '
      [
        .[] as $os
        | $os.tabs[] as $tab
        | $tab.windows[]?
        | select(.session_name != null and .session_name != "")
          | {
              session_name: .session_name,
              pwd: (.env.PWD // .cwd),
              os_focused: ($os.is_focused // false),
              tab_focused: ($tab.is_focused // false),
              last_focused_at: (.last_focused_at // 0)
            }
        ]
      # Sort sessions by recency using Kitty-provided window last_focused_at
      # See: https://github.com/kovidgoyal/kitty/issues/9799
      | sort_by(.session_name)
      | group_by(.session_name)
      | map({
          session_last_focused_at: (map(.last_focused_at) | max),
          pick: (
            if (map(.os_focused and .tab_focused) | any) then
              (map(select(.os_focused and .tab_focused)) | .[0])
            else
              .[0]
            end
          )
        })
      | map(.pick + {session_last_focused_at: .session_last_focused_at})
      # Most recent sessions first, then name for stable ordering
      | sort_by(-.session_last_focused_at, .session_name)
        | .[]
        | [(.session_name|tostring), (.os_focused|tostring), (.tab_focused|tostring), (.pwd|tostring)]
        | @tsv
    '
  )"

  if [[ -z "${sessions_tsv:-}" ]]; then
    return 1
  fi

  # session_name<TAB>pretty_display ("*" marks the current session)
  printf "%s\n" "$sessions_tsv" | awk -F'\t' -v home="${HOME}" '{
    session_name=$1
    os_focused=$2
    tab_focused=$3
    path=$4
    if (home != "" && index(path, home) == 1) {
      path = "~" substr(path, length(home) + 1)
    }
    current=(os_focused == "true" && tab_focused == "true") ? "*" : " "
    printf "%s\t%s %s  %s\n", session_name, current, session_name, path
  }'
}

# fzf's reload(...) re-runs this script with --list after a close
if [[ "${1:-}" == "--list" ]]; then
  build_menu_lines || true
  exit 0
fi

menu_lines="$(build_menu_lines || true)"
if [[ -z "${menu_lines:-}" ]]; then
  echo "No sessions found."
  exit 1
fi

self="$(printf '%q' "${BASH_SOURCE[0]}")"
export KITTY_LISTEN_ON="$sock"

# DECSCUSR: bar while typing, restore block on exit (cursor_shape in kitty.conf)
printf '\e[6 q' >/dev/tty
trap "printf '\e[2 q' >/dev/tty" EXIT

# Selection line is: session_name<TAB>pretty_display
sel="$(
  printf "%s\n" "$menu_lines" |
    fzf --height=100% --reverse \
      --header="enter open, alt-x close, esc quit" \
      --prompt="List Open Kitty Sessions > " \
      --no-multi \
      --delimiter='\t' --with-nth=2.. \
      --bind 'ctrl-j:down,ctrl-k:up,ctrl-n:down,ctrl-p:up' \
      --bind "alt-x:execute-silent($kitty_bin @ action close_session {1})+reload($self --list)" \
      --bind 'esc:abort'
)" || exit 0

selected_title="$(printf "%s" "$sel" | cut -f1)"
[[ -n "$selected_title" ]] || exit 0

# switch_session.py instead of goto_session: lands on the pane you last
# used in that session, even one that belongs to no session
"$kitty_bin" @ --to "${sock}" action kitten switch_session.py "$selected_title"
