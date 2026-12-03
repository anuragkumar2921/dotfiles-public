# kitty tab bar: everything drawn in the tab bar, plus the kitty hooks it needs.
# Enabled by tab_title_template "{custom}" in kitty.conf. kitty re-runs this file
# on every config reload, so its timers and hooks replace the previous ones.
# The tab bar style (separator), theme and fonts are unchanged.
#
#   1. Tab titles   agent status, title, zoom and mode icons, program logo
#   2. Left end     prefix / look mode icon, or a short "COPIED ..." flash
#   3. Right end    session name
#   4. kitty hooks  redraw on mode changes, flash after copies, draw 2 and 3
#
# 4 replaces methods on kitty's own (private) classes: a kitty update that
# renames them breaks that feature only. kitty's original always runs first,
# and errors go to LOG.

import os
import time
import traceback

import kitty.boss as _kboss
import kitty.keys as _kkeys
import kitty.tab_bar as _ktb
import kitty.window as _kwin
from kitty.fast_data_types import (
    add_timer,
    get_boss,
    get_options,
    remove_timer,
    wcswidth,
)

LOG = os.path.expanduser("~/.cache/kitty-tab-bar.log")


# ── Helpers ──────────────────────────────────────────────────────────────────


def log_error() -> None:
    # From an except block: append the traceback to LOG instead of breaking kitty
    os.makedirs(os.path.dirname(LOG), exist_ok=True)
    with open(LOG, "a") as f:
        traceback.print_exc(file=f)


def redraw_tab_bars() -> None:
    for tm in get_boss().os_window_map.values():
        tm.mark_tab_bar_dirty()


def start_timer(name: str, callback, interval: float) -> None:
    # A repeating timer, replacing the one the previous load of this file started
    old = getattr(_kboss, name, None)
    if old is not None:
        try:
            remove_timer(old)
        except Exception:
            pass
    setattr(_kboss, name, add_timer(callback, interval, True))


def kitty_original(cls, name: str):
    # kitty's own method, saved the first time: a reload then wraps the
    # original again instead of wrapping the previous wrapper
    saved = f"_orig_{name}"
    if not hasattr(cls, saved):
        setattr(cls, saved, getattr(cls, name))
    return getattr(cls, saved)


# ── 1. Tab titles ────────────────────────────────────────────────────────────

# Status prefix, from the state Claude Code (or any program using the OSC 7501
# program status protocol) reports to kitty by itself. Plain text, no color.
# The most urgent state across the tab's windows wins.
INTERVAL = 0.1  # seconds per frame
SPINNER = "⠋⠙⠹⠸⠼⠴⠦⠧⠇⠏"
BLOCKED = "◆◆◆◆◇◇◇◇"  # slow pulse
STATIC = {"done": "✓", "error": "✗"}
IDLE_PANE = "✳"  # idle pane, only shown next to another pane that isn't idle
ZOOMED = "\ueb81"  # nf-fa-expand, after the title while a pane is zoomed (prefix+m)
# After the title while the scrollback pager is open (prefix+v, read mode o and /).
# The logo is then the program underneath (claude, zsh, ...), not the pager's nvim.
SCROLLBACK = "\ue62b"  # nf-fa-history
# After the active tab's title while a kitty keyboard mode (map --new-mode) is on
MODE_GLYPHS = {
    "resize": "\uf0b2",  # nf-fa-arrows_alt (prefix+h/j/k/l)
    "read": "\uf441",  # nf-fa-book (prefix+[)
}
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
    "docker": ("\uf308", "_2496ed"),  # nf-linux-docker in Docker blue
    "docker-compose": ("\uf308", "_2496ed"),
    "lazydocker": ("\uf308", "_2496ed"),
    "podman": ("\uf308", "_2496ed"),  # same container logo for podman
    "podman-compose": ("\uf308", "_2496ed"),
    # Scripts, matched by file name, and preferred over the fzf they run
    "kitty-list-agents.sh": ("\U000f06a9", "_c6a0f6"),  # nf-md-robot in Macchiato mauve
    "zsh": ("", "_8bd5ca"),  # nf-oct-terminal in Macchiato teal
    "bash": ("", "_8bd5ca"),
}
# A command not listed above (make, npm, ...) is running in a shell's pane
BUSY = "<busy>"
BUSY_GLYPH = ("\uf252", "_f5a97f")  # nf-fa-hourglass_half in Macchiato peach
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


start_timer("_status_spinner_timer", tick, INTERVAL)


def foreground_exes(tab) -> list:
    # Every foreground process of the active window, not just the oldest or
    # newest: Claude Code spawns caffeinate while working (newest), and the
    # ctrl+a>g overlay runs lazygit under zsh (oldest)
    w = program_window(tab)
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
    if matches:
        return min(matches, key=program_rank)
    # A command not listed above (make, npm, ...) is in the foreground, and the
    # shell that started it isn't: show that the shell is busy
    return BUSY if pane_shell(tab) else None


def pane_shell(tab):
    w = program_window(tab)
    try:
        exe = os.path.basename((w.child.cmdline or [""])[0]).lstrip("-")
    except Exception:
        return None
    return exe if exe in SHELLS else None


def program_glyph(tab, fmt) -> str:
    # Use what the watcher found (process lookups are the costly part, and the
    # spinner redraws 10x a second), computing it only for a tab it hasn't seen
    exe = _program_by_tab[tab.id] if tab.id in _program_by_tab else current_program(tab)
    if exe is None:
        return ""
    glyph, color = BUSY_GLYPH if exe == BUSY else program_glyphs[exe]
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
            snapshot = (
                programs,
                tuple(is_zoomed(t) for t in tm),
                tuple(in_scrollback(t) for t in tm),
            )
        except Exception:
            continue
        seen.update(programs)
        if _last_programs.get(os_window_id) != snapshot:
            _last_programs[os_window_id] = snapshot
            _program_by_tab.update(programs)
            tm.mark_tab_bar_dirty()
    for tab_id in set(_program_by_tab) - set(seen):  # closed tabs
        del _program_by_tab[tab_id]


start_timer("_program_watch_timer", watch_programs, PROGRAM_CHECK_INTERVAL)


def is_scrollback_pager(window) -> bool:
    # The overlay kitty opens with scrollback_pager: started with exactly that
    # command (the first word may be resolved to a full path)
    try:
        if window is None or window.overlay_parent is None:
            return False
        pager = list(get_options().scrollback_pager)
        return list(window.child.argv)[1:] == pager[1:]
    except Exception:
        return False


def in_scrollback(tab) -> bool:
    return is_scrollback_pager(tab.active_window)


def program_window(tab):
    # The pane whose program the tab's logo shows: the one under the
    # scrollback pager while it is open, else the active one
    w = tab.active_window
    return w.overlay_parent if is_scrollback_pager(w) else w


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


def mode_glyph(tab) -> str:
    # Keyboard modes are global, so only the focused tab shows it
    boss = get_boss()
    if boss.active_tab is not tab:
        return ""
    glyph = MODE_GLYPHS.get(boss.mappings.current_keyboard_mode_name)
    return f" {glyph}" if glyph else ""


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
        scrollback = f" {SCROLLBACK}" if in_scrollback(tab) else ""
        return (
            status_prefix(tab)
            + title
            + zoom
            + mode_glyph(tab)
            + scrollback
            + program_glyph(tab, data["fmt"])
        )
    except Exception:
        log_error()
        return title


# ── 2. Left end: mode icon or copy flash ─────────────────────────────────────
# Drawn into the blank cells before the first tab (kitty centers the tabs).

# At the left end of the tab bar while one of these keyboard modes is on: modes
# about the whole terminal rather than one tab. (Tab/pane modes go in
# MODE_GLYPHS instead, after the active tab's title.)
LEFT_MODES = {
    # mode: (icon, color)
    # prefix (ctrl+a) pressed: kitty runs a pending multi-key sequence as its
    # own keyboard mode, "__sequence__"
    "__sequence__": ("\uf11c", 0xED8796),  # nf-fa-keyboard_o in Macchiato red
    "look": ("\uf042", 0xEED49F),  # nf-fa-adjust in Macchiato yellow (prefix+e)
}

# A short message in the same spot after a copy, shown over any mode icon:
# mouse selection (copy_on_select), prefix+y (last command output) and
# prefix+p (copy_cwd.py, the current path)
FLASH_SECONDS = 1.5
FLASH_ICON = "\uf0c5"  # nf-fa-copy
FLASH_OK = 0xA6DA95  # Macchiato green
FLASH_FAIL = 0xED8796  # Macchiato red
_flash = None  # (texts, color) while showing: the text, then shorter fallbacks
_flash_timer = None


def flash(
    text: str, color: int = FLASH_OK, fallbacks=(), seconds=FLASH_SECONDS
) -> None:
    # fallbacks: shorter texts, used in order when `text` doesn't fit the tab bar
    global _flash, _flash_timer
    _flash = ((text, *fallbacks), color)
    if _flash_timer is not None:
        remove_timer(_flash_timer)
    _flash_timer = add_timer(_end_flash, seconds, False)
    redraw_tab_bars()


def _end_flash(timer_id=None) -> None:
    global _flash, _flash_timer
    _flash = _flash_timer = None
    redraw_tab_bars()


# For kittens (copy_cwd.py): this module can't be imported by name
_kboss._tab_bar_flash = flash


def draw_mode_indicator(tab_bar, data) -> None:
    # At the left end of the tab bar, in the blank cells before the first tab.
    # Keyboard modes are global, so only the focused OS window shows it.
    # A copy flash takes the spot while it lasts.
    boss = get_boss()
    if _flash is not None:
        texts, color = _flash
        labels = (*(f" {FLASH_ICON} {t} " for t in texts), f" {FLASH_ICON} ")
    else:
        mode = LEFT_MODES.get(boss.mappings.current_keyboard_mode_name)
        if mode is None:
            return
        icon, color = mode
        labels = (f" {icon} ",)
    active = next((t for t in data if t.is_active), None)
    if active is None or boss.active_tab is None or boss.active_tab.id != active.tab_id:
        return
    s = tab_bar.screen
    first_tab_x = tab_bar.tab_extents[0].x.start if tab_bar.tab_extents else s.columns
    # the longest label that doesn't run into the tabs (just the icon if the text won't fit)
    label = next((l for l in labels if wcswidth(l) < first_tab_x), None)
    if label is None:
        return
    s.cursor.x = 0
    s.cursor.fg = _ktb.as_rgb(color)
    s.cursor.bg = 0
    s.cursor.bold, s.cursor.italic = True, False
    s.draw(label)
    s.cursor.fg = s.cursor.bg = 0
    s.cursor.bold = False


# ── 3. Right end: session name ───────────────────────────────────────────────
# Drawn into the blank cells after the last tab. Skipped when there is no
# session or not enough room.

SESSION_ICON = "\uebc8"  # nf-cod-terminal_tmux
SESSION_FG = 0xB7BDF8  # Macchiato mauve


def session_name(tab_data) -> str:
    # The tab's session comes from its active window, and an overlay (the
    # ctrl+a>v scrollback pager, lazygit, pickers) isn't created in a session:
    # fall back to the session of any other window in the tab
    if tab_data.active_session_name:
        return tab_data.active_session_name
    tab = get_boss().tab_for_id(tab_data.tab_id)
    if tab is None:
        return ""
    return next(
        (w.created_in_session_name for w in tab if w.created_in_session_name), ""
    )


def draw_session_label(tab_bar, data) -> None:
    active = next((t for t in data if t.is_active), None)
    name = session_name(active) if active else ""
    if not name:
        return
    label = f" {SESSION_ICON}  {name} "
    s = tab_bar.screen
    width = wcswidth(label)
    last_tab_end = tab_bar.tab_extents[-1].x.end + 1 if tab_bar.tab_extents else 0
    if last_tab_end + width > s.columns:  # would run into the tabs
        return
    s.cursor.x = s.columns - width
    s.cursor.fg = _ktb.as_rgb(SESSION_FG)
    s.cursor.bg = 0
    s.cursor.bold, s.cursor.italic = True, False
    s.draw(label)
    s.cursor.fg = s.cursor.bg = 0
    s.cursor.bold = False


# ── 4. kitty hooks ───────────────────────────────────────────────────────────

# kitty doesn't redraw the tab bar when a keyboard mode starts or ends, so
# redraw after the methods that change the mode stack (push, pop on esc/unknown
# key/timeout, clear): the mode icons in 1 and 2 then show up right away.
for _name in ("_push_keyboard_mode", "pop_keyboard_mode", "clear_keyboard_modes"):

    def _redrawing(self, *args, _orig=kitty_original(_kkeys.Mappings, _name), **kwargs):
        ans = _orig(self, *args, **kwargs)
        try:
            redraw_tab_bars()
        except Exception:
            log_error()
        return ans

    setattr(_kkeys.Mappings, _name, _redrawing)


_orig_copy_selected = kitty_original(_kboss.Boss, "copy_selected_text")


def copy_selected_text(self, text, *args, **kwargs):
    # kitty calls this when a mouse selection ends
    ans = _orig_copy_selected(self, text, *args, **kwargs)
    if text and get_options().copy_on_select not in ("", "primary"):
        try:
            flash("COPIED")
        except Exception:
            log_error()
    return ans


_kboss.Boss.copy_selected_text = copy_selected_text

_orig_copy_last = kitty_original(_kwin.Window, "copy_last_command_output")


def copy_last_command_output(self, *args, **kwargs):
    # Same lookup kitty does, to tell whether there was anything to copy
    try:
        has_output = bool(self.cmd_output(_kwin.CommandOutput.last_non_empty))
    except Exception:
        has_output = True
    ans = _orig_copy_last(self, *args, **kwargs)
    try:
        if has_output:
            flash("COPIED LAST COMMAND")
        else:
            flash("NO COMMAND OUTPUT", FLASH_FAIL)
    except Exception:
        log_error()
    return ans


_kwin.Window.copy_last_command_output = copy_last_command_output

# kitty has no hook for drawing outside the tabs: after it lays out and centers
# the tabs as usual, draw 2 and 3 into the blank cells on either side.
_orig_update_horizontal = kitty_original(_ktb.TabBar, "update_horizontal")


def update_horizontal(self, data):
    ans = _orig_update_horizontal(self, data)
    try:
        draw_mode_indicator(self, data)
        draw_session_label(self, data)
    except Exception:
        log_error()
    return ans


_ktb.TabBar.update_horizontal = update_horizontal
