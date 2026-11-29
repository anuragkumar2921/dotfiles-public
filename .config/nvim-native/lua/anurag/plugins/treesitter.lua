-- ── nvim-treesitter ──
-- The `main` rewrite only installs parsers and ships queries; highlighting,
-- indent and folds are switched on here. Building parsers needs the
-- tree-sitter CLI and a C compiler (spec 0.2).
local parsers = {
  "lua", "vim", "vimdoc", "query", "markdown", "markdown_inline",
  "bash", "json", "yaml", "toml", "html", "css", "scss",
  "javascript", "typescript", "tsx", "go", "gomod", "python", "java",
  "c", "cpp", "swift", "diff", "regex",
}

-- Runs in the background; a no-op for parsers already installed.
require("nvim-treesitter").install(parsers)

-- ]f/[f jump to the next/previous function start, ]F/[F to its end; same for
-- c (class) and a (parameter). Moves are added to the jumplist (plugin default).
local moves = {
  goto_next_start = { ["]f"] = "@function.outer", ["]c"] = "@class.outer", ["]a"] = "@parameter.inner" },
  goto_next_end = { ["]F"] = "@function.outer", ["]C"] = "@class.outer", ["]A"] = "@parameter.inner" },
  goto_previous_start = { ["[f"] = "@function.outer", ["[c"] = "@class.outer", ["[a"] = "@parameter.inner" },
  goto_previous_end = { ["[F"] = "@function.outer", ["[C"] = "@class.outer", ["[A"] = "@parameter.inner" },
}
local names = { ["@function.outer"] = "function", ["@class.outer"] = "class", ["@parameter.inner"] = "parameter" }

local function map_moves(buf)
  for method, keys in pairs(moves) do
    for key, capture in pairs(keys) do
      local desc = (key:sub(1, 1) == "]" and "Next " or "Prev ")
        .. names[capture]
        .. (method:find("end") and " end" or " start")
      vim.keymap.set({ "n", "x", "o" }, key, function()
        -- In a diff, ]c/[c keep Vim's jump to the next/previous change.
        if vim.wo.diff and key:find("[cC]") then
          return vim.cmd("normal! " .. key)
        end
        require("nvim-treesitter-textobjects.move")[method](capture, "textobjects")
      end, { buffer = buf, desc = desc })
    end
  end
end

-- Matched by language, not a list of filetypes: the filetype -> language map
-- (sh -> bash, typescriptreact -> tsx) is filled in by the plugin's own
-- plugin/ file, which runs only after init.lua.
vim.api.nvim_create_autocmd("FileType", {
  group = vim.api.nvim_create_augroup("anurag_treesitter", { clear = true }),
  callback = function(ev)
    local lang = vim.treesitter.language.get_lang(ev.match)
    if not vim.list_contains(parsers, lang) then
      return
    end
    -- Fails while the parser is still installing; the next open picks it up.
    if not pcall(vim.treesitter.start, ev.buf, lang) then
      return
    end
    -- Treesitter indent (experimental), only where the language has an indents query.
    if vim.treesitter.query.get(lang, "indents") then
      vim.bo[ev.buf].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
    end
    if vim.treesitter.query.get(lang, "textobjects") then
      map_moves(ev.buf)
    end
  end,
})

-- ── mini.ai ──
-- Extra a/i textobjects. Built in: quotes (q, ", ', `), brackets (b, (, [, {),
-- tags (t), arguments (a), function calls (f, replaced below).
local ai = require("mini.ai")
ai.setup({
  n_lines = 500, -- search this far for a match (default 50, too short for long functions); as in LazyVim
  custom_textobjects = {
    f = ai.gen_spec.treesitter({ a = "@function.outer", i = "@function.inner" }), -- function definition
    c = ai.gen_spec.treesitter({ a = "@class.outer", i = "@class.inner" }), -- class
    -- Whole file: `ag` every line, `ig` without leading/trailing blank lines (LazyVim's).
    g = function(ai_type)
      local first, last = 1, vim.fn.line("$")
      if ai_type == "i" then
        first, last = vim.fn.nextnonblank(first), vim.fn.prevnonblank(last)
        if first == 0 then -- only blank lines
          return { from = { line = 1, col = 1 } }
        end
      end
      return { from = { line = first, col = 1 }, to = { line = last, col = math.max(#vim.fn.getline(last), 1) } }
    end,
  },
})

-- ── nvim-ts-autotag ──
-- Typing `<div>` adds `</div>`; renaming an opening tag renames its closing one.
-- The plugin knows many filetypes (vue, xml, markdown…): off for all of them,
-- on for html and js/ts (with jsx/tsx) only.
local on = { enable_close = true, enable_rename = true }
require("nvim-ts-autotag").setup({
  opts = { enable_close = false, enable_rename = false },
  per_filetype = {
    html = on,
    javascript = on,
    javascriptreact = on,
    typescript = on,
    typescriptreact = on,
  },
})
