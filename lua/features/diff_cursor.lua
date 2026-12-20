-- The other pane of a diff keeps its cursor on a line it shows. 'cursorbind'
-- puts that cursor on the line across from the cursor; across from a
-- one-sided block it is the line after the filler, often below the pane.
-- Neovim doesn't scroll a 'scrollbind' pane to its cursor, but a plugin that
-- reads line("w0") of the pane does (colorizer, todo-comments), and the two
-- sides no longer line up.
local M = {}

-- Unfocused diff panes whose local 'scrolloff' is 0 here, so the cursor can
-- sit on their first or last row. vim.wo would set the global value too.
local unfocused = {}

-- The first and last line the pane shows. line("w$") computes the last one
-- without scrolling; line("w0") would scroll the pane to its cursor.
local function shown_range(win)
  return vim.fn.getwininfo(win)[1].topline, vim.fn.line("w$", win)
end

-- Move the cursor of every other bound diff pane of win's tab onto a line it
-- shows: below the pane, onto the line above the filler; above the pane,
-- onto its first line.
function M.keep_shown(win)
  if not (vim.wo[win].diff and vim.wo[win].cursorbind) then return end
  for _, w in ipairs(vim.api.nvim_tabpage_list_wins(vim.api.nvim_win_get_tabpage(win))) do
    if w ~= win and vim.wo[w].diff and vim.wo[w].cursorbind and vim.wo[w].scrollbind then
      if not unfocused[w] then
        vim.api.nvim_set_option_value("scrolloff", 0, { win = w, scope = "local" })
        unfocused[w] = true
      end
      local lnum, col = unpack(vim.api.nvim_win_get_cursor(w))
      local first, last = shown_range(w)
      local target = lnum < first and first or lnum > last and lnum - 1 or lnum
      if target ~= lnum and target >= first and target <= last then
        vim.api.nvim_win_set_cursor(w, { target, col })
      end
    end
  end
end

function M.setup()
  local group = vim.api.nvim_create_augroup("DiffCursor", { clear = true })
  vim.api.nvim_create_autocmd("CursorMoved", {
    group = group,
    callback = function() M.keep_shown(vim.api.nvim_get_current_win()) end,
  })
  vim.api.nvim_create_autocmd("WinEnter", {
    group = group,
    callback = function()
      local win = vim.api.nvim_get_current_win()
      if unfocused[win] then
        unfocused[win] = nil
        vim.api.nvim_set_option_value("scrolloff", -1, { win = win, scope = "local" })
      end
    end,
  })
  vim.api.nvim_create_autocmd("WinClosed", {
    group = group,
    callback = function(ev) unfocused[tonumber(ev.match)] = nil end,
  })
end

return M
