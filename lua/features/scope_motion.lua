-- tf/tc and Tf/Tc in Visual and Operator-pending mode: from the cursor to the
-- end (t) or back to the start (T) of the body of the function/class around
-- the cursor, like t]/T[ for brackets. The braces, `def ...:` and `end` stay
-- out. Other characters after t/T keep the flash.nvim till-char motion.
local M = {}

-- Body of the function/class at the cursor as {srow, scol, erow, ecol}:
-- 0-based, end column exclusive.
local function body_range(capture)
  local ok, shared = pcall(require, "nvim-treesitter-textobjects.shared")
  if not ok then return nil end
  local ok_range, range = pcall(shared.textobject_at_point, "@" .. capture .. ".inner", "textobjects")
  if not ok_range or not range then return nil end
  return { range[1], range[2], range[4], range[5] }
end

-- Byte column of the last char before (row, col), 0-based.
local function last_char_before(row, col)
  if col == 0 then
    row = row - 1
    col = #vim.api.nvim_buf_get_lines(0, row, row + 1, false)[1]
    if col == 0 then return row, 0 end
  end
  local line = vim.api.nvim_buf_get_lines(0, row, row + 1, false)[1]
  return row, col - 1 + vim.str_utf_start(line, col)
end

---@param capture "function"|"class"
---@param forward boolean t: to the body end; T: to the body start
function M.motion(capture, forward)
  local range = body_range(capture)
  if not range then return end
  -- Visual: the selection ends on the target char. Operator: the motion is
  -- exclusive, so T leaves the char under the cursor (as T[ does) and t goes
  -- one past the last body char (past the line end through virtualedit).
  local row, col
  if not forward then
    row, col = range[1], range[2]
  elseif vim.fn.mode(true):sub(1, 2) == "no" then
    row, col = range[3], range[4]
  else
    row, col = last_char_before(range[3], range[4])
  end
  vim.api.nvim_win_set_cursor(0, { row + 1, col })
end

return M
