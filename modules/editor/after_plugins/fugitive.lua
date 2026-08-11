-- Extends fugitive
--
-- In the status window and in `G diff` views, <CR> opens the file under the
-- cursor in a split and <S-CR> in a tab, positioned on the line the cursor is
-- on. gf/gF do the same, overriding the global maps from 99_keymaps.lua.
-- <Leader>v goes one step further and leaves a review comment there.
--
-- Every line of a diff whose new side is the code you are working on resolves to
-- the working tree, including context lines and deletions, so review always lands
-- somewhere editable. That means `G diff` and `G diff --cached`, and also
-- `G diff origin...HEAD` -- the diff of a whole branch, which is the review this
-- exists for. It covers the headers too: a hunk header aims at the start of its
-- hunk, and a file header aims at the file's first hunk. Since `foldmethod` is
-- syntax for git buffers and the git syntax folds one level per file, a
-- collapsed file diff shows its `diff --git` line, so this is also what makes
-- <CR> work straight off a closed fold.
--
-- For a diff of history we defer to fugitive, which already translates a hunk line
-- to the right line of whichever blob it is showing. Feeding <Plug>fugitive:…
-- resolves at keypress time, so it does not matter whether this file runs before
-- or after fugitive installs its buffer local maps.
--
-- NOTE: this leans on `diff.mnemonicPrefix = true` (see modules/git.nix), which
-- is what labels the sides of a diff `i/` and `w/` so we can tell a diff of
-- uncommitted work from a diff between two revisions.

local FILE = "^diff %-%-git "
local BLOBS = "^index "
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
    return nil, "Not inside a file's diff"
  end

  local header = scanDown(fileStart + 1, NEW_SIDE, { FILE, HUNK })
  if header == 0 then
    return nil, "This file's diff has no +++ header"
  end

  local firstHunk = scanDown(header + 1, HUNK, { FILE })
  if firstHunk == 0 then
    return nil, "This file's diff has no hunks"
  end

  -- Nothing above the first `@@` carries a sigil, so the barrier stops this and
  -- leaves hunk at 0 for every one of a file's header lines -- `diff --git`,
  -- `index`, `old`/`new mode`, `--- `, `+++ `, and so on. They all aim at the
  -- file's first change.
  local hunk = scanUp(cursor, HUNK, { FILE })
  if hunk == 0 then
    return { fileStart = fileStart, header = header, hunk = firstHunk, upto = firstHunk }
  end

  return { fileStart = fileStart, header = header, hunk = hunk, upto = cursor }
end

-- The abbreviated hash of the new side's blob, off the file's `index` line. nil
-- when there is nothing to read one from: a mode-only change carries no `index`
-- line, and a merge's combined diff lists a hash per parent (`index a,b..c`),
-- which is not a shape worth interpreting.
local function newSideBlob(fileStart)
  local at = scanDown(fileStart + 1, BLOBS, { FILE, HUNK })
  if at == 0 then
    return nil
  end

  return vim.fn.getline(at):match("^index %x+%.%.(%x+)")
end

-- Whether `blob` is what HEAD holds at `file`, which is the question that decides
-- whether the working tree can stand in for the new side of a diff between two
-- revisions.
--
-- Asking about content rather than about which revisions were diffed is what keeps
-- this honest and is also what makes it survive its own output: leaving a review
-- comment edits the working tree, so the file stops matching the diff immediately,
-- but HEAD does not move and the answer does not change. A blob HEAD no longer has
-- is genuinely history -- some later commit rewrote those lines, and nothing on
-- disk descends from them.
local function isHeadBlob(blob, file)
  local result = vim.fn.FugitiveExecute({ "rev-parse", "--verify", "HEAD:" .. file })
  if result.exit_status ~= 0 then
    return false
  end

  return (result.stdout[1] or ""):sub(1, #blob) == blob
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

-- Where the cursor's position in the diff lives in the working tree, or nil and
-- the reason we cannot say for certain. <CR> only cares whether it resolved, but
-- a refusal to comment has to explain itself: every reason below is a case where
-- the working tree holds nothing the cursor could sensibly point at, and saying
-- so beats leaving you to guess which one you hit.
--
-- Fugitive only resolves `+` and `-` lines, and never to the working tree: on a
-- context line it falls back to `expand('<cfile>')` and opens a junk buffer named
-- after the word under the cursor, in a `G diff --cached` or a
-- `G diff origin...HEAD` it hands back a read only index blob, and on the headers
-- it opens a whole second diff via `Gdiffsplit!`.
local function workTreePosition()
  local at, reason = locate()
  if at == nil then
    return nil, reason
  end

  -- `w/` is the working tree (`G diff`) and `i/` the index (`G diff --cached`).
  -- Both describe uncommitted work, so the working tree holds the file you mean
  -- to edit.
  local header = vim.fn.getline(at.header)
  local side, file = header:match("^%+%+%+ ([iwb])/(.*)$")
  if file == nil then
    -- A deleted file's header is `+++ /dev/null`. Its lines only exist in the
    -- index, which is also where <CR> lands you, so there is nothing here to
    -- attach a comment to.
    if header:match("^%+%+%+ /dev/null") then
      return nil, "File is deleted, so it has no working tree lines"
    end

    return nil, "Cannot tell what the new side of this diff is"
  end

  -- `b/` is a commit's blob, which is what a diff between two revisions gets since
  -- git has no mnemonic prefix for that case: `G diff origin...HEAD` and
  -- `G diff main..HEAD`, but equally `G log -p` and `G show`. The working tree only
  -- stands in for a blob HEAD still holds -- for the branch diffs that is every
  -- file in them, and for a commit deep in history it is only the files nothing
  -- has touched since, whose lines really are still where the diff says.
  if side == "b" then
    local blob = newSideBlob(at.fileStart)
    if blob == nil then
      return nil, "Could not read the blobs this file's diff is between"
    end

    if not isHeadBlob(blob, file) then
      return nil, string.format("%s has been rewritten since this revision, so its lines have moved", file)
    end
  end

  local lnum = tonumber(vim.fn.getline(at.hunk):match("^@@+ %-%d+,?%d* %+(%d+)"))
  if lnum == nil then
    return nil, "Could not read this hunk's header"
  end

  -- Walk from the hunk header down, counting the lines that exist on the new
  -- side. Deletions do not advance it, so a `-` line resolves to wherever the
  -- deletion happened rather than to the removed text.
  for i = at.hunk + 1, at.upto - 1 do
    local sigil = vim.fn.getline(i):sub(1, 1)
    if sigil == " " or sigil == "+" then
      lnum = lnum + 1
    elseif sigil ~= "-" then
      return nil, "Cursor is past the end of the hunk"
    end
  end

  local path = repoPath(file)
  if path == nil then
    return nil, "Not in a git working tree"
  end

  if vim.fn.filereadable(path) == 0 then
    return nil, string.format("%s is not in the working tree", file)
  end

  -- Whatever the new side has at the cursor, which is a sounder anchor than the
  -- line number. Only lines that exist on the new side carry text worth matching:
  -- a deletion resolves to the gap it left, and the header lines resolve to a
  -- hunk they are nowhere near.
  local text = nil
  if at.upto == vim.fn.line(".") then
    local line = vim.fn.getline(at.upto)
    if line:sub(1, 1) == " " or line:sub(1, 1) == "+" then
      text = line:sub(2)
    end
  end

  -- A hunk that only removes lines is reported as `+N,0`, and a file emptied
  -- entirely as `+0,0`.
  return { path = path, lnum = math.max(lnum, 1), text = text }
end

-- The line of the current buffer holding `text`, searching outwards from `from`.
-- Falls back to `from` when there is no match nearby, clamped to a line that
-- exists: the file can have lost more than it gained since the diff was taken, and
-- `+N` past the end of a file is a no-op for :split but an error to set as a
-- cursor position.
local function nearestLine(text, from)
  local last = vim.fn.line("$")

  for offset = 0, 100 do
    for _, at in ipairs({ from - offset, from + offset }) do
      if at >= 1 and at <= last and vim.fn.getline(at) == text then
        return at
      end
    end
  end

  return math.min(from, last)
end

-- A diff is a snapshot, and the file moves on without it: review comments written
-- into the file (see lua/review.lua) push everything below them down, and an
-- agent working in the background does the same. So aim by line number, then slide
-- onto the nearest line whose text is what the diff said was there.
local function jump(splitCmd, position)
  vim.cmd(string.format("%s +%d %s", splitCmd, position.lnum, vim.fn.fnameescape(position.path)))

  if position.text ~= nil and vim.fn.getline(".") ~= position.text then
    vim.api.nvim_win_set_cursor(0, { nearestLine(position.text, position.lnum), 0 })
  end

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

-- Add a review comment (see lua/review.lua) for the line under the cursor.
-- The comment is an edit to the file, and a diff is not the file, so open the real
-- line first and comment from there.
--
-- That split is scaffolding, not somewhere to be: a review is a walk down the
-- diff, and one window left behind per comment would bury it (and eventually run
-- into `E36: Not enough room`). So it closes again once the comment window does,
-- leaving the cursor back in the diff. Nothing is lost by closing it, since the
-- comment is written to disk as it is added.
--
-- Unlike <CR> this refuses rather than guesses: where the new side is a blob HEAD
-- has since replaced, its line numbers say nothing about where that code lives now,
-- and a comment pointing at the wrong line is worse than no comment. So comment on
-- current work -- the status window, `G diff`, `G diff --cached`, or a branch diff
-- like `G diff origin...HEAD` -- and review superseded code by other means.
local function comment(splitCmd, fugitiveKey)
  local diffWin = vim.api.nvim_get_current_win()

  if vim.bo.filetype == "git" then
    local position, reason = workTreePosition()
    if position == nil then
      vim.notify(reason, vim.log.levels.WARN)
      return
    end

    jump(splitCmd, position)
  else
    -- The status window opens whatever the cursor was sitting on, and that is not
    -- always a file: a section header opens nothing and leaves us where we are,
    -- and the `Head:` line opens the commit. review.comment turns the second one
    -- down, since a fugitive:// URL is not a file it could write a comment into.
    feedFugitive(fugitiveKey, "mx")
  end

  local fileWin = vim.api.nvim_get_current_win()
  if fileWin == diffWin then
    vim.notify("Nothing here to open", vim.log.levels.WARN)
    return
  end

  require("review").comment({
    after = function()
      if vim.api.nvim_win_is_valid(fileWin) then
        pcall(vim.api.nvim_win_close, fileWin, false)
      end
      if vim.api.nvim_win_is_valid(diffWin) then
        vim.api.nvim_set_current_win(diffWin)
      end
    end,
  })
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
    map("<Leader>v", comment, "split", "<Plug>fugitive:o", "Comment on line under cursor")
  end,
})
