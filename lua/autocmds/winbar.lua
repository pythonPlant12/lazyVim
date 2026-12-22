---@diagnostic disable: undefined-global

-- Show the window's file path from the folder Neovim was opened in, as much of it as fits
-- (a longer one starts with ...), in the top-left winbar, but ONLY when the tab is
-- split across 2+ real file windows. A single window (or an editor + tool pane
-- like the explorer) gets no winbar, so nothing changes in the common case.
-- Cheap: only reacts to window layout and size events, never to cursor movement/scroll.
local group = vim.api.nvim_create_augroup("SplitFilenameWinbar", { clear = true })

local paths = require("utils.path_display")

-- Left-aligned `frontend/src/common/file.js`, padded from the edge.
local function winbar(win)
  local name = paths.fit(paths.relative(vim.api.nvim_buf_get_name(vim.api.nvim_win_get_buf(win))), vim.api.nvim_win_get_width(win) - 2)
  return " " .. name:gsub("%%", "%%%%") .. " "
end

-- Non-floating windows only; floats can't carry a winbar.
local function is_normal_win(win)
  return vim.api.nvim_win_get_config(win).relative == ""
end

-- A "real file" window: normal buftype with an actual file name (excludes
-- explorer/help/terminal/quickfix and empty scratch buffers).
local function is_file_win(win)
  local buf = vim.api.nvim_win_get_buf(win)
  return vim.bo[buf].buftype == "" and vim.api.nvim_buf_get_name(buf) ~= ""
end

local function update()
  local wins = vim.tbl_filter(is_normal_win, vim.api.nvim_tabpage_list_wins(0))
  local file_wins = vim.tbl_filter(is_file_win, wins)
  local split = #file_wins > 1
  for _, win in ipairs(wins) do
    -- A split diff's own bar (features/diff_bar) wins.
    vim.wo[win].winbar = vim.w[win].diff_bar or (split and is_file_win(win)) and winbar(win) or ""
  end
end

local function schedule_update() vim.schedule(update) end

vim.api.nvim_create_autocmd(
  { "WinEnter", "WinLeave", "WinNew", "WinClosed", "BufWinEnter", "TabEnter", "WinResized", "VimResized" },
  {
    group = group,
    -- Defer so the window list is settled (WinClosed fires pre-removal).
    callback = schedule_update,
  }
)
vim.api.nvim_create_autocmd("User", { group = group, pattern = "DiffBar", callback = schedule_update })

-- The bar of an unfocused window is bold like the focused one's; Neovim's
-- default WinBarNC is not.
local function bold_inactive_bar()
  local hl = vim.api.nvim_get_hl(0, { name = "WinBarNC", link = false })
  hl.bold = true
  vim.api.nvim_set_hl(0, "WinBarNC", hl)
end
bold_inactive_bar()
vim.api.nvim_create_autocmd("ColorScheme", { group = group, callback = bold_inactive_bar })
