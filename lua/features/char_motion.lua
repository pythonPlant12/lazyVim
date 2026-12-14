-- f/F/t/T across lines: to the next (f/t) or previous (F/T) occurrence of a
-- char anywhere in the buffer, t/T stopping one char before it. ; repeats the
-- last one, , in the other direction. Rows are 0-based, columns 0-based bytes.
local M = {}

local last

local function line_at(row)
  return vim.api.nvim_buf_get_lines(0, row, row + 1, false)[1]
end

-- The char after (forward) or before (row, col), across lines; nil at the
-- buffer edge.
function M.step(row, col, forward)
  local line = line_at(row)
  if forward then
    local nxt = col + 1 + (line ~= "" and vim.str_utf_end(line, col + 1) or 0)
    if nxt < #line then return row, nxt end
    if row + 1 < vim.api.nvim_buf_line_count(0) then return row + 1, 0 end
  elseif col > 0 then
    return row, col - 1 + vim.str_utf_start(line, col)
  elseif row > 0 then
    local prev = line_at(row - 1)
    return row - 1, prev == "" and 0 or #prev - 1 + vim.str_utf_start(prev, #prev)
  end
end

-- The first char after (forward) or the last before (row, col) that is char.
local function find(char, forward, row, col)
  if forward then
    for r = row, vim.api.nvim_buf_line_count(0) - 1 do
      local s = line_at(r):find(char, r == row and col + 2 or 1, true)
      if s then return r, s - 1 end
    end
    return
  end
  for r = row, 0, -1 do
    local line, found, init = line_at(r), nil, 1
    local limit = r == row and col or #line
    while true do
      local s = line:find(char, init, true)
      if not s or s > limit then break end
      found, init = s, s + 1
    end
    if found then return r, found - 1 end
  end
end

-- Where the motion lands from the cursor; nil without a match. A repeated
-- t/T skips the char next to the cursor, or ; would not move.
local function target(char, forward, till, count, again)
  local cur = vim.api.nvim_win_get_cursor(0)
  local row, col = cur[1] - 1, cur[2]
  if till and again then
    row, col = M.step(row, col, forward)
    if not row then return end
  end
  for _ = 1, count do
    row, col = find(char, forward, row, col)
    if not row then return end
  end
  if till then return M.step(row, col, not forward) end
  return row, col
end

-- Keys of the expr mappings. The jump runs in <Cmd> so . repeats it from the new
-- cursor; v makes it inclusive for an operator, as f/t are. No match cancels
-- the operator.
local function keys(char, forward, till, again)
  local op = vim.fn.mode(true) == "no"
  local count = vim.v.count1
  if not target(char, forward, till, count, again) then return op and "<Esc>" or "" end
  return ("%s<Cmd>lua require('features.char_motion').go(%d, %s, %s, %d, %s)<CR>")
    :format(op and forward and "v" or "", vim.fn.char2nr(char), forward, till, count, again)
end

function M.go(nr, forward, till, count, again)
  local row, col = target(vim.fn.nr2char(nr), forward, till, count, again)
  if row then vim.api.nvim_win_set_cursor(0, { row + 1, col }) end
end

---@param forward boolean f/t, else F/T
---@param till boolean t/T, else f/F
function M.motion(forward, till)
  local char = vim.fn.getcharstr()
  if char == "\27" then return vim.fn.mode(true) == "no" and "<Esc>" or "" end
  last = { char = char, forward = forward, till = till }
  return keys(char, forward, till, false)
end

---@param reverse boolean , instead of ;
function M.again(reverse)
  if not last then return "" end
  return keys(last.char, last.forward ~= reverse, last.till, true)
end

return M
