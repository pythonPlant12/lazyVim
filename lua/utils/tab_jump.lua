-- Tab-aware buffer and path jumps, plus one back/forward history for all
-- windows and tabs.
local M = {}

local uv = vim.uv or vim.loop

-- Resolve a path to a normalized absolute real path (follows symlinks) for reliable comparison.
local function canonical(path)
  if not path or path == "" then
    return nil
  end
  local abs = vim.fn.fnamemodify(path, ":p")
  if abs == "" then
    return nil
  end
  local real = uv.fs_realpath(abs)
  local normalized = vim.fs.normalize(real or abs)
  return normalized:gsub("[\\/]$", "")
end

-- Another tab with a floating terminal (LazyGit) on top of its windows. A jump
-- into it would leave the cursor under the float.
local function covered(tab)
  return tab ~= vim.api.nvim_get_current_tabpage()
    and vim.iter(vim.api.nvim_tabpage_list_wins(tab)):any(function(win)
      return vim.api.nvim_win_get_config(win).relative ~= "" and vim.bo[vim.api.nvim_win_get_buf(win)].buftype == "terminal"
    end)
end

-- Tabs to search: the current one first, covered tabs last.
local function ordered_tabs()
  local current = vim.api.nvim_get_current_tabpage()
  local tabs, under_float = { current }, {}
  for _, tab in ipairs(vim.api.nvim_list_tabpages()) do
    if tab ~= current then table.insert(covered(tab) and under_float or tabs, tab) end
  end
  return vim.list_extend(tabs, under_float)
end

-- Skip floats and picker preview windows; only jump to real editing windows.
-- In each tab the window in use comes first: it stays when it shows the target.
local function find_visible(match)
  for _, tab in ipairs(ordered_tabs()) do
    local wins = vim.api.nvim_tabpage_list_wins(tab)
    table.insert(wins, 1, vim.api.nvim_tabpage_get_win(tab))
    for _, win in ipairs(wins) do
      local cfg = vim.api.nvim_win_get_config(win)
      if cfg.relative == "" and not vim.w[win].snacks_picker_preview then
        local buf = vim.api.nvim_win_get_buf(win)
        if vim.bo[buf].filetype ~= "snacks_picker_preview" and match(buf) then
          return tab, win, buf
        end
      end
    end
  end
end

-- Focus win. A window of a covered tab stays out of reach: bufnr opens in a
-- new tab instead.
local function focus(win, bufnr)
  if covered(vim.api.nvim_win_get_tabpage(win)) then
    -- Not `tab sbuffer`: with 'switchbuf' it goes to the window under the float.
    vim.cmd.tabnew()
    vim.bo.bufhidden = "wipe"
    pcall(vim.api.nvim_win_set_buf, 0, bufnr)
  else
    vim.api.nvim_set_current_win(win)
  end
end

-- Locate the tab/window displaying the given buffer number.
function M.find_visible_buf(bufnr)
  if not bufnr or bufnr <= 0 or not vim.api.nvim_buf_is_valid(bufnr) then
    return nil, nil, nil
  end
  return find_visible(function(buf)
    return buf == bufnr
  end)
end

-- Locate the tab/window displaying the buffer for the given file path.
function M.find_visible_path(path)
  local target = canonical(path)
  if not target then
    return nil, nil, nil
  end
  return find_visible(function(buf)
    local name = vim.api.nvim_buf_get_name(buf)
    return name ~= "" and canonical(name) == target
  end)
end

-- Jump to an existing window showing this buffer; returns true on success.
function M.goto_visible_buf(bufnr)
  local _, win = M.find_visible_buf(bufnr)
  if win then focus(win, bufnr) end
  return win ~= nil
end

-- Jump to an existing window showing this path; returns true on success.
function M.goto_visible_path(path)
  local _, win, bufnr = M.find_visible_path(path)
  if win then focus(win, bufnr) end
  return win ~= nil
end

-- Prefer already-visible buffers before opening another copy of the same path.
function M.edit_or_goto_path(path)
  if M.goto_visible_path(path) then
    return true
  end

  local ok, err = pcall(vim.cmd, "edit " .. vim.fn.fnameescape(path))
  if not ok then
    return false, err
  end
  return true
end

-- Back/forward history. Neovim keeps one jumplist per window, so a step into
-- another tab broke the chain. Every jump still lands in the jumplist of its
-- window; harvest() moves those entries into this one list and clears the
-- jumplist. index > #history means "at the live spot, after the last entry".
local ns = vim.api.nvim_create_namespace("tab_jump_history")
local history, index = {}, 1

local function usable(buf)
  return vim.api.nvim_buf_is_valid(buf) and vim.bo[buf].buftype == "" and vim.api.nvim_buf_get_name(buf) ~= ""
end

-- The extmark keeps the position correct after edits above it.
local function place(e, row, col, win, view)
  e.row, e.col, e.win, e.view = row, col, win, view
  local ok, mark = pcall(vim.api.nvim_buf_set_extmark, e.buf, ns, row - 1, col, { id = e.mark, strict = false })
  e.mark = ok and mark or nil
end

local function position(e)
  local ok, m = pcall(vim.api.nvim_buf_get_extmark_by_id, e.buf, ns, e.mark or -1, {})
  if ok and m[1] then return m[1] + 1, m[2] end
  return e.row, e.col
end

local function remove(i)
  local e = table.remove(history, i)
  if e.mark then pcall(vim.api.nvim_buf_del_extmark, e.buf, ns, e.mark) end
end

-- Record a location. A new step drops the forward steps, as in a browser.
local function add(buf, row, col, win, view)
  if not usable(buf) then return end
  for i = #history, index, -1 do remove(i) end
  local last = history[#history]
  if last and last.buf == buf and position(last) == row then remove(#history) end
  local e = { buf = buf }
  place(e, row, col, win, view)
  table.insert(history, e)
  if #history > 100 then remove(1) end
  index = #history + 1
end

local function here()
  local win = vim.api.nvim_get_current_win()
  local pos = vim.api.nvim_win_get_cursor(win)
  return vim.api.nvim_win_get_buf(win), pos[1], pos[2], win, vim.fn.winsaveview()
end

-- With 'splitkeep' "screen", a window that loses rows at the top (the tabline
-- or a winbar shows up) pushes the cursor down and adds a jumplist entry the
-- user never made. Entries from a window whose height changed are dropped.
local function harvest()
  local win = vim.api.nvim_get_current_win()
  local height = vim.api.nvim_win_get_height(win)
  local resized = vim.w[win].tab_jump_height ~= height
  vim.w[win].tab_jump_height = height
  local jumps = vim.fn.getjumplist()[1]
  if #jumps == 0 then return end
  vim.cmd("clearjumps")
  if resized then return end
  for _, j in ipairs(jumps) do add(j.bufnr, j.lnum, j.col, win) end
end

local group = vim.api.nvim_create_augroup("TabJumpHistory", { clear = true })
vim.api.nvim_create_autocmd({ "CursorMoved", "WinLeave", "WinResized" }, { group = group, callback = harvest })
-- Drop the jumps of the last session that shada restores at startup.
vim.api.nvim_create_autocmd("VimEnter", { group = group, once = true, command = "clearjumps" })

-- Record the current location before a jump that leaves no jumplist entry
-- here, for example a picker opening a file in another tab.
function M.mark()
  harvest()
  add(here())
end

-- Show entry e: in the current window if it shows the buffer, else in the
-- window where it was recorded, else in any window or tab that shows it, else
-- load it in the current window.
local function open(e)
  local function shows(win)
    return win and vim.api.nvim_win_is_valid(win) and vim.api.nvim_win_get_buf(win) == e.buf
  end
  local current = vim.api.nvim_get_current_win()
  local win = shows(current) and current
    or (shows(e.win) and not covered(vim.api.nvim_win_get_tabpage(e.win)) and e.win)
    or select(2, M.find_visible_buf(e.buf))
  if win then
    focus(win, e.buf)
  else
    vim.bo[e.buf].buflisted = true
    vim.api.nvim_win_set_buf(0, e.buf)
  end
  local row, col = position(e)
  row = math.min(row, vim.api.nvim_buf_line_count(e.buf))
  if e.view then
    vim.fn.winrestview(vim.tbl_extend("force", e.view, { lnum = row, col = col, curswant = col }))
  else
    pcall(vim.api.nvim_win_set_cursor, 0, { row, col })
  end
  vim.cmd("normal! zv")
  vim.cmd("clearjumps")
end

local function go(step)
  harvest()
  local buf, row, col, win, view = here()
  local current = history[index]
  if current and current.buf == buf then
    -- Keep where the cursor is now, so the way back returns to it.
    place(current, row, col, win, view)
  elseif usable(buf) then
    index = math.min(index + 1, #history + 1)
    add(buf, row, col, win, view)
    index = #history
  end
  local target = index + step
  while history[target] and not usable(history[target].buf) do
    remove(target)
    if step < 0 then target = target - 1 end
  end
  if not history[target] then return end
  index = target
  open(history[target])
end

function M.back() go(-1) end
function M.forward() go(1) end

-- Open a Snacks picker item (an LSP location) in a brand-new tab, closing the
-- picker. Used by gD/gR to force a new tab regardless of where the target already
-- lives. Works whether Snacks auto-jumps (single result) or shows the chooser.
function M.open_lsp_item_in_new_tab(picker, item)
  if not item then
    return
  end
  if picker then
    picker:close()
  end
  require("snacks.picker.util").resolve_loc(item)

  local path = Snacks.picker.util.path(item) or item.file
  if not path or path == "" then
    return
  end

  M.mark()
  local ok, err = pcall(vim.cmd, "tabedit " .. vim.fn.fnameescape(path))
  if not ok then
    vim.notify("Failed to open location: " .. (err or "unknown error"), vim.log.levels.ERROR)
    return
  end

  -- Position the cursor on the target within the freshly opened tab.
  local pos = item.pos
  if not (pos and pos[1]) and item.loc and item.loc.range and item.loc.range.start then
    local start = item.loc.range.start
    pos = { start.line + 1, start.character }
  end
  if pos and pos[1] then
    local row = math.max(1, math.min(pos[1], vim.api.nvim_buf_line_count(0)))
    pcall(vim.api.nvim_win_set_cursor, 0, { row, math.max(0, pos[2] or 0) })
    pcall(vim.cmd, "normal! zvzz")
  end
end

return M
