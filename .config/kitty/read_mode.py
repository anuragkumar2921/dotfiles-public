# Read mode (prefix+[) belongs to the pane it was started in. kitty's keyboard
# modes are global, so on their own they follow you to every pane. This
# watcher (kitty.conf: watcher read_mode.py) runs on every focus change:
#   - leaving a pane that is in read mode: turn the mode off and remember it
#     on that pane (its scroll position is kept)
#   - coming back to that pane: turn read mode on again
# Works for keyboard navigation, mouse clicks, tab switches and other apps.

MODE = "read"


def on_focus_change(boss, window, data) -> None:
    mappings = boss.mappings
    current = mappings.current_keyboard_mode_name
    if not data.get("focused"):
        if current == MODE:
            mappings.pop_keyboard_mode()
            window.read_mode_paused = True
    elif getattr(window, "read_mode_paused", False):
        window.read_mode_paused = False
        if not current:  # not while another mode (resize, look) is on
            mappings.push_keyboard_mode(MODE)
