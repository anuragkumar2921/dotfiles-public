-- ── leetcode.nvim ──
-- LeetCode client, Java by default. Picker is disabled so the problem list is
-- opened through :Leet instead of a fuzzy finder.
-- Used rarely, so not set up at startup (~6 ms): a stand-in :Leet sets it up on
-- first use and hands over to the real command. (`nvim leetcode.nvim` isn't
-- supported: that needs setup before VimEnter.)
local function setup()
  require("leetcode").setup({
    lang = "java",
    picker = { provider = nil },
  })

  local function map(lhs, cmd, desc)
    vim.keymap.set("n", lhs, "<cmd>Leet " .. cmd .. "<cr>", { desc = desc })
  end
  map("<leader>l'", "run", "LeetCode run")
  map("<leader>l<CR>", "submit", "LeetCode submit")
  map("<leader>lc", "console", "LeetCode console")
  map("<leader>lh", "hints", "LeetCode hints")

  -- Pass/fail case highlights in catppuccin colours.
  local cp = require("catppuccin.palettes").get_palette()
  vim.schedule(function()
    vim.api.nvim_set_hl(0, "leetcode_case_focus_ok", { fg = cp.base, bg = cp.green, bold = true })
    vim.api.nvim_set_hl(0, "leetcode_case_focus_err", { fg = cp.base, bg = cp.red, bold = true })
  end)
end

-- setup() replaces this command with leetcode's own :Leet.
vim.api.nvim_create_user_command("Leet", function(o)
  setup()
  vim.cmd("Leet" .. (o.bang and "!" or "") .. (o.args ~= "" and " " .. o.args or ""))
end, { bang = true, nargs = "*", desc = "Open leetcode.nvim (loads it first)" })
