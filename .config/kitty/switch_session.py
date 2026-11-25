# Switch kitty sessions and land on the pane you last used there.
#
#   kitten switch_session.py          previous session (prefix+enter)
#   kitten switch_session.py NAME     session NAME (sessions picker, prefix+o)
#
# kitty's goto_session has two problems with panes that belong to no session
# (kitty's own new_window, ctrl+shift+enter, or the scrollback viewer):
# - goto_session -1 reads the session from the pane the cursor is in, so from
#   such a pane it "goes back" to the session you're already in. This takes
#   the session from the tab instead, and goes to the most recent other
#   session that is still open.
# - Switching focuses the session's most recently used pane among panes that
#   belong to the session, so if you were last in such a pane you land on
#   another one, maybe in another tab. This focuses the pane you actually
#   used last.

import os
import traceback

from kittens.tui.handler import result_handler

LOG = os.path.expanduser("~/.cache/kitty-switch-session.log")


def main(args):
    pass


def tab_session(tab) -> str:
    # Session of a tab: the first of its panes that belongs to one
    for w in tab:
        name = getattr(w, "created_in_session_name", "") or ""
        if name:
            return name
    return ""


def last_used_pane(boss, name: str, exclude_id: int):
    # The pane you last used in any of the session's tabs, counting panes that
    # belong to no session. Must be called before switching, which updates
    # focus times. exclude_id skips the window this was run from (the picker
    # overlay, when called from the sessions picker).
    panes = [
        w
        for t in boss.all_tabs
        if tab_session(t) == name
        for w in t
        if w.id != exclude_id
    ]
    return max(panes, key=lambda w: getattr(w, "last_focused_at", 0) or 0) if panes else None


def switch(boss, name: str, exclude_id: int) -> bool:
    from kitty.session import switch_to_session

    target = last_used_pane(boss, name, exclude_id)
    # switch_to_session updates the session history and the active session,
    # and also overwrites the active pane of the tab it picks, so focus the
    # pane you last used afterwards
    if not switch_to_session(boss, name, True):
        return False
    if target is not None:
        boss.set_active_window(target, switch_os_window_if_needed=True)
    return True


@result_handler(no_ui=True)
def handle_result(args, result, target_window_id, boss):
    window = boss.window_id_map.get(target_window_id)
    wanted = args[1] if len(args) > 1 else ""
    try:
        if wanted:
            if not switch(boss, wanted, target_window_id):
                raise LookupError(f"session not open: {wanted!r}")
            return

        # kitty internals: the session history goto_session -1 uses
        from kitty.session import goto_session_history, most_recent_session

        tab = window.tabref() if window is not None else None
        current = (tab_session(tab) if tab is not None else "") or most_recent_session()
        # Most recent first, skipping the current session and closed ones
        for name in reversed(list(goto_session_history)):
            if name != current and switch(boss, name, target_window_id):
                return
        boss.ring_bell_if_allowed()
    except Exception:
        os.makedirs(os.path.dirname(LOG), exist_ok=True)
        with open(LOG, "a") as f:
            traceback.print_exc(file=f)
        # Fall back to kitty's own action if the internals changed
        if window is not None:
            boss.call_remote_control(window, ("action", "goto_session", wanted or "-1"))
