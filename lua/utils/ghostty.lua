-- Settings of the Ghostty terminal that Neovim runs in.
local M = {}

-- { fonts = { family, ... }, alpha = background opacity, backdrop = "#rrggbb" of the theme
-- background or nil }, read from the Ghostty config and its theme file.
function M.settings()
  local out = { fonts = {}, alpha = 1 }
  local dir = vim.fn.expand("~/Library/Application Support/com.mitchellh.ghostty")
  if vim.fn.isdirectory(dir) == 0 then dir = vim.fn.expand("~/.config/ghostty") end
  local theme
  local ok, lines = pcall(vim.fn.readfile, dir .. "/config")
  for _, l in ipairs(ok and lines or {}) do
    local font = l:match('^%s*font%-family%s*=%s*"?(.-)"?%s*$')
    if font and font ~= "" then table.insert(out.fonts, font) end
    out.alpha = tonumber(l:match("^%s*background%-opacity%s*=%s*([%d%.]+)")) or out.alpha
    theme = l:match("^%s*theme%s*=%s*(%S+)") or theme
  end
  local ok2, theme_lines = pcall(vim.fn.readfile, theme and dir .. "/themes/" .. theme or "")
  for _, l in ipairs(ok2 and theme_lines or {}) do
    out.backdrop = l:match("^%s*background%s*=%s*(#%x%x%x%x%x%x)")
    if out.backdrop then break end
  end
  return out
end

return M
