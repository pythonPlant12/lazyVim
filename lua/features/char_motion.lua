-- f/F/t/T across lines: to the next (f/t) or previous (F/T) occurrence of a
-- char anywhere in the buffer, t/T stopping one char before it. f/t on a
-- closing bracket and F/T on an opening one go to the bracket of the scope
-- around the cursor. ; repeats the last one, , in the other direction. Rows
-- are 0-based, columns 0-based bytes.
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

-- Calls on_match(row, col, text) for each match of the Lua pattern pat after
-- (forward) or before (row, col), nearest first, until it returns true; then
-- returns that row and col.
local function scan(pat, forward, row, col, on_match)
  local stop = forward and vim.api.nvim_buf_line_count(0) - 1 or 0
  for r = row, stop, forward and 1 or -1 do
    local line, hits, init = line_at(r), {}, 1
    while true do
      local s, e = line:find(pat, init)
      if not s then break end
      if r ~= row or (forward and s - 1 > col) or (not forward and s - 1 < col) then hits[#hits + 1] = s end
      init = e + 1
    end
    for i = forward and 1 or #hits, forward and #hits or 1, forward and 1 or -1 do
      local c = hits[i] - 1
      if on_match(r, c, line:sub(hits[i], hits[i])) then return r, c end
    end
  end
end

local closes = { [")"] = "(", ["]"] = "[", ["}"] = "{" }
local opens = { ["("] = ")", ["["] = "]", ["{"] = "}" }

-- The next (forward) or previous char after/before (row, col). A closing
-- bracket forward or an opening one backward is first the one of the scope
-- around (row, col), nested pairs skipped; outside any scope the next one.
local function find(char, forward, row, col)
  local partner = forward and closes[char] or not forward and opens[char]
  if partner then
    local depth = 0
    local r, c = scan("[" .. vim.pesc(char .. partner) .. "]", forward, row, col, function(_, _, text)
      if text == partner then depth = depth + 1 return false end
      if depth == 0 then return true end
      depth = depth - 1
    end)
    if r then return r, c end
  end
  return scan(vim.pesc(char), forward, row, col, function() return true end)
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
