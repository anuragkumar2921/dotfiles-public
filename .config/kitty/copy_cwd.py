# prefix+p: copy the current pane's working directory to the clipboard,
# the same directory --cwd=current would open in (the foreground program's).
# Flashes "COPIED <path>" in the tab bar (tab_bar.py exposes the flash).

import os
import traceback

import kitty.boss as _kboss
from kitty.clipboard import set_clipboard_string
from kittens.tui.handler import result_handler

LOG = os.path.expanduser("~/.cache/kitty-copy-cwd.log")


def main(args):
    pass


@result_handler(no_ui=True)
def handle_result(args, result, target_window_id, boss):
    flash = getattr(_kboss, "_tab_bar_flash", None)
    try:
        window = boss.window_id_map.get(target_window_id)
        cwd = window.get_cwd_of_child() if window else None
        if not cwd:
            if flash:
                flash("NO PATH", 0xED8796)
            return
        set_clipboard_string(cwd)
        if flash:
            # Shown with ~ for home; the clipboard gets the full path.
            # Narrow tab bar: just the last folder, then just "COPIED PATH"
            home = os.path.expanduser("~")
            shown = "~" + cwd[len(home):] if cwd == home or cwd.startswith(home + "/") else cwd
            last = os.path.basename(cwd.rstrip("/")) or cwd
            flash(
                f"COPIED {shown}",
                fallbacks=(f"COPIED …/{last}", "COPIED PATH"),
                seconds=2.5,  # a path takes longer to read
            )
    except Exception:
        os.makedirs(os.path.dirname(LOG), exist_ok=True)
        with open(LOG, "a") as f:
            traceback.print_exc(file=f)
