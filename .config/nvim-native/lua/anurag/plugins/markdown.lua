-- ── render-markdown ──
-- Renders headings, code blocks, lists and checkboxes in the buffer; raw text
-- comes back on the cursor line and in insert mode.
require("render-markdown").setup({
  heading = { width = "block" }, -- background only as wide as the heading
  code = {
    width = "block", -- background only as wide as the code
    disable_background = false, -- background for every language, diff included
    highlight_border = false, -- no shaded lines above and below
  },
})

-- ── bullets.vim ──
-- Enter continues a list; on an empty last bullet it removes the bullet
-- (the plugin's default). Markdown only, not text or gitcommit.
vim.g.bullets_enabled_file_types = { "markdown" }

-- ── img-clip ──
-- <leader>ip pastes the clipboard image into assets/ and inserts a relative link.
require("img-clip").setup({
  default = {
    prompt_for_file_name = false,
    drag_and_drop = { enabled = false },
  },
})
vim.keymap.set("n", "<leader>ip", "<cmd>PasteImage<cr>", { desc = "Paste image from clipboard" })

-- ── Per markdown buffer ──
vim.api.nvim_create_autocmd("FileType", {
  group = vim.api.nvim_create_augroup("anurag_markdown", { clear = true }),
  pattern = "markdown",
  callback = function(ev)
    local function map(lhs, rhs, desc)
      vim.keymap.set("n", lhs, rhs, { buffer = ev.buf, desc = desc })
    end
    map("<leader>mt", function()
      require("toggle-checkbox").toggle()
    end, "Toggle checkbox")
    map("<leader>cp", "<cmd>MarkdownPreviewToggle<cr>", "Markdown preview")
    -- Image float while the cursor is on an image link (snacks.lua has the options).
    Snacks.image.doc.attach(ev.buf)
  end,
})

-- ── My helpers ──
-- Wrap the line (normal) or the selection (visual) in a marker, or unwrap the
-- line if it's already wrapped.
local function toggle_wrap(wrapper)
  local mode = vim.fn.mode()
  if mode == "n" then
    local line = vim.api.nvim_get_current_line()
    local wlen = #wrapper
    local wrapped = #line >= wlen * 2 and line:sub(1, wlen) == wrapper and line:sub(-wlen) == wrapper
    -- A single * must not match **bold**.
    if wrapped and wrapper == "*" and line:sub(1, 2) == "**" and line:sub(-2) == "**" then
      wrapped = false
    end
    if wrapped then
      vim.api.nvim_set_current_line(line:sub(wlen + 1, -wlen - 1))
    else
      vim.api.nvim_set_current_line(wrapper .. line .. wrapper)
    end
  elseif mode == "v" or mode == "V" or mode == "\22" then
    vim.cmd("normal! \27") -- leave visual mode so '< and '> are set
    if mode == "V" then
      vim.cmd("'<,'>s/^/" .. wrapper .. "/")
      vim.cmd("'<,'>s/$/" .. wrapper .. "/")
    else
      vim.cmd("normal! `>a" .. wrapper)
      vim.cmd("normal! `<i" .. wrapper)
    end
  end
end

vim.keymap.set({ "n", "x" }, "<leader>mb", function()
  toggle_wrap("**")
end, { desc = "Toggle bold (line or selection)" })
vim.keymap.set({ "n", "x" }, "<leader>mi", function()
  toggle_wrap("*")
end, { desc = "Toggle italic (line or selection)" })
vim.keymap.set({ "n", "x" }, "<leader>ms", function()
  toggle_wrap("~~")
end, { desc = "Toggle strikethrough (line or selection)" })

-- Create (or open) "<root>/3 - tags/<name>.md" for the [[wikilink]] under the
-- cursor; asks for a name when the cursor isn't on one.
vim.keymap.set("n", "<leader>mnt", function()
  local name
  local line = vim.api.nvim_get_current_line()
  local col = vim.api.nvim_win_get_cursor(0)[2] + 1 -- 1-indexed
  for s, inner, e in line:gmatch("()%[%[([^%]]+)%]%]()") do
    if col >= s and col < e then
      name = inner
      break
    end
  end

  local function create(n)
    if not n or n == "" then
      return
    end
    n = n:gsub("%.md$", ""):gsub("|.*$", "") -- drop extension and |alias
    local root = vim.fs.root(0, { ".git", ".marksman.toml" }) or vim.fn.getcwd()
    local dir = root .. "/3 - tags"
    vim.fn.mkdir(dir, "p")
    local path = dir .. "/" .. n .. ".md"
    if vim.fn.filereadable(path) == 0 then
      vim.fn.writefile({ "# " .. n, "" }, path)
    end
    vim.cmd.edit(vim.fn.fnameescape(path))
  end

  if name then
    create(name)
  else
    vim.ui.input({ prompt = "Tag note name: " }, create)
  end
end, { desc = "New tag note" })

-- Run my `vault-sync` script in the background; notify when it's done.
vim.keymap.set("n", "<leader>mv", function()
  if vim.fn.executable("vault-sync") == 0 then
    return vim.notify("vault-sync not found on PATH", vim.log.levels.ERROR)
  end
  vim.notify("Syncing vault...", vim.log.levels.INFO)
  vim.system({ "vault-sync" }, { text = true }, function(out)
    vim.schedule(function()
      if out.code == 0 then
        vim.notify("Vault synced successfully", vim.log.levels.INFO)
      else
        vim.notify("Vault sync failed\n" .. (out.stdout or "") .. (out.stderr or ""), vim.log.levels.ERROR)
      end
    end)
  end)
end, { desc = "Sync Obsidian vault (async)" })
