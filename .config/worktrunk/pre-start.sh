#!/usr/bin/env bash
# ~/.config/worktrunk/pre-start.sh
# Worktrunk pre-start hook: runs once inside each NEW worktree, before post-switch
# opens its kitty session.   Usage: pre-start.sh <default-branch> <branch>
#
# 1. All repos, fresh branch only (still at the local default branch, no own commits):
#    a. the branch already exists on the remote -> use the remote branch and track it
#       (e.g. typed a teammate's branch name + Alt-c in the picker)
#    b. otherwise -> fast-forward to the latest remote default branch (no stale develop)
# 2. Python/poetry projects only: create the venv and install dependencies.
#
# Never fails the switch: problems are printed as warnings and the session still opens.
set -uo pipefail
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"

default="${1:?usage: pre-start.sh <default-branch> <branch>}"
branch="${2:-}"

# ---- 1. start from the right, up-to-date commit -------------------------------------
# Only when HEAD is exactly the local default branch (a brand-new, empty branch); a
# worktree for a branch with its own commits, or made with another --base, is left alone.
if upstream="$(git rev-parse --abbrev-ref "$default@{upstream}" 2>/dev/null)" &&
  [[ "$(git rev-parse HEAD)" == "$(git rev-parse "$default")" ]]; then
  remote="${upstream%%/*}"

  if [[ -n "$branch" && "$branch" != "$default" ]] &&
    git ls-remote --exit-code --heads "$remote" "refs/heads/$branch" >/dev/null 2>&1; then
    # a. branch exists on the remote: take its commits (safe: this worktree is brand new
    #    and the branch has no commits of its own yet) and track it
    if git fetch --quiet "$remote" "+refs/heads/$branch:refs/remotes/$remote/$branch" &&
      git reset --quiet --hard "$remote/$branch" &&
      git branch --quiet --set-upstream-to="$remote/$branch"; then
      echo "wt pre-start: using existing $remote/$branch ($(git rev-parse --short HEAD)), tracking it"
    else
      echo "wt pre-start: warning: could not switch to $remote/$branch" >&2
    fi
  elif git fetch --quiet "$remote" "$default"; then
    # b. new branch: start from the latest remote default branch
    if git merge --ff-only --quiet "$upstream"; then
      echo "wt pre-start: new branch starts from latest $upstream ($(git rev-parse --short HEAD))"
    else
      echo "wt pre-start: warning: could not fast-forward to $upstream" >&2
    fi
  else
    echo "wt pre-start: warning: fetch failed (offline?); starting from local $default" >&2
  fi
fi

# ---- 2. Python (poetry) projects only -----------------------------------------------
if [[ -f pyproject.toml ]] && grep -q '^\[tool\.poetry' pyproject.toml &&
  command -v poetry >/dev/null 2>&1; then
  # If pyproject pins an exact python (e.g. python = "3.13.13") that pyenv has, use it.
  # This never touches the committed .python-version.
  pin="$(sed -nE 's/^python[[:space:]]*=[[:space:]]*"=?=?([0-9]+\.[0-9]+\.[0-9]+)".*/\1/p' pyproject.toml | head -n1)"
  py="$HOME/.pyenv/versions/$pin/bin/python"
  if [[ -n "$pin" && -x "$py" ]]; then
    poetry env use "$py" || echo "wt pre-start: warning: poetry env use $py failed" >&2
  fi
  poetry install || echo "wt pre-start: warning: poetry install failed; run it in the shell tab" >&2
fi

exit 0
