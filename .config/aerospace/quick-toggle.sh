#!/bin/sh
# ⌃` (aerospace.toml): if a kitty quick-access dropdown is in front, hide it
# (one key press); otherwise enter aerospace's 'quick' mode to pick one.
# Each dropdown is its own kitty-quick-access process, started with
# --instance-group=<name>; running the kitten again with that name toggles it.

KITTEN=/Applications/kitty.app/Contents/MacOS/kitten

pid=$(/usr/bin/lsappinfo info -only pid "$(/usr/bin/lsappinfo front)" | sed -n 's/.*pid *= *\([0-9]*\).*/\1/p')
cmd=$([ -n "$pid" ] && ps -o command= -p "$pid")

case $cmd in
*kitty-quick-access*--instance-group=*)
    group=$(printf '%s\n' "$cmd" | tr ' ' '\n' | sed -n 's/^--instance-group=//p' | head -n 1)
    exec "$KITTEN" quick-access-terminal --instance-group "$group"
    ;;
esac

exec /opt/homebrew/bin/aerospace mode quick
