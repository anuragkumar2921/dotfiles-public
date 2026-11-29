-- ── PackChanged: build steps ──
-- One hook for every plugin that needs a build step after install/update.
-- Registered before vim.pack.add() below, so it also fires on first install.
-- Each entry: plugin name -> function(ev); `ev.data` has `spec`, `path`, `kind`, `active`.
local builds = {
  -- Parsers must match the plugin version, so update them with it. On a fresh
  -- install the plugin isn't loaded yet when this fires, hence the packadd.
  ["nvim-treesitter"] = function(ev)
    if not ev.data.active then
      vim.cmd.packadd("nvim-treesitter")
    end
    vim.cmd("TSUpdate")
  end,
  -- Downloads the prebuilt preview server into app/bin. This is what
  -- mkdp#util#install runs, minus the terminal window it opens.
  ["markdown-preview.nvim"] = function(ev)
    vim.system({ "./install.sh" }, { cwd = ev.data.path .. "/app" }):wait()
  end,
  -- leetcode.nvim uses the html parser for its UI.
  ["leetcode.nvim"] = function(ev)
    if not ev.data.active then
      vim.cmd.packadd("nvim-treesitter")
    end
    vim.cmd("TSUpdate html")
  end,
}

vim.api.nvim_create_autocmd("PackChanged", {
  group = vim.api.nvim_create_augroup("anurag_pack_build", { clear = true }),
  callback = function(ev)
    local data = ev.data
    -- catppuccin bakes highlights for the plugins it detects (snacks, blink,
    -- gitsigns…) into a compiled cache, but its cache key ignores which plugins
    -- are installed. Drop the key so it recompiles on the next setup().
    os.remove(vim.fn.stdpath("cache") .. "/catppuccin/cached")
    if data.kind ~= "install" and data.kind ~= "update" then
      return
    end
    local build = builds[data.spec.name]
    if build then
      build(ev)
    end
  end,
})

-- ── Plugins ──
-- Every plugin, in one call: installs run in parallel behind a single prompt,
-- and every plugin is on the runtimepath before any area file sets one up.
-- No `version` unless a comment says why: each plugin tracks its default branch.
local function gh(repo)
  return "https://github.com/" .. repo
end

vim.pack.add({
  -- UI
  { src = gh("catppuccin/nvim"), name = "catppuccin" }, -- repo is "nvim", so name it
  { src = gh("nvim-mini/mini.icons") },
  { src = gh("nvim-lualine/lualine.nvim") },
  { src = gh("folke/which-key.nvim") },
  { src = gh("rachartier/tiny-cmdline.nvim") }, -- centred command line on top of ui2
  -- Navigation
  { src = gh("folke/snacks.nvim") },
  -- Fork with the fix for stevearc/oil.nvim#632; back to upstream once PR #769 merges.
  { src = gh("FelipeSharkao/oil.nvim"), name = "oil.nvim", version = "fix/632" },
  { src = gh("nvim-lua/plenary.nvim") }, -- needed by harpoon
  { src = gh("ThePrimeagen/harpoon"), version = "harpoon2" }, -- harpoon2 lives on this branch, not the default one
  { src = gh("folke/flash.nvim") },
  -- Editing
  { src = gh("nvim-mini/mini.pairs") },
  { src = gh("nvim-mini/mini.surround") },
  -- Git
  { src = gh("lewis6991/gitsigns.nvim") },
  -- Syntax
  { src = gh("nvim-treesitter/nvim-treesitter") }, -- default branch is `main`, the rewrite
  { src = gh("nvim-mini/mini.ai") },
  -- Its `textobjects` queries (mini.ai's af/if and ac/ic need them; nvim-treesitter
  -- no longer ships them) and the ]f/[c… moves. No setup.
  { src = gh("nvim-treesitter/nvim-treesitter-textobjects") },
  { src = gh("windwp/nvim-ts-autotag") },
  -- Code smarts
  { src = gh("mason-org/mason.nvim") },
  { src = gh("WhoIsSethDaniel/mason-tool-installer.nvim") },
  { src = gh("neovim/nvim-lspconfig") }, -- only for its server defaults (lsp/*.lua)
  -- Release tags ship a prebuilt fuzzy matcher; the main branch would need a Rust build.
  { src = gh("saghen/blink.cmp"), version = vim.version.range("*") },
  { src = gh("rafamadriz/friendly-snippets") }, -- blink picks these up by itself
  { src = gh("stevearc/conform.nvim") },
  { src = gh("mfussenegger/nvim-lint") },
  { src = gh("folke/trouble.nvim") }, -- diagnostics/symbols lists (editor.lua)
  -- Markdown & notes
  { src = gh("MeanderingProgrammer/render-markdown.nvim") },
  { src = gh("bullets-vim/bullets.vim") },
  { src = gh("opdavies/toggle-checkbox.nvim") },
  { src = gh("HakonHarnes/img-clip.nvim") },
  { src = gh("Gowa2017/markdown-preview.nvim") }, -- fork of iamcco's, as in the original
  -- Debug & test
  { src = gh("mfussenegger/nvim-dap") },
  { src = gh("nvim-neotest/nvim-nio") }, -- async library dap-ui and neotest need
  { src = gh("rcarriga/nvim-dap-ui") },
  { src = gh("theHamsta/nvim-dap-virtual-text") },
  { src = gh("leoluz/nvim-dap-go") }, -- delve adapter + Go configs
  { src = gh("mfussenegger/nvim-dap-python") }, -- debugpy adapter + Python configs
  { src = gh("nvim-neotest/neotest") },
  { src = gh("fredrikaverpil/neotest-golang") },
  { src = gh("nvim-neotest/neotest-python") },
  -- Language extras
  { src = gh("mfussenegger/nvim-jdtls") },
  { src = gh("kawre/leetcode.nvim") },
  { src = gh("MunifTanjim/nui.nvim") }, -- leetcode.nvim UI dependency
})

-- Installed and tracked like the rest, but not loaded at startup: its plugin/ file
-- runs `kitten @` synchronously (~18 ms). editor.lua loads it on the first <C-h/j/k/l>.
vim.pack.add({ { src = gh("knubie/vim-kitty-navigator") } }, { load = function() end })

-- ── Area files, in a fixed order ──
for _, area in ipairs({ "ui", "snacks", "editor", "lsp", "treesitter", "markdown", "debug", "lang" }) do
  require("anurag.plugins." .. area)
end
