-- A cursor that Neovim draws itself, for themes that set `cursor.draw` in
-- vim.g.theme_custom_hl. The terminal cursor color does not get through Herdr
-- (it drops OSC 12), so the terminal shows the color of its own theme. With
-- `cursor.draw`, the terminal cursor is hidden ('guicursor' group with
-- blend=100) and the cell under the cursor takes the theme colors instead:
-- a full-width block in Normal, Visual and Insert mode (each mode its own
-- color) and an underline in Replace mode, also on a closed fold. In Noice's
-- command line popup, Noice draws the cursor cell (NoiceCursor) in the Insert
-- colors; without Noice the command line keeps the terminal cursor.
local M = {}

local ns = vim.api.nvim_create_namespace("drawn_cursor")
local group = vim.api.nvim_create_augroup("DrawnCursor", { clear = true })
local default_guicursor = vim.o.guicursor
local drawn = {} -- { buf = number } of the current mark

-- The theme's cursor settings when it asks for a drawn cursor, else nil.
local function settings()
  local t = vim.g.theme_custom_hl
  local cursor = type(t) == "table" and t.name == vim.g.colors_name and t.cursor
  return type(cursor) == "table" and cursor.draw and cursor or nil
end

-- "normal", "insert", "replace", or nil where the terminal cursor stays
-- (command line, prompts, terminal mode).
local function kind(mode)
  local m = mode:sub(1, 1)
  if m == "i" then return "insert" end
  if m == "R" then return "replace" end
  if m == "c" or m == "r" or m == "!" or m == "t" then return nil end
  return "normal"
end

-- With `real_cursor` off, Noice draws the command line cursor cell itself and
-- hides the terminal cursor. Noice loads after the theme, so draw() sets it.
local function noice_real_cursor(on)
  local cmdline = package.loaded["noice.ui.cmdline"]
  if cmdline then cmdline.real_cursor = on end
end

local function set_guicursor(value)
  vim.o.guicursor = value
  -- Noice restores the 'guicursor' it saved when its command line opened.
  local hacks = package.loaded["noice.util.hacks"]
  if hacks and hacks._guicursor then hacks._guicursor = value end
end

local function clear()
  if drawn.buf and vim.api.nvim_buf_is_valid(drawn.buf) then
    vim.api.nvim_buf_clear_namespace(drawn.buf, ns, 0, -1)
  end
  drawn.buf = nil
end

local function draw()
  clear()
  noice_real_cursor(false)
  local k = kind(vim.api.nvim_get_mode().mode)
  if not k then return end
  local win, buf = vim.api.nvim_get_current_win(), vim.api.nvim_get_current_buf()
  local row, col = unpack(vim.api.nvim_win_get_cursor(win))

  local hl = k == "insert" and "DrawnCursorInsertCell" or k == "replace" and "DrawnCursorReplaceCell" or "DrawnCursorNormalCell"
  local line = vim.api.nvim_buf_get_lines(buf, row - 1, row, false)[1] or ""
  -- The character under the cursor (all of its bytes); a blank cell at the end
  -- of the line and on a tab. A closed fold shows its fold text, so there the
  -- character is the one on the screen.
  local char = " "
  local fold_start = vim.fn.foldclosed(row)
  if fold_start ~= -1 then
    char = vim.fn.screenstring(vim.fn.screenrow(), vim.fn.screencol())
    if char == "" or char == "\t" then char = " " end
    -- The mark goes on the line the fold shows (the cursor may be on a hidden line).
    row, col, line = fold_start, 0, ""
  elseif col < #line then
    char = line:sub(col + 1, col + 1 + vim.str_utf_end(line, col + 1))
    if char == "\t" then char = " " end
  end
  -- Drawn as text over the cursor's screen cell: virtual text keeps its colors
  -- inside a Visual selection, and also shows after the end of the line.
  local textoff = vim.fn.getwininfo(win)[1].textoff
  -- Only this window shows the mark, not other windows on the same buffer.
  pcall(vim.api.nvim__ns_set, ns, { wins = { win } })
  pcall(vim.api.nvim_buf_set_extmark, buf, ns, row - 1, math.min(col, #line), {
    virt_text = { { char, hl } },
    virt_text_win_col = vim.fn.wincol() - 1 - textoff,
    priority = 10000,
  })
  drawn.buf = buf
end

local function enable(c)
  local hl = vim.api.nvim_set_hl
  hl(0, "DrawnCursorNormalCell",  { fg = c.text, bg = c.normal })
  hl(0, "DrawnCursorInsertCell",  { fg = c.text, bg = c.insert })
  hl(0, "DrawnCursorReplaceCell", { underline = true, sp = c.replace })
  hl(0, "DrawnCursorCmdline",     { bg = c.normal })
  hl(0, "NoiceCursor",            { fg = c.text, bg = c.insert })
  -- The 'guicursor' groups hide the terminal cursor (blend=100).
  hl(0, "DrawnCursorNormal",  { bg = c.normal, blend = 100 })
  hl(0, "DrawnCursorInsert",  { bg = c.insert, blend = 100 })
  hl(0, "DrawnCursorReplace", { bg = c.replace, blend = 100 })
  set_guicursor(table.concat({
    "n-v-sm-o:block-DrawnCursorNormal",
    "i-ve:block-DrawnCursorInsert",
    "r:hor20-DrawnCursorReplace",
    "c-ci-cr:ver25-DrawnCursorCmdline",
    "a:blinkwait0-blinkon0-blinkoff0",
  }, ","))

  vim.api.nvim_clear_autocmds({ group = group })
  vim.api.nvim_create_autocmd({ "CursorMoved", "CursorMovedI", "BufEnter", "WinEnter", "TextChanged", "TextChangedI", "WinScrolled" }, {
    group = group,
    callback = draw,
  })
  -- A plugin can change mode inside nvim_win_call (Neo-tree's filter renders
  -- its tree with `normal!` while the input stays in Insert mode). ModeChanged
  -- then fires in that other window and no event follows when the call
  -- returns, so draw again after it.
  vim.api.nvim_create_autocmd("ModeChanged", {
    group = group,
    callback = function()
      draw()
      vim.schedule(draw)
    end,
  })
  vim.api.nvim_create_autocmd("WinLeave", { group = group, callback = clear })
  draw()
end

local function disable()
  vim.api.nvim_clear_autocmds({ group = group })
  clear()
  noice_real_cursor(vim.api.nvim__redraw ~= nil)
  vim.api.nvim_set_hl(0, "NoiceCursor", { link = "Cursor" })
  set_guicursor(default_guicursor)
end

-- Turn the drawn cursor on or off for the active theme.
function M.apply()
  local c = settings()
  if c then enable(c) else disable() end
end

function M.setup()
  vim.api.nvim_create_autocmd("ColorScheme", {
    group = vim.api.nvim_create_augroup("DrawnCursorTheme", { clear = true }),
    callback = M.apply,
  })
  M.apply()
end

return M
