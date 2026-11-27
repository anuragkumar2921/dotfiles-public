# Tab title with an animated agent status and a program logo.
# Only customizes the title text: the tab bar style (separator), theme and
# fonts are unchanged. Enabled by tab_title_template "{custom}" in kitty.conf.

import os
import time
import traceback

import kitty.boss as _kboss
from kitty.fast_data_types import add_timer, get_boss, remove_timer

LOG = os.path.expanduser("~/.cache/kitty-tab-bar.log")

# Status prefix, from the state Claude Code (or any program using the OSC 7501
# program status protocol) reports to kitty by itself. Plain text, no color.
# The most urgent state across the tab's windows wins.
INTERVAL = 0.1  # seconds per frame
SPINNER = "⠋⠙⠹⠸⠼⠴⠦⠧⠇⠏"
BLOCKED = "◆◆◆◆◇◇◇◇"  # slow pulse
STATIC = {"done": "✓", "error": "✗"}
IDLE_PANE = "✳"  # idle pane, only shown next to another pane that isn't idle
ZOOMED = "\ueb81"  # nf-fa-expand, after the title while a pane is zoomed (prefix+m)
URGENCY = ("blocked", "error", "working", "done")
ANIMATED = {"working", "blocked"}

# Logo after the title of a tab running one of these programs.
program_glyphs = {
    # exe: (glyph, color)
    "claude": (" ", "_d97757"),  # ✳ in Claude orange
    "opencode": ("\uf44f", "_8aadf4"),  # opencode
    "ocv": ("\uf44f", "_8aadf4"),  # opencode
    "nvim": ("", "_57a143"),  # nf-linux-neovim
    "ssh": ("", "_a0a0a0"),  # nf-fa-server
    "lazygit": ("", "_f05133"),  # nf-dev-git in git orange
    "btop": ("", "_a6da95"),  # nf-fa-microchip in Macchiato green
    "fzf": ("", "_eed49f"),  # nf-fa-search in Macchiato yellow
    # Scripts, matched by file name, and preferred over the fzf they run
    "kitty-list-agents.sh": ("\U000f06a9", "_c6a0f6"),  # nf-md-robot in Macchiato mauve
    "zsh": ("", "_8bd5ca"),  # nf-oct-terminal in Macchiato teal
    "bash": ("", "_8bd5ca"),
}
# Shown only when no other program matches, e.g. the ctrl+a>g overlay runs
# lazygit under zsh and should show the lazygit logo
SHELLS = {"zsh", "bash"}
# Programs that run a script: the script's file name is matched too
INTERPRETERS = {"bash", "zsh", "sh", "python3", "python"}


def window_states(window) -> set:
    try:
        return {r.get("state") for r in window.program_status.as_list()}
    except Exception:
        return set()


def window_state(window):
    # Most urgent state one pane reports, "idle" if it only reports idle
    states = window_states(window)
    return next(
        (s for s in URGENCY if s in states), "idle" if "idle" in states else None
    )


def frame(seq: str) -> str:
    return seq[int(time.monotonic() / INTERVAL) % len(seq)]


def glyph(state: str) -> str:
    if state == "working":
        return frame(SPINNER)
    if state == "blocked":
        return frame(BLOCKED)
    return STATIC.get(state, IDLE_PANE)


def status_prefix(tab) -> str:
    # One glyph per pane that reports a status, the active pane first, then
    # the others in tab order. Nothing at all when every pane is idle.
    active = tab.active_window
    panes = sorted(tab, key=lambda w: w is not active)
    states = [s for s in map(window_state, panes) if s is not None]
    if all(s == "idle" for s in states):
        return ""
    return " ".join(map(glyph, states)) + " "


# Redraw the tab bar every frame, only while some tab is working or blocked.
def tick(timer_id=None) -> None:
    boss = get_boss()
    if boss is None:
        return
    for tm in boss.os_window_map.values():
        if any(window_states(w) & ANIMATED for t in tm for w in t):
            tm.mark_tab_bar_dirty()


# One timer only, even across config reloads (this module is re-imported).
_old = getattr(_kboss, "_status_spinner_timer", None)
if _old is not None:
    try:
        remove_timer(_old)
    except Exception:
        pass
_kboss._status_spinner_timer = add_timer(tick, INTERVAL, True)


def foreground_exes(tab) -> list:
    # Every foreground process of the active window, not just the oldest or
    # newest: Claude Code spawns caffeinate while working (newest), and the
    # ctrl+a>g overlay runs lazygit under zsh (oldest)
    w = tab.active_window
    try:
        cmdlines = [
            p.get("cmdline") or [""]
            for p in (w.child.foreground_processes if w else [])
        ]
    except Exception:
        cmdlines = [[tab.get_exe_of_active_window(oldest=True) or ""]]
    names = []
    for cmd in cmdlines:
        exe = os.path.basename(cmd[0]).lstrip("-")  # login shells show up as -zsh
        names.append(exe)
        # bash /path/kitty-list-agents.sh -> also kitty-list-agents.sh
        if exe in INTERPRETERS and len(cmd) > 1 and not cmd[1].startswith("-"):
            names.append(os.path.basename(cmd[1]))
    return names


def program_rank(name: str) -> int:
    # Scripts first, then programs, then shells
    if name.endswith((".sh", ".py")):
        return 0
    return 2 if name in SHELLS else 1


def current_program(tab):
    # The program whose logo the tab shows
    matches = [e for e in foreground_exes(tab) if e in program_glyphs]
    return min(matches, key=program_rank) if matches else None


def program_glyph(tab, fmt) -> str:
    # Use what the watcher found (process lookups are the costly part, and the
    # spinner redraws 10x a second), computing it only for a tab it hasn't seen
    exe = _program_by_tab[tab.id] if tab.id in _program_by_tab else current_program(tab)
    if exe is None:
        return ""
    glyph, color = program_glyphs[exe]
    if is_active_tab(tab):
        # The active tab's background is light, so colored logos don't show:
        # use the tab's own text color there
        return f" {glyph}"
    return f" {getattr(fmt.fg, color)}{glyph}{fmt.fg.tab}"


# kitty only redraws the tab bar when something it tracks changes (focus,
# titles), not when a pane starts a new program: an overlay opens, kitty
# redraws, and only then does fzf start. So check twice a second whether any
# tab's program changed, and redraw only when one did.
PROGRAM_CHECK_INTERVAL = 0.5
_last_programs: dict = {}
_program_by_tab: dict = {}  # tab id -> program, read by program_glyph


def watch_programs(timer_id=None) -> None:
    boss = get_boss()
    if boss is None:
        return
    seen = {}
    for os_window_id, tm in boss.os_window_map.items():
        try:
            programs = tuple((t.id, current_program(t)) for t in tm)
            # zoom state too, so the zoom icon shows up even if kitty doesn't redraw
            snapshot = (programs, tuple(is_zoomed(t) for t in tm))
        except Exception:
            continue
        seen.update(programs)
        if _last_programs.get(os_window_id) != snapshot:
            _last_programs[os_window_id] = snapshot
            _program_by_tab.update(programs)
            tm.mark_tab_bar_dirty()
    for tab_id in set(_program_by_tab) - set(seen):  # closed tabs
        del _program_by_tab[tab_id]


_old = getattr(_kboss, "_program_watch_timer", None)
if _old is not None:
    try:
        remove_timer(_old)
    except Exception:
        pass
_kboss._program_watch_timer = add_timer(watch_programs, PROGRAM_CHECK_INTERVAL, True)


def is_zoomed(tab) -> bool:
    # Stack layout with more than one pane: one is zoomed, the others hidden.
    # Groups, not windows: an overlay (lazygit, pickers) shares its pane's group.
    # Not while prefix+g lazygit has switched the tab to stack to fill it: its
    # overlay sets the lazygit_fullscreen user var (lazygit-fullscreen.sh)
    try:
        if tab.current_layout.name != "stack" or tab.windows.num_groups < 2:
            return False
        return not any(w.user_vars.get("lazygit_fullscreen") for w in tab)
    except Exception:
        return False


def is_active_tab(tab) -> bool:
    tm = get_boss().os_window_map.get(tab.os_window_id)
    return tm is not None and tm.active_tab is tab


def draw_title(data: dict) -> str:
    # Same title as before: {title or session_name}
    title = data.get("title") or data.get("session_name") or ""
    try:
        tab = get_boss().tab_for_id(data["tab_id"])
        if tab is None:
            return title
        zoom = f" {ZOOMED}" if is_zoomed(tab) else ""
        return status_prefix(tab) + title + zoom + program_glyph(tab, data["fmt"])
    except Exception:
        os.makedirs(os.path.dirname(LOG), exist_ok=True)
        with open(LOG, "a") as f:
            traceback.print_exc(file=f)
        return title


# Session name at the left end of the tab bar. kitty has no hook for this, so
# wrap TabBar.update_horizontal: kitty lays out and aligns (centers) the tabs
# as usual, then the label is drawn into the blank cells left of the first tab.
# Skipped when there is no session or not enough room.
import kitty.tab_bar as _ktb
from kitty.fast_data_types import wcswidth

SESSION_ICON = "\uebc8"  # nf-cod-terminal_tmux
SESSION_FG = 0xB7BDF8  # Macchiato mauve

_orig_update_horizontal = getattr(
    _ktb.TabBar, "_orig_update_horizontal", _ktb.TabBar.update_horizontal
)
_ktb.TabBar._orig_update_horizontal = _orig_update_horizontal


def draw_session_label(tab_bar, data) -> None:
    active = next((t for t in data if t.is_active), None)
    name = active.active_session_name if active else ""
    if not name:
        return
    label = f" {SESSION_ICON}  {name} "
    s = tab_bar.screen
    first_tab_x = tab_bar.tab_extents[0].x.start if tab_bar.tab_extents else s.columns
    if wcswidth(label) >= first_tab_x:  # would run into the tabs
        return
    s.cursor.x = 0
    s.cursor.fg = _ktb.as_rgb(SESSION_FG)
    s.cursor.bg = 0
    s.cursor.bold, s.cursor.italic = True, False
    s.draw(label)
    s.cursor.fg = s.cursor.bg = 0
    s.cursor.bold = False


def update_horizontal(self, data):
    ans = _orig_update_horizontal(self, data)
    try:
        draw_session_label(self, data)
    except Exception:
        os.makedirs(os.path.dirname(LOG), exist_ok=True)
        with open(LOG, "a") as f:
            traceback.print_exc(file=f)
    return ans


_ktb.TabBar.update_horizontal = update_horizontal
