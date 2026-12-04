-- A cursor that Neovim draws itself, for themes that set `cursor.draw` in
-- vim.g.theme_custom_hl. The terminal cursor color does not get through Herdr
-- (it drops OSC 12), so the terminal shows the color of its own theme. With
-- `cursor.draw`, the terminal cursor is hidden ('guicursor' group with
-- blend=100) and the cell under the cursor takes the theme colors instead:
-- a full-width block in Normal, Visual and Insert mode (each mode its own
-- color) and an underline in Replace mode. The command line keeps the
-- terminal cursor.
local M = {}

local ns = vim.api.nvim_create_namespace("drawn_cursor")
local group = vim.api.nvim_create_augroup("DrawnCursor", { clear = true })
local default_guicursor = vim.o.guicursor
local drawn = {} -- { buf = number } of the current mark
local terminal_visible = false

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

-- The 'guicursor' groups: hidden (blend=100), or shown where the cursor
-- cannot be drawn (a closed fold).
local function set_terminal_cursor(visible)
  local c = settings()
  if not c then return end
  terminal_visible = visible
  local blend = visible and 0 or 100
  vim.api.nvim_set_hl(0, "DrawnCursorNormal",  { bg = c.normal, blend = blend })
  vim.api.nvim_set_hl(0, "DrawnCursorInsert",  { bg = c.insert, blend = blend })
  vim.api.nvim_set_hl(0, "DrawnCursorReplace", { bg = c.replace, blend = blend })
end

local function clear()
  if drawn.buf and vim.api.nvim_buf_is_valid(drawn.buf) then
    vim.api.nvim_buf_clear_namespace(drawn.buf, ns, 0, -1)
  end
  drawn.buf = nil
end

local function draw()
  clear()
  local k = kind(vim.api.nvim_get_mode().mode)
  if not k then return end
  local win, buf = vim.api.nvim_get_current_win(), vim.api.nvim_get_current_buf()
  local row, col = unpack(vim.api.nvim_win_get_cursor(win))
  -- A closed fold shows its fold text, not the line: use the terminal cursor.
  local folded = vim.fn.foldclosed(row) ~= -1
  if folded ~= terminal_visible then set_terminal_cursor(folded) end
  if folded then return end

  local hl = k == "insert" and "DrawnCursorInsertCell" or k == "replace" and "DrawnCursorReplaceCell" or "DrawnCursorNormalCell"
  local line = vim.api.nvim_buf_get_lines(buf, row - 1, row, false)[1] or ""
  -- The character under the cursor (all of its bytes); a blank cell at the end
  -- of the line and on a tab.
  local char = " "
  if col < #line then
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
  set_terminal_cursor(false)
  vim.o.guicursor = table.concat({
    "n-v-sm-o:block-DrawnCursorNormal",
    "i-ve:block-DrawnCursorInsert",
    "r:hor20-DrawnCursorReplace",
    "c-ci-cr:ver25-DrawnCursorCmdline",
    "a:blinkwait0-blinkon0-blinkoff0",
  }, ",")

  vim.api.nvim_clear_autocmds({ group = group })
  vim.api.nvim_create_autocmd({ "CursorMoved", "CursorMovedI", "ModeChanged", "BufEnter", "WinEnter", "TextChanged", "TextChangedI", "WinScrolled" }, {
    group = group,
    callback = draw,
  })
  vim.api.nvim_create_autocmd("WinLeave", { group = group, callback = clear })
  draw()
end

local function disable()
  vim.api.nvim_clear_autocmds({ group = group })
  clear()
  terminal_visible = false
  vim.o.guicursor = default_guicursor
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
