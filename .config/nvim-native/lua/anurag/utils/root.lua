-- Project root detection, the same order LazyVim used:
--   1. root of an LSP client attached to the buffer (workspace folders / root_dir)
--   2. nearest parent with `.git` or `lua`
--   3. the cwd
-- Cached per buffer; the cache clears on events that can change the answer.
local M = {}

local cache = {} ---@type table<integer, string>

vim.api.nvim_create_autocmd({ "LspAttach", "BufWritePost", "DirChanged", "BufEnter" }, {
  group = vim.api.nvim_create_augroup("anurag_root_cache", { clear = true }),
  callback = function(ev)
    cache[ev.buf] = nil
  end,
})

---Resolve symlinks and normalise, or nil for an empty path.
---@param path string?
---@return string?
local function realpath(path)
  if path == nil or path == "" then
    return nil
  end
  return vim.fs.normalize(vim.uv.fs_realpath(path) or path)
end

---@return string
function M.cwd()
  return realpath(vim.uv.cwd()) or ""
end

---@param buf integer
---@return string?
local function lsp_root(buf)
  local bufpath = realpath(vim.api.nvim_buf_get_name(buf))
  if not bufpath then
    return nil
  end
  local roots = {} ---@type string[]
  for _, client in ipairs(vim.lsp.get_clients({ bufnr = buf })) do
    for _, ws in ipairs(client.config.workspace_folders or {}) do
      roots[#roots + 1] = vim.uri_to_fname(ws.uri)
    end
    roots[#roots + 1] = client.root_dir
  end
  -- Keep roots that contain the buffer; the deepest one wins.
  local best ---@type string?
  for _, r in ipairs(roots) do
    r = realpath(r)
    if r and bufpath:find(r, 1, true) == 1 and (not best or #r > #best) then
      best = r
    end
  end
  return best
end

---Root directory for a buffer (default: current).
---@param buf? integer
---@return string
function M.get(buf)
  buf = (buf == nil or buf == 0) and vim.api.nvim_get_current_buf() or buf
  if not cache[buf] then
    cache[buf] = lsp_root(buf) or realpath(vim.fs.root(buf, { { ".git", "lua" } })) or M.cwd()
  end
  return cache[buf]
end

return M
