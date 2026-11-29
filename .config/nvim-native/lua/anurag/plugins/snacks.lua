-- ── snacks ──
-- Only the modules I use. terminal, lazygit and toggle have no on/off switch:
-- they work on demand and are configured in their own steps (3.7, 6.2, 5.5).
vim.g.snacks_animate = false -- no animations anywhere (smooth scrolling stays off: `scroll` isn't enabled)

-- Notifications that are only noise.
local noisy = {
  ["No information available"] = true, -- LSP hover/signature with nothing to show
  ["Pending"] = true, -- leetcode judge spinner
  ["Judging"] = true,
}

-- Dashboard header: copied byte-for-byte from the original config by a script,
-- leading tabs included (they set its position). It holds Nerd Font glyphs.
-- stylua: ignore
local header = table.concat({
  "                                                                                            ",
  "\t\t\t\t\t                                                                                ",
  "\t\t\t\t\t       ████ ██████           █████      ██                                ",
  "\t\t\t\t\t      ███████████             █████                                       Z",
  "\t\t\t\t\t      █████████ ███████████████████ ███   ███████████         Z    ",
  "\t\t\t\t\t     █████████  ███    █████████████ █████ ██████████████      z       ",
  "\t\t\t\t\t    █████████ ██████████ █████████ █████ █████ ████ █████    z         ",
  "\t\t\t\t\t  ███████████ ███    ███ █████████ █████ █████ ████ █████             ",
  "\t\t\t\t\t ██████  █████████████████████ ████ █████ █████ ████ ██████            ",
  "",
  "\t\t\t\t\t          ",
}, "\n")

-- Sessions: saved on exit, restored with `s` on the dashboard (utils/session.lua).
require("anurag.utils.session").setup()

require("snacks").setup({
  notifier = {
    filter = function(notif)
      local msg = (notif.msg or ""):gsub("…$", "") -- leetcode appends "…" while spinning
      return not noisy[msg]
    end,
  },
  picker = {
    sources = {
      -- Sizes as in the original config.
      files = {
        hidden = true,
        ignored = false,
        layout = { preset = "default", preview = false, layout = { height = 0.6, width = 0.7, max_width = 80 } },
      },
      grep = {
        hidden = true,
        ignored = false,
        layout = { preset = "default", layout = { height = 0.6, width = 0.7, max_width = 120 } },
      },
      buffers = {
        layout = { preset = "ivy", preview = false },
      },
    },
    win = {
      input = {
        keys = {
          ["<S-j>"] = { "preview_scroll_down", mode = { "i", "n" } },
          ["<S-k>"] = { "preview_scroll_up", mode = { "i", "n" } },
        },
      },
    },
  },
  dashboard = {
    preset = {
      header = header,
      keys = {
        -- stylua: ignore
        { icon = "\u{e348} ", key = "s", desc = "Restore Session", action = function() require("anurag.utils.session").load() end },
        { icon = "\u{f426} ", key = "q", desc = "Quit", action = ":qa" },
      },
    },
    -- Default sections minus "startup", which reads lazy.nvim's stats (not used here).
    sections = {
      { section = "header" },
      { section = "keys", gap = 1, padding = 1 },
    },
  },
  -- Large float; snacks also syncs lazygit's colours with the colorscheme (its default).
  lazygit = { win = { width = 0.9, height = 0.9 } },
  words = {},
  -- Sign column as in LazyVim: marks and diagnostics left of the number,
  -- folds and git signs right of it. Snacks sets 'statuscolumn' itself.
  statuscolumn = {},
  indent = {}, -- indent guides
  input = {}, -- vim.ui.input in a small float (rename and other prompts)
  bigfile = {}, -- turn off heavy features in huge files
  quickfile = {}, -- draw the first file before plugins finish loading
  -- Images in notes: a float while the cursor is on an image link, never inline.
  -- Attached to markdown buffers only, in markdown.lua (enabled = true would
  -- attach to every document filetype snacks knows).
  image = {
    doc = { enabled = false, inline = false, float = true },
  },
  styles = {
    notification = { wo = { wrap = true } }, -- long notifications wrap instead of being cut off
    snacks_image = { relative = "editor", col = -1 }, -- top-right of the editor, not under the cursor
  },
})

-- Delete buffers but keep windows open; an unsaved buffer asks Yes/No/Cancel.
vim.keymap.set("n", "<leader>bd", function()
  Snacks.bufdelete()
end, { desc = "Delete buffer" })
vim.keymap.set("n", "<leader>bo", function()
  Snacks.bufdelete.other()
end, { desc = "Delete other buffers" })

-- ── toggles ──
-- Soft wrap for the current window, on <leader>uw as in LazyVim (which-key shows its state).
Snacks.toggle.option("wrap", { name = "Wrap" }):map("<leader>uw")

-- ── picker keys ──
-- "Root" is the project root from utils/root.lua (LSP root, else .git/lua, else cwd).
local function root()
  return require("anurag.utils.root").get()
end

-- stylua: ignore start
local pick = {
  { "<leader><space>", function() Snacks.picker.files() end, "Find files (cwd)" },
  { "<leader>ff", function() Snacks.picker.files({ cwd = root() }) end, "Find files (root)" },
  { "<leader>/", function() Snacks.picker.grep({ cwd = root() }) end, "Grep (root)" },
  { "<leader>sw", function() Snacks.picker.grep_word({ cwd = root() }) end, "Word or selection (root)", { "n", "x" } },
  { "<leader>sb", function() Snacks.picker.lines() end, "Search lines in buffer" },
  { "<leader>fb", function() Snacks.picker.buffers() end, "Buffers" },
  { "<leader>fr", function() Snacks.picker.recent() end, "Recent files" },
  { "<leader>sh", function() Snacks.picker.help() end, "Help pages" },
  { "<leader>sk", function() Snacks.picker.keymaps() end, "Keymaps" },
  { "<leader>sd", function() Snacks.picker.diagnostics() end, "Diagnostics" },
  { "<leader>sR", function() Snacks.picker.resume() end, "Resume picker" },
  { "<leader>n", function() Snacks.picker.notifications() end, "Notification history" },
}
-- stylua: ignore end
for _, k in ipairs(pick) do
  vim.keymap.set(k[4] or "n", k[1], k[2], { desc = k[3] })
end

-- ── terminal ──
-- Quick commands only: :restart kills Neovim's terminals (the agent runs in a kitty split).
-- Both keys: in kitty, Neovim receives Ctrl+/ as <C-/> and Ctrl+_ as <C-_>.
for _, key in ipairs({ "<C-_>", "<C-/>" }) do
  vim.keymap.set({ "n", "t" }, key, function()
    Snacks.terminal.toggle()
  end, { desc = "Toggle terminal" })
end

-- ── git ──
-- The repo root of the current file (works in worktrees too: there .git is a file).
local function git_root()
  return vim.fs.root(0, ".git")
end

-- stylua: ignore start
local git = {
  { "<leader>gg", function() Snacks.lazygit({ cwd = git_root() }) end, "Lazygit" },
  { "<leader>gs", function() Snacks.picker.git_status() end, "Git status" },
  { "<leader>gd", function() Snacks.picker.git_diff() end, "Git diff (hunks)" },
  { "<leader>gl", function() Snacks.picker.git_log({ cwd = git_root() }) end, "Git log" },
  { "<leader>gf", function() Snacks.picker.git_log_file() end, "Git file history" },
  { "<leader>gb", function() Snacks.picker.git_log_line() end, "Git blame line" }, -- commits that touched this line (LazyVim's)
  { "<leader>gB", function() Snacks.gitbrowse() end, "Open on GitHub", { "n", "x" } },
}
-- stylua: ignore end
for _, k in ipairs(git) do
  vim.keymap.set(k[4] or "n", k[1], k[2], { desc = k[3] })
end
