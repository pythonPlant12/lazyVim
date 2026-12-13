-- Option+Right in insert and normal mode: put the cursor after the end of the
-- word at or after the cursor, like `e` one character further. After the last
-- word, the cursor stays on the line (past its end in normal mode, through
-- virtualedit=onemore); the next press goes to the next line.
local M = {}

-- The last char of a keyword run, or of a run of other non-blank chars.
local word_end = [[\v\k\k@!|%(\k|\s)@!.%(%(\k|\s)@!.)@!]]

function M.forward()
  if vim.fn.search(word_end, "cW") == 0 then return end
  local row, col = unpack(vim.api.nvim_win_get_cursor(0))
  local line = vim.api.nvim_get_current_line()
  vim.api.nvim_win_set_cursor(0, { row, col + #vim.fn.strcharpart(line:sub(col + 1), 0, 1) })
end

return M
