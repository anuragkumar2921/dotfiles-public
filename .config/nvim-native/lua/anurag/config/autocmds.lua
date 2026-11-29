local function augroup(name)
  return vim.api.nvim_create_augroup("anurag_" .. name, { clear = true })
end

-- ── Reload files changed on disk ──
-- 'autoread' only acts when Neovim checks; check when coming back to it
-- (e.g. from the agent's kitty split) or out of a terminal.
vim.api.nvim_create_autocmd({ "FocusGained", "TermClose", "TermLeave" }, {
  group = augroup("checktime"),
  callback = function()
    if vim.o.buftype ~= "nofile" then
      vim.cmd("checktime")
    end
  end,
})

-- ── Highlight on yank ──
vim.api.nvim_create_autocmd("TextYankPost", {
  group = augroup("highlight_yank"),
  callback = function()
    vim.hl.on_yank()
  end,
})

-- ── Restore the cursor position on reopen ──
vim.api.nvim_create_autocmd("BufReadPost", {
  group = augroup("last_loc"),
  callback = function(ev)
    if vim.bo[ev.buf].filetype == "gitcommit" or vim.b[ev.buf].anurag_last_loc then
      return
    end
    vim.b[ev.buf].anurag_last_loc = true
    local mark = vim.api.nvim_buf_get_mark(ev.buf, '"')
    if mark[1] > 0 and mark[1] <= vim.api.nvim_buf_line_count(ev.buf) then
      pcall(vim.api.nvim_win_set_cursor, 0, mark)
    end
  end,
})

-- ── `q` closes help, quickfix and similar windows ──
-- (:checkhealth already maps q itself.)
vim.api.nvim_create_autocmd("FileType", {
  group = augroup("close_with_q"),
  pattern = {
    "help",
    "qf",
    "dap-float",
    "gitsigns-blame",
    "nvim-undotree",
    "neotest-output",
    "neotest-output-panel",
    "neotest-summary",
  },
  callback = function(ev)
    vim.bo[ev.buf].buflisted = false
    vim.schedule(function()
      vim.keymap.set("n", "q", function()
        vim.cmd("close")
        pcall(vim.api.nvim_buf_delete, ev.buf, { force = true })
      end, { buffer = ev.buf, silent = true, desc = "Quit buffer" })
    end)
  end,
})

-- ── Create missing parent folders on save ──
vim.api.nvim_create_autocmd("BufWritePre", {
  group = augroup("auto_create_dir"),
  callback = function(ev)
    if ev.match:match("^%w%w+:[\\/][\\/]") then -- skip URLs like oil:// or scp://
      return
    end
    local file = vim.uv.fs_realpath(ev.match) or ev.match
    vim.fn.mkdir(vim.fn.fnamemodify(file, ":p:h"), "p")
  end,
})

-- ── Equalise splits when the terminal is resized ──
vim.api.nvim_create_autocmd("VimResized", {
  group = augroup("resize_splits"),
  callback = function()
    local current_tab = vim.fn.tabpagenr()
    vim.cmd("tabdo wincmd =")
    vim.cmd("tabnext " .. current_tab)
  end,
})

-- ── Cursorline only in the focused window ──
-- Normal windows only: floats (pickers, popups) keep whatever their plugin set,
-- e.g. snacks turns it off for the picker's input line.
local cursorline = augroup("cursorline")
local function is_float()
  return vim.api.nvim_win_get_config(0).relative ~= ""
end
vim.api.nvim_create_autocmd({ "WinEnter", "BufWinEnter" }, {
  group = cursorline,
  callback = function()
    if not is_float() then
      vim.wo.cursorline = true
    end
  end,
})
vim.api.nvim_create_autocmd("WinLeave", {
  group = cursorline,
  callback = function()
    if not is_float() then
      vim.wo.cursorline = false
    end
  end,
})

-- ── Search count at the end of the line ──
-- "[3/10]" after the match under the cursor, as noice showed it. ui2 puts the
-- search count in the command line, which never shows with cmdheight=0.
-- Drawn on each redraw (ephemeral), so it goes away by itself after :noh, <Esc>
-- or moving off the match. searchcount() only runs when cursor or text changed.
local search_ns = vim.api.nvim_create_namespace("anurag_search_count")
local last_key, last_text
vim.api.nvim_set_decoration_provider(search_ns, {
  on_win = function(_, win, buf)
    if win ~= vim.api.nvim_get_current_win() or vim.v.hlsearch == 0 or vim.api.nvim_get_mode().mode ~= "n" then
      return false
    end
    local row, col = unpack(vim.api.nvim_win_get_cursor(win))
    local key = table.concat({ buf, vim.b[buf].changedtick, row, col, vim.fn.getreg("/") }, "\0")
    if key ~= last_key then
      last_key, last_text = key, nil
      local ok, sc = pcall(vim.fn.searchcount, { maxcount = 999, timeout = 100 })
      if ok and sc.exact_match == 1 and sc.total > 0 then
        last_text = sc.incomplete == 1 and "[?/??]"
          or sc.incomplete == 2 and ("[%s/>%d]"):format(sc.current > sc.maxcount and ">" .. sc.maxcount or sc.current, sc.maxcount)
          or ("[%d/%d]"):format(sc.current, sc.total)
      end
    end
    if last_text then
      vim.api.nvim_buf_set_extmark(buf, search_ns, row - 1, 0, {
        virt_text = { { last_text, "DiagnosticVirtualTextInfo" } },
        virt_text_pos = "eol",
        hl_mode = "combine", -- keep the cursorline background behind it
        ephemeral = true,
      })
    end
    return false
  end,
})

-- ── Sessions ──
-- One per folder, saved on exit; restored with <leader>qs (utils/session.lua).
require("anurag.utils.session").setup()
