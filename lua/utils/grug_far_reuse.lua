---@diagnostic disable: undefined-global

-- Reuse one grug-far instance per tab so repeated searches focus existing windows.
local M = {}

-- Stable per-tab instance name so grug-far reuses one buffer per tabpage.
local function instance_name(tabpage)
  return "__grug_far_tab_instance__" .. tostring(tabpage)
end

-- Find an existing grug-far window/instance in the given tabpage, if any.
local function grug_window_instance(grug_far, tabpage)
  for _, win in ipairs(vim.api.nvim_tabpage_list_wins(tabpage)) do
    local buf = vim.api.nvim_win_get_buf(win)
    if vim.bo[buf].filetype == "grug-far" then
      local inst = grug_far.get_instance(buf)
      if inst then return win, inst end
    end
  end
end

-- Fill in default search/replace/flags so update_input_values has all fields.
local function normalized_prefills(prefills)
  return vim.tbl_extend("force", {
    search = "",
    replacement = "",
    filesFilter = "",
    flags = "--fixed-strings",
    paths = "",
  }, prefills or {})
end

-- Focus a window if it is still valid.
local function focus_window(win)
  if win and vim.api.nvim_win_is_valid(win) then
    vim.api.nvim_set_current_win(win)
    return true
  end
  return false
end

-- Focus an already-open grug-far window in this tab and return its instance.
local function focus_open_grug_window(grug_far, tabpage)
  local win, inst = grug_window_instance(grug_far, tabpage)
  if focus_window(win) then return inst end
end

-- Once the instance is ready, focus its search input and enter insert mode.
local function focus_search_input(inst)
  inst:when_ready(function()
    vim.schedule(function()
      vim.schedule(function()
        if not inst:is_valid() then return end
        inst:open()
        pcall(function() inst:goto_input("search") end)
        if vim.api.nvim_get_current_buf() == inst:get_buf() then
          vim.cmd("startinsert!")
        end
      end)
    end)
  end)
end

-- Open or reuse this tab's grug-far instance with the given prefills.
function M.open_for_buffer(_, opts)
  local grug_far = require("grug-far")
  local tabpage = vim.api.nvim_get_current_tabpage()
  local name = instance_name(tabpage)
  opts = vim.deepcopy(opts or {})
  opts.prefills = normalized_prefills(opts.prefills)
  local from = vim.api.nvim_get_current_win()

  local inst = focus_open_grug_window(grug_far, tabpage)

  if not inst and grug_far.has_instance(name) then
    inst = grug_far.get_instance(name)
  end
  -- grug-far records the window it opens results in (prevWin) only when it
  -- creates its window: a reused one takes the window this search starts from.
  if inst and inst._context and vim.bo[vim.api.nvim_win_get_buf(from)].filetype ~= "grug-far" then
    inst._context.prevWin = from
  end

  if not inst then
    opts.instanceName = name
    inst = grug_far.open(opts)
    focus_search_input(inst)
    return inst
  end

  inst:open()
  inst:update_input_values(opts.prefills, true)
  focus_search_input(inst)
  return inst
end

return M
