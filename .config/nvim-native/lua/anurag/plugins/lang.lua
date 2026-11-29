-- ── leetcode.nvim ──
-- LeetCode client, Java by default. Picker is disabled so the problem list is
-- opened through :Leet instead of a fuzzy finder.
require("leetcode").setup({
  lang = "java",
  picker = { provider = nil },
})

-- Pass/fail case highlights in catppuccin colours.
local cp = require("catppuccin.palettes").get_palette()
vim.schedule(function()
  vim.api.nvim_set_hl(0, "leetcode_case_focus_ok", { fg = cp.base, bg = cp.green, bold = true })
  vim.api.nvim_set_hl(0, "leetcode_case_focus_err", { fg = cp.base, bg = cp.red, bold = true })
end)
