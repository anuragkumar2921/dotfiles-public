-- Angled tabline in catppuccin colours. Ported from the original utils/tabline.lua.
local M = {}

-- Powerline triangle glyphs that create the angled tab look.
-- Written as escapes: the raw Nerd Font characters are invisible and easy to lose in copy/paste.
local SOLID_LEFT_ARROW = "\u{e0ba}" -- nf-ple-lower_right_triangle
local SOLID_RIGHT_ARROW = "\u{e0b8}" -- nf-ple-lower_left_triangle
local MAX_NAME_LENGTH = 20
local TRUNCATE_TO = 17

---Resolve colors from the active colorscheme
---@return table colors
local function get_colors()
  local ok, palette = pcall(function()
    return require("catppuccin.palettes").get_palette("macchiato")
  end)

  if ok then
    return {
      active_bg = palette.yellow,
      active_fg = palette.base,
      inactive_bg = palette.surface1,
      inactive_fg = palette.text,
    }
  end

  -- Fallback palette if catppuccin is not available
  return {
    active_bg = "#eed49f",
    active_fg = "#24273a",
    inactive_bg = "#494d64",
    inactive_fg = "#cad3f5",
  }
end

---Setup/refresh highlight groups for the tabline
function M.setup()
  local function set_highlights()
    local c = get_colors()
    vim.api.nvim_set_hl(0, "TabLineActive", { fg = c.active_fg, bg = c.active_bg, bold = true })
    vim.api.nvim_set_hl(0, "TabLineInactive", { fg = c.inactive_fg, bg = c.inactive_bg })
    vim.api.nvim_set_hl(0, "TabLineSepActive", { fg = c.active_bg, bg = "NONE" })
    vim.api.nvim_set_hl(0, "TabLineSepInactive", { fg = c.inactive_bg, bg = "NONE" })
    vim.api.nvim_set_hl(0, "TabLineFill", { bg = "NONE" })
  end

  set_highlights()
  vim.api.nvim_create_autocmd("ColorScheme", {
    group = vim.api.nvim_create_augroup("anurag_tabline_highlights", { clear = true }),
    callback = set_highlights,
  })
end

---Get file icon using MiniIcons with fallback
---@param filename string
---@return string icon
local function get_icon(filename)
  if MiniIcons and MiniIcons.get then
    return (MiniIcons.get("file", filename))
  end
  return ""
end

---Get display name for a buffer
---@param bufnr number
---@return string name, string icon
local function get_buf_info(bufnr)
  local bufname = vim.api.nvim_buf_get_name(bufnr)
  local buftype = vim.bo[bufnr].buftype
  local filetype = vim.bo[bufnr].filetype

  -- Handle special buffer types
  if buftype == "terminal" then
    return "[Terminal]", ""
  end

  if filetype == "oil" then
    local dir = bufname:gsub("^oil://", "")
    dir = vim.fn.fnamemodify(dir, ":~")
    if #dir > MAX_NAME_LENGTH then
      dir = "…" .. dir:sub(-TRUNCATE_TO)
    end
    return dir, ""
  end

  if bufname == "" then
    return "[No Name]", ""
  end

  local filename = vim.fn.fnamemodify(bufname, ":t")
  local icon = get_icon(filename)

  -- Truncate long filenames
  if #filename > MAX_NAME_LENGTH then
    filename = filename:sub(1, TRUNCATE_TO) .. "…"
  end

  return filename, icon
end

---Render a single tab
---@param tabnr number
---@param is_active boolean
---@return string
local function render_tab(tabnr, is_active)
  local buflist = vim.fn.tabpagebuflist(tabnr)
  local winnr = vim.fn.tabpagewinnr(tabnr)
  local bufnr = buflist[winnr]

  if not bufnr then
    return ""
  end

  local filename, icon = get_buf_info(bufnr)
  local modified = vim.bo[bufnr].modified and "[+] " or ""
  local title = "   " .. modified .. icon .. " " .. filename .. "   "

  -- Select highlight groups based on active state
  local tab_hl = is_active and "%#TabLineActive#" or "%#TabLineInactive#"
  local sep_hl = is_active and "%#TabLineSepActive#" or "%#TabLineSepInactive#"

  -- Build clickable tab with separators
  return string.format(
    "%%%dT%s%s%s%s%s%s%%T",
    tabnr,
    sep_hl,
    SOLID_LEFT_ARROW,
    tab_hl,
    title,
    sep_hl,
    SOLID_RIGHT_ARROW
  )
end

---Render the complete tabline
---@return string
function M.render()
  local ok, result = pcall(function()
    local parts = {}
    local current_tab = vim.fn.tabpagenr()
    for tabnr = 1, vim.fn.tabpagenr("$") do
      parts[#parts + 1] = render_tab(tabnr, tabnr == current_tab)
    end
    return table.concat(parts) .. "%#TabLineFill#"
  end)

  if not ok then
    return "%#TabLineFill#"
  end
  return result
end

return M
