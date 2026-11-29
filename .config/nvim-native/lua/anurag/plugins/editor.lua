-- ── vim-kitty-navigator ──
-- <C-h/j/k/l> move between Neovim windows and, at the edge, into the kitty split.
-- The kitty side is kitty.conf's `kitten pass_keys.py` maps plus remote control
-- (allow_remote_control + listen_on). The plugin no longer ships kittens, so
-- there's no build step.
-- Loaded on the first press (not at startup, see plugins/init.lua), as LazyVim did.
-- Safe because kitty spots Neovim by its process name, not the plugin's IS_VIM var.
vim.g.kitty_navigator_no_mappings = 1 -- read when the plugin loads

local kitty_loaded = false
for key, dir in pairs({ h = "Left", j = "Down", k = "Up", l = "Right" }) do
  vim.keymap.set({ "n", "x", "i" }, "<C-" .. key .. ">", function()
    if not kitty_loaded then
      kitty_loaded = true
      vim.cmd.packadd("vim-kitty-navigator")
    end
    vim.cmd("KittyNavigate" .. dir)
  end, { desc = "Kitty navigate " .. dir:lower() })
end

-- ── oil ──
-- File explorer that edits the filesystem like a buffer. Also replaces netrw
-- for directory buffers (`nvim .`, `:e src/`); netrw is off in options.lua.
require("oil").setup({
  columns = {
    "icon",
    { "permissions", highlight = "Type" },
    { "size", highlight = "String" },
    { "mtime", highlight = "Keyword" },
  },
  keymaps = {
    ["h"] = { "actions.parent", mode = "n" },
    ["q"] = { "actions.close", mode = "n" },
    ["J"] = { "actions.preview_scroll_down", mode = "n" },
    ["K"] = { "actions.preview_scroll_up", mode = "n" },
    ["<C-l>"] = false, -- oil's refresh; <C-l> is kitty navigation
    ["gy"] = { "actions.yank_entry", mode = "n", desc = "Copy absolute path" },
    ["gY"] = { "actions.yank_entry", opts = { modify = ":." }, mode = "n", desc = "Copy relative path" },
  },
  view_options = { show_hidden = true },
  float = { max_width = 200 }, -- border comes from 'winborder'
  preview_win = { preview_method = "load" }, -- full load, so previews get highlighting
  -- Renames and moves ask the language server to update imports, then save those files.
  lsp_file_methods = { autosave_changes = true },
})

vim.keymap.set("n", "<leader>o", function()
  require("oil").open_float(nil, { preview = {} })
end, { desc = "File explorer (oil)" })

-- ── harpoon ──
-- A short, per-project list of files to jump between.
-- Set up on the first harpoon key, not at startup (~6 ms with plenary).
local harpoon_ready = false
local function harpoon()
  local h = require("harpoon")
  if not harpoon_ready then
    harpoon_ready = true
    h:setup({
      settings = { save_on_toggle = true }, -- edits made in the menu are kept when it closes
    })
  end
  return h
end

vim.keymap.set("n", "<leader>H", function()
  harpoon():list():add()
end, { desc = "Harpoon file" })
vim.keymap.set("n", "<leader>h", function()
  local h = harpoon()
  h.ui:toggle_quick_menu(h:list())
end, { desc = "Harpoon menu" })
for i = 1, 9 do
  vim.keymap.set("n", "<leader>" .. i, function()
    harpoon():list():select(i)
  end, { desc = "Harpoon to file " .. i })
end

-- ── flash ──
-- `s` jumps to any visible spot by typing a few letters; `S` selects a treesitter node.
require("flash").setup({})

vim.keymap.set({ "n", "x", "o" }, "s", function()
  require("flash").jump()
end, { desc = "Flash" })
vim.keymap.set({ "n", "x", "o" }, "S", function()
  require("flash").treesitter()
end, { desc = "Flash treesitter" })

-- ── mini.pairs ──
-- Typing ( [ { " ' ` adds the closing one. Insert mode only (the plugin's default).
require("mini.pairs").setup()

-- ── mini.surround ──
-- gsa{motion}{char} adds, gsd{char} deletes, gsr{old}{new} replaces.
-- On gs* rather than the default s*, which is flash.
require("mini.surround").setup({
  mappings = {
    add = "gsa",
    delete = "gsd",
    replace = "gsr",
    -- Not used; off so they don't claim keys under `s`.
    find = "",
    find_left = "",
    highlight = "",
  },
})

-- ── gitsigns ──
-- Changed lines in the sign column, hunk actions, and the counts in lualine (ui.lua).
local bar, triangle = "\u{258e}", "\u{f0da}" -- LazyVim's signs
require("gitsigns").setup({
  signs = {
    add = { text = bar },
    change = { text = bar },
    delete = { text = triangle },
    topdelete = { text = triangle },
    changedelete = { text = bar },
    untracked = { text = bar },
  },
  signs_staged = {
    add = { text = bar },
    change = { text = bar },
    delete = { text = triangle },
    topdelete = { text = triangle },
    changedelete = { text = bar },
  },
  -- Hunk keys, as in LazyVim; only in buffers gitsigns tracks.
  on_attach = function(buf)
    local gs = require("gitsigns")
    local function map(mode, lhs, rhs, desc)
      vim.keymap.set(mode, lhs, rhs, { buffer = buf, desc = desc, silent = true })
    end
    -- "Hunk 2 of 5" as a notification (top-right, as noice showed it) instead of
    -- gitsigns' echo, which ui2 puts bottom-right. One id, so presses replace it.
    local function nav(direction)
      gs.nav_hunk(direction, { navigation_message = false }, function()
        local hunks = gs.get_hunks(buf) or {}
        if #hunks == 0 then
          return vim.notify("No hunks", vim.log.levels.WARN, { id = "gitsigns_nav", title = "Gitsigns" })
        end
        local line = vim.api.nvim_win_get_cursor(0)[1]
        for i, h in ipairs(hunks) do
          if line >= h.added.start and line < h.added.start + math.max(h.added.count, 1) then
            return vim.notify(("Hunk %d of %d"):format(i, #hunks), vim.log.levels.INFO, { id = "gitsigns_nav", title = "Gitsigns" })
          end
        end
      end)
    end
    -- stylua: ignore start
    -- In a diff, ]h/[h keep Vim's jump to the next/previous change.
    map("n", "]h", function() if vim.wo.diff then vim.cmd.normal({ "]c", bang = true }) else nav("next") end end, "Next hunk")
    map("n", "[h", function() if vim.wo.diff then vim.cmd.normal({ "[c", bang = true }) else nav("prev") end end, "Prev hunk")
    -- As : commands so a visual selection is passed as the range. Staging a staged hunk unstages it.
    map({ "n", "x" }, "<leader>ghs", ":Gitsigns stage_hunk<CR>", "Stage hunk")
    map({ "n", "x" }, "<leader>ghr", ":Gitsigns reset_hunk<CR>", "Reset hunk")
    map("n", "<leader>ghS", gs.stage_buffer, "Stage buffer")
    map("n", "<leader>ghR", gs.reset_buffer, "Reset buffer")
    map("n", "<leader>ghu", gs.undo_stage_hunk, "Undo stage hunk") -- deprecated upstream (use ghs on the staged hunk), still works
    map("n", "<leader>ghp", gs.preview_hunk_inline, "Preview hunk inline")
    map("n", "<leader>ghb", function() gs.blame_line({ full = true }) end, "Blame line (full)")
    map("n", "<leader>ghB", function() gs.blame() end, "Blame buffer")
    map("n", "<leader>ghd", gs.diffthis, "Diff against index")
    map("n", "<leader>ghD", function() gs.diffthis("~") end, "Diff against last commit")
    -- stylua: ignore end
  end,
})

-- ── trouble ──
-- Diagnostics, symbols and quickfix/location lists as a tree grouped by file
-- (snacks' picker is a flat list). Keys as in LazyVim, minus the ones I don't use.
require("trouble").setup()

-- stylua: ignore start
local trouble = {
  { "<leader>xx", "<cmd>Trouble diagnostics toggle<cr>", "Diagnostics (Trouble)" },
  { "<leader>xX", "<cmd>Trouble diagnostics toggle filter.buf=0<cr>", "Buffer diagnostics (Trouble)" },
  { "<leader>cs", "<cmd>Trouble symbols toggle<cr>", "Symbols (Trouble)" },
}
-- stylua: ignore end
for _, k in ipairs(trouble) do
  vim.keymap.set("n", k[1], k[2], { desc = k[3] })
end

-- [q/]q step through trouble's list when it's open, else the quickfix list
-- (replacing Neovim's own [q/]q, which only know the quickfix list).
local function trouble_step(dir)
  return function()
    if require("trouble").is_open() then
      require("trouble")[dir]({ skip_groups = true, jump = true })
    else
      local ok, err = pcall(dir == "next" and vim.cmd.cnext or vim.cmd.cprev)
      if not ok then
        vim.notify(err, vim.log.levels.ERROR)
      end
    end
  end
end
vim.keymap.set("n", "[q", trouble_step("prev"), { desc = "Previous trouble/quickfix item" })
vim.keymap.set("n", "]q", trouble_step("next"), { desc = "Next trouble/quickfix item" })
