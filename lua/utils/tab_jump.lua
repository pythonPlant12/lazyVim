-- Share tab-aware buffer and path jumps between keymaps and picker actions.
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

-- Tabs to search: the current one first, covered tabs after the other tabs.
-- With others_first the current tab goes last, so a copy in another tab wins
-- (after a jumplist motion the current window always shows the buffer).
local function ordered_tabs(others_first)
  local current = vim.api.nvim_get_current_tabpage()
  local tabs, under_float = {}, {}
  for _, tab in ipairs(vim.api.nvim_list_tabpages()) do
    if tab ~= current then table.insert(covered(tab) and under_float or tabs, tab) end
  end
  vim.list_extend(tabs, under_float)
  table.insert(tabs, others_first and #tabs + 1 or 1, current)
  return tabs
end

-- Skip floats and picker preview windows; only jump to real editing windows.
local function find_visible(match, others_first)
  for _, tab in ipairs(ordered_tabs(others_first)) do
    local wins = vim.api.nvim_tabpage_list_wins(tab)
    -- The window in use first: it stays when it shows the target.
    if not others_first then table.insert(wins, 1, vim.api.nvim_tabpage_get_win(tab)) end
    for _, win in ipairs(wins) do
      local cfg = vim.api.nvim_win_get_config(win)
      if cfg.relative == "" and not vim.w[win].snacks_picker_preview then
      local buf = vim.api.nvim_win_get_buf(win)
        if vim.bo[buf].filetype ~= "snacks_picker_preview" and match(buf, win, tab) then
          return tab, win, buf
        end
      end
    end
  end
end

-- After cross-tab jump, restore the temporary buffer shown in the old window.
local function restore_window_buf(bufnr, restore)
  if not restore or not restore.win or not restore.buf then
    return
  end
  if restore.buf == bufnr then
    return
  end
  if not vim.api.nvim_win_is_valid(restore.win) or not vim.api.nvim_buf_is_valid(restore.buf) then
    return
  end
  if vim.api.nvim_win_get_buf(restore.win) ~= bufnr then
    return
  end
  pcall(vim.api.nvim_win_set_buf, restore.win, restore.buf)
end

-- Focus win. A window of a covered tab stays out of reach: bufnr opens in a
-- new tab instead. Returns the window in focus.
local function focus(win, bufnr)
  if covered(vim.api.nvim_win_get_tabpage(win)) then
    -- Not `tab sbuffer`: with 'switchbuf' it goes to the window under the float.
    vim.cmd.tabnew()
    vim.bo.bufhidden = "wipe"
    pcall(vim.api.nvim_win_set_buf, 0, bufnr)
  else
    vim.api.nvim_set_current_win(win)
  end
  return vim.api.nvim_get_current_win()
end

-- Switch to the given tab/window; restore the old buffer in the window we left behind.
local function goto_visible(tab, win, bufnr, opts)
  if not (tab and win) then
    return false
  end

  if tab ~= vim.api.nvim_get_current_tabpage() then
    restore_window_buf(bufnr, opts and opts.restore)
  end
  focus(win, bufnr)
  return true
end

-- Locate the tab/window currently displaying the given buffer number, other tabs first.
function M.find_visible_buf(bufnr)
  if not bufnr or bufnr <= 0 or not vim.api.nvim_buf_is_valid(bufnr) then
    return nil, nil, nil
  end
  return find_visible(function(buf)
    return buf == bufnr
  end, true)
end

-- Locate the tab/window currently displaying the buffer for the given file
-- path, the current window and tab first.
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
function M.goto_visible_buf(bufnr, opts)
  local tab, win = M.find_visible_buf(bufnr)
  return goto_visible(tab, win, bufnr, opts)
end

-- Jump to an existing window showing this path; returns true on success.
function M.goto_visible_path(path, opts)
  local tab, win, bufnr = M.find_visible_path(path)
  return goto_visible(tab, win, bufnr, opts)
end

-- Prefer already-visible buffers before opening another copy of the same path.
function M.edit_or_goto_path(path, opts)
  if M.goto_visible_path(path, opts) then
    return true
  end

  local escaped = vim.fn.fnameescape(path)
  local ok, err = pcall(vim.cmd, "edit " .. escaped)
  if not ok then
    return false, err
  end
  return true
end

-- Wrap jumplist motions (<C-o>/<C-i>) so they land on an already-visible copy of
-- the target buffer in another tab instead of duplicating it in the current window.
function M.jump(motion)
  local pre_buf = vim.api.nvim_get_current_buf()
  local pre_win = vim.api.nvim_get_current_win()
  -- The "x" flag forces the fed motion to run immediately, so we can inspect the
  -- result synchronously (scheduling could run before the jump finished).
  vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes(motion, true, false, true), "nx", false)

  local post_buf = vim.api.nvim_get_current_buf()
  -- Nothing to do if the motion stayed in the same buffer or landed on a scratch/no-name buffer.
  if post_buf == pre_buf or not vim.api.nvim_buf_is_valid(post_buf) then
    return
  end
  if vim.bo[post_buf].buftype ~= "" or vim.api.nvim_buf_get_name(post_buf) == "" then
    return
  end
  -- Jump to the existing tab/window showing this buffer and put the old buffer back
  -- in the window we came from (restore), avoiding a duplicate.
  local view = vim.fn.winsaveview()
  M.goto_visible_buf(post_buf, {
    restore = { win = pre_win, buf = pre_buf },
  })
  local win = vim.api.nvim_get_current_win()
  if win ~= pre_win then
    vim.fn.winrestview(view)
    M._retarget(pre_win, win, post_buf)
  end
end

-- Cross-tab back/forward history. Neovim's jumplist is per-window, so a jump that
-- crosses tabs (e.g. gd/gr landing in another tab) leaves no breadcrumb in the
-- destination window. We record those hops here so <C-h>/<C-l> can walk them.
M._back = {}
M._forward = {}

-- A step landed in window `to` because it already shows `buf`. Point every
-- recorded location for `buf` in window `from` at it, or the next <C-h>/<C-l>
-- would not match its entry and the chain of steps would break.
function M._retarget(from, to, buf)
  for _, stack in ipairs({ M._back, M._forward }) do
    for _, entry in ipairs(stack) do
      for _, snap in ipairs({ entry.origin, entry.dest }) do
        if snap.win == from and snap.buf == buf then snap.win = to end
      end
    end
  end
end

-- Set snap's cursor and view (the scroll position, so the line returns to
-- the same height on screen) from the current window.
local function remember(snap)
  snap.pos = vim.api.nvim_win_get_cursor(0)
  snap.view = vim.fn.winsaveview()
  return snap
end

-- Capture the current window, its buffer, cursor and view as a restorable location.
local function snapshot()
  local win = vim.api.nvim_get_current_win()
  return remember({ win = win, buf = vim.api.nvim_win_get_buf(win) })
end

-- True if we're currently in the window+buffer `snap` points at. The cursor
-- line is deliberately not compared: after a cross-tab jump the user reads
-- around before going back, and a moved cursor must not break the return hop.
local function loc_matches(snap)
  if not snap or not vim.api.nvim_win_is_valid(snap.win) then return false end
  if vim.api.nvim_get_current_win() ~= snap.win then return false end
  if vim.api.nvim_win_get_buf(snap.win) ~= snap.buf then return false end
  return true
end

-- Move focus to `snap`: switch its tab, focus its window, restore buffer, cursor and view.
-- When its window no longer shows its buffer, or sits in a covered tab, and
-- another window shows the buffer, the step goes to that window instead of
-- loading the buffer a second time.
local function restore(snap)
  if not snap then return false end
  local function moved_to(win)
    M._retarget(snap.win, win, snap.buf)
    snap.win = win
  end
  local has_win = vim.api.nvim_win_is_valid(snap.win)
  if not has_win or covered(vim.api.nvim_win_get_tabpage(snap.win)) or vim.api.nvim_win_get_buf(snap.win) ~= snap.buf then
    local _, shown = M.find_visible_buf(snap.buf)
    if shown then
      moved_to(shown)
    elseif not has_win then
      return false
    end
  end
  moved_to(focus(snap.win, snap.buf))
  if snap.buf and vim.api.nvim_buf_is_valid(snap.buf)
    and vim.api.nvim_win_get_buf(snap.win) ~= snap.buf then
    pcall(vim.api.nvim_win_set_buf, snap.win, snap.buf)
  end
  if snap.view then
    pcall(vim.api.nvim_win_call, snap.win, function() vim.fn.winrestview(snap.view) end)
  end
  return true
end

-- Run a navigation `fn`, recording the origin->destination hop if it crossed
-- windows/tabs so <C-h> can bring us back. Clears the redo (forward) stack.
-- The destination is snapshotted on the next tick: picker opens place the
-- cursor via vim.schedule (apply_item_pos), so a synchronous snapshot would
-- record a stale position and the back-hop would never match.
function M.record(fn)
  local origin = snapshot()
  fn()
  vim.schedule(function()
    local dest = snapshot()
    -- Same-buffer jumps are recorded too. Without them, a later intra-file
    -- jump would leave the previous cross-file entry on top of the stack, and
    -- since entries match by window+buffer, one <C-h> would skip a step.
    local moved = dest.win ~= origin.win
      or dest.buf ~= origin.buf
      or dest.pos[1] ~= origin.pos[1]
    if moved then
      M._back[#M._back + 1] = { origin = origin, dest = dest }
      if #M._back > 100 then table.remove(M._back, 1) end
      M._forward = {}
    end
  end)
end

local function push(stack, entry)
  stack[#stack + 1] = entry
  if #stack > 100 then table.remove(stack, 1) end
end

-- Go back: if we're at a recorded cross-tab destination, return to its origin;
-- otherwise fall back to the normal (tab-aware) jumplist motion. When that
-- fallback itself lands in another window/buffer (e.g. it switched tabs), the
-- hop is recorded so <C-l> can reverse it — the jumplist alone can't, because
-- the forward entry lives in the window we just left.
function M.back()
  local entry = M._back[#M._back]
  if entry and loc_matches(entry.dest) then
    M._back[#M._back] = nil
    remember(entry.dest) -- the spot for redo
    push(M._forward, entry)
    restore(entry.origin)
    return
  end
  local pre = snapshot()
  M.jump("<C-o>")
  local post = snapshot()
  if post.win ~= pre.win or post.buf ~= pre.buf then
    -- Reversal entry: forward() at `post` (origin) returns to `pre` (dest).
    push(M._forward, { origin = post, dest = pre })
  end
end

-- Go forward: redo the most recent cross-tab back, else normal jumplist
-- forward (recording its own cross-window hops for back(), symmetrically).
function M.forward()
  local entry = M._forward[#M._forward]
  if entry and loc_matches(entry.origin) then
    M._forward[#M._forward] = nil
    remember(entry.origin)
    push(M._back, entry)
    restore(entry.dest)
    return
  end
  local pre = snapshot()
  M.jump("<C-i>")
  local post = snapshot()
  if post.win ~= pre.win or post.buf ~= pre.buf then
    -- Reversal entry: back() at `post` (dest) returns to `pre` (origin).
    push(M._back, { origin = pre, dest = post })
  end
end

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
