---@diagnostic disable: undefined-global

-- grug-far.nvim: interactive project-wide search and replace, with custom result handling.
-- After opening a result, focus its file window instead of grug-far: the one
-- grug-far opened it in (prev_win) first, as another may show the same file.
local function focus_window_for_location(grug_buf, filename, prev_win)
  if not filename or filename == "" then
    return
  end

  local target = vim.fn.fnamemodify(filename, ":p")
  local wins = vim.api.nvim_tabpage_list_wins(0)
  if prev_win and vim.api.nvim_win_is_valid(prev_win) then
    table.insert(wins, 1, prev_win)
  end
  for _, win in ipairs(wins) do
    local buf = vim.api.nvim_win_get_buf(win)
    local name = vim.fn.fnamemodify(vim.api.nvim_buf_get_name(buf), ":p")
    if buf ~= grug_buf and name == target then
      vim.api.nvim_set_current_win(win)
      return
    end
  end
end

local function run_enter_fallback(fallback)
  if fallback and type(fallback.callback) == "function" then
    fallback.callback()
  end
end

-- Open the result under the cursor defensively, then focus its file window.
local function open_grug_result_and_focus(buf, fallback)
  local grug_far = require("grug-far")
  local inst = grug_far.get_instance(buf)
  if not inst or not inst._context then
    run_enter_fallback(fallback)
    return
  end

  if vim.v.count and vim.v.count > 0 then
    pcall(function() inst:goto_match(vim.v.count) end)
  end

  local ok, results_list = pcall(require, "grug-far.render.resultsList")
  if not ok then
    run_enter_fallback(fallback)
    return
  end

  local location = results_list.getResultLocationAtCursor(buf, inst._context)
  if not location then
    run_enter_fallback(fallback)
    return
  end

  inst:open_location()
  focus_window_for_location(buf, location.filename, inst._context.prevWin)
end

return {
  {
    "MagicDuck/grug-far.nvim",
    opts = {
      windowCreationCommand = "botright vsplit",
      -- Results open in the window the search started from, not the one
      -- next to the panel.
      openTargetWindow = { preferredLocation = "prev" },
      -- Trim long result lines (minified build files) to keep the buffer fast.
      -- The config below stops sync from writing a trimmed line back.
      maxLineLength = 500,
      keymaps = {
        -- grug-far's default <enter> action is gotoLocation, which calls
        -- nvim_win_set_cursor without guarding against stale result line
        -- numbers. OpenLocation performs the same jump defensively.
        gotoLocation = false,
        openLocation = { n = "<enter>" },
        syncNext    = { n = "<S-CR>", i = "<S-CR>" },
        historyOpen = { n = "<localleader>h" },
        refresh     = { n = "<localleader>r" },
        close       = { n = "<localleader>C" },
      },
      prefills = { flags = "--fixed-strings" },
      -- Search hidden files/folders (.github, dotfiles, ...) too; .git,
      -- .scratch (the local issue tracker) and .claude stay excluded, in repos
      -- that track them too. Gitignore rules still apply.
      engines = {
        ripgrep = {
          extraArgs = "--hidden -g !.git -g !.scratch -g !.claude",
        },
      },
    },
    -- Set up grug-far, patch a CRLF bug, and add buffer-local keymaps per instance.
    config = function(_, opts)
      require("grug-far").setup(opts)

      -- Monkey-patch fix: grug-far's getLineWithoutCarriageReturn is a no-op on
      -- non-Windows, so \r from CRLF files leaks into the results buffer. When
      -- those lines are written back, they get an extra \r prepended to \r\n.
      -- Strip \r unconditionally on all platforms to prevent double-CR corruption.
      local utils = require("grug-far.utils")
      utils.getLineWithoutCarriageReturn = function(line)
        if string.sub(line, -1) == "\r" then
          return string.sub(line, 1, -2)
        end
        return line
      end

      -- Sync writes each changed result line back to its file. A trimmed line
      -- holds only its first maxLineLength chars plus a marker, so skip it.
      local results = require("grug-far.render.resultsList")
      local for_each_changed = results.forEachChangedLocation
      results.forEachChangedLocation = function(buf, context, start_row, end_row, callback, force)
        for_each_changed(buf, context, start_row, end_row, function(loc, new_line, ...)
          if new_line:find("%.%.%. %(very long line, trimmed to %d+ chars%)$") then
            vim.notify_once("grug-far: sync skips trimmed long lines", vim.log.levels.WARN)
            return
          end
          callback(loc, new_line, ...)
        end, force)
      end

      vim.api.nvim_create_autocmd("FileType", {
        pattern = "grug-far",
        callback = function(ev)
          -- Keep the search panel narrow enough to leave code visible.
          local width = math.max(40, math.floor(vim.o.columns * 0.25))
          local grug_win = vim.fn.bufwinid(ev.buf)
          pcall(vim.api.nvim_win_set_width, grug_win, width)
          -- LazyVim's global conceallevel=2 lets the result lines' syntax
          -- highlighting conceal characters (JSON quotes, markdown markup...),
          -- which looks like grug-far shows wrong file content. Show verbatim.
          if grug_win ~= -1 then
            vim.api.nvim_set_option_value("conceallevel", 0, { win = grug_win })
          end

          local map = function(lhs, fn, desc)
            vim.keymap.set({ "n", "i" }, lhs, fn, { buffer = ev.buf, silent = true, desc = desc })
          end
          local inst = function() return require("grug-far").get_instance(ev.buf) end

          vim.schedule(function()
            if vim.api.nvim_buf_is_valid(ev.buf) then
              -- Replace Enter after grug-far installs defaults so fallback still works.
              local enter_fallback = nil
              for _, mapping in ipairs(vim.api.nvim_buf_get_keymap(ev.buf, "n")) do
                if mapping.lhs == "<CR>" or mapping.lhs:lower() == "<enter>" then
                  enter_fallback = mapping
                  break
                end
              end
              vim.keymap.set("n", "<enter>", function()
                open_grug_result_and_focus(ev.buf, enter_fallback)
              end, { buffer = ev.buf, silent = true, desc = "Open result and focus file" })

              -- grug-far's Sync Next uses open_location = false, so after
              -- syncing it advances but the left buffer doesn't follow. Re-map
              -- <S-CR> to the same action with open_location = true so the next
              -- match is opened on the left (like the <up>/<down> nav maps).
              vim.keymap.set({ "n", "i" }, "<S-CR>", function()
                local sync_inst = require("grug-far").get_instance(ev.buf)
                if sync_inst then
                  sync_inst:apply_next_change({ open_location = true, remove_synced = false, notify = true })
                end
              end, { buffer = ev.buf, silent = true, desc = "Sync change and open next match" })
            end
          end)

          map("<localleader>c", function() inst():toggle_flags({ "--smart-case" })    end, "Toggle camel/smart case")
          map("<localleader>w", function() inst():toggle_flags({ "--word-regexp" })   end, "Toggle whole word")
          map("<localleader>R", function() inst():toggle_flags({ "--fixed-strings" }) end, "Toggle regex")
        end,
      })
    end,
    keys = function()
      local grug_far_reuse = require("utils.grug_far_reuse")

      -- Escape spaces so paths survive grug-far's argument splitting.
      local function escape_path(p)
        return p:gsub(" ", "\\ ")
      end

      -- Resolve the path under the cursor, honoring neo-tree selections.
      local function current_path()
        if vim.bo.filetype == "neo-tree" then
          local ok, state = pcall(function()
            return require("neo-tree.sources.manager").get_state("filesystem")
          end)
          local node = ok and state and state.tree and state.tree:get_node() or nil
          local path = node and node:get_id() or nil
          if path and path ~= "" then return path end
        end

        return vim.api.nvim_buf_get_name(0)
      end

      -- Path under the cursor relative to cwd, e.g. "lua/plugins/foo.lua".
      local function current_relpath()
        local path = current_path()
        if path == "" then return "" end
        return vim.fn.fnamemodify(path, ":.")
      end

      -- grug-far opts that search the current relative path, or false if none.
      local function relpath_search_opts()
        local rel = current_relpath()
        if rel == "" then
          vim.notify("No current file path", vim.log.levels.WARN, { title = "grug-far" })
          return false
        end
        return { prefills = { search = rel, flags = "--fixed-strings --ignore-case", paths = "" } }
      end

      local function current_dir()
        local path = current_path()
        if path == "" then return "" end
        if vim.fn.isdirectory(path) == 1 then return path end
        return vim.fn.fnamemodify(path, ":h")
      end

      local function open_grug(opts)
        -- Reuse one grug-far instance per tab instead of stacking panels.
        return grug_far_reuse.open_for_buffer(vim.api.nvim_get_current_buf(), opts)
      end

      -- Build (but don't open) the prefills for a visual-selection search.
      local function grug_visual_prefills(extra_prefills)
        -- Single-word visual searches default to whole-word matching.
        local s = vim.fn.getpos("'<")
        local e = vim.fn.getpos("'>")
        local sr, er = s[2], e[2]
        local is_word = false
        if sr > 0 and er > 0 and sr == er then
          local line = vim.api.nvim_buf_get_lines(0, sr - 1, sr, false)[1] or ""
          local sc = s[3]
          local ec = math.min(e[3], #line)
          local text = line:sub(sc, ec)
          is_word = text ~= "" and not text:match("%s")
        end

        local prefills = vim.tbl_extend("force", {}, extra_prefills or {})
        prefills.search = require("grug-far").get_current_visual_selection(true)
        prefills.flags = prefills.flags or "--fixed-strings"
        prefills.paths = prefills.paths or ""
        if is_word then
          local flags = prefills.flags or "--fixed-strings"
          if not flags:find("--word%-regexp") then
            prefills.flags = flags .. " --word-regexp"
          end
        end

        return prefills
      end

      local function grug_visual(extra_prefills)
        local prefills = grug_visual_prefills(extra_prefills)
        open_grug(next(prefills) ~= nil and { prefills = prefills } or nil)
      end

      -- Open the same search in a NEW TAB. `build` runs in the current buffer
      -- (so cursor word / path / visual selection are captured BEFORE the tab
      -- switch) and returns the open_grug opts, or false to abort without
      -- creating a tab.
      local function in_new_tab(build)
        local opts
        if build then
          opts = build()
          if opts == false then return end
        end
        vim.cmd("tabnew")
        open_grug(opts or nil)
      end

      -- New-tab wrapper for a visual-selection search with the given flags.
      local function tab_visual(extra_prefills)
        return function()
          in_new_tab(function()
            local p = grug_visual_prefills(extra_prefills)
            return next(p) ~= nil and { prefills = p } or nil
          end)
        end
      end

      return {
        {
          "<leader>sr",
          function() open_grug() end,
          desc = "Search and Replace (grug-far)",
        },
        {
          "<leader>sr",
          function() grug_visual() end,
          mode = "v",
          desc = "Search selected text (grug-far)",
        },
        {
          "<leader>srw",
          function() open_grug() end,
          desc = "Search and Replace in Workspace (grug-far)",
        },
        {
          "<leader>srw",
          function() grug_visual() end,
          mode = "v",
          desc = "Search selected text in Workspace (grug-far)",
        },
        {
          "<C-s>g",
          function() open_grug() end,
          desc = "Search and Replace (grug-far)",
        },
        {
          "<C-s>g",
          function() grug_visual() end,
          mode = "v",
          desc = "Search and Replace selected text (grug-far)",
        },
        {
          "<C-s>r",
          function()
            open_grug({ prefills = { flags = "--fixed-strings --ignore-case" } })
          end,
          desc = "Search and Replace (grug-far)",
        },
        {
          "<C-s>r",
          function() grug_visual({ flags = "--fixed-strings --ignore-case" }) end,
          mode = "v",
          desc = "Search selected text (grug-far)",
        },
        {
          "<C-s>s",
          function()
            open_grug({ prefills = { search = vim.fn.expand("<cword>"), flags = "--fixed-strings --ignore-case", paths = "" } })
          end,
          desc = "Search and Replace word under cursor (grug-far)",
        },
        {
          "<C-s>s",
          function() grug_visual({ flags = "--fixed-strings --ignore-case" }) end,
          mode = "v",
          desc = "Search and Replace selected text (grug-far)",
        },
        {
          "<C-s>f",
          function()
            local path = current_path()
            if path == "" then
              vim.notify("No current file path", vim.log.levels.WARN, { title = "grug-far" })
              return
            end
            open_grug({ prefills = { paths = escape_path(path), flags = "--fixed-strings" } })
          end,
          desc = "Search in current file (grug-far)",
        },
        {
          "<C-s>f",
          function() grug_visual({ paths = escape_path(vim.fn.expand("%")) }) end,
          mode = "v",
          desc = "Search selected text in current file (grug-far)",
        },
        {
          "<C-s>F",
          function()
            local filename = vim.fn.fnamemodify(current_path(), ":t")
            if filename == "" then
              vim.notify("No current file name", vim.log.levels.WARN, { title = "grug-far" })
              return
            end
            open_grug({ prefills = { search = filename, flags = "--fixed-strings --ignore-case", paths = "" } })
          end,
          desc = "Search current filename (grug-far)",
        },
        {
          "<C-s>d",
          function()
            local dir = current_dir()
            if dir == "" then
              vim.notify("No current directory", vim.log.levels.WARN, { title = "grug-far" })
              return
            end
            open_grug({ prefills = { paths = escape_path(dir), flags = "--fixed-strings --ignore-case" } })
          end,
          desc = "Search in current directory (grug-far)",
        },
        {
          "<C-s>d",
          function() grug_visual({ paths = escape_path(vim.fn.expand("%:h")), flags = "--fixed-strings --ignore-case" }) end,
          mode = "v",
          desc = "Search selected text in current directory (grug-far)",
        },
        {
          "<C-s>p",
          function()
            local opts = relpath_search_opts()
            if opts then open_grug(opts) end
          end,
          desc = "Search current relative path (grug-far)",
        },
        {
          "<C-s>P",
          function() in_new_tab(relpath_search_opts) end,
          desc = "Search current relative path in new tab (grug-far)",
        },
        {
          "<C-s>w",
          function()
            open_grug({
              prefills = {
                search = vim.fn.expand("<cword>"),
                flags  = "--fixed-strings --word-regexp --case-sensitive",
                paths = "",
              },
            })
          end,
          desc = "Search whole word under cursor (grug-far)",
        },
        {
          "<C-s>w",
          function()
            grug_visual({ flags = "--fixed-strings --word-regexp --case-sensitive", paths = "" })
          end,
          mode = "v",
          desc = "Search whole word (selected text) (grug-far)",
        },

        -- Same searches under <C-S-s>, but opened in a new tab.
        {
          "<C-S-s>g",
          function() in_new_tab() end,
          desc = "Search and Replace in new tab (grug-far)",
        },
        {
          "<C-S-s>g",
          tab_visual(),
          mode = "v",
          desc = "Search selected text in new tab (grug-far)",
        },
        {
          "<C-S-s>r",
          function()
            in_new_tab(function()
              return { prefills = { flags = "--fixed-strings --ignore-case" } }
            end)
          end,
          desc = "Search and Replace in new tab (grug-far)",
        },
        {
          "<C-S-s>r",
          tab_visual({ flags = "--fixed-strings --ignore-case" }),
          mode = "v",
          desc = "Search selected text in new tab (grug-far)",
        },
        {
          "<C-S-s>s",
          function()
            in_new_tab(function()
              return { prefills = { search = vim.fn.expand("<cword>"), flags = "--fixed-strings --ignore-case", paths = "" } }
            end)
          end,
          desc = "Search word under cursor in new tab (grug-far)",
        },
        {
          "<C-S-s>s",
          tab_visual({ flags = "--fixed-strings --ignore-case" }),
          mode = "v",
          desc = "Search selected text in new tab (grug-far)",
        },
        {
          "<C-S-s>f",
          function()
            in_new_tab(function()
              local path = current_path()
              if path == "" then
                vim.notify("No current file path", vim.log.levels.WARN, { title = "grug-far" })
                return false
              end
              return { prefills = { paths = escape_path(path), flags = "--fixed-strings" } }
            end)
          end,
          desc = "Search in current file in new tab (grug-far)",
        },
        {
          "<C-S-s>f",
          function()
            in_new_tab(function()
              local p = grug_visual_prefills({ paths = escape_path(vim.fn.expand("%")) })
              return next(p) ~= nil and { prefills = p } or nil
            end)
          end,
          mode = "v",
          desc = "Search selected text in current file in new tab (grug-far)",
        },
        {
          "<C-S-s>F",
          function()
            in_new_tab(function()
              local filename = vim.fn.fnamemodify(current_path(), ":t")
              if filename == "" then
                vim.notify("No current file name", vim.log.levels.WARN, { title = "grug-far" })
                return false
              end
              return { prefills = { search = filename, flags = "--fixed-strings --ignore-case", paths = "" } }
            end)
          end,
          desc = "Search current filename in new tab (grug-far)",
        },
        {
          "<C-S-s>d",
          function()
            in_new_tab(function()
              local dir = current_dir()
              if dir == "" then
                vim.notify("No current directory", vim.log.levels.WARN, { title = "grug-far" })
                return false
              end
              return { prefills = { paths = escape_path(dir), flags = "--fixed-strings --ignore-case" } }
            end)
          end,
          desc = "Search in current directory in new tab (grug-far)",
        },
        {
          "<C-S-s>d",
          function()
            in_new_tab(function()
              local p = grug_visual_prefills({ paths = escape_path(vim.fn.expand("%:h")), flags = "--fixed-strings --ignore-case" })
              return next(p) ~= nil and { prefills = p } or nil
            end)
          end,
          mode = "v",
          desc = "Search selected text in current directory in new tab (grug-far)",
        },
        {
          "<C-S-s>w",
          function()
            in_new_tab(function()
              return {
                prefills = {
                  search = vim.fn.expand("<cword>"),
                  flags  = "--fixed-strings --word-regexp --case-sensitive",
                  paths = "",
                },
              }
            end)
          end,
          desc = "Search whole word under cursor in new tab (grug-far)",
        },
        {
          "<C-S-s>w",
          tab_visual({ flags = "--fixed-strings --word-regexp --case-sensitive", paths = "" }),
          mode = "v",
          desc = "Search whole word (selected text) in new tab (grug-far)",
        },
      }
    end,
  },
}
