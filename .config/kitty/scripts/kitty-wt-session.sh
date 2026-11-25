#!/usr/bin/env bash
# ~/.config/kitty/scripts/kitty-wt-session.sh
# One kitty session per Worktrunk worktree. Called by wt hooks:
#   kitty-wt-session.sh open  <worktree-path> <session-name>
#   kitty-wt-session.sh close <session-name>
#
# Layout: tabs NVIM, AI (claude) and shell, all in the worktree folder.
# Python projects only: every window starts with the project's venv active
# (VIRTUAL_ENV is passed in; zsh/env.zsh puts $VIRTUAL_ENV/bin ahead of pyenv shims).
set -euo pipefail

# kitty keybinds and wt hooks may run with a minimal PATH; make sure homebrew is on it
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"

kitty_bin="/Applications/kitty.app/Contents/MacOS/kitty"
dir="${XDG_DATA_HOME:-$HOME/.local/share}/kitty/wt-sessions"

# Prefer KITTY_LISTEN_ON (set by kitty), else fall back to the newest /tmp/kitty-<pid> socket
sock="${KITTY_LISTEN_ON:-}"
if [[ -z "$sock" ]]; then
  latest="$(ls -t /tmp/kitty-[0-9]* 2>/dev/null | head -n1 || true)"
  [[ -n "$latest" && -S "$latest" ]] && sock="unix:$latest"
fi
[[ -z "$sock" ]] && {
  echo "kitty-wt-session: no kitty socket" >&2
  exit 1
}

# Prints the venv path for Python projects; prints nothing for anything else (e.g. Go)
python_venv() {
  local p="$1" v=""
  # In-project venv (uv, python -m venv, poetry with virtualenvs.in-project)
  if [[ -x "$p/.venv/bin/python" ]]; then
    printf '%s' "$p/.venv"
    return 0
  fi
  # Poetry-managed venv in poetry's cache dir
  if [[ -f "$p/pyproject.toml" ]] && grep -q '^\[tool\.poetry' "$p/pyproject.toml" &&
    command -v poetry >/dev/null 2>&1; then
    v="$(cd "$p" && poetry env info -p 2>/dev/null | tail -n1 || true)"
    [[ -n "$v" && -x "$v/bin/python" ]] && printf '%s' "$v"
  fi
  return 0
}

# Physical path (resolves symlinks) so folders compare reliably
real_path() { (cd "$1" 2>/dev/null && pwd -P); }

# Prints the name of an already-open session to reuse for this worktree:
#   1. the session named <name> (made earlier by this script), else
#   2. any session with a window in the worktree folder or a subfolder of it
#      (e.g. the z-<repo> session from ctrl+a>z, or one restored from kitty/sessions)
find_session() {
  local target="$1" name="$2" s c r ls_json
  ls_json="$("$kitty_bin" @ --to "$sock" ls 2>/dev/null)" || return 1
  if jq -e --arg n "$name" 'any(.[].tabs[].windows[]; .session_name == $n)' \
    <<<"$ls_json" >/dev/null; then
    printf '%s' "$name"
    return 0
  fi
  while IFS=$'\t' read -r s c; do
    [[ -z "$s" || -z "$c" ]] && continue
    r="$(real_path "$c")" || continue
    if [[ "$r" == "$target" || "$r" == "$target"/* ]]; then
      printf '%s' "$s"
      return 0
    fi
  done < <(jq -r '.[].tabs[].windows[]
      | select((.session_name // "") != "")
      | [.session_name, (.cwd // .env.PWD // "")] | @tsv' <<<"$ls_json")
  return 1
}

case "${1:-}" in
find) # debugging: which open session would be reused for <path> [name]
  target="$(real_path "$2")" || {
    echo "no such dir: $2" >&2
    exit 1
  }
  find_session "$target" "${3:-}" || {
    echo "(none: a new session would be created)"
    exit 0
  }
  echo
  ;;
open)
  path="$2" name="$3"

  # Already have a session for this worktree? Just go there.
  target="$(real_path "$path")" || target="$path"
  if existing="$(find_session "$target" "$name")"; then
    "$kitty_bin" @ --to "$sock" action goto_session "$existing"
    exit 0
  fi

  mkdir -p "$dir"

  venv="$(python_venv "$path")"
  if [[ -n "$venv" ]]; then
    env_opt="--env \"VIRTUAL_ENV=$venv\""
  else
    env_opt="--env VIRTUAL_ENV" # non-Python: make sure no venv leaks in
  fi

  # Layout for every worktree session; edit to taste.
  # nvim/claude run inside an interactive zsh; quitting them leaves a shell in that tab.
  cat >"$dir/$name.kitty-session" <<EOF
new_tab NVIM
layout tall
cd $path
launch $env_opt --title nvim /bin/zsh -ic 'nvim; exec zsh'
focus

new_tab AI
layout grid
cd $path
launch $env_opt --title claude /bin/zsh -ic 'claude; exec zsh'

new_tab shell
layout grid
cd $path
launch $env_opt --title shell

focus_os_window
EOF
  # Switches to the session if it's open, otherwise creates it
  "$kitty_bin" @ --to "$sock" action goto_session "$dir/$name.kitty-session"
  ;;
close)
  name="$2"
  rm -f "$dir/$name.kitty-session"
  "$kitty_bin" @ --to "$sock" action close_session "$name" || true
  ;;
*)
  echo "usage: $0 open <path> <name> | close <name>" >&2
  exit 2
  ;;
esac
