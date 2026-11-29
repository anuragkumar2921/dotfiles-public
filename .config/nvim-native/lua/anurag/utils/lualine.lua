-- lualine helpers, ported from LazyVim's util/lualine.lua (no LazyVim needed).
local M = {}

---Wrap text in a lualine highlight built from an existing highlight group.
---@param component table lualine component (`self`)
---@param text string
---@param hl_group? string
---@return string
function M.format(component, text, hl_group)
  text = text:gsub("%%", "%%%%")
  if not hl_group or hl_group == "" then
    return text
  end
  component.hl_cache = component.hl_cache or {}
  local lualine_hl_group = component.hl_cache[hl_group]
  if not lualine_hl_group then
    local utils = require("lualine.utils.utils")
    local gui = vim.tbl_filter(function(x)
      return x
    end, {
      utils.extract_highlight_colors(hl_group, "bold") and "bold",
      utils.extract_highlight_colors(hl_group, "italic") and "italic",
    })
    lualine_hl_group = component:create_hl({
      fg = utils.extract_highlight_colors(hl_group, "fg"),
      gui = #gui > 0 and table.concat(gui, ",") or nil,
    }, "anurag_" .. hl_group)
    component.hl_cache[hl_group] = lualine_hl_group
  end
  return component:format_hl(lualine_hl_group) .. text .. component:get_default_hl()
end

---Short path of the current file: relative to the cwd (or else the project root),
---cut to the last `length` parts, filename in bold, coloured when modified.
---@param opts? {relative?: "cwd"|"root", modified_hl?: string, directory_hl?: string, filename_hl?: string, modified_sign?: string, readonly_icon?: string, length?: integer}
function M.pretty_path(opts)
  opts = vim.tbl_extend("force", {
    relative = "cwd",
    modified_hl = "MatchParen",
    directory_hl = "",
    filename_hl = "Bold",
    modified_sign = "",
    readonly_icon = " \u{f033e} ",
    length = 3,
  }, opts or {})

  return function(self)
    local path = vim.fn.expand("%:p") --[[@as string]]
    if path == "" then
      return ""
    end

    local root_util = require("anurag.utils.root")
    path = vim.fs.normalize(path)
    local root = root_util.get()
    local cwd = root_util.cwd()

    if opts.relative == "cwd" and path:find(cwd, 1, true) == 1 then
      path = path:sub(#cwd + 2)
    elseif path:find(root, 1, true) == 1 then
      path = path:sub(#root + 2)
    end

    local parts = vim.split(path, "/")
    if opts.length > 0 and #parts > opts.length then
      parts = { parts[1], "…", unpack(parts, #parts - opts.length + 2, #parts) }
    end

    if opts.modified_hl and vim.bo.modified then
      parts[#parts] = M.format(self, parts[#parts] .. opts.modified_sign, opts.modified_hl)
    else
      parts[#parts] = M.format(self, parts[#parts], opts.filename_hl)
    end

    local dir = ""
    if #parts > 1 then
      dir = M.format(self, table.concat({ unpack(parts, 1, #parts - 1) }, "/") .. "/", opts.directory_hl)
    end

    local readonly = vim.bo.readonly and M.format(self, opts.readonly_icon, opts.modified_hl) or ""
    return dir .. parts[#parts] .. readonly
  end
end

return M
