# prefix+space: go to the last used tab (tmux last-window), staying inside the
# current session.
#
# The session is taken from the tab, not the pane the cursor is in: panes
# opened without --cwd (kitty's own new_window, ctrl+shift+enter) and the
# scrollback viewer belong to no session, and reading the session from them
# used to make this jump to a tab in another session.
# Candidates are the tabs the tab bar shows (tab_bar_filter
# "session:~ or session:^$"): the current session's tabs plus tabs that
# belong to no session.

import os
import traceback

from kittens.tui.handler import result_handler

LOG = os.path.expanduser("~/.cache/kitty-last-tab.log")


def main(args):
    pass


def tab_session(tab) -> str:
    # Session of a tab: the first of its panes that belongs to one
    for w in tab:
        name = getattr(w, "created_in_session_name", "") or ""
        if name:
            return name
    return ""


def last_focused(tab) -> float:
    return max((getattr(w, "last_focused_at", 0) or 0 for w in tab), default=0)


@result_handler(no_ui=True)
def handle_result(args, result, target_window_id, boss):
    try:
        window = boss.window_id_map.get(target_window_id)
        current_tab = window.tabref() if window is not None else None
        if current_tab is None:
            return

        session = tab_session(current_tab)
        if not session:
            # A tab with no session shows the most recent session's tabs
            from kitty.session import most_recent_session

            session = most_recent_session()

        candidates = [
            tab
            for tab in boss.all_tabs
            if tab is not current_tab
            # Same OS window only: make_active can't bring another one forward
            and tab.os_window_id == current_tab.os_window_id
            and tab_session(tab) in (session, "")
        ]
        if not candidates:
            return
        max(candidates, key=last_focused).make_active()
    except Exception:
        os.makedirs(os.path.dirname(LOG), exist_ok=True)
        with open(LOG, "a") as f:
            traceback.print_exc(file=f)
