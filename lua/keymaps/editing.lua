---@diagnostic disable: undefined-global, unused-local, unused-function, param-type-mismatch

-- Register the custom editing, navigation, Git, search, theme, and language keymaps.
-- Keymaps are automatically loaded on the VeryLazy event
-- Default keymaps that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/keymaps.lua
-- Add any additional keymaps here
local keymaps = vim.keymap
local opts = { noremap = true, silent = true }
-- LuaJIT (nvim) only has the global unpack; Lua 5.4 moved it to table.unpack.
-- Alias it so lua_ls stops flagging the call sites as deprecated.
local unpack = table.unpack or unpack ---@diagnostic disable-line: deprecated
local lazygit_edit = require("features.lazygit_edit")
local tab_jump = require("utils.tab_jump")
local python_lsp_settings = require("lsp.python_settings")
local typescript_lsp_settings = require("lsp.typescript_settings")

vim.keymap.set({ "n", "i", "x", "s" }, "<C-s>", "<Nop>", { noremap = true, silent = true })

-- Macro recording is disabled: a stray q<letter> silently started recording,
-- and blink.cmp disables ALL completion (insert, / and :) while recording.
-- q closes a hover popup and clears the search highlight, Q is a no-op; q keeps its buffer-local uses (popups,
-- resize mode). The built-in multicursor Q / q= are reached from keymaps/multicursor.lua.
vim.keymap.set("n", "q", function()
  require("features.hover").close()
  vim.cmd.nohlsearch()
end, { silent = true, desc = "Close hover popup and clear search highlight (no macro recording)" })
vim.keymap.set("n", "Q", "<Nop>", { noremap = true, silent = true, desc = "Disabled (no macro recording)" })

-- Increment/decrement
keymaps.set("n", "+", "C-a")
keymaps.set("n", "-", "C-x")

-- Select all
keymaps.set("n", "<C-a>", "gg<S-v>G")

-- Back/forward through one history for all windows and tabs (utils/tab_jump).
keymaps.set("n", "<leader>i", tab_jump.back, opts)
keymaps.set("n", "<leader>o", tab_jump.forward, opts)
keymaps.set("n", "<C-o>", tab_jump.back, opts)

-- Fold actions run on the whole file in normal mode and on the selected lines in visual mode.
local function open_folds(first, last)
  vim.cmd(("silent! %d,%dfoldopen!"):format(first, last))
end

-- Open all when one fold is closed, else close all levels of the folds that start in the range.
-- `:foldclose!` also closes the folds around the range, so reopen the ones that start before `first`.
local function toggle_folds(first, last)
  for l = first, last do
    if vim.fn.foldclosed(l) ~= -1 then return open_folds(first, last) end
  end
  vim.cmd(("silent! %d,%dfoldclose!"):format(first, last))
  for l = first, last do
    while vim.fn.foldclosed(l) ~= -1 and vim.fn.foldclosed(l) < first do
      vim.cmd(l .. "foldopen")
    end
  end
end

local function map_folds(lhs, action, desc)
  keymaps.set("n", lhs, function() action(1, vim.fn.line("$")) end, { desc = desc .. " in file" })
  keymaps.set("x", lhs, function()
    local a, b = vim.fn.line("v"), vim.fn.line(".")
    local first = math.min(a, b)
    vim.cmd("normal! \27")
    action(first, math.max(a, b))
    -- Stay on the top of the selection, not on the line where the Visual cursor ended.
    vim.api.nvim_win_set_cursor(0, { first, 0 })
    vim.cmd("normal! ^")
  end, { desc = desc .. " in selection" })
end

map_folds("za", toggle_folds, "Toggle folds")
map_folds("zu", open_folds, "Open folds")
keymaps.set("n", "zc", "za", { desc = "Toggle fold" })
keymaps.set("v", "zs", "zf", { desc = "Fold selection" })

-- New tab
keymaps.set("n", "te", "tabedit")
vim.api.nvim_set_keymap("n", "te", ":tabedit<CR>", opts)
vim.api.nvim_set_keymap("n", "tq", ":tabclose<CR>", opts)

-- Split window
keymaps.set("n", "ss", ":split<Return>", opts)
keymaps.set("n", "sv", ":vsplit<Return>", opts)

-- Window resize mode lives in features/window_resize.
keymaps.set("n", "<C-w>r", function() require("features.window_resize").enter() end, { desc = "Enter resize mode" })

-- Diagnostics

-- A motion that first puts the line it leaves in the jumplist (<C-o> returns
-- to it) when its count is min_count or more.
local function with_jump_mark(motion, min_count)
  return function()
    local count = vim.v.count
    -- m' takes the typed count, so the motion gets it again.
    return count >= min_count and "m'" .. (count > 0 and count or "") .. motion or motion
  end
end
local expr_opts = { noremap = true, silent = true, expr = true }

-- Swap j/k (j=up, k=down); a count above 5 is a jump.
keymaps.set("n", "j", with_jump_mark("k", 6), expr_opts)
keymaps.set("n", "k", with_jump_mark("j", 6), expr_opts)
-- Half-page scrolls are jumps too.
keymaps.set("n", "<C-d>", with_jump_mark("<C-d>", 0), expr_opts)
keymaps.set("n", "<C-u>", with_jump_mark("<C-u>", 0), expr_opts)
keymaps.set("v", "j", "k", opts)
keymaps.set("v", "k", "j", opts)

-- Delete without copying to clipboard (black hole register)
keymaps.set("n", "d", '"_d', opts)
keymaps.set("n", "D", '"_D', opts)
keymaps.set("n", "dd", '"_dd', opts)
keymaps.set("n", "dw", '"_dw', opts)
keymaps.set("n", "db", '"_db', opts)
keymaps.set("n", "c", '"_c', opts)
keymaps.set("n", "C", '"_C', opts)
keymaps.set("n", "cc", '"_cc', opts)
keymaps.set("n", "cw", '"_cw', opts)
keymaps.set("n", "cb", '"_cb', opts)
keymaps.set("n", "x", '"+x', opts)
keymaps.set("n", "X", '"+X', opts)
keymaps.set("n", "s", '"_s', opts)
-- Backspace deletes the char before the cursor, Shift+Backspace the word before it.
-- On the first char Backspace joins the line to the one above, as in insert mode,
-- and the cursor stays on the same char.
keymaps.set("n", "<BS>", function()
  for _ = 1, vim.v.count1 do
    local lnum = vim.fn.line(".")
    if vim.fn.col(".") > 1 then
      -- One char at a time: with a count before the register, Neovim 0.13-dev
      -- squares it for X.
      vim.cmd.normal({ '"_X', bang = true })
    elseif lnum > 1 then
      local prev_len = #vim.fn.getline(lnum - 1)
      vim.cmd.normal({ "kgJ", bang = true })
      vim.fn.cursor(lnum - 1, prev_len + 1)
    end
  end
end, { silent = true, desc = "Delete previous char" })
keymaps.set("n", "<S-BS>", '"_db', { noremap = true, silent = true, desc = "Delete previous word" })
keymaps.set("v", "d", '"_d', opts)
keymaps.set("v", "D", '"_D', opts)
keymaps.set("v", "c", '"_c', opts)
keymaps.set("v", "C", '"_C', opts)
keymaps.set("v", "x", '"+x', opts)
-- Paste over selection without yanking the replaced text
keymaps.set("v", "p", '"_dP', opts)
keymaps.set("v", "P", '"_dP', opts)

-- Custom B/W delete/change motions respect the remapped line-start/end behavior.
-- Delete a text span and reposition the cursor, optionally dropping into insert mode.
local function delete_range(start_row, start_col, end_row, end_col, enter_insert)
  vim.api.nvim_buf_set_text(0, start_row, start_col, end_row, end_col, { "" })
  vim.api.nvim_win_set_cursor(0, { start_row + 1, start_col })
  if enter_insert then vim.cmd("startinsert") end
end

-- Delete/change from the cursor to the custom line start (^/0) or line end target.
local function change_to_custom_line_motion(side, enter_insert)
  local row, col = unpack(vim.api.nvim_win_get_cursor(0))
  local line = vim.api.nvim_get_current_line()
  local row0 = row - 1

  if side == "right" then
    if col >= #line - 1 then
      if enter_insert then vim.cmd("startinsert!") end
      return
    end
    delete_range(row0, col, row0, #line, false)
    if enter_insert then vim.cmd("startinsert!") end
    return
  end

  local first_nonblank = vim.fn.indent(row) + 1
  local target_col = col == first_nonblank - 1 and 0 or first_nonblank - 1
  if target_col == col then
    if enter_insert then vim.cmd("startinsert") end
    return
  end
  delete_range(row0, target_col, row0, col, enter_insert)
end

keymaps.set("n", "dW", function() change_to_custom_line_motion("right", false) end, { desc = "Delete to custom W target" })
keymaps.set("n", "dB", function() change_to_custom_line_motion("left", false) end, { desc = "Delete to custom B target" })
keymaps.set("n", "cW", function() change_to_custom_line_motion("right", true) end, { desc = "Change to custom W target" })
keymaps.set("n", "cB", function() change_to_custom_line_motion("left", true) end, { desc = "Change to custom B target" })

-- True if the (row, col) cursor position falls within the Treesitter node's range.
local function node_contains_cursor(node, row, col)
  local start_row, start_col, end_row, end_col = node:range()
  if row < start_row or row > end_row then return false end
  if row == start_row and col < start_col then return false end
  if row == end_row and col > end_col then return false end
  return true
end

-- Check whether a Treesitter node type belongs to the requested function/class kind.
local function node_type_matches(kind, node_type)
  local function_types = {
    function_declaration = true,
    function_definition = true,
    function_item = true,
    function_statement = true,
    function_expression = true,
    arrow_function = true,
    method_declaration = true,
    method_definition = true,
    method = true,
    closure_expression = true,
  }
  local class_types = {
    class_declaration = true,
    class_definition = true,
    class = true,
    struct_item = true,
    enum_item = true,
    trait_item = true,
    impl_item = true,
    interface_declaration = true,
    type_alias_declaration = true,
  }
  return kind == "function" and function_types[node_type] or kind == "class" and class_types[node_type]
end

-- Prefer Treesitter for containing function/class edits, with LSP as fallback below.
local function treesitter_containing_range(kind)
  local ok, node = pcall(vim.treesitter.get_node)
  if not ok or not node then return nil end

  local row, col = unpack(vim.api.nvim_win_get_cursor(0))
  row = row - 1
  while node do
    if node_type_matches(kind, node:type()) and node_contains_cursor(node, row, col) then
      local start_row, _, end_row = node:range()
      return start_row, end_row
    end
    node = node:parent()
  end
  return nil
end

-- Map an LSP document symbol kind to the requested function/class category.
local function lsp_symbol_kind_matches(kind, symbol_kind)
  local lsp_kind = vim.lsp.protocol.SymbolKind
  if kind == "function" then
    return symbol_kind == lsp_kind.Function or symbol_kind == lsp_kind.Method or symbol_kind == lsp_kind.Constructor
  end
  return symbol_kind == lsp_kind.Class
    or symbol_kind == lsp_kind.Interface
    or symbol_kind == lsp_kind.Struct
    or symbol_kind == lsp_kind.Enum
end

-- Find the smallest LSP document symbol of the given kind that encloses the cursor.
local function lsp_containing_range(kind)
  local params = { textDocument = vim.lsp.util.make_text_document_params(0) }
  local responses = vim.lsp.buf_request_sync(0, "textDocument/documentSymbol", params, 1000)
  if not responses then return nil end

  local cursor_row = vim.api.nvim_win_get_cursor(0)[1] - 1
  local best_start
  local best_end
  local best_size

  local function visit(symbols)
    for _, symbol in ipairs(symbols or {}) do
      local range = symbol.range or symbol.location and symbol.location.range
      if range then
        local start_row = range.start.line
        local end_row = range["end"].line
        if cursor_row >= start_row and cursor_row <= end_row and lsp_symbol_kind_matches(kind, symbol.kind) then
          local size = end_row - start_row
          if not best_size or size < best_size then
            best_start = start_row
            best_end = end_row
            best_size = size
          end
        end
      end
      visit(symbol.children)
    end
  end

  for _, response in pairs(responses) do
    if response.result then visit(response.result) end
  end

  return best_start, best_end
end

-- Delete the containing function/class (Treesitter, else LSP), optionally entering insert.
local function delete_code_object(kind, enter_insert)
  local start_row, end_row = treesitter_containing_range(kind)
  if not start_row then
    start_row, end_row = lsp_containing_range(kind)
  end

  if not start_row then
    vim.notify("No containing " .. kind .. " found", vim.log.levels.WARN, { title = "Code Object" })
    if enter_insert then vim.cmd("startinsert") end
    return
  end

  local line_count = vim.api.nvim_buf_line_count(0)
  vim.api.nvim_buf_set_lines(0, start_row, math.min(end_row + 1, line_count), false, {})
  local target_row = math.min(start_row + 1, vim.api.nvim_buf_line_count(0))
  vim.api.nvim_win_set_cursor(0, { target_row, 0 })
  if enter_insert then vim.cmd("startinsert") end
end

keymaps.set("n", "dF", function() delete_code_object("function", false) end, { desc = "Delete containing function" })
keymaps.set("n", "dC", function() delete_code_object("class", false) end, { desc = "Delete containing class" })
keymaps.set("n", "cF", function() delete_code_object("function", true) end, { desc = "Change containing function" })
keymaps.set("n", "cC", function() delete_code_object("class", true) end, { desc = "Change containing class" })

-- Line navigation
keymaps.set({ "n", "v" }, "B", function()
  local col = vim.fn.col(".")
  local first_nonblank = vim.fn.indent(".") + 1
  if col == first_nonblank then
    vim.cmd("normal! 0")
  else
    vim.cmd("normal! ^")
  end
end, { desc = "Go to beginning of line (toggle ^/0)" })
keymaps.set("n", "W", "$l", { desc = "Go past the end of line" })
keymaps.set("v", "W", "$", { desc = "Go to end of line" })

-- f/F/t/T search across lines; ; repeats the last one, , in the other direction.
for lhs, args in pairs({
  f = { true, false, "To next char" },
  F = { false, false, "To previous char" },
  t = { true, true, "Till next char" },
  T = { false, true, "Till previous char" },
}) do
  keymaps.set({ "n", "x", "o" }, lhs, function() return require("features.char_motion").motion(args[1], args[2]) end, { expr = true, desc = args[3] })
end
keymaps.set({ "n", "x", "o" }, ";", function() return require("features.char_motion").again(false) end, { expr = true, desc = "Repeat f/t" })
keymaps.set({ "n", "x", "o" }, ",", function() return require("features.char_motion").again(true) end, { expr = true, desc = "Repeat f/t backwards" })

-- Scope motions: tf/tc to the end of the function/class body, Tf/Tc back to
-- its start (Visual and Operator-pending). t/T + other chars stay the char motion.
for lhs, args in pairs({
  tf = { "function", true, "Till end of function body" },
  Tf = { "function", false, "Till start of function body" },
  tc = { "class", true, "Till end of class body" },
  Tc = { "class", false, "Till start of class body" },
}) do
  keymaps.set({ "x", "o" }, lhs, function() require("features.scope_motion").motion(args[1], args[2]) end, { desc = args[3] })
end

-- Hover (show definition/error)
keymaps.set("n", "<leader>k", function()
  vim.lsp.buf.hover()
end, { desc = "Show hover information" })

-- Show diagnostic error message
keymaps.set("n", "<leader>K", function()
  vim.diagnostic.open_float()
end, { desc = "Show diagnostic message" })

-- Go to function definition
keymaps.set("n", "<C-S-CR>", function() Snacks.picker.lsp_definitions() end, { desc = "Go to definition" })
keymaps.set("n", "<C-CR>", function() Snacks.picker.lsp_definitions() end, { desc = "Go to definition" })
keymaps.set("n", "gd", function() Snacks.picker.lsp_definitions() end, { desc = "Go to definition" })
keymaps.set("n", "gr", function() Snacks.picker.lsp_references() end, { desc = "Go to references" })

-- Open the picked reference in a NEW tab. Runs on confirm, so it works whether
-- Snacks auto-jumps (single reference) or shows the chooser (multiple references).
keymaps.set("n", "gR", function()
  Snacks.picker.lsp_references({ confirm = tab_jump.open_lsp_item_in_new_tab })
end, { desc = "Go to references (new tab)" })

keymaps.set("n", "<leader>fp", function()
  local root = vim.fn.systemlist("git rev-parse --show-toplevel")[1]
  if vim.v.shell_error ~= 0 then root = vim.fn.getcwd() end
  local rel = vim.fn.expand("%:p"):sub(#root + 2)
  vim.fn.setreg("+", rel)
  vim.notify("Copied: " .. rel, vim.log.levels.INFO, { title = "Path" })
end, { desc = "Copy path relative to project root" })

keymaps.set("n", "<leader>fP", function()
  local abs = vim.fn.expand("%:p")
  vim.fn.setreg("+", abs)
  vim.notify("Copied: " .. abs, vim.log.levels.INFO, { title = "Path" })
end, { desc = "Copy absolute path" })

-- Neo-tree buffers expose a selected node path instead of a normal file buffer path.
local function path_under_cursor_or_buffer()
  if vim.bo.filetype == "neo-tree" then
    local ok, state = pcall(function()
      return require("neo-tree.sources.manager").get_state("filesystem")
    end)

    if ok and state and state.tree then
      local node = state.tree:get_node()
      if node then
        local path = node:get_id()
        if path and path ~= "" then return path end
      end
    end
  end

  return vim.api.nvim_buf_get_name(0)
end

-- Build the OS-specific command to reveal a path in the system file manager.
local function file_manager_reveal_command(path)
  if vim.fn.has("macunix") == 1 then
    return { "open", "-R", path }
  end

  if vim.fn.has("win32") == 1 or vim.fn.has("win64") == 1 then
    return { "explorer", "/select," .. path:gsub("/", "\\") }
  end

  local target = path
  if vim.fn.filereadable(path) == 1 then
    target = vim.fn.fnamemodify(path, ":h")
  end

  return { "xdg-open", target }
end

keymaps.set("n", "<leader>fd", function()
  local path = path_under_cursor_or_buffer()
  if path == "" then
    vim.notify("Current buffer has no file path", vim.log.levels.WARN, { title = "Reveal File" })
    return
  end

  path = vim.fn.fnamemodify(path, ":p")
  if vim.fn.filereadable(path) ~= 1 and vim.fn.isdirectory(path) ~= 1 then
    vim.notify("File not found: " .. path, vim.log.levels.WARN, { title = "Reveal File" })
    return
  end

  local cmd = file_manager_reveal_command(path)
  if vim.fn.executable(cmd[1]) ~= 1 then
    vim.notify("File manager command not found: " .. cmd[1], vim.log.levels.ERROR, { title = "Reveal File" })
    return
  end

  local ok = pcall(vim.system, cmd, { detach = true })
  if not ok then
    vim.notify("Failed to reveal: " .. path, vim.log.levels.ERROR, { title = "Reveal File" })
    return
  end

  vim.notify("Revealed externally: " .. vim.fn.fnamemodify(path, ":t"), vim.log.levels.INFO, { title = "Reveal File" })
end, { desc = "Reveal file in file manager" })

keymaps.set("n", "<leader>fo", function()
  local path = vim.api.nvim_buf_get_name(0)
  if path == "" then
    vim.notify("Current buffer has no file path", vim.log.levels.WARN, { title = "Open File" })
    return
  end

  path = vim.fn.fnamemodify(path, ":p")
  if vim.fn.filereadable(path) ~= 1 and vim.fn.isdirectory(path) ~= 1 then
    vim.notify("File not found: " .. path, vim.log.levels.WARN, { title = "Open File" })
    return
  end

  local cmd
  if vim.fn.has("macunix") == 1 then
    cmd = { "open", path }
  elseif vim.fn.has("win32") == 1 or vim.fn.has("win64") == 1 then
    cmd = { "cmd", "/c", "start", "", path }
  else
    cmd = { "xdg-open", path }
  end

  if vim.fn.executable(cmd[1]) ~= 1 then
    vim.notify("Open command not found: " .. cmd[1], vim.log.levels.ERROR, { title = "Open File" })
    return
  end

  local ok = pcall(vim.system, cmd, { detach = true })
  if not ok then
    vim.notify("Failed to open: " .. path, vim.log.levels.ERROR, { title = "Open File" })
    return
  end

  vim.notify("Opened externally: " .. vim.fn.fnamemodify(path, ":t"), vim.log.levels.INFO, { title = "Open File" })
end, { desc = "Open file externally" })

keymaps.set("n", "<CR>", function()
  return vim.bo.modifiable and vim.bo.buftype == "" and "i<CR><Esc>^" or "<CR>"
end, { expr = true, desc = "Split line at cursor" })
keymaps.set("i", "<C-n>", function() require("blink.cmp").show() end, { desc = "Show suggestions" })
keymaps.set("i", "<C-a>", function() require("blink.cmp").show({ providers = { "copilot" } }) end, { desc = "Show Copilot suggestions only" })
-- Shift+Enter: open a new line below and land on it, like `o` but staying in
-- the current mode. Needs a terminal that disambiguates <S-CR> from <CR> (CSI u).
keymaps.set("n", "<S-CR>", "o<Esc>", { desc = "New line below (stay in normal mode)" })
keymaps.set("i", "<S-CR>", "<C-o>o", { desc = "New line below (stay in insert mode)" })

keymaps.set("n", "<leader>ce", function()
  vim.lsp.buf.code_action({
    apply = true,
    context = { only = { "source.fixAll.eslint" }, diagnostics = {} },
  })
end, { desc = "ESLint fix file" })

keymaps.set("n", "<C-j>", "<Cmd>tabprev<CR>", { desc = "Previous tab" })
keymaps.set("n", "<C-k>", "<Cmd>tabnext<CR>", { desc = "Next tab" })
keymaps.set("n", "<C-S-h>", function()
  if vim.fn.tabpagenr() > 1 then vim.cmd("tabmove -1") end
end, { desc = "Move tab left" })
keymaps.set("n", "<C-S-l>", function()
  if vim.fn.tabpagenr() < vim.fn.tabpagenr("$") then vim.cmd("tabmove +1") end
end, { desc = "Move tab right" })
keymaps.set("n", "<leader><tab>q", ":tabclose<CR>", { desc = "Close tab" })
pcall(vim.keymap.del, "n", "<leader><tab>]")
pcall(vim.keymap.del, "n", "<leader><tab>[")

local function move_buf_to_win(dir)
  local buf = vim.api.nvim_get_current_buf()
  local cur_win = vim.api.nvim_get_current_win()
  vim.cmd("wincmd " .. dir)
  local target_win = vim.api.nvim_get_current_win()
  if target_win == cur_win then
    vim.cmd(dir == "h" and "leftabove vsplit" or "rightbelow vsplit")
    vim.cmd("wincmd " .. dir)
    target_win = vim.api.nvim_get_current_win()
  end
  vim.api.nvim_win_set_buf(target_win, buf)
  vim.api.nvim_set_current_win(cur_win)
  local ok = pcall(vim.cmd, "bprevious")
  if not ok or vim.api.nvim_get_current_buf() == buf then
    vim.cmd("enew")
  end
  vim.api.nvim_set_current_win(target_win)
end

keymaps.set("n", "<C-h>", tab_jump.back, { desc = "Jump back" })
keymaps.set("n", "<C-l>", tab_jump.forward, { desc = "Jump forward" })

-- Smart buffer goto: if the buffer is already visible in another tab, jump there
local function smart_buf_goto(bufnr)
  if not bufnr or bufnr <= 0 then return end
  tab_jump.mark()
  if tab_jump.goto_visible_buf(bufnr) then return end
  vim.api.nvim_set_current_buf(bufnr)
end

-- Buffer history comes from autocmds/buffers.lua and stays tab-aware via tab_jump.
local function goto_alt_buf()
  local cur = vim.api.nvim_get_current_buf()

  local function usable(bufnr)
    if not bufnr or bufnr <= 0 or bufnr == cur then return false end
    if not vim.api.nvim_buf_is_valid(bufnr) then return false end
    if vim.fn.buflisted(bufnr) ~= 1 then return false end
    if vim.bo[bufnr].buftype ~= "" then return false end
    if vim.api.nvim_buf_get_name(bufnr) == "" then return false end
    return true
  end

  local h = vim.g.buf_history or {}
  for i = #h, 1, -1 do
    if usable(h[i]) then
      smart_buf_goto(h[i])
      return
    end
  end
end
keymaps.set("n", "<C-^>",      goto_alt_buf, { desc = "Alternate buffer (tab-aware)" })
keymaps.set("n", "<leader>bb", goto_alt_buf, { desc = "Switch to Other Buffer" })

keymaps.set("n", "<C-w>z", function()
  if vim.t.maximized then
    vim.cmd("wincmd =")
    vim.t.maximized = false
  else
    vim.cmd("wincmd _")
    vim.cmd("wincmd |")
    vim.t.maximized = true
  end
end, { desc = "Toggle maximize window" })

keymaps.set("n", "<C-w>_", "<cmd>vsplit<CR>", { desc = "Split window vertically" })
keymaps.set("n", "<C-w>-", "<cmd>split<CR>",  { desc = "Split window horizontally" })

-- Open (or close) a bottom terminal split via Snacks.
local function toggle_terminal_split()
  Snacks.terminal.toggle(nil, {
    count = 1,
    win = {
      position = "bottom",
    },
  })
end

keymaps.set("n", "<C-w>t", toggle_terminal_split, { desc = "Toggle terminal split" })

keymaps.set("n", "<C-w>=", function()
  vim.cmd("wincmd =")
  for _, win in ipairs(vim.api.nvim_list_wins()) do
    local buf = vim.api.nvim_win_get_buf(win)
    if vim.bo[buf].filetype == "neo-tree" then
      local ok, state = pcall(function()
        return require("neo-tree.sources.manager").get_state("filesystem")
      end)
      local width = (ok and state and state.window and state.window.width) or 30
      vim.api.nvim_win_set_width(win, width)
      break
    end
  end
end, { desc = "Equalize windows (preserve neo-tree width)" })

local function pick_buffers_smart()
  Snacks.picker.buffers({
    -- Start in normal mode: j/k walk the list right away, i or / filters.
    focus = "list",
    confirm = function(picker, item)
      local buf = item and item.buf
      picker:close()
      vim.schedule(function()
        if buf then smart_buf_goto(buf) end
      end)
    end,
  })
end
keymaps.set("n", "<C-Tab>",    pick_buffers_smart, { desc = "Find buffers" })
keymaps.set("n", "<leader>bl", pick_buffers_smart, { desc = "List buffers" })

-- Reload the buffer from disk. Refuses when the buffer has unsaved edits.
keymaps.set("n", "<leader>bu", function()
  if vim.bo.modified then
    vim.notify("Buffer has unsaved changes; save or discard first", vim.log.levels.WARN, { title = "Buffer" })
    return
  end
  vim.cmd("edit!")
  vim.notify("Reloaded " .. vim.fn.expand("%:t"), vim.log.levels.INFO, { title = "Buffer" })
end, { desc = "Reload buffer from disk" })

local function pick_tabs()
  local items = {}
  local tabs = vim.api.nvim_list_tabpages()
  local cur = vim.api.nvim_get_current_tabpage()
  for i, tab in ipairs(tabs) do
    local win = vim.api.nvim_tabpage_get_win(tab)
    local buf = vim.api.nvim_win_get_buf(win)
    local name = vim.api.nvim_buf_get_name(buf)
    local fname = name ~= "" and vim.fn.fnamemodify(name, ":~:.") or "[No Name]"

    -- Other named buffers visible in this tab (besides the active window's).
    local seen, extra = { [buf] = true }, {}
    for _, w in ipairs(vim.api.nvim_tabpage_list_wins(tab)) do
      local b = vim.api.nvim_win_get_buf(w)
      local n = vim.api.nvim_buf_get_name(b)
      if not seen[b] and n ~= "" then
        seen[b] = true
        extra[#extra + 1] = vim.fn.fnamemodify(n, ":t")
      end
    end

    local label = ("%d: %s"):format(i, fname)
    if #extra > 0 then label = label .. "  (" .. table.concat(extra, ", ") .. ")" end

    items[#items + 1] = {
      text = label,
      idx = i,
      tabpage = tab,
      current = tab == cur,
      file = name ~= "" and name or nil,
    }
  end

  Snacks.picker({
    title = "Tabs",
    items = items,
    format = function(item)
      local ret = {}
      ret[#ret + 1] = item.current
        and { "● ", "SnacksPickerGitStatusUntracked" }
        or { "  ", "SnacksPickerDimmed" }
      ret[#ret + 1] = { item.text }
      return ret
    end,
    confirm = function(picker, item)
      picker:close()
      if item and item.tabpage and vim.api.nvim_tabpage_is_valid(item.tabpage) then
        vim.api.nvim_set_current_tabpage(item.tabpage)
      end
    end,
  })
end
keymaps.set("n", "<leader><tab>l", pick_tabs, { desc = "List tabs" })

keymaps.set("n", "<Tab>", ">>", { desc = "Indent line" })
keymaps.set("n", "<S-Tab>", "<<", { desc = "Unindent line" })
keymaps.set("v", "<Tab>", ">gv", { desc = "Indent selection" })
keymaps.set("v", "<S-Tab>", "<gv", { desc = "Unindent selection" })
keymaps.set("i", "<Tab>", "<C-t>", { desc = "Indent" })
keymaps.set("i", "<S-Tab>", "<C-d>", { desc = "Unindent" })


-- Ctrl+Shift+arrow and Ctrl+Shift+j/k move the line or the visual selection.
-- j = up, k = down, matching the inverted j/k of this config.
local function map_move_line(keys, dir)
  local line = dir == "up" and ".-2" or ".+1"
  local range = dir == "up" and "'<-2" or "'>+1"
  for _, lhs in ipairs(keys) do
    keymaps.set("n", lhs, "<cmd>m " .. line .. "<CR>==", { desc = "Move line " .. dir })
    keymaps.set("v", lhs, ":m " .. range .. "<CR>gv=gv", { desc = "Move selection " .. dir })
    keymaps.set("i", lhs, "<Esc><cmd>m " .. line .. "<CR>==gi", { desc = "Move line " .. dir })
  end
end
map_move_line({ "<C-S-Up>", "<C-S-j>" }, "up")
map_move_line({ "<C-S-Down>", "<C-S-k>" }, "down")

keymaps.set("n", "<C-e>", vim.diagnostic.open_float, { desc = "Show line diagnostics" })



-- Swap vertical window navigation to match the inverted j/k (j=up, k=down)
keymaps.set("n", "<C-w>j", "<C-w>k", opts)
keymaps.set("n", "<C-w>k", "<C-w>j", opts)
