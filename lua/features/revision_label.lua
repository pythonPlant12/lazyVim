-- The revision label of a tab names the commit in the left pane of its
-- revision diff: the tab line shows `file @hash`, the statusline `hash (source)`.
-- A diff of two revisions names both: `hash..@hash` or `hash..working`.
local M = {}

-- Hash characters shown, as many as LazyGit shows (its gui.commitHashLength).
M.hash_len = 8
-- The git option that gives %h that length.
M.abbrev = "--abbrev=" .. M.hash_len
local long_hash = ("(%s)%%x*"):format(("%x"):rep(M.hash_len))

-- text with its hashes cut to hash_len; at_start: only a hash it starts with.
function M.short(text, at_start) return (text:gsub((at_start and "^" or "") .. long_hash, "%1")) end

-- Label the tab with the file at ref (hashes shortened) from source; no ref drops it.
function M.set(tab, abs, ref, source)
  if not vim.api.nvim_tabpage_is_valid(tab) then return end
  vim.t[tab].revision = ref and { file = abs, ref = M.short(ref), source = source } or nil
  vim.cmd.redrawtabline()
  local ok, lualine = pcall(require, "lualine")
  if ok then lualine.refresh({ place = { "statusline" } }) end
end

-- file (full path), ref, source of the tab's label (default: current tab); nil without one.
function M.get(tab)
  local r = vim.t[tab or 0].revision
  if r then return r.file, r.ref, r.source end
end

return M
