-- Gitsigns: change markers in the gutter and inline "who changed this line" blame.
return {
  {
    "lewis6991/gitsigns.nvim",
    opts = {
      current_line_blame = true,
      -- The branch icon first, as in Zed's inline blame (the statusline branch icon).
      current_line_blame_formatter = "   󰘬  <author>, <author_time:%R> - <summary> ",
      current_line_blame_formatter_nc = "   󰘬  <author>",
      current_line_blame_opts = {
        virt_text = true,
        virt_text_pos = "eol",
      },
      on_attach = function(bufnr)
        vim.schedule(function()
          -- Remove LazyVim's default hunk maps; custom git maps live under <C-g>.
          local leader_g_maps = {
            "<leader>ghs", "<leader>ghr", "<leader>ghS", "<leader>ghu",
            "<leader>ghR", "<leader>ghp", "<leader>ghb", "<leader>ghB",
            "<leader>ghd", "<leader>ghD",
          }
          for _, lhs in ipairs(leader_g_maps) do
            pcall(vim.keymap.del, "n", lhs, { buffer = bufnr })
            pcall(vim.keymap.del, "v", lhs, { buffer = bufnr })
            pcall(vim.keymap.del, "x", lhs, { buffer = bufnr })
          end
        end)
      end,
    },
  },
}
