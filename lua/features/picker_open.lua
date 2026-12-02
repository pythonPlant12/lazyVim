-- Shared "open picker result" behavior for Snacks and fzf-lua:
-- jump to the file if it is already visible in some tab instead of reopening it,
-- land on the exact line/column, and support opening results in a new tab.
local tab_jump = require("utils.tab_jump")

local M = {}

-- Folders/files every file picker and grep should skip.
M.excludes = {
  "node_modules/**",
  "venv/**",
  ".venv/**",
  ".idea",
  ".idea/**",
  "**/.idea/**",
  ".vscode/**",
  ".zed/**",
  ".git/**",
  "shelved.patch",
  "**/shelved.patch",
  -- The local issue tracker and the Claude Code folder, at any depth.
  ".scratch",
  ".claude",
}

-- Remove LazyVim's default LazyGit key from picker specs; custom Git maps own it.
function M.remove_gl_key(_, keys)
  return vim.tbl_filter(function(k)
    local lhs = type(k) == "string" and k or k[1]
    return lhs ~= "<leader>gl"
  end, keys)
end

-- Grep runs case-insensitive by default; camel mode switches to smart-case.
local function grep_case_mode_args(args, camel_case)
  local filtered = {}
  for _, arg in ipairs(args or {}) do
    if arg ~= "--ignore-case" and arg ~= "--case-sensitive" and arg ~= "--smart-case" then
      filtered[#filtered + 1] = arg
    end
  end
  if not camel_case then
    filtered[#filtered + 1] = "--ignore-case"
  end
  return filtered
end

-- Toggle grep between camel/smart-case and insensitive, then rerun the search.
function M.toggle_grep_camel_case(picker)
  local source = picker and picker.opts and picker.opts.source or nil
  if source ~= "grep" and source ~= "grep_word" then
    return
  end

  picker.opts.camel_case = not picker.opts.camel_case
  picker.opts.args = grep_case_mode_args(picker.opts.args, picker.opts.camel_case)
  picker.list:set_target()
  picker:find()

  vim.notify(
    picker.opts.camel_case and "Grep case mode: camel/smart" or "Grep case mode: insensitive",
    vim.log.levels.INFO,
    { title = "Grep" }
  )
end

-- Picker opens are async: place the cursor once Snacks resolves the target location.
function M.apply_item_pos(item)
  if not item then
    return
  end

  require("snacks.picker.util").resolve_loc(item)

  local pos = item.pos
  if not (pos and pos[1]) and item.loc and item.loc.range and item.loc.range.start then
    local start = item.loc.range.start
    pos = { start.line + 1, start.character }
  end
  if not (pos and pos[1]) then
    return
  end

  vim.schedule(function()
    local line_count = vim.api.nvim_buf_line_count(0)
    local row = math.max(1, math.min(pos[1], line_count))
    local col = math.max(0, pos[2] or 0)
    local ok = pcall(vim.cmd, ("keepjumps call cursor(%d, %d)"):format(row, col + 1))
    if not ok then
      pcall(vim.api.nvim_win_set_cursor, 0, { row, col })
    end
    pcall(vim.cmd, "normal! zv")
    pcall(vim.cmd, "normal! zz")
  end)
end

-- Open the picker item in a new tab without auto-closing the picker (Shift-Enter).
function M.open_in_tab(picker, item)
  if not item then
    return
  end

  require("snacks.picker.util").resolve_loc(item)

  local path = Snacks.picker.util.path(item) or item.file
  if not path or path == "" then
    local bufnr = item.buf
    if not bufnr then return end
    picker.opts.auto_close = false
    vim.api.nvim_win_call(picker.main, function()
      vim.cmd("tabnew")
      vim.api.nvim_set_current_buf(bufnr)
    end)
    picker:focus()
    picker.opts.auto_close = nil
    return
  end

  local buf = vim.fn.bufadd(path)
  vim.bo[buf].buflisted = true

  picker.opts.auto_close = false
  vim.api.nvim_win_call(picker.main, function()
    vim.cmd(("tab sbuffer %d"):format(buf))
  end)
  M.apply_item_pos(item)
  picker:focus()
  picker.opts.auto_close = nil
end

-- Open the picker item in a vertical split to the right (Ctrl-Enter).
-- Snacks' own edit_vsplit is `{ action = "confirm", cmd = "vsplit" }`, and the
-- confirm action is overridden here with a tab-aware open that has no notion of
-- cmd, so the split has to be done explicitly.
function M.open_in_vsplit(picker, item)
  if not item then
    return
  end

  require("snacks.picker.util").resolve_loc(item)

  local main = picker.main
  local path = Snacks.picker.util.path(item) or item.file
  local bufnr = item.buf
  if (not path or path == "") and not bufnr then
    return
  end

  picker:close()

  local target_win
  vim.api.nvim_win_call(main, function()
    -- splitright puts the new window on the right.
    vim.cmd("vsplit")
    target_win = vim.api.nvim_get_current_win()
    if path and path ~= "" then
      local buf = vim.fn.bufadd(path)
      vim.bo[buf].buflisted = true
      vim.api.nvim_set_current_buf(buf)
    else
      vim.api.nvim_set_current_buf(bufnr)
    end
  end)

  if target_win and vim.api.nvim_win_is_valid(target_win) then
    vim.api.nvim_set_current_win(target_win)
  end
  M.apply_item_pos(item)
end

-- Confirm an LSP location (references/definitions): tab-aware open plus a
-- jumplist mark so <C-h>/<C-l> can return to where the jump started.
function M.confirm_lsp_location(picker, item)
  if not item then
    return
  end

  -- Drop a jumplist mark unless we're sitting in a throwaway empty buffer.
  local function remember_jump_origin()
    local win = vim.api.nvim_get_current_win()
    local buf = vim.api.nvim_get_current_buf()
    local is_empty = vim.bo[buf].buftype == ""
      and vim.bo[buf].filetype == ""
      and vim.api.nvim_buf_line_count(buf) == 1
      and vim.api.nvim_buf_get_lines(buf, 0, -1, false)[1] == ""
      and vim.api.nvim_buf_get_name(buf) == ""
    if is_empty then
      return
    end

    vim.api.nvim_win_call(win, function()
      vim.cmd("normal! m'")
    end)
  end

  remember_jump_origin()
  picker:close()
  require("snacks.picker.util").resolve_loc(item)

  local path = Snacks.picker.util.path(item) or item.file
  if not path or path == "" then
    return
  end

  tab_jump.record(function()
    local ok, err = tab_jump.edit_or_goto_path(path)
    if not ok then
      vim.notify("Failed to open file: " .. (err or "unknown error"), vim.log.levels.ERROR)
      return
    end
    M.apply_item_pos(item)
  end)
end

-- Default confirm for file pickers: tab-aware open on Enter.
function M.confirm_tab_aware(picker, item)
  if not item then return end
  picker:close()

  local path = Snacks.picker.util.path(item)

  if path then
    local ok, err = tab_jump.edit_or_goto_path(path)
    if not ok then
      vim.notify("Failed to open file: " .. (err or "unknown error"), vim.log.levels.ERROR)
      return
    end
    M.apply_item_pos(item)
    return
  end

  local bufnr = item.buf
  if not bufnr then return end
  vim.bo[bufnr].buflisted = true
  vim.api.nvim_set_current_buf(bufnr)
  M.apply_item_pos(item)
end

-- fzf-lua Enter action with the same tab-aware behavior as the Snacks pickers.
function M.fzf_file_switch_or_edit(selected, opts)
  if not (selected and selected[1]) then
    return
  end
  local actions = require("fzf-lua.actions")
  if #selected > 1 then
    return actions.file_sel_to_qf(selected, opts)
  end

  local path_mod = require("fzf-lua.path")
  local entry = path_mod.entry_to_file(selected[1], opts)
  local target = entry.path or entry.bufname
  if not target then
    return actions.file_edit(selected, opts)
  end

  local ok, err = tab_jump.edit_or_goto_path(target)
  if not ok then
    vim.notify("Failed to open file: " .. (err or "unknown error"), vim.log.levels.ERROR)
    return
  end

  if (entry.line or 0) > 0 or (entry.col or 0) > 0 then
    local row = math.max(1, entry.line or 1)
    local col = math.max(1, entry.col or 1)
    local set_ok = pcall(vim.cmd, ("keepjumps call cursor(%d, %d)"):format(row, col))
    if not set_ok then
      pcall(vim.api.nvim_win_set_cursor, 0, { row, col - 1 })
    end
    pcall(vim.cmd, "normal! zv")
    pcall(vim.cmd, "normal! zz")
  end
end

return M
