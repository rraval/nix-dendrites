-- Extends fugitive
--
-- In the status window and in `G diff` views, <CR> opens the file under the
-- cursor in a split and <S-CR> in a tab, positioned on the line the cursor is
-- on. gf/gF do the same, overriding the global maps from 99_keymaps.lua.
-- <Leader>vc goes one step further and leaves a review comment there.
--
-- Inside a diff of uncommitted work every line resolves to the working tree,
-- including context lines and deletions, so review always lands somewhere
-- editable. That covers the headers too: a hunk header aims at the start of its
-- hunk, and a file header aims at the file's first hunk. Since `foldmethod` is
-- syntax for git buffers and the git syntax folds one level per file, a
-- collapsed file diff shows its `diff --git` line, so this is also what makes
-- <CR> work straight off a closed fold.
--
-- Everywhere else we defer to fugitive, which already translates a hunk line to
-- the right line of whichever blob it is showing. Feeding <Plug>fugitive:…
-- resolves at keypress time, so it does not matter whether this file runs before
-- or after fugitive installs its buffer local maps.
--
-- NOTE: this leans on `diff.mnemonicPrefix = true` (see modules/git.nix), which
-- is what labels the sides of a diff `i/` and `w/` so we can tell uncommitted
-- work from history.

local FILE = "^diff %-%-git "
local NEW_SIDE = "^%+%+%+ "
local HUNK = "^@@"

local function matchesAny(line, patterns)
  for _, pattern in ipairs(patterns) do
    if line:match(pattern) then
      return true
    end
  end

  return false
end

-- First line at or after `from` matching `pattern`, giving up at `barriers`.
local function scanDown(from, pattern, barriers)
  for i = from, vim.fn.line("$") do
    local line = vim.fn.getline(i)
    if line:match(pattern) then
      return i
    end
    if matchesAny(line, barriers) then
      return 0
    end
  end

  return 0
end

-- First line at or before `from` matching `pattern`, giving up at `barriers`.
local function scanUp(from, pattern, barriers)
  for i = from, 1, -1 do
    local line = vim.fn.getline(i)
    if line:match(pattern) then
      return i
    end
    if matchesAny(line, barriers) then
      return 0
    end
  end

  return 0
end

-- The `+++` header of the file the cursor is in and the `@@` header of the hunk
-- to aim at, plus the line to stop counting at.
--
-- Everything hangs off the file's own `diff --git` line rather than off what the
-- cursor line looks like, because the sigils are ambiguous: deleting a line of
-- Lua or SQL beginning with `--` renders as `--- ...`, which is indistinguishable
-- from an old side header. Whether the cursor sits above or below the file's
-- first `@@` settles it instead, and that costs nothing extra to determine.
local function locate()
  local cursor = vim.fn.line(".")

  local fileStart = scanUp(cursor, FILE, {})
  if fileStart == 0 then
    return nil
  end

  local header = scanDown(fileStart + 1, NEW_SIDE, { FILE, HUNK })
  if header == 0 then
    return nil
  end

  local firstHunk = scanDown(header + 1, HUNK, { FILE })
  if firstHunk == 0 then
    return nil
  end

  -- Nothing above the first `@@` carries a sigil, so the barrier stops this and
  -- leaves hunk at 0 for every one of a file's header lines -- `diff --git`,
  -- `index`, `old`/`new mode`, `--- `, `+++ `, and so on. They all aim at the
  -- file's first change.
  local hunk = scanUp(cursor, HUNK, { FILE })
  if hunk == 0 then
    return { header = header, hunk = firstHunk, upto = firstHunk }
  end

  return { header = header, hunk = hunk, upto = cursor }
end

-- Diff paths are relative to the repository root, so they cannot just be handed
-- to :split, which would resolve them against the current directory.
local function repoPath(file)
  local tree = vim.fn.FugitiveWorkTree()
  if tree == "" then
    return nil
  end

  return tree .. "/" .. file
end

-- Where the cursor's position in the diff lives in the working tree, or nil if
-- we cannot say for certain.
--
-- Fugitive only resolves `+` and `-` lines, and only ever to the blob the diff
-- was taken against: on a context line it falls back to `expand('<cfile>')` and
-- opens a junk buffer named after the word under the cursor, in a
-- `G diff --cached` it hands back a read only index blob, and on the headers it
-- opens a whole second diff via `Gdiffsplit!`.
local function workTreePosition()
  local at = locate()
  if at == nil then
    return nil
  end

  -- `w/` is the working tree (`G diff`) and `i/` the index (`G diff --cached`).
  -- Both describe uncommitted work, so the working tree holds the file you mean
  -- to edit. `G log -p` and `G show` label the new side `b/`, where a working
  -- tree line number would be meaningless, so fugitive keeps those. A deleted
  -- file's header is `+++ /dev/null`, which matches neither.
  local file = vim.fn.getline(at.header):match("^%+%+%+ [iw]/(.*)$")
  if file == nil then
    return nil
  end

  local lnum = tonumber(vim.fn.getline(at.hunk):match("^@@+ %-%d+,?%d* %+(%d+)"))
  if lnum == nil then
    return nil
  end

  -- Walk from the hunk header down, counting the lines that exist on the new
  -- side. Deletions do not advance it, so a `-` line resolves to wherever the
  -- deletion happened rather than to the removed text.
  for i = at.hunk + 1, at.upto - 1 do
    local sigil = vim.fn.getline(i):sub(1, 1)
    if sigil == " " or sigil == "+" then
      lnum = lnum + 1
    elseif sigil ~= "-" then
      -- ran off the end of the hunk
      return nil
    end
  end

  local path = repoPath(file)
  if path == nil or vim.fn.filereadable(path) == 0 then
    return nil
  end

  -- A hunk that only removes lines is reported as `+N,0`, and a file emptied
  -- entirely as `+0,0`.
  return { path = path, lnum = math.max(lnum, 1) }
end

local function jump(splitCmd, position)
  vim.cmd(string.format("%s +%d %s", splitCmd, position.lnum, vim.fn.fnameescape(position.path)))
  vim.cmd("normal! zv")
end

-- `mode` is nvim_feedkeys'; "x" on top of "m" drains the typeahead before
-- returning, which anything that has to run after the file is open needs.
local function feedFugitive(fugitiveKey, mode)
  vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes(fugitiveKey, true, false, true), mode, false)
end

local function open(splitCmd, fugitiveKey)
  -- The status window resolves every case correctly on its own, including
  -- context lines inside an inline diff expanded with `=`.
  if vim.bo.filetype == "git" then
    local position = workTreePosition()
    if position ~= nil then
      jump(splitCmd, position)
      return
    end
  end

  feedFugitive(fugitiveKey, "m")
end

-- Add a review comment (see plugin/50_postilla.lua) for the line under the
-- cursor. postilla anchors a comment to the buffer the cursor is in, and a diff is
-- not the file, so open the real line first and comment from there.
--
-- Unlike <CR> this refuses rather than guesses: in a `G log -p` or `G show` the
-- new side is a commit's blob, whose line numbers say nothing about where that
-- code lives now, and a comment pointing at the wrong line is worse than no
-- comment. Comment on uncommitted work -- `G diff`, `G diff --cached`, or the
-- status window -- and review history by other means.
local function comment(splitCmd, fugitiveKey)
  if vim.bo.filetype == "git" then
    local position = workTreePosition()
    if position == nil then
      vim.notify("Can only comment on uncommitted changes", vim.log.levels.WARN)
      return
    end

    jump(splitCmd, position)
  else
    -- The status window opens whatever the cursor was sitting on, and that is not
    -- always a file: a section header opens nothing and leaves us where we are,
    -- and the `Head:` line opens the commit. :ReviewComment turns both down,
    -- since a fugitive:// URL is not a path anything downstream can act on.
    feedFugitive(fugitiveKey, "mx")
  end

  vim.cmd("ReviewComment")
end

vim.api.nvim_create_autocmd("FileType", {
  pattern = { "git", "fugitive" },
  callback = function(ev)
    local function map(lhs, action, splitCmd, fugitiveKey, desc)
      vim.keymap.set("n", lhs, function()
        action(splitCmd, fugitiveKey)
      end, { buffer = ev.buf, desc = desc })
    end

    map("<CR>", open, "split", "<Plug>fugitive:o", "Open file under cursor in split")
    map("gf", open, "split", "<Plug>fugitive:o", "Open file under cursor in split")
    map("<S-CR>", open, "tabedit", "<Plug>fugitive:O", "Open file under cursor in tab")
    map("gF", open, "tabedit", "<Plug>fugitive:O", "Open file under cursor in tab")
    map("<Leader>vc", comment, "split", "<Plug>fugitive:o", "Comment on line under cursor")
  end,
})
