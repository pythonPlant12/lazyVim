local keymaps = vim.keymap

-- Visual search uses a temporary yank but restores the unnamed register after.
local function set_exact_visual_search(text)
  if not text or text == "" then
    return false
  end
  local escaped = vim.fn.escape(text, "/\\")
  escaped = escaped:gsub("\n", "\\n")
  if text:match("^%w+$") then
    vim.fn.setreg("/", "\\<" .. escaped .. "\\>")
  else
    vim.fn.setreg("/", "\\V" .. escaped)
  end
  vim.cmd("set hlsearch")
  return true
end

-- Prefix grammar before ':': re = regex, c = case-sensitive, w = whole-word.
local function parse_search_query(input)
  if not input or input == "" then
    return nil
  end

  local has_prefix = false
  local regex = false
  local case_sensitive = false
  local whole_word = false
  local search_text = input

  local colon = input:find(":", 1, true)
  if colon then
    local prefix = vim.trim(input:sub(1, colon - 1)):lower()
    local rest = input:sub(colon + 1)

    if prefix ~= "" then
      local i = 1
      local ok_prefix = true
      while i <= #prefix do
        local two = prefix:sub(i, i + 1)
        local one = prefix:sub(i, i)
        if two == "re" then
          regex = true
          has_prefix = true
          i = i + 2
        elseif one == "c" then
          case_sensitive = true
          has_prefix = true
          i = i + 1
        elseif one == "w" then
          whole_word = true
          has_prefix = true
          i = i + 1
        elseif one == " " then
          i = i + 1
        else
          ok_prefix = false
          break
        end
      end

      if ok_prefix and has_prefix then
        search_text = rest
      end
    end
  end

  search_text = vim.trim(search_text)
  if search_text == "" then
    return nil
  end

  local case_flag = case_sensitive and "\\C" or "\\c"
  local pattern

  if regex then
    pattern = case_flag .. search_text
    if whole_word then
      pattern = case_flag .. "\\<" .. search_text .. "\\>"
    end
  else
    local escaped = vim.fn.escape(search_text, "/\\")
    if whole_word then
      pattern = case_flag .. "\\V\\<" .. escaped .. "\\>"
    else
      pattern = case_flag .. "\\V" .. escaped
    end
  end

  return {
    pattern = pattern,
  }
end

-- Parse the input, then load the pattern into the search register and highlight.
local function set_prefixed_search(input)
  local parsed = parse_search_query(input)
  if not parsed then
    return false
  end

  vim.fn.setreg("/", parsed.pattern)
  vim.fn.histadd("search", parsed.pattern)
  vim.cmd("set hlsearch")
  return true
end

-- <Esc> also ends a multicursor session (the built-in clear key, <C-l>, is the
-- jump-forward map here).
keymaps.set("n", "<Esc>", function()
  require("features.hover").close()
  require("keymaps.multicursor").clear()
  vim.cmd.nohlsearch()
end, { desc = "Clear search highlight, multicursors and hover popup" })

-- In a diff view (or gitsigns inline preview) normal-mode n/N navigate hunks,
-- so landing on a search match in normal mode would silently change what n
-- means. There, select the landed match (gn/gN): the visual n/N mappings keep
-- walking occurrences while the selection lasts; <Esc> returns n/N to hunks.
local ns_inline = vim.api.nvim_create_namespace("gitsigns_preview_inline")
local function hunk_nav_active()
  return vim.wo.diff
    or #vim.api.nvim_buf_get_extmarks(0, ns_inline, 0, -1, { limit = 1 }) > 0
end

-- Prompt for a pattern and jump to the next match. `backward` mirrors Vim's
-- `?`: search up, and flip n/N via v:searchforward.
local function prompt_search(backward)
  local input = vim.fn.input(backward and "? " or "/ ")
  if not set_prefixed_search(input) then
    return
  end

  local pattern = vim.fn.getreg("/")
  if pattern == "" then
    vim.notify("No search pattern set", vim.log.levels.INFO, { title = "Search" })
    return
  end

  vim.v.searchforward = backward and 0 or 1
  local ok, match_line = pcall(vim.fn.search, pattern, backward and "bsw" or "sw")
  if not ok then
    vim.notify("Invalid search pattern", vim.log.levels.WARN, { title = "Search" })
    return
  end

  if not match_line or match_line == 0 then
    vim.notify("No matches found", vim.log.levels.INFO, { title = "Search" })
    return
  end

  pcall(vim.cmd, "normal! zv")
  -- In diff views, select the match so n/N continue the search (see above).
  if hunk_nav_active() then
    local keys = backward and "gN" or "gn"
    vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes(keys, true, false, true), "n", false)
  end
end

local search_desc = " (prefix flags before ':' e.g. re:, c:, w:, cw:, wcre:)"
keymaps.set("n", "/", function() prompt_search(false) end, { desc = "Search forward" .. search_desc })
keymaps.set("n", "?", function() prompt_search(true) end, { desc = "Search backward" .. search_desc })

-- Yank the visual selection (restoring the register) and search for it exactly.
local function visual_search_set()
  local saved = vim.fn.getreg('"')
  local saved_type = vim.fn.getregtype('"')
  vim.cmd("normal! y")
  local text = vim.fn.getreg('"')
  vim.fn.setreg('"', saved, saved_type)
  set_exact_visual_search(text)
end

-- Visual n/N: jump to the next/previous occurrence of the selection. In diff
-- views the landed match is re-selected (gn/gN) so n/N keep walking
-- occurrences while the selection lasts; <Esc> returns n/N to hunk navigation.
local function visual_search_jump(key)
  visual_search_set()
  local keys = key
  if hunk_nav_active() then
    keys = "<Esc>" .. key .. (key == "n" and "gn" or "gN")
  end
  vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes(keys, true, false, true), "n", false)
end

keymaps.set("v", "n", function() visual_search_jump("n") end, { desc = "Search selected text forward" })
keymaps.set("v", "/", function() visual_search_jump("n") end, { desc = "Search selected text" })
keymaps.set("v", "N", function() visual_search_jump("N") end, { desc = "Search selected text backward" })
keymaps.set("v", "?", function() visual_search_jump("N") end, { desc = "Search selected text backward" })
