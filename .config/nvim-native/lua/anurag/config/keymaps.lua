local map = vim.keymap.set

-- Visual-only maps use "x", not "v": "v" also covers select mode, so typing
-- J, K, + or - into a snippet placeholder would fire the map instead.

-- ── Editing ──
map("x", "J", ":m '>+1<CR>gv=gv", { silent = true, desc = "Move selection down" })
map("x", "K", ":m '<-2<CR>gv=gv", { silent = true, desc = "Move selection up" })
map("n", "x", '"_x', { desc = "Delete char (keep yank)" })
map("x", "<leader>p", [["_dP]], { desc = "Paste over (keep yank)" })
-- <C-a> is the tmux prefix, so increment/decrement live on +/-.
map({ "n", "x" }, "+", "<C-a>", { desc = "Increment" })
map({ "n", "x" }, "-", "<C-x>", { desc = "Decrement" })
map("n", "<C-p>", "o<Esc>p", { desc = "Paste on a new line" })
map({ "i", "x", "n", "s" }, "<C-s>", "<cmd>w<cr><esc>", { desc = "Save file" })

-- ── Move by screen line on wrapped text ──
-- j/k step through wrapped lines (gj/gk), as in LazyVim; with a count (5j) they
-- move by real lines, so counted jumps still land right.
map({ "n", "x" }, "j", "v:count == 0 ? 'gj' : 'j'", { expr = true, silent = true, desc = "Down" })
map({ "n", "x" }, "k", "v:count == 0 ? 'gk' : 'k'", { expr = true, silent = true, desc = "Up" })

-- ── Keep the cursor centred ──
map("n", "<C-d>", "<C-d>zz", { desc = "Half page down (centred)" })
map("n", "<C-u>", "<C-u>zz", { desc = "Half page up (centred)" })
map("n", "n", "nzzzv", { desc = "Next match (centred)" })
map("n", "N", "Nzzzv", { desc = "Prev match (centred)" })

-- ── Escape ──
map({ "i", "n", "s" }, "<Esc>", "<cmd>nohlsearch<cr><Esc>", { desc = "Escape and clear hlsearch" })
map("t", "<Esc><Esc>", "<C-\\><C-n>", { desc = "Leave terminal mode" })

-- ── Windows ──
map("n", "<Up>", "<cmd>resize +2<cr>", { desc = "Taller window" })
map("n", "<Down>", "<cmd>resize -2<cr>", { desc = "Shorter window" })
map("n", "<Right>", "<cmd>vertical resize +2<cr>", { desc = "Wider window" })
map("n", "<Left>", "<cmd>vertical resize -2<cr>", { desc = "Narrower window" })
for key, desc in pairs({
  v = "Split window right",
  s = "Split window below",
  o = "Close other windows",
  q = "Quit window",
  x = "Swap window",
}) do
  map("n", "<leader>w" .. key, "<C-w>" .. key, { desc = desc })
end

-- ── Tabs ──
-- <leader> prefix because <Tab> and <C-i> are the same key.
map("n", "<leader><tab>n", "<cmd>tabnew<cr>", { desc = "New tab" })
map("n", "<leader><tab>l", "<cmd>tabnext<cr>", { desc = "Next tab" })
map("n", "<leader><tab>h", "<cmd>tabprevious<cr>", { desc = "Previous tab" })
map("n", "<leader><tab><tab>", "g<tab>", { desc = "Last visited tab" })
map("n", "<leader><tab>d", "<cmd>tabclose<cr>", { desc = "Close tab" })

-- ── Buffers ──
map("n", "<leader>`", "<cmd>e #<cr>", { desc = "Switch to last buffer" })
-- <leader>bd / <leader>bo (delete buffers) live in plugins/snacks.lua.

-- ── Quit / restart ──
map("n", "<leader>qq", "<cmd>qa<cr>", { desc = "Quit all" })
map("n", "ZR", "<cmd>restart<cr>", { desc = "Restart Neovim" })
-- Saved on exit (utils/session.lua, set up in autocmds.lua); restored only on request.
map("n", "<leader>qs", function()
  require("anurag.utils.session").load()
end, { desc = "Restore session (cwd)" })

-- ── Diagnostics ──
-- Jump, then show the diagnostic in a float (replaces the deprecated `float = true`).
-- With none to jump to, a notification instead of jump()'s echo (bottom-right).
local function diagnostic_goto(next, severity)
  local sev = severity and vim.diagnostic.severity[severity] or nil
  return function()
    if not (next and vim.diagnostic.get_next or vim.diagnostic.get_prev)({ severity = sev }) then
      vim.notify("No more valid diagnostics to move to", vim.log.levels.WARN, { id = "diagnostic_jump" })
      return
    end
    vim.diagnostic.jump({
      count = (next and 1 or -1) * vim.v.count1,
      severity = sev,
      on_jump = function(diagnostic, bufnr)
        if diagnostic then
          vim.diagnostic.open_float({ bufnr = bufnr, scope = "cursor", focus = false })
        end
      end,
    })
  end
end
map("n", "]d", diagnostic_goto(true), { desc = "Next diagnostic" })
map("n", "[d", diagnostic_goto(false), { desc = "Prev diagnostic" })
map("n", "]e", diagnostic_goto(true, "ERROR"), { desc = "Next error" })
map("n", "[e", diagnostic_goto(false, "ERROR"), { desc = "Prev error" })
map("n", "]w", diagnostic_goto(true, "WARN"), { desc = "Next warning" })
map("n", "[w", diagnostic_goto(false, "WARN"), { desc = "Prev warning" })
map("n", "<leader>cd", vim.diagnostic.open_float, { desc = "Line diagnostics" }) -- as in LazyVim

-- ── Copy context for agents ──
-- To the system clipboard, with a notification. Relative paths are relative to
-- the cwd, which is where the agent runs.
local function copy(text, label)
  vim.fn.setreg("+", text)
  vim.notify("Copied " .. label)
end

local function copy_path(mod, label)
  return function()
    local path = vim.fn.expand(mod)
    if path == "" then
      return vim.notify("No file path", vim.log.levels.WARN)
    end
    copy(path, label .. ": " .. path)
  end
end
map("n", "<leader>yp", copy_path("%:p", "absolute path"), { desc = "Copy absolute path" })
map("n", "<leader>yP", copy_path("%:.", "relative path"), { desc = "Copy relative path" })

map("n", "<leader>yl", function()
  local path = vim.fn.expand("%:.")
  if path == "" then
    return vim.notify("No file path", vim.log.levels.WARN)
  end
  local ref = ("%s#L%d"):format(path, vim.fn.line("."))
  copy(ref, ref)
end, { desc = "Copy path with line" })

-- The selection as a fenced block, e.g. ```lua lua/foo.lua#L10-L20
map("x", "<leader>yc", function()
  local path = vim.fn.expand("%:.")
  local mode = vim.fn.mode()
  local from, to = vim.fn.getpos("v"), vim.fn.getpos(".")
  local lines = vim.fn.getregion(from, to, { type = mode })
  local first, last = math.min(from[2], to[2]), math.max(from[2], to[2])
  local range = first == last and ("#L%d"):format(first) or ("#L%d-L%d"):format(first, last)
  local fence = ("```%s %s%s"):format(vim.bo.filetype, path ~= "" and path or "[No Name]", range)
  copy(table.concat({ fence, table.concat(lines, "\n"), "```" }, "\n") .. "\n", "code block " .. path .. range)
  vim.api.nvim_feedkeys(vim.keycode("<Esc>"), "n", false) -- leave visual mode
end, { desc = "Copy selection as code block" })

-- ── LeetCode ──
map("n", "<leader>l'", "<cmd>Leet run<cr>", { desc = "LeetCode run" })
map("n", "<leader>l<CR>", "<cmd>Leet submit<cr>", { desc = "LeetCode submit" })
map("n", "<leader>lc", "<cmd>Leet console<cr>", { desc = "LeetCode console" })
map("n", "<leader>lh", "<cmd>Leet hints<cr>", { desc = "LeetCode hints" })

-- ── Undo tree ──
-- Neovim's built-in undotree (an opt package, loaded on first use) instead of
-- mbbill/undotree. Toggles; moving the cursor in it steps through undo states.
-- On the left, as the old plugin was ('splitright' would put it right).
map("n", "<leader>z", function()
  vim.cmd.packadd("nvim.undotree")
  require("undotree").open({ command = "topleft 30vnew" })
end, { desc = "Toggle undotree" })
