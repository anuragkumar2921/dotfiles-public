#!/usr/bin/env bash

# Lists every kitty window running Claude Code or opencode in fzf, across all sessions,
# tabs and OS windows, with its status, and jumps to the one you pick.
# - Status comes from what Claude reports to kitty itself (OSC 7501), the same
#   as the tab bar: agents waiting on you first, then working, done, idle
# - The preview shows that agent's current screen
# - enter: focus the agent, ctrl-r: refresh the list, esc: quit

set -euo pipefail

# kitty keybinds run with a minimal GUI PATH; make sure homebrew is on it
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"

kitten_bin="/Applications/kitty.app/Contents/MacOS/kitten"

for cmd in fzf jq; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "$cmd is not installed or not in PATH (brew install $cmd)."
    exit 1
  fi
done

# Prefer KITTY_LISTEN_ON (set by kitty), else fall back to the newest /tmp/kitty-* socket
sock="${KITTY_LISTEN_ON:-}"
if [[ -z "$sock" ]]; then
  latest_sock="$(ls -t /tmp/kitty-* 2>/dev/null | head -n1 || true)"
  [[ -n "$latest_sock" && -S "$latest_sock" ]] && sock="unix:${latest_sock}"
fi
if [[ -z "$sock" ]] || ! "$kitten_bin" @ --to "$sock" ls >/dev/null 2>&1; then
  echo "No kitty socket found (kitty not running, or remote control not available)."
  exit 1
fi
export sock kitten_bin

# id<TAB>session<TAB>pretty line, most urgent first, then most recently focused
list_agents() {
  "$kitten_bin" @ --to "$sock" ls 2>/dev/null | jq -r --arg home "$HOME" '
    def state_label:
      {blocked: "◆ needs you", error: "✗ error", working: "◐ working",
       done: "✓ done", idle: "  idle"}[.] // "  idle";
    def rank: {blocked: 0, error: 1, working: 2, done: 3, idle: 4}[.] // 4;
    # Truncate/pad to n characters (jq counts characters, awk counts bytes)
    def fit($n): tostring | .[:$n] | if length < $n then . + (" " * ($n - length)) else . end;
    [
      .[] as $os | $os.tabs[] as $tab | $tab.windows[]
      | select(any(.foreground_processes[]?; (.cmdline[0] // "") | split("/") | last | IN("claude", "opencode", "ocv")))
      | (.program_status | map(.state) | sort_by(rank) | .[0] // "idle") as $state
      # Session of the tab: panes split off later have an empty session_name
      | ([$tab.windows[].session_name // "" | select(. != "")][0] // "") as $session
      | {
          id, state: $state,
          session: $session,
          tab: $tab.title,
          task: .title,
          cwd: ((.cwd // "") | if startswith($home) then "~" + .[($home | length):] else . end),
          last: (.last_focused_at // 0)
        }
    ]
    | sort_by((.state | rank), -.last)
    | .[]
    | "\(.id)\t\(.session)\t\(.state | state_label | fit(11))  \(if .session == "" then "-" else .session end | fit(18))  \(.tab | fit(14))  \(.task | fit(40))  \(.cwd)"
  '
}
export -f list_agents

agents="$(list_agents)"
if [[ -z "$agents" ]]; then
  echo "No Claude or opencode agents running."
  read -rsn1 -p "Press any key to close"
  exit 0
fi

set +e
sel="$(
  printf "%s\n" "$agents" |
    fzf --height=100% --reverse \
      --prompt="List Claude Agents > " \
      --header="enter focus, ctrl-r refresh, esc quit" \
      --no-multi \
      --delimiter=$'\t' --with-nth=3.. \
      --preview '"$kitten_bin" @ --to "$sock" get-text --ansi --extent screen --match id:{1}' \
      --preview-window='down,70%,follow,border-top' \
      --bind 'ctrl-r:reload(list_agents)'
)"
set -e

[[ -z "${sel:-}" ]] && exit 0
IFS=$'\t' read -r win_id win_session _ <<<"$sel"

# Switch session first, like the sessions picker does: focus-window alone
# moves to the tab but leaves kitty's current session unchanged, so
# tab_bar_filter (session:~) keeps showing the old session's tabs
if [[ -n "$win_session" ]]; then
  "$kitten_bin" @ --to "$sock" action goto_session "$win_session" >/dev/null 2>&1 || true
fi
"$kitten_bin" @ --to "$sock" focus-window --match "id:${win_id}"
