-- Git keymaps under <C-g>: LazyGit, history/status/diff pickers, hunk actions,
-- and fullscreen file diffs (native gitsigns view, q to close).
local keymaps = vim.keymap
local opts = { noremap = true, silent = true }
local lazygit_edit = require("features.lazygit_edit")
local live_diff = require("features.live_diff")
local diff_bar = require("features.diff_bar")
local revision_label = require("features.revision_label")

-- Git (<C-g>): custom workflows around LazyGit, Snacks pickers, and gitsigns.
-- Guard bare <C-g> so it acts only as a prefix; without this, pausing after
-- <C-g> falls through to the native CTRL-G file-info ruler.
keymaps.set("n", "<C-g>", "<Nop>", opts)
keymaps.set("n", "<C-g>g", function()
  if not lazygit_edit.jump_to_lazygit() then
    lazygit_edit.open_lazygit()
  end
end, { desc = "Lazygit" })
-- A changed hunk in the inline preview keeps the red and green lines and
-- marks the changed chars in a slightly lighter red and green.
-- Added-only and deleted-only hunks keep the gitsigns colors.
local change_hunk_hl = table.concat({
  "GitSignsAddInline:LineDiffNewText",
  "GitSignsChangeInline:LineDiffNewText",
  "GitSignsDeleteVirtLnInLine:LineDiffOldText",
}, ",")

local function preview_line_diff()
  local win, buf = vim.api.nvim_get_current_win(), vim.api.nvim_get_current_buf()
  require("gitsigns").preview_hunk_inline(function()
    vim.schedule(function()
      local ns = vim.api.nvim_create_namespace("gitsigns_preview_inline")
      local has_old, has_new = false, false
      for _, mark in ipairs(vim.api.nvim_buf_get_extmarks(buf, ns, 0, -1, { details = true })) do
        has_old = has_old or mark[4].virt_lines ~= nil
        has_new = has_new or mark[4].hl_group == "GitSignsAddPreview"
      end
      if not (has_old and has_new and vim.api.nvim_win_is_valid(win)) then
        return
      end
      local prev_hl = vim.wo[win].winhighlight
      vim.wo[win].winhighlight = prev_hl == "" and change_hunk_hl or prev_hl .. "," .. change_hunk_hl
      -- gitsigns clears the preview on the same events.
      vim.api.nvim_create_autocmd({ "CursorMoved", "InsertEnter", "BufLeave" }, {
        buffer = buf,
        once = true,
        callback = function()
          if vim.api.nvim_win_is_valid(win) then
            vim.wo[win].winhighlight = prev_hl
          end
        end,
      })
    end)
  end)
end

keymaps.set("n", "<C-g>l",  "<Nop>", opts) -- disable bare <C-g>l so it acts only as a prefix
keymaps.set("n", "<C-g>h",  function() Snacks.picker.git_log({ cwd = LazyVim.root.git() }) end, { desc = "Git history" })
keymaps.set("n", "<C-g>s",  function() Snacks.picker.git_status() end, { desc = "Git status" })
keymaps.set("n", "<C-g>d",  function() Snacks.picker.git_diff() end, { desc = "Git diff" })
keymaps.set("n", "<C-g>ld", preview_line_diff, { desc = "Line diff" })
keymaps.set("n", "<C-g>lr", function() require("gitsigns").reset_hunk() end, { desc = "Revert line/hunk to HEAD" })
-- The file behind the current buffer.
local function current_real_file()
  return vim.api.nvim_buf_get_name(0)
end

-- Return the current branch name (or "HEAD" if detached/unknown).
local function current_branch(cwd)
  local lines = live_diff.git_lines({ "rev-parse", "--abbrev-ref", "HEAD" }, cwd)
  if type(lines) == "table" and lines[1] and lines[1] ~= "" then
    return lines[1]
  end
  return "HEAD"
end

-- Current branch first, then the remote default branch (origin/HEAD), the
-- other remote branches and the local ones, each newest first. Symbolic refs
-- are aliases and left out. rank keeps the groups in order while searching.
local function list_branches(cwd)
  local lines, err = live_diff.git_lines({
    "for-each-ref", "--sort=-committerdate",
    "--format=%(refname)%09%(refname:short)%09%(symref:short)%09%(committerdate:relative)",
    "refs/heads", "refs/remotes",
  }, cwd)
  if not lines then
    return nil, err
  end
  local active = current_branch(cwd)
  local detached = active == "HEAD" and (live_diff.git_lines({ "rev-parse", "--short=" .. revision_label.hash_len, "HEAD" }, cwd) or {})[1]
  local groups = { { { ref = active, label = ("Current (%s)"):format(detached and "HEAD " .. detached or active) } }, {}, {}, {} }
  local default
  local refs = {}
  for _, line in ipairs(lines) do
    local full, ref, target, date = unpack(vim.split(line, "\t"))
    if target ~= "" then
      default = full == "refs/remotes/origin/HEAD" and target or default
    elseif ref == active and not vim.startswith(full, "refs/remotes/") then
      groups[1][1].date = date
    else
      refs[#refs + 1] = { ref = ref, label = ref, date = date, remote = vim.startswith(full, "refs/remotes/") }
    end
  end
  for _, it in ipairs(refs) do
    local g = groups[it.ref == default and 2 or it.remote and 3 or 4]
    g[#g + 1] = it
  end
  local items = {}
  for rank, g in ipairs(groups) do
    for _, it in ipairs(g) do
      it.rank, it.remote = rank, nil
      items[#items + 1] = it
    end
  end
  return items, nil
end

-- The repo-relative name of the file at path on ref, which differs after a
-- move; the current name when ref does not have the file.
local function file_on_branch(ref, path, cwd)
  local rel = live_diff.relpath(cwd, path)
  return live_diff.path_at(ref, rel, cwd) or rel
end

-- Branch list in the commit list's bottom strip, opened in normal mode (i
-- reaches the search). on_pick(item) gets the chosen branch.
local function select_branch(title, cwd, on_pick)
  local branches, err = list_branches(cwd)
  if not branches then
    vim.notify("Could not list branches: " .. err, vim.log.levels.ERROR, { title = title })
    return
  end
  local width = 0
  for i, it in ipairs(branches) do
    it.idx, it.text = i, it.label
    width = math.max(width, vim.api.nvim_strwidth(it.label))
  end
  Snacks.picker.pick({
    title = "Select branch",
    items = branches,
    focus = "list",
    layout = live_diff.bottom_layout,
    sort = { fields = { "rank", "score:desc", "idx" } },
    format = function(item)
      return {
        { live_diff.icons.branch .. " " },
        { item.label .. string.rep(" ", width - vim.api.nvim_strwidth(item.label) + 2), item.rank == 1 and "SnacksPickerGitBranchCurrent" or nil },
        { item.date or "", "SnacksPickerDimmed" },
      }
    end,
    confirm = function(picker, item)
      picker:close()
      if item then vim.schedule(function() on_pick(item) end) end
    end,
  })
end

-- Map a buffer line to its line number in the gitsigns base (usually HEAD) by
-- undoing the line-count shifts of the hunks above it. Inside a changed block
-- the base block start is used.
local function buf_line_to_base(lnum)
  local ok, gs = pcall(require, "gitsigns")
  if not ok then
    return lnum
  end
  local hunks = gs.get_hunks(0) or {}
  local delta = 0
  for _, h in ipairs(hunks) do
    local a, r = h.added, h.removed
    local a_end = a.start + math.max(a.count, 1) - 1
    if a.count > 0 and lnum >= a.start and lnum <= a_end then
      return math.max(r.start, 1)
    end
    if a_end < lnum then
      delta = delta + (a.count - r.count)
    end
  end
  return math.max(lnum - delta, 1)
end

-- Commits that changed one specific line (git log -L follows the line as it
-- moves through history). Each item carries the line's content as of that
-- commit (post-image of the -L hunk), used to restore it, and its line
-- number there (lnum).
local function list_line_commits(path, lnum, cwd, ref)
  local rel = (vim.fs.relpath and vim.fs.relpath(cwd, path)) or path
  local cmd = { "git", "log", "--no-color", revision_label.abbrev, "--format=%x01%h%x09%ae%x09%ad%x09%s", "--date=format:%Y-%m-%d %H:%M" }
  if ref then
    cmd[#cmd + 1] = ref
  end
  cmd[#cmd + 1] = ("-L%d,%d:%s"):format(lnum, lnum, rel)
  local result = vim.system(cmd, { cwd = cwd, text = true }):wait()
  if result.code ~= 0 then
    local err = vim.trim(result.stderr or "")
    return nil, err ~= "" and err or "git log -L failed"
  end

  local items = {}
  local cur, in_hunk
  for _, line in ipairs(vim.split(result.stdout or "", "\n")) do
    local header = line:match("^\1(.*)$")
    if header then
      local sha, email, date, subj = header:match("^([^\t]+)\t([^\t]*)\t([^\t]*)\t(.*)$")
      if sha then
        cur = {
          ref = sha,
          email = email,
          date = date,
          subj = subj,
          lines = {},
        }
        items[#items + 1] = cur
      end
      in_hunk = false
    elseif cur then
      if line:match("^@@") then
        in_hunk = true
        cur.lnum = cur.lnum or tonumber(line:match("^@@ %-%d+,?%d* %+(%d+)"))
      elseif line:match("^diff %-%-git") then
        in_hunk = false
      elseif in_hunk then
        local first = line:sub(1, 1)
        if first == "+" or first == " " then
          cur.lines[#cur.lines + 1] = line:sub(2)
        end
      end
    end
  end
  return items, nil
end

-- Pick a ref, set gitsigns' diff base, and preview the current hunk inline.
-- Only commits that changed the current line are offered.
local function pick_line_diff_base_and_preview()
  local path = current_real_file()
  if path == "" then
    vim.notify("No file in current buffer", vim.log.levels.ERROR, { title = "Git Diff" })
    return
  end
  local base_lnum = buf_line_to_base(vim.api.nvim_win_get_cursor(0)[1])
  local cwd = live_diff.git_root()
  select_branch("Git Diff", cwd, function(branch_item)
    local rel = file_on_branch(branch_item.ref, path, cwd)
    local commits, commits_err = list_line_commits(cwd .. "/" .. rel, base_lnum, cwd, branch_item.ref)
    if not commits then
      vim.notify("Could not list commits: " .. commits_err, vim.log.levels.ERROR, { title = "Git Diff" })
      return
    end
    commits = live_diff.with_branch_head(commits, branch_item.ref, cwd, rel)
    if #commits == 0 then
      vim.notify("No commits changed this line on " .. branch_item.ref, vim.log.levels.WARN, { title = "Git Diff" })
      return
    end

    -- The commit list of fD without the live diff; <CR> previews inline.
    live_diff.pick({
      items = commits,
      title = "Line diff against commit (" .. branch_item.ref .. ")",
      live = false,
      on_confirm = function(commit_item)
        local gs = require("gitsigns")
        local buf = vim.api.nvim_get_current_buf()
        gs.change_base(commit_item.ref, false)
        preview_line_diff()
        -- The changed base is only for this preview. The same events that
        -- dismiss the inline preview also restore the default base (index),
        -- so gutter signs and <C-g>fd don't keep diffing against the commit.
        vim.defer_fn(function()
          vim.api.nvim_create_autocmd({ "CursorMoved", "InsertEnter", "BufLeave" }, {
            buffer = buf,
            once = true,
            desc = "Restore gitsigns base after line diff preview",
            callback = function()
              vim.schedule(function()
                pcall(function() require("gitsigns").change_base(nil, false) end)
              end)
            end,
          })
        end, 150)
      end,
    })
  end)
end

keymaps.set("n", "<C-g>lD", pick_line_diff_base_and_preview, { desc = "Line diff against ref" })

-- Every diff view gets the side colors. A revision pane (gitsigns://, scratch)
-- is the old side next to a real file; with only one kind, the first pane is.
local function color_diff_sides()
  local wins = vim.tbl_filter(function(w) return vim.wo[w].diff end, vim.api.nvim_tabpage_list_wins(0))
  local function is_revision(w)
    local buf = vim.api.nvim_win_get_buf(w)
    return vim.bo[buf].buftype ~= "" or vim.api.nvim_buf_get_name(buf):find("://") ~= nil
  end
  local mixed = vim.iter(wins):any(is_revision) and not vim.iter(wins):all(is_revision)
  for i, w in ipairs(wins) do
    local is_old = mixed and is_revision(w) or (not mixed and i == 1)
    live_diff.color_diff_side(w, is_old and "Old" or "New")
  end
end
vim.api.nvim_create_autocmd("DiffUpdated", {
  group = vim.api.nvim_create_augroup("diff_side_colors", { clear = true }),
  callback = color_diff_sides,
})
-- `nvim -d` (git difftool) diffs before this module loads.
color_diff_sides()

-- Native gitsigns diff; q closes only the diff (scratch pane + diff mode),
-- leaving every other split untouched. The right pane is the real buffer, so
-- closing the diff leaves the cursor exactly where it was.
local function open_file_diff_fullscreen(base)
  local orig_win = vim.api.nvim_get_current_win()
  local orig_buf = vim.api.nvim_get_current_buf()
  local orig_view = vim.fn.winsaveview()
  require("gitsigns").diffthis(base)

  vim.defer_fn(function()
    -- Only the two windows gitsigns put into diff mode take part.
    local diff_wins = {}
    for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
      if vim.wo[win].diff then
        diff_wins[#diff_wins + 1] = win
      end
    end
    if #diff_wins == 0 then return end
    -- The diff folds moved the cursor to a fold start. Open them before the
    -- view returns, or it moves again.
    for _, win in ipairs(diff_wins) do vim.wo[win].foldenable = false end
    if vim.api.nvim_win_is_valid(orig_win) then
      vim.api.nvim_win_call(orig_win, function() live_diff.keep_view(orig_view) end)
    end

    local close_autocmds = {}
    local function close_diff()
      for _, id in ipairs(close_autocmds) do
        pcall(vim.api.nvim_del_autocmd, id)
      end
      -- The file pane is gone: the revision pane takes the file.
      if not vim.api.nvim_win_is_valid(orig_win) then
        orig_win = vim.iter(diff_wins):find(vim.api.nvim_win_is_valid) or orig_win
        pcall(vim.api.nvim_win_set_buf, orig_win, orig_buf)
      end
      for _, win in ipairs(diff_wins) do
        live_diff.closers[win] = nil
        if vim.api.nvim_win_is_valid(win) then
          local buf = vim.api.nvim_win_get_buf(win)
          if vim.api.nvim_buf_get_name(buf):match("^gitsigns://") then
            pcall(vim.api.nvim_win_close, win, true)
          else
            vim.api.nvim_win_call(win, function() vim.cmd("diffoff") end)
            live_diff.color_diff_side(win, nil)
          end
        end
      end
      diff_bar.clear(diff_wins[1], diff_wins[2])
      pcall(vim.keymap.del, "n", "q", { buffer = orig_buf })
      if vim.api.nvim_win_is_valid(orig_win) then
        vim.api.nvim_set_current_win(orig_win)
      end
    end

    for _, win in ipairs(diff_wins) do
      vim.keymap.set("n", "q", close_diff, { buffer = vim.api.nvim_win_get_buf(win), silent = true })
      live_diff.closers[win] = function(line)
        close_diff()
        pcall(vim.api.nvim_win_set_cursor, orig_win, { line, 0 })
      end
    end

    -- The gitsigns pane is named `gitsigns://<gitdir>//<base>:<path>`; the
    -- index base (`:0`) is HEAD.
    local gs_win = vim.iter(diff_wins):find(function(w) return vim.api.nvim_buf_get_name(vim.api.nvim_win_get_buf(w)):match("^gitsigns://") end)
    if gs_win then
      local path = vim.api.nvim_buf_get_name(orig_buf)
      local base = vim.api.nvim_buf_get_name(vim.api.nvim_win_get_buf(gs_win)):match("^gitsigns://.*//(:?[^:]*):")
      diff_bar.show(gs_win, orig_win, live_diff.git_root(path), { path = path, ref = base:find("^:") and "HEAD" or base }, { path = path })
    end

    -- If a pane is closed by other means (:q, :close), still clean up. The
    -- file then takes the view of its pane, read before the window goes.
    for _, win in ipairs(diff_wins) do
      close_autocmds[#close_autocmds + 1] = vim.api.nvim_create_autocmd("WinClosed", {
        pattern = tostring(win),
        once = true,
        callback = function()
          local view = vim.api.nvim_win_call(orig_win, vim.fn.winsaveview)
          vim.schedule(function()
            close_diff()
            if vim.api.nvim_win_is_valid(orig_win) then
              vim.api.nvim_win_call(orig_win, function() vim.fn.winrestview(view) end)
            end
          end)
        end,
      })
    end
  end, 50)
end

-- Branch prompt, then the commits of that branch that changed the current
-- file, tip first: on_pick(branch, commits). title names the notices.
local function pick_branch_commits(title, on_pick)
  local fpath = current_real_file()
  if fpath == "" then
    vim.notify("No file in current buffer", vim.log.levels.ERROR, { title = title })
    return
  end
  local cwd = live_diff.git_root()
  select_branch(title, cwd, function(branch_item)
    local rel = file_on_branch(branch_item.ref, fpath, cwd)
    local commits, commits_err = live_diff.list_commits(branch_item.ref, 150, cwd, cwd .. "/" .. rel)
    if not commits then
      vim.notify("Could not list commits: " .. commits_err, vim.log.levels.ERROR, { title = title })
      return
    end
    commits = live_diff.with_branch_head(commits, branch_item.ref, cwd, rel)
    if #commits == 0 then
      vim.notify("No commits changed this file on " .. branch_item.ref, vim.log.levels.WARN, { title = title })
      return
    end
    on_pick(branch_item.ref, commits)
  end)
end

-- Pick a branch then commit and open that ref's diff in fullscreen.
-- Only commits that touched the current file are offered.
local function pick_diff_base_and_open()
  pick_branch_commits("Git Diff", function(branch, commits)
    -- Hovering a commit shows the diff live in the background; <CR> keeps it
    -- open (q closes), <Esc> restores the previous layout.
    live_diff.pick({
      items = commits,
      title = "Diff against commit (" .. branch .. ")",
      keep_diff = true,
      worktree_row = true,
      branch = branch,
    })
  end)
end

keymaps.set("n", "<C-g>fd", function()
  local path = current_real_file()
  if path == "" then
    vim.notify("No file in current buffer", vim.log.levels.ERROR, { title = "Git Diff" })
    return
  end
  -- Same native diff view as fD; respects the gitsigns base (<C-g>lD).
  open_file_diff_fullscreen()
end, { desc = "File diff" })
keymaps.set("n", "<C-g>fD", pick_diff_base_and_open, { desc = "File diff against ref" })

-- Compare two revisions of the current file: pick the left one (no diff
-- yet), then the right list diffs each commit, or the working file on its
-- `working` row, against it. new_tab: the diff opens in a tab that q closes.
local function compare_revisions(new_tab)
  pick_branch_commits("Git Compare", function(left_branch, left_commits)
    live_diff.pick({
      items = left_commits,
      title = "Compare: left revision (" .. left_branch .. ")",
      live = false,
      on_confirm = function(left_item)
        pick_branch_commits("Git Compare", function(branch, commits)
          local fpath = current_real_file()
          if new_tab then vim.cmd("tab split") end
          local tab = vim.api.nvim_get_current_tabpage()
          live_diff.pick({
            items = commits,
            title = ("Compare %s with (%s)"):format(left_item.ref, branch),
            keep_diff = true,
            esc_keeps_diff = true,
            left = { ref = left_item.ref, branch = left_branch, path = left_item.path },
            branch = branch,
            -- `file @left..@right` or `file @left..working`; none once closed.
            on_ref = function(ref)
              revision_label.set(tab, fpath, ref and left_item.ref .. ".." .. (ref == "working" and ref or "@" .. ref))
            end,
            on_quit = new_tab and function()
              if vim.api.nvim_tabpage_is_valid(tab) and #vim.api.nvim_list_tabpages() > 1 then
                vim.cmd.tabclose(vim.api.nvim_tabpage_get_number(tab))
              end
            end or nil,
          })
        end)
      end,
    })
  end)
end

keymaps.set("n", "<C-g>fc", function() compare_revisions(false) end, { desc = "Compare two revisions" })
keymaps.set("n", "<C-g>fC", function() compare_revisions(true) end, { desc = "Compare two revisions in a new tab" })

-- Restore only the current file from the selected commit/ref.
-- Only commits that touched the current file are offered.
local function pick_ref_and_restore_file()
  pick_branch_commits("Git Restore", function(branch, commits)
    -- Hovering a commit previews the diff live; <CR> closes the preview and
    -- actually restores the file, <Esc> cancels without touching anything.
    live_diff.pick({
      items = commits,
      title = "Restore file from (" .. branch .. ")",
      keep_diff = false,
      branch = branch,
      on_confirm = function(commit_item)
        local filepath = current_real_file()
        if not filepath or filepath == "" then
          vim.notify("No file in current buffer", vim.log.levels.ERROR, { title = "Git Restore" })
          return
        end

        local git_root = live_diff.git_root(filepath)
        local lock = git_root .. "/.git/index.lock"
        if vim.uv.fs_stat(lock) then
          vim.uv.fs_unlink(lock)
        end
        -- Like `git checkout <ref> -- file`, but from the file's name at that
        -- commit, which differs before a rename.
        local rel = commit_item.path or live_diff.relpath(git_root, filepath)
        local result = vim.system({ "git", "cat-file", "--filters", commit_item.ref .. ":" .. rel }, { cwd = git_root }):wait()
        if result.code == 0 then
          local f = assert(io.open(filepath, "wb"))
          f:write(result.stdout)
          f:close()
          result = vim.system({ "git", "add", "--", filepath }, { cwd = git_root }):wait()
        end
        if result.code ~= 0 then
          vim.notify("git restore failed:\n" .. (result.stderr or ""), vim.log.levels.ERROR, { title = "Git Restore" })
          return
        end

        vim.cmd("edit!")
        vim.notify("Restored to " .. commit_item.ref, vim.log.levels.INFO, { title = "Git Restore" })
      end,
    })
  end)
end

keymaps.set("n", "<C-g>fR", pick_ref_and_restore_file, { desc = "Restore file to ref" })

-- Pick from the commits that touched the current line and restore the line's
-- content from the chosen commit (buffer edit only; nothing is written).
local function pick_line_commit_and_restore()
  local path = current_real_file()
  if path == "" then
    vim.notify("No file in current buffer", vim.log.levels.ERROR, { title = "Git Restore Line" })
    return
  end

  local buf_lnum = vim.api.nvim_win_get_cursor(0)[1]
  local base_lnum = buf_line_to_base(buf_lnum)
  local cwd = live_diff.git_root()

  local items, err = list_line_commits(path, base_lnum, cwd)
  if not items then
    vim.notify("Could not get line history: " .. err, vim.log.levels.ERROR, { title = "Git Restore Line" })
    return
  end
  if #items == 0 then
    vim.notify("No commits changed this line", vim.log.levels.WARN, { title = "Git Restore Line" })
    return
  end

  live_diff.set_labels(items)
  vim.ui.select(items, {
    prompt = ("Restore line %d from:"):format(buf_lnum),
    format_item = function(item) return item.label end,
  }, function(item)
    if not item then return end
    vim.api.nvim_buf_set_lines(0, buf_lnum - 1, buf_lnum, false, item.lines)
    local what = #item.lines == 1 and "line" or (#item.lines .. " lines")
    vim.notify(("Restored %s from %s"):format(what, item.ref), vim.log.levels.INFO, { title = "Git Restore Line" })
  end)
end

keymaps.set("n", "<C-g>lR", pick_line_commit_and_restore, { desc = "Restore line from commit" })

-- History of the current file, or of the cursor line with by_line: the
-- commit list of fD, where each row diffs the file before that commit (left)
-- against the file at it (right). ask_branch: pick the branch first, else
-- the current one.
local function show_history(by_line, ask_branch)
  local title = by_line and "Line history" or "File history"
  local path = current_real_file()
  if path == "" then
    vim.notify("No file in current buffer", vim.log.levels.ERROR, { title = title })
    return
  end
  local lnum = buf_line_to_base(vim.api.nvim_win_get_cursor(0)[1])
  local cwd = live_diff.git_root()
  local function open(ref, branch)
    local file = cwd .. "/" .. file_on_branch(ref, path, cwd)
    local file_commits, err = live_diff.list_commits(ref, 150, cwd, file)
    local items = file_commits
    if items and by_line then items, err = list_line_commits(file, lnum, cwd, ref) end
    if not items then
      vim.notify("Could not list commits: " .. err, vim.log.levels.ERROR, { title = title })
      return
    end
    if #items == 0 then
      vim.notify(("No commits changed this %s on %s"):format(by_line and "line" or "file", branch), vim.log.levels.WARN, { title = title })
      return
    end
    -- The file before a commit: at its parent, under the name the commit
    -- before it gave the file (a rename changes the name).
    local before, at, lnums = {}, {}, {}
    for i, it in ipairs(file_commits) do
      before[it.ref] = { ref = it.ref .. "^", path = (file_commits[i + 1] or it).path }
      at[it.ref] = it.path
    end
    for _, it in ipairs(items) do
      it.path = it.path or at[it.ref]
      lnums[it.ref] = it.lnum
    end
    local tab = vim.api.nvim_get_current_tabpage()
    live_diff.pick({
      items = items,
      title = ("%s (%s)"):format(title, branch),
      keep_diff = true,
      branch = branch,
      left = function(commit) return before[commit] or { ref = commit .. "^" } end,
      line = by_line and function(commit) return lnums[commit] end or nil,
      on_ref = function(commit) revision_label.set(tab, path, commit) end,
    })
  end
  if ask_branch then
    select_branch(title, cwd, function(item) open(item.ref, item.ref) end)
  else
    open("HEAD", current_branch(cwd))
  end
end

keymaps.set("n", "<C-g>fh", function() show_history(false, false) end, { desc = "File history" })
keymaps.set("n", "<C-g>fH", function() show_history(false, true) end, { desc = "File history of a branch" })
keymaps.set("n", "<C-g>lh", function() show_history(true, false) end, { desc = "Line history" })
keymaps.set("n", "<C-g>lH", function() show_history(true, true) end, { desc = "Line history of a branch" })
keymaps.set("n", "<C-g>fr", function() require("gitsigns").reset_buffer() end, { desc = "Revert file to HEAD" })
-- E in a window of a diff view; elsewhere E stays the motion.
keymaps.set("n", "E", function()
  local in_view = vim.wo.diff and live_diff.closers[vim.api.nvim_get_current_win()]
  return in_view and "<Cmd>lua require('features.live_diff').open_working_file()<CR>" or "E"
end, { expr = true, desc = "Diff: close the diff, stay on the working file" })
keymaps.set("n", "<C-g>fb", function() require("features.blame_all").toggle() end, { desc = "Toggle blame on all lines" })

local ns_inline = vim.api.nvim_create_namespace("gitsigns_preview_inline")

-- n/N switch to hunk navigation only while a diff/inline preview is active.
local function has_inline_preview()
  local bufnr = vim.api.nvim_get_current_buf()
  return #vim.api.nvim_buf_get_extmarks(bufnr, ns_inline, 0, -1, { limit = 1 }) > 0
end

-- The jump's CursorMoved clears the preview before gitsigns would show it on
-- the next hunk, so the line diff opens there again after the jump.
local function nav_line_diff(direction)
  require("gitsigns").nav_hunk(direction, { preview = false }, function()
    vim.schedule(preview_line_diff)
  end)
end

keymaps.set("n", "n", function()
  if vim.wo.diff then
    vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("]c", true, false, true), "n", false)
  elseif has_inline_preview() then
    nav_line_diff("next")
  else
    vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("n", true, false, true), "n", false)
  end
end, { desc = "Next hunk in diff, otherwise next search match" })

keymaps.set("n", "N", function()
  if vim.wo.diff then
    vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("[c", true, false, true), "n", false)
  elseif has_inline_preview() then
    nav_line_diff("prev")
  else
    vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("N", true, false, true), "n", false)
  end
end, { desc = "Prev hunk in diff, otherwise previous search match" })
