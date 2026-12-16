-- ALL_CAPS variables keep the constant color. Treesitter colors them @constant
-- by name; the language server later sends a plain `variable` token (white)
-- that covers it, so the name would change color a few seconds after opening.
local M = {}

local function is_caps(token, name)
  return token.type == "variable" and name:match("^_*[A-Z][A-Z%d_]*$") ~= nil
end

-- Group for the token: @constant for an ALL_CAPS variable, else nil.
function M.group(token, name)
  return is_caps(token, name) and "@constant" or nil
end

function M.setup()
  vim.api.nvim_create_autocmd("LspTokenUpdate", {
    group = vim.api.nvim_create_augroup("CapsConstantHl", { clear = true }),
    callback = function(args)
      local token = args.data.token
      if token.line ~= token.end_line then return end
      local line = vim.api.nvim_buf_get_lines(args.buf, token.line, token.line + 1, false)[1] or ""
      if is_caps(token, line:sub(token.start_col + 1, token.end_col)) then
        vim.lsp.semantic_tokens.highlight_token(token, args.buf, args.data.client_id, "@constant")
      end
    end,
  })
end

return M
