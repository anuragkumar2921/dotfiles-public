# ~/.config/kitty/scripts/python-env.sh
# Shared Python venv helpers. Source it (bash); don't run it.
# Used by:
#   kitty-wt-session.sh      venv for worktree sessions (ctrl+a>w)
#   kitty-zoxide-session.sh  venv + first-time poetry install for zoxide sessions (ctrl+a>z)
#   ~/.config/worktrunk/pre-start.sh  poetry install in each new worktree
#
# Every function is safe under `set -euo pipefail` and only returns non-zero where noted.

# True for poetry projects ([tool.poetry] in pyproject.toml) when poetry is installed.
is_poetry_project() {
  [[ -f "$1/pyproject.toml" ]] && grep -q '^\[tool\.poetry' "$1/pyproject.toml" &&
    command -v poetry >/dev/null 2>&1
}

# Prints the project's venv path; prints nothing for non-Python projects (e.g. Go)
# or a poetry project whose venv doesn't exist yet.
python_venv() {
  local p="$1" v=""
  # In-project venv (uv, python -m venv, poetry with virtualenvs.in-project)
  if [[ -x "$p/.venv/bin/python" ]]; then
    printf '%s' "$p/.venv"
    return 0
  fi
  # Poetry-managed venv in poetry's cache dir
  if is_poetry_project "$p"; then
    v="$(cd "$p" && poetry env info -p 2>/dev/null | tail -n1 || true)"
    [[ -n "$v" && -x "$v/bin/python" ]] && printf '%s' "$v"
  fi
  return 0
}

# Creates the venv and runs poetry install in <dir>. If pyproject pins an exact python
# (e.g. python = "3.13.13") that pyenv has, the venv uses it; the committed
# .python-version is never touched.
# Returns non-zero when poetry install fails (the caller decides what to tell the user).
poetry_setup() {
  local p="$1"
  (
    cd "$p" || exit 1
    local pin py
    pin="$(sed -nE 's/^python[[:space:]]*=[[:space:]]*"=?=?([0-9]+\.[0-9]+\.[0-9]+)".*/\1/p' pyproject.toml | head -n1)"
    py="$HOME/.pyenv/versions/$pin/bin/python"
    if [[ -n "$pin" && -x "$py" ]]; then
      poetry env use "$py" || echo "warning: poetry env use $py failed" >&2
    fi
    poetry install
  )
}

# poetry_setup, but only for poetry projects that have no venv yet.
# Returns non-zero only when it ran and poetry install failed.
ensure_poetry_env() {
  local p="$1"
  is_poetry_project "$p" || return 0
  [[ -n "$(python_venv "$p")" ]] && return 0
  echo "No virtualenv for $(basename "$p"): running poetry install..."
  poetry_setup "$p"
}

# Prints the kitty `launch` option that sets the session's venv:
#   --env "VIRTUAL_ENV=<venv>"  for Python projects (zsh/env.zsh puts $VIRTUAL_ENV/bin
#                               ahead of pyenv shims)
#   --env VIRTUAL_ENV           otherwise, so no venv leaks in from kitty's environment
kitty_venv_opt() {
  local venv
  venv="$(python_venv "$1")"
  if [[ -n "$venv" ]]; then
    printf '%s' "--env \"VIRTUAL_ENV=$venv\""
  else
    printf '%s' "--env VIRTUAL_ENV"
  fi
}
