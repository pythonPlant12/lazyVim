-- Highlight the delimiter under the cursor together with its counterpart using
-- a distinct foreground + background. Brackets/parens/braces (and angle
-- brackets) are handled by the built-in matchparen plugin; quotes are matched
-- here because matchparen ignores them. Works for every filetype.

local group = vim.api.nvim_create_augroup("MatchPairsHighlight", { clear = true })

-- Let the built-in matchparen also pair angle brackets.
vim.opt.matchpairs:append("<:>")

-- MatchParen and MatchQuote take the theme's `match_*` colors
-- (themes/color_groups.lua).

-- Quote matching -----------------------------------------------------------
local ns = vim.api.nvim_create_namespace("MatchQuoteHighlight")
local quotes = { ['"'] = true, ["'"] = true, ["`"] = true }
local debounce -- pending timer from vim.defer_fn

local function clear()
  vim.api.nvim_buf_clear_namespace(0, ns, 0, -1)
end

local function highlight_quote()
  clear()

  local col = vim.fn.col(".") - 1 -- 0-indexed cursor column
  local line = vim.api.nvim_get_current_line()
  local char = line:sub(col + 1, col + 1)
  if not quotes[char] then
    return
  end

  -- Collect unescaped occurrences of this quote char on the current line.
  local positions = {}
  for i = 1, #line do
    if line:sub(i, i) == char and (i == 1 or line:sub(i - 1, i - 1) ~= "\\") then
      positions[#positions + 1] = i - 1 -- 0-indexed
    end
  end

  -- Pair them sequentially; highlight the pair containing the cursor.
  local row = vim.fn.line(".") - 1
  for i = 1, #positions - 1, 2 do
    local open, close = positions[i], positions[i + 1]
    if col == open or col == close then
      vim.api.nvim_buf_set_extmark(0, ns, row, open, { end_col = open + 1, hl_group = "MatchQuote" })
      vim.api.nvim_buf_set_extmark(0, ns, row, close, { end_col = close + 1, hl_group = "MatchQuote" })
      return
    end
  end
end

vim.api.nvim_create_autocmd({ "CursorMoved", "CursorMovedI" }, {
  group = group,
  callback = function()
    clear()
    if debounce then
      debounce:stop()
    end
    debounce = vim.defer_fn(highlight_quote, 100)
  end,
})
vim.api.nvim_create_autocmd("BufLeave", { group = group, callback = clear })
