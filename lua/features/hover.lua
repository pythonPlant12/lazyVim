-- Close an LSP hover/signature popup the cursor is not in (Noice's docs view or
-- the built-in floating preview). Returns true when one was open.
local M = {}

function M.close()
  local closed = false
  local docs = package.loaded["noice.lsp.docs"]
  for _, message in pairs(docs and docs._messages or {}) do
    if message:win() then
      docs.hide(message)
      closed = true
    end
  end
  local win = vim.b.lsp_floating_preview
  if win and vim.api.nvim_win_is_valid(win) then
    vim.api.nvim_win_close(win, true)
    closed = true
  end
  return closed
end

return M
