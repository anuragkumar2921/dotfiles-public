-- Native sessions, one per folder (replaces persistence.nvim).
--   save: on exit, if at least one real file is open
--   load: <leader>qs (config/keymaps.lua), the only way to restore
local M = {}

local dir = vim.fn.stdpath("state") .. "/sessions/"

---Session file for the current folder, e.g. ".../sessions/%Users%me%project.vim".
---@return string
local function file()
  return dir .. vim.fn.getcwd():gsub("[\\/:]", "%%") .. ".vim"
end

---True when a listed buffer holds a file that exists on disk.
---@return boolean
local function has_real_file()
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    local name = vim.api.nvim_buf_get_name(buf)
    if vim.bo[buf].buflisted and vim.bo[buf].buftype == "" and name ~= "" and vim.uv.fs_stat(name) then
      return true
    end
  end
  return false
end

function M.save()
  -- An empty exit (empty start, scratch buffers) must not overwrite a good session.
  if not has_real_file() then
    return
  end
  vim.fn.mkdir(dir, "p")
  vim.cmd("mksession! " .. vim.fn.fnameescape(file()))
end

function M.load()
  local f = file()
  if vim.fn.filereadable(f) == 0 then
    vim.notify("No session for " .. vim.fn.fnamemodify(vim.fn.getcwd(), ":~"), vim.log.levels.WARN)
    return
  end
  vim.cmd("silent! source " .. vim.fn.fnameescape(f))
end

function M.setup()
  -- What a session restores (LazyVim's list): no empty windows or terminals.
  vim.opt.sessionoptions = { "buffers", "curdir", "tabpages", "winsize", "help", "globals", "skiprtp", "folds" }
  vim.api.nvim_create_autocmd("VimLeavePre", {
    group = vim.api.nvim_create_augroup("anurag_session", { clear = true }),
    callback = M.save,
  })
end

return M
