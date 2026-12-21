-- Window resize mode (<C-w>r): h/l/j/k or arrows resize the current window in
-- steps, = equalizes, Esc/q exits. The statusline mode chip shows RESIZE WINDOW.
local M = {}

local active = false
local resize_keys = { "h", "l", "j", "k", "<Left>", "<Right>", "<Up>", "<Down>", "<Esc>", "q", "=" }
local saved = {}

-- Redraw lualine after toggling so the mode chip updates immediately.
local function refresh_statusline()
  vim.schedule(function()
    local ok, lualine = pcall(require, "lualine")
    if ok then lualine.refresh({ place = { "statusline" } }) end
  end)
end

function M.exit()
  if not active then return end
  active = false
  vim.g.window_resize_mode = false
  for _, k in ipairs(resize_keys) do
    pcall(vim.keymap.del, "n", k)
    if saved[k] then vim.fn.mapset(saved[k]) end
  end
  saved = {}
  vim.api.nvim_echo({}, false, {})
  refresh_statusline()
end

-- Temporarily rebind movement keys to window resizing.
function M.enter()
  if active then return end
  active = true
  vim.g.window_resize_mode = true
  for _, m in ipairs(vim.api.nvim_get_keymap("n")) do
    if vim.tbl_contains(resize_keys, m.lhs) then saved[m.lhs] = m end
  end
  local step = 3
  local map = vim.keymap.set
  local o = { nowait = true, silent = true }

  -- Move a border of the current window toward `dir`: its right (bottom) border when a window
  -- is on that side, else its left (top) border. Without a window on either side, nothing moves.
  local function resize(dir)
    return function()
      local vertical = dir == "left" or dir == "right"
      local has_next = vim.fn.winnr(vertical and "l" or "j") ~= vim.fn.winnr()
      if not has_next and vim.fn.winnr(vertical and "h" or "k") == vim.fn.winnr() then return end
      local grow = has_next == (dir == "right" or dir == "down")
      vim.cmd(("%dwincmd %s"):format(step, vertical and (grow and ">" or "<") or (grow and "+" or "-")))
    end
  end

  -- j is up and k is down, as in this config's inverted j/k movement.
  map("n", "h",       resize("left"), o)
  map("n", "l",       resize("right"), o)
  map("n", "j",       resize("up"), o)
  map("n", "k",       resize("down"), o)
  map("n", "<Left>",  resize("left"), o)
  map("n", "<Right>", resize("right"), o)
  map("n", "<Up>",    resize("up"), o)
  map("n", "<Down>",  resize("down"), o)
  map("n", "<Esc>",   M.exit, o)
  map("n", "q",       M.exit, o)
  map("n", "=",       function() vim.cmd("wincmd =") end, o)

  vim.api.nvim_echo({ { "-- RESIZE -- (h/l/j/k, <Esc> to exit)", "ModeMsg" } }, false, {})
  refresh_statusline()
end

return M
