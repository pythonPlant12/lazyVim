-- LazyGit <-> Neovim integration: in LazyGit, e opens the file in this tab, E
-- in a new tab, D its diff in a new tab (in a commit's files: the commit's own
-- change; C compares with the working file), through the entry point (open_file).
-- Called by
-- scripts/lazygit-edit through nvim --remote. Also starts LazyGit (<C-g>g)
-- and shows a commit in it (L in a commit list).
local M = {}

-- LazyGit's own edit action, moved to <f12> (raw terminal bytes) by the
-- config below, so custom e/E/D can press it after they sent their message.
local EDIT_KEY = "\27[24~"
-- LazyGit's copy of the selected patch lines, also on <f11>: E/D from a patch
-- press it before the edit, as LazyGit's line is 0 for a file renamed since.
local COPY_KEY = "\27[23~"

-- The commit, source and target from the last e/E/D, until LazyGit's edit
-- sends the path and line.
local pending

-- True if the buffer is a Snacks terminal running LazyGit.
local function is_lazygit_buf(buf)
  if vim.bo[buf].filetype ~= "snacks_terminal" then
    return false
  end

  local meta = vim.b[buf].snacks_terminal
  local cmd = type(meta) == "table" and meta.cmd or nil
  return (type(cmd) == "table" and cmd[1] == "lazygit")
    or (type(cmd) == "string" and cmd:find("lazygit", 1, true) ~= nil)
end

-- LazyGit's diffing mode (W) names its base ref only on the bottom line, and a
-- filter or a search takes that line over. So each LazyGit buffer is watched:
-- the ref it named last stays until the line shows something else.
local diff_base, watched = {}, {}
local function track_diff_base(buf)
  if not vim.api.nvim_buf_is_valid(buf) then return end
  local line = vim.iter(vim.api.nvim_buf_get_lines(buf, -4, -1, false)):rev():find(function(l) return l:match("%S") end) or ""
  local base = line:match("Showing output for: git diff %-%-stat %-p (%S+)")
  if base or not (line:find("^%s*Filter: ") or line:find("^%s*Search: ") or line:find("Running custom command", 1, true)) then
    diff_base[buf] = base
  end
end
local function watch_diff_base(buf)
  track_diff_base(buf)
  if watched[buf] then return end
  watched[buf] = true
  local scheduled = false
  vim.api.nvim_buf_attach(buf, false, {
    on_lines = function()
      if scheduled then return end
      scheduled = true
      vim.schedule(function()
        scheduled = false
        track_diff_base(buf)
      end)
    end,
    on_detach = function() diff_base[buf], watched[buf] = nil, nil end,
  })
end

-- First message of e/E/D/C (args: commit, source, refs, new_tab, diff, folder,
-- hunk: from a patch, whose selected lines come first through M.copy): keep them, then
-- press LazyGit's edit (M.edit). The on-screen "Diff files (<hash>|stash@{N}"
-- title wins over SelectedCommit, which is wrong for a stash or in the patch view.
-- The last title counts: lines above may be scrollback. A narrow panel cuts
-- it short: its border is not part of the ref.
function M.expect(args)
  pending = nil
  if args.folder then
    return vim.notify("e/E/D open files, not folders", vim.log.levels.INFO, { title = "Lazygit" })
  end
  -- The focused LazyGit first: the key goes to the one that sent e/E/D.
  for _, buf in ipairs({ vim.api.nvim_get_current_buf(), unpack(vim.api.nvim_list_bufs()) }) do
    if is_lazygit_buf(buf) and vim.bo[buf].channel > 0 then
      local title = args.commit and table.concat(vim.api.nvim_buf_get_lines(buf, 0, -1, false), "\n"):match(".*─Diff files %(([^%s:)─]+)")
      watch_diff_base(buf)
      pending = {
        commit = title or args.commit,
        base = diff_base[buf],
        source = (title or ""):match("^stash@") and "stash" or args.source,
        refs = args.refs,
        new_tab = args.new_tab ~= nil,
        diff = args.diff,
        hunk = args.hunk ~= nil,
        at = vim.uv.now(),
      }
      return vim.api.nvim_chan_send(vim.bo[buf].channel, (args.hunk and COPY_KEY or "") .. EDIT_KEY)
    end
  end
end

-- LazyGit's copy: the selected patch lines of a pending E/D from a patch, else
-- the clipboard.
function M.copy(text)
  if pending and pending.hunk and not pending.selection then
    pending.selection = text
  else
    vim.fn.setreg("+", text)
  end
end

-- A file only this Neovim writes: a shared cache file lets another instance
-- (or a test run) swap the paths under a running LazyGit, which reloads it.
local instance_dir = vim.fn.fnamemodify(vim.fn.tempname(), ":h")
function M.instance_file(name)
  return instance_dir .. "/" .. name
end

-- LazyGit config for e/E/D, in its own file after the user's config.yml (Snacks'
-- YAML cannot hold custom commands). LazyGit's edit adds <f12>; E replaces "edit hunk".
-- D in the Files panel stays LazyGit's reset menu. D in a conflicted file diffs it, markers
-- included, against HEAD. In a commit's files D shows the commit's own change and C
-- (cherry-pick copy in Commits only) compares with the working file.
function M.configure_lazygit()
  local file = M.instance_file("lazygit-edit.yml")
  if (vim.env.LG_CONFIG_FILE or ""):find(file, 1, true) and vim.uv.fs_stat(file) then return end
  -- LG_CONFIG_FILE comes from the environment, also after :restart or from a parent Neovim:
  -- drop the files of any Neovim's temp folder (deleted when it quits) and any missing file.
  local tmp_root = vim.fs.dirname(instance_dir)
  local files = vim.tbl_filter(function(f)
    return vim.fs.dirname(vim.fs.dirname(f)) ~= tmp_root and vim.uv.fs_stat(f) ~= nil
  end, vim.split(vim.env.LG_CONFIG_FILE or "", ",", { trimempty = true }))
  vim.fn.mkdir(instance_dir, "p")

  local script = vim.fn.shellescape(vim.fn.stdpath("config") .. "/scripts/lazygit-edit")
  local expect = ("python3 %s --expect"):format(script)
  -- SelectedCommit is the very SelectedReflogCommit object when the view
  -- was opened from the reflog, SelectedSubCommit from a branch's commits.
  -- Which panel opened those is unknown: refs lists the local branch, remote
  -- branch and tag selections.
  local commit_args = " commit={{.SelectedCommit.Hash}}{{if eq .SelectedCommit .SelectedReflogCommit}} source=reflog{{end}}"
    .. "{{if eq .SelectedCommit .SelectedSubCommit}} refs={{with .SelectedLocalBranch}}{{.Name}}{{end}},{{with .SelectedRemoteBranch}}{{.RemoteName}}/{{.Name}}{{end}},{{with .SelectedTag}}{{.Name}}{{end}}{{end}}"
    .. "{{if not .SelectedCommitFile}} folder=1{{end}}"
  local commands = {}
  for _, c in ipairs({
    { context = "files, staging, stagingSecondary, mergeConflicts", diff_context = "staging, stagingSecondary, mergeConflicts", args = "{{if not .SelectedFile}} folder=1{{end}}" },
    { context = "commitFiles", commit_diff = true, args = commit_args },
    { context = "patchBuilding", commit_diff = true, args = commit_args .. " hunk=1" },
  }) do
    table.insert(commands, { key = "e", context = c.context, command = expect .. c.args, description = "Open in Neovim" })
    table.insert(commands, { key = "E", context = c.context, command = expect .. c.args .. " new_tab=1", description = "Open in a new Neovim tab" })
    table.insert(commands, { key = "D", context = c.diff_context or c.context, command = expect .. c.args .. " new_tab=1 diff=" .. (c.commit_diff and "commit" or "1"), description = "Diff in a new Neovim tab" })
    if c.commit_diff then
      table.insert(commands, { key = "C", context = c.context, command = expect .. c.args .. " new_tab=1 diff=1", description = "Compare with the working file in a new Neovim tab" })
    end
  end
  -- JSON is YAML.
  vim.fn.writefile({ vim.json.encode({
    keybinding = { universal = { edit = { "e", "<f12>" }, copyToClipboard = { "<c-o>", "<f11>" } }, main = { editSelectHunk = "<disabled>" } },
    os = { copyToClipboardCmd = ("python3 %s --copy {{text}}"):format(script) },
    customCommands = commands,
  }) }, file)

  -- Snacks adds the user's config.yml only when LG_CONFIG_FILE is empty.
  if #files == 0 then
    local user = vim.split(vim.fn.system({ "lazygit", "-cd" }), "\n")[1] .. "/config.yml"
    if vim.uv.fs_stat(user) then files = { user } end
  end
  table.insert(files, file)
  vim.env.LG_CONFIG_FILE = table.concat(files, ",")
end

-- Focus the LazyGit terminal window across any tab; false if not open.
function M.jump_to_lazygit()
  for _, tab in ipairs(vim.api.nvim_list_tabpages()) do
    for _, win in ipairs(vim.api.nvim_tabpage_list_wins(tab)) do
      local buf = vim.api.nvim_win_get_buf(win)
      if is_lazygit_buf(buf) then
        vim.api.nvim_set_current_tabpage(tab)
        vim.api.nvim_set_current_win(win)
        return true
      end
    end
  end

  return false
end

-- Lazygit writes its directory here on every worktree/repo switch and on
-- quit, so the next open can start in the worktree you switched to instead
-- of the main tree Neovim's root points at. The path is unique per Neovim
-- instance, so two editors on the same repository do not follow each other.
local lazygit_dir_file = vim.fn.tempname()

local function git_common_dir(dir)
  local out = vim.fn.systemlist({ "git", "-C", dir, "rev-parse", "--path-format=absolute", "--git-common-dir" })
  return vim.v.shell_error == 0 and out[1] or nil
end

-- The folder LazyGit was last in, if it still exists.
local function last_lazygit_dir()
  local ok, lines = pcall(vim.fn.readfile, lazygit_dir_file)
  local last = ok and lines[1] or nil
  return last and vim.fn.isdirectory(last) == 1 and last or nil
end

-- The last lazygit directory when it is a worktree of the same repository.
local function lazygit_cwd(root)
  local last = last_lazygit_dir()
  if not last or last == root then
    return root
  end
  local common = git_common_dir(last)
  if common and common == git_common_dir(root) then
    return last
  end
  return root
end

-- Listed file buffers (no terminals, pickers, or scratch buffers).
local function file_buffers()
  return vim.tbl_filter(function(buf)
    return vim.bo[buf].buflisted and vim.bo[buf].buftype == ""
  end, vim.api.nvim_list_bufs())
end

-- Close every file buffer. With unsaved changes, ask first (question takes
-- the buffer count, choices is a confirm() list whose first entry accepts)
-- and run on_accept. False when the user declines.
local function close_file_buffers(question, choices, on_accept)
  local modified = vim.tbl_filter(function(buf) return vim.bo[buf].modified end, file_buffers())
  if #modified > 0 then
    if vim.fn.confirm(question:format(#modified), choices, 2) ~= 1 then
      return false
    end
    if on_accept then on_accept() end
  end
  for _, buf in ipairs(file_buffers()) do
    pcall(vim.api.nvim_buf_delete, buf, { force = true })
  end
  return true
end

-- What dir has checked out: { branch (nil on a detached HEAD), hash }.
local function git_head(dir)
  local function git(...)
    local out = vim.fn.systemlist({ "git", "-C", dir, ... })
    return vim.v.shell_error == 0 and out[1] or nil
  end
  local hash = git("rev-parse", "--short=" .. require("features.revision_label").hash_len, "HEAD")
  return hash and { branch = git("symbolic-ref", "-q", "--short", "HEAD"), hash = hash }
end

-- Notify a checkout for 10 seconds: title, then what was checked out before
-- and now, each { worktree (optional), branch, hash }. The tip of a branch
-- reads HEAD (<hash>).
local function notify_checkout(title, from, to)
  local lines = { title }
  for _, side in ipairs({ { "from:", from }, { "to:", to } }) do
    local head = side[2]
    lines[#lines + 1] = side[1]
    if head.worktree then
      lines[#lines + 1] = "  worktree: " .. vim.fn.fnamemodify(head.worktree, ":~")
    end
    lines[#lines + 1] = "  branch: " .. (head.branch or "detached")
    lines[#lines + 1] = "  commit: " .. (head.branch and ("HEAD (%s)"):format(head.hash) or head.hash or "unknown")
  end
  vim.notify(table.concat(lines, "\n"), vim.log.levels.INFO, { title = title, timeout = 10000 })
end

-- The folder LazyGit runs in and what it had checked out when last looked
-- at. One table for every open: Snacks reuses a hidden LazyGit and its
-- first on_close.
local seen = {}

-- Nothing on screen may belong to what was checked out before. When LazyGit
-- switched to another worktree of the same repository, close every file
-- buffer and move Neovim there. When it checked out another branch or commit,
-- close every file buffer. Runs when LazyGit closes and before e/E/D open a
-- file; a second run finds nothing new.
local function follow_lazygit()
  local cwd = vim.fn.getcwd()
  -- LazyGit removed the worktree Neovim was in: getcwd() is "".
  local gone = vim.fn.isdirectory(cwd) ~= 1
  local target = gone and last_lazygit_dir() or lazygit_cwd(cwd)
  if not target then return end
  if target == cwd then
    local before, head = seen.head, seen.dir and git_head(seen.dir)
    seen.head = head
    -- Another branch, or another commit on a detached HEAD; new commits on
    -- the same branch do not count.
    local moved = before and head and (head.branch ~= before.branch or not head.branch and head.hash ~= before.hash)
    if moved and close_file_buffers(
      "%d buffer(s) have unsaved changes. Discard them and close all buffers?",
      "&Discard and close\n&Keep buffers"
    ) then
      notify_checkout("Git checked out", before, head)
    end
    return
  end

  local to = vim.fn.fnamemodify(target, ":~")
  local closed
  if gone then
    -- Its files cannot be saved: their folder is deleted.
    closed = close_file_buffers("%d buffer(s) have unsaved changes in the removed worktree. Discard them and switch to " .. to .. "?", "&Discard and switch\n&Stay here")
  else
    closed = close_file_buffers("%d buffer(s) have unsaved changes. Save all and switch to " .. to .. "?", "&Save and switch\n&Stay here", function() vim.cmd("wall") end)
  end
  if not closed then
    return
  end

  local from = vim.tbl_extend("force", (gone or seen.dir == cwd) and seen.head or git_head(cwd) or {}, { worktree = gone and seen.dir or cwd })
  vim.cmd.cd(vim.fn.fnameescape(target))
  seen = { dir = target, head = git_head(target) }
  for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
    if vim.bo[vim.api.nvim_win_get_buf(win)].filetype == "neo-tree" then
      require("neo-tree.command").execute({ source = "filesystem", dir = target, action = "show" })
      break
    end
  end
  notify_checkout("Worktree checked out", from, vim.tbl_extend("force", seen.head or {}, { worktree = target }))
end

-- Start LazyGit (<C-g>g) with the config for e/E, in the last worktree it
-- switched to.
function M.open_lazygit()
  M.configure_lazygit()
  -- Neovim's folder was deleted (a worktree removed outside LazyGit, or "Stay here"):
  -- LazyGit cannot start there.
  local dir = vim.fn.isdirectory(vim.fn.getcwd()) == 1 and lazygit_cwd(LazyVim.root.git())
    or last_lazygit_dir() or vim.uv.os_homedir()
  seen = { dir = dir, head = git_head(dir) }
  -- LazyGit draws the graph path of the selected commit in bright white (15),
  -- with no setting for it, and the hashes in yellow (3): both get the theme's
  -- warning color.
  local warn = vim.api.nvim_get_hl(0, { name = "DiagnosticWarn", link = false }).fg
  local path_color = warn and ("#%06x"):format(warn)
  local term = Snacks.lazygit({
    cwd = dir,
    env = { LAZYGIT_NEW_DIR_FILE = lazygit_dir_file },
    win = {
      b = { terminal_color_3 = path_color, terminal_color_15 = path_color },
      on_close = function()
        vim.schedule(follow_lazygit)
      end,
    },
  })
  watch_diff_base(term.buf)
  return term
end

-- Send keys to a terminal one by one, 150 ms apart: an <Esc> followed at
-- once by a key reads as Alt+key. A function in keys runs at its turn.
local function send_keys(chan, keys)
  local key = table.remove(keys, 1)
  if key then
    if type(key) == "function" then key() else vim.api.nvim_chan_send(chan, key) end
    vim.defer_fn(function() send_keys(chan, keys) end, 150)
  end
end

-- L in a commit list: LazyGit in a new tab (the running one, or a new one)
-- on its Commits panel, the commit selected by a search for its hash.
function M.show_commit(hash, cwd)
  vim.cmd.tabnew()
  local term = vim.iter(Snacks.terminal.list()):find(function(t) return is_lazygit_buf(t.buf) end)
  -- A new LazyGit draws its panels at once but loads them for a while; a
  -- selection made before that is lost.
  local settle = term and 0 or 1000
  if term then
    -- A window in another tab would stay there.
    if term:valid() then term:hide() end
    term:show():focus()
  else
    term = M.open_lazygit()
  end
  local buf = term.buf
  local function shows(text)
    return table.concat(vim.api.nvim_buf_get_lines(buf, 0, -1, false), "\n"):find(text, 1, true) ~= nil
  end
  -- <Esc> leaves a sub-view, a popup or a search; 4 is the Commits panel,
  -- and [ goes from its Reflog tab back to Commits.
  local keys = { "\27", "\27", "\27", "4", function()
    if shows("─Reflog Entry") then vim.api.nvim_chan_send(vim.bo[buf].channel, "[") end
  end }
  if vim.system({ "git", "merge-base", "--is-ancestor", hash, "HEAD" }, { cwd = cwd }):wait().code == 0 then
    keys[#keys + 1] = "/" .. require("features.revision_label").short(hash) .. "\r"
  else
    vim.notify(hash .. " is not on the current branch", vim.log.levels.INFO, { title = "Lazygit" })
  end
  local tries = 0
  local function start()
    if not shows("Commits") and tries < 50 then
      tries = tries + 1
      return vim.defer_fn(start, 100)
    end
    vim.defer_fn(function() send_keys(vim.bo[buf].channel, keys) end, settle)
  end
  start()
end

-- `<cmd> +line path` for an Ex edit command; nil without a path.
local function edit_cmd(cmd, path, line)
  if not path or path == "" then return end
  local escaped = vim.fn.fnameescape(vim.fn.fnamemodify(path, ":p"))
  line = tonumber(line)
  return line and line > 0 and ("%s +%d %s"):format(cmd, line, escaped) or ("%s %s"):format(cmd, escaped)
end

-- Run an Ex command that opens a new tab. The new window copies the options
-- of the LazyGit window, so drop its float colors.
local function new_tab(cmd)
  vim.cmd(cmd)
  vim.wo.winhighlight = ""
end

-- Open a file in a new tab, optionally at a line.
local function open_new_tab(path, line)
  local cmd = edit_cmd("tabedit", path, line)
  if cmd then new_tab(cmd) end
end

-- Same-tab opens reuse a real editing window and avoid terminal/float windows.
local function normal_window_in_current_tab()
  local function usable(win)
    if vim.api.nvim_win_get_config(win).relative ~= "" then return false end
    local buf = vim.api.nvim_win_get_buf(win)
    return vim.bo[buf].filetype ~= "snacks_terminal"
  end

  -- Prefer the current window so the file reopens exactly where it was launched from.
  local cur = vim.api.nvim_get_current_win()
  if usable(cur) then return cur end

  for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
    if usable(win) then return win end
  end
end

-- The LazyGit window in the current tab, if focused.
local function current_lazygit_window()
  local win = vim.api.nvim_get_current_win()
  local buf = vim.api.nvim_win_get_buf(win)
  return is_lazygit_buf(buf) and win or nil
end

-- Close the LazyGit window after a short delay.
local function close_lazygit_window(win)
  if not win or not vim.api.nvim_win_is_valid(win) then
    return
  end

  vim.defer_fn(function()
    if vim.api.nvim_win_is_valid(win) then
      pcall(vim.api.nvim_win_close, win, true)
    end
  end, 50)
end

-- Run open() in a normal window of this tab, then close the LazyGit float.
-- Without one, the float closes first and open() runs in the window below it.
local function in_this_tab(open)
  local lazygit_win = current_lazygit_window()
  local target = normal_window_in_current_tab()
  if target then
    vim.api.nvim_set_current_win(target)
    open()
    close_lazygit_window(lazygit_win)
  else
    close_lazygit_window(lazygit_win)
    vim.defer_fn(open, 60)
  end
end

-- Open a file in this tab, optionally at a line, closing the LazyGit float.
local function open_this_tab(path, line)
  local cmd = edit_cmd("edit", path, line)
  if cmd then in_this_tab(function() vim.cmd(cmd) end) end
end

-- Show a revision file alone (its working file is gone) as a read-only
-- scratch buffer, in this tab or a new tab; q closes it (the tab for E).
-- on_show gets the window that shows it.
local function open_revision(abs, lines, line, in_new_tab, on_show)
  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].modifiable = false
  vim.bo[buf].filetype = vim.filetype.match({ filename = abs, buf = buf }) or ""
  vim.keymap.set("n", "q", function()
    if in_new_tab and #vim.api.nvim_list_tabpages() > 1 then vim.cmd.tabclose() end
    vim.api.nvim_buf_delete(buf, { force = true })
  end, { buffer = buf, nowait = true })
  local function show()
    if in_new_tab then new_tab("tab sbuffer " .. buf) else vim.api.nvim_win_set_buf(0, buf) end
    pcall(vim.api.nvim_win_set_cursor, 0, { tonumber(line) or 1, 0 })
    on_show(vim.api.nvim_get_current_win())
  end
  if in_new_tab then show() else in_this_tab(show) end
  return buf
end

-- The name the file rel of commit has now: its renames since then, in order.
local function renamed_since(rel, commit, cwd)
  local lines = require("features.live_diff").git_lines({ "log", "--reverse", "-M", "--diff-filter=R", "--name-status", "--format=", commit .. "..HEAD" }, cwd)
  for _, line in ipairs(lines or {}) do
    local old, new = line:match("^R%d*\t([^\t]+)\t([^\t]+)$")
    if old == rel then rel = new end
  end
  return rel
end

-- The branch a commit came from: the first of refs (lazygit's local, remote and
-- tag selections, for a branch's commits) that holds it, else for a commit off
-- HEAD the branch git names it by; nil is the current branch.
local function branch_of(commit, refs, cwd)
  local function holds(ref)
    return vim.system({ "git", "merge-base", "--is-ancestor", commit, ref }, { cwd = cwd }):wait().code == 0
  end
  for ref in vim.gsplit(refs or "", ",", { trimempty = true }) do
    if holds(ref) then return ref end
  end
  if not holds("HEAD") then
    local name = (require("features.live_diff").git_lines({ "name-rev", "--name-only", "--refs=refs/heads/*", "--refs=refs/remotes/*", "--exclude=*/HEAD", commit }, cwd) or {})[1]
    return name and name ~= "undefined" and (name:gsub("^remotes/", ""):gsub("[~^].*$", "")) or nil
  end
end

-- Entry point of lazygit's e/E/D/C: the plain file, with diff a revision diff or
-- a diff against HEAD, or the revision file alone. opts: path (the file's name
-- at the commit), line, commit, source, refs (comma list), new_tab, diff
-- ("commit": the commit's own change, as in the file history), base (the ref
-- of LazyGit's diffing mode: D/C compare it with the commit, or with the
-- working file without one).
function M.open_file(opts)
  local abs = vim.fn.fnamemodify(opts.path, ":p")
  -- LazyGit maps the line onto the working file; 0 when the file is not
  -- there under that name, which leaves no line.
  local line = tonumber(opts.line)
  line = line and line > 0 and line or nil
  local live_diff = require("features.live_diff")
  local label = require("features.revision_label")
  local diff_bar = require("features.diff_bar")
  local cwd = live_diff.git_root(abs)
  local function rev_parse(rev) return (live_diff.git_lines({ "rev-parse", rev }, cwd) or {})[1] end
  local head = rev_parse("HEAD")
  local commit = opts.commit and rev_parse(opts.commit)
  local source = opts.source or commit and branch_of(commit, opts.refs, cwd)
  -- The working file: renamed since the commit, it has another name now.
  local work = abs
  if commit and not vim.uv.fs_stat(abs) then
    work = cwd .. "/" .. renamed_since(live_diff.relpath(cwd, abs), commit, cwd)
  end
  -- From a patch the selected lines place the cursor, as LazyGit's line is 0
  -- there for a file renamed since: found in the file at the commit (the
  -- parent holds removed lines), on the same text in `lines`.
  local function selected(lines)
    if not opts.selection then return end
    local function show(rev)
      local res = vim.system({ "git", "show", rev .. ":" .. live_diff.relpath(cwd, abs) }, { cwd = cwd, text = true }):wait()
      return res.code == 0 and vim.split((res.stdout:gsub("\n$", "")), "\n", { plain = true }) or nil
    end
    local rev = commit and show(commit)
    local at = rev and live_diff.selection_line(opts.selection, rev, show(commit .. "^"))
    if at then return live_diff.matching_line(rev, at, lines) end
    return live_diff.selection_line(opts.selection, lines)
  end
  -- Without a working file the revision file opens alone, even for HEAD (the
  -- Files panel, or the commit that deleted it).
  if (commit or head) and not vim.uv.fs_stat(work) then
    return live_diff.show_revision(commit or head, vim.fs.relpath(cwd, abs), cwd, function(lines, shown)
      if not lines then
        return vim.notify(("%s did not exist at %s"):format(opts.path, opts.commit or "HEAD"), vim.log.levels.WARN)
      end
      local win
      local buf = open_revision(abs, lines, line or selected(lines), opts.new_tab, function(w)
        win = w
        diff_bar.show(win, nil, cwd, { path = abs, ref = shown, branch = source })
      end)
      local tab = vim.api.nvim_get_current_tabpage()
      label.set(tab, abs, shown, source)
      -- The label and the bar go with the revision file.
      vim.api.nvim_create_autocmd("BufWinLeave", { buffer = buf, once = true, callback = function()
        label.set(tab)
        diff_bar.clear(win)
      end })
    end)
  end

  if not line and opts.selection then line = selected(vim.fn.readfile(work)) end
  if opts.new_tab then open_new_tab(work, line) else open_this_tab(work, line) end
  if not opts.diff then return end

  -- D on a commit selects the last change to the file before it, so the
  -- diff holds the commit's own changes. None (root, or the commit added or
  -- renamed the file): the commit itself.
  local base = opts.base and rev_parse(opts.base)
  -- The source belongs to the commit lazygit gave, not to others in the list.
  local function source_of(ref)
    return ref and commit and vim.startswith(commit, (ref:gsub("%^$", ""))) and source or nil
  end
  local tab = vim.api.nvim_get_current_tabpage()
  local on_quit = opts.new_tab and function()
    if vim.api.nvim_tabpage_is_valid(tab) and #vim.api.nvim_list_tabpages() > 1 then
      vim.cmd.tabclose(vim.api.nvim_tabpage_get_number(tab))
    end
  end or nil

  if opts.diff == "commit" and commit and not base then
    local items = live_diff.list_commits(commit, 150, cwd, abs) or {}
    return live_diff.pick({
      items = items,
      title = "Commit diff",
      keep_diff = true,
      left = live_diff.history_left(items),
      select = commit,
      focus_diff = true,
      line = line,
      selection = opts.selection,
      esc_keeps_diff = true,
      on_ref = function(ref) label.set(tab, work, ref, source_of(ref)) end,
      branch = source_of,
      on_quit = on_quit,
    })
  end

  local before = commit and (live_diff.list_commits(commit .. "^", 1, cwd, abs) or {})[1]
  if commit == head and not base then
    commit = nil
  end

  -- Untracked and unchanged files have nothing to diff against HEAD.
  if not base and not commit and not before and (not head or vim.system({ "git", "diff", "--quiet", "HEAD", "--", work }, { cwd = cwd }):wait().code == 0) then
    return
  end
  live_diff.pick({
    -- Commits of the file reachable from HEAD or from the commit, HEAD first.
    -- With a base the commit itself comes first: the right pane starts on the
    -- file as that commit has it, whichever commit changed it last.
    items = live_diff.with_branch_head(live_diff.list_commits({ "HEAD", commit }, 150, cwd, work) or {}, base and commit or "HEAD", cwd,
      live_diff.relpath(cwd, base and commit and abs or work)),
    title = base and ("Compare %s with"):format(opts.base) or "Diff against commit",
    keep_diff = true,
    worktree_row = true,
    left = base and { ref = base, branch = branch_of(base, opts.base, cwd), path = live_diff.path_at(base, live_diff.relpath(cwd, work), cwd) } or nil,
    select = base and (commit or "working") or before and before.ref or commit or head,
    focus_diff = true,
    line = line or not base and 1 or nil,
    selection = opts.selection,
    esc_keeps_diff = true,
    -- `file @base..@commit` or `file @base..working` with a base; else no
    -- label for HEAD or a closed diff.
    on_ref = function(ref)
      if base and ref then return label.set(tab, work, ("%s..%s"):format(opts.base, ref == "working" and ref or "@" .. ref)) end
      if not ref or vim.startswith(head, ref) then return label.set(tab) end
      label.set(tab, work, ref, source_of(ref))
    end,
    branch = source_of,
    on_quit = on_quit,
  })
end

-- Second message: LazyGit's edit with the path and line. After a recent e/E/D
-- it opens through the entry point; otherwise (the config file) it opens the
-- file in this tab as before.
function M.edit(path, line)
  follow_lazygit()
  local p = pending
  pending = nil
  if not p or vim.uv.now() - p.at > 5000 then
    return open_this_tab(path, line)
  end
  M.open_file({ path = path, line = line, commit = p.commit, source = p.source, refs = p.refs, new_tab = p.new_tab, diff = p.diff, base = p.base, selection = p.selection })
end

return M
