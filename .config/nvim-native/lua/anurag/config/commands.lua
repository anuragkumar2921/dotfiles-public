-- ── :ToggleFormatter ──
-- Turns format-on-save off/on for the current buffer only (conform, plugins/lsp.lua).
-- <leader>uf flips the same flag.
vim.api.nvim_create_user_command("ToggleFormatter", function()
  vim.b.disable_autoformat = not vim.b.disable_autoformat
  if vim.b.disable_autoformat then
    vim.notify("Format on save off for this buffer", vim.log.levels.WARN)
  else
    vim.notify("Format on save on for this buffer", vim.log.levels.INFO)
  end
end, { desc = "Toggle format on save for the current buffer" })
