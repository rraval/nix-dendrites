-- Review comments that live in the file they are about.
--
-- <Leader>v opens a floating window; what you write there is inserted below the
-- line under the cursor as a comment in that file's own syntax, marked `REVIEW:`.
-- The window is an ordinary buffer with unwritten changes, so it is saved and
-- dismissed like a commit message: ZZ (or :x, :wq) puts the comment in and closes,
-- ZQ throws it away, :w puts it in and stays. Nothing else can lose it, since
-- <Esc> and :q both refuse a buffer that has not been written.
--
-- From visual mode the note is about the selection rather than the line, and says
-- so by quoting it: part of a line comes back as the text itself, and a run of
-- lines as how many of them there are.
--
--     local ok = pcall(risky, arg)
--     -- REVIEW: (`pcall(risky`) swallows the error
--
-- An agent then reads the note where the code is, with everything around it,
-- instead of a `path:line` reference it has to go and resolve -- and it can strike
-- the comment as it deals with it. The marker is what makes them findable again,
-- by grep or by asking the agent.
--
-- The same keymap covers a Claude Code plan opened with Ctrl+G: that buffer is
-- markdown, so a note lands as `<!-- REVIEW: ... -->` beside the step it is about,
-- and the whole buffer goes back as the reply. Nothing to export, nothing to
-- paste. See after_plugins/fugitive.lua for reaching a line from a diff.

local M = {}

local MARKER = "REVIEW:"

local ns = vim.api.nvim_create_namespace("review")

-- Wrap `text` in the target's `commentstring`, indented to match the code it is
-- about. Continuation lines carry the comment syntax too but not the marker, so one
-- comment reads as one block and greps as one hit.
local function commentLines(text, target)
  -- Some filetypes have no comment syntax at all. A bare marked line is still the
  -- most readable thing to leave behind.
  local commentstring = target.commentstring
  if commentstring == "" then
    commentstring = "%s"
  end

  local function comment(body)
    -- gsub rather than format: a `%` in the comment would otherwise be read as a
    -- replacement, and `%s` is the only placeholder commentstring defines
    return target.indent .. (commentstring:gsub("%%s", function()
      return body
    end))
  end

  -- Quoted code the comment would close early takes the rest of the line out with
  -- it, so drop the quote rather than break the file. Only the paired
  -- commentstrings have anything to close.
  local closing = commentstring:match("%%s%s*(%S.*)$")
  local fragment = target.fragment
  if fragment ~= nil and closing ~= nil and fragment:find(closing, 1, true) then
    fragment = nil
  end

  -- What the note is about, when it is not just the line above it. A caret line
  -- would be the other way to point at part of a line, but the reader here is an
  -- agent: resolving carets means counting columns, and quoting the text does not.
  -- It also survives anything that reindents the comment, which carets do not.
  local scope = ""
  if fragment ~= nil then
    scope = string.format("(`%s`) ", fragment)
  elseif target.lines > 1 then
    scope = string.format("(%d lines above) ", target.lines)
  end

  local lines = {}

  for i, line in ipairs(vim.split(vim.trim(text), "\n", { plain = true })) do
    table.insert(lines, comment(i == 1 and string.format("%s %s%s", MARKER, scope, line) or "  " .. line))
  end

  return lines
end

-- Writing more than once is ordinary -- ZZ is a write, and so is the :w you do
-- halfway through a long note -- so the second write has to edit the comment the
-- first one left rather than leave another copy of it. The extmark is what
-- remembers where that was, and it keeps up with whatever else moves the file
-- around in between, an agent working in it included.
local function insertComment(target, text)
  local lines = commentLines(text, target)

  local from, to = target.lnum, target.lnum
  if target.mark ~= nil then
    local at = vim.api.nvim_buf_get_extmark_by_id(target.bufnr, ns, target.mark, { details = true })
    if at[1] ~= nil then
      from, to = at[1], at[3].end_row + 1
    end
  end

  vim.api.nvim_buf_set_lines(target.bufnr, from, to, false, lines)
  target.mark = vim.api.nvim_buf_set_extmark(target.bufnr, ns, from, 0, {
    end_row = from + #lines - 1,
    end_col = #lines[#lines],
  })

  -- Straight to disk: an agent reads files, not buffers, and the fugitive maps
  -- close the window they opened as soon as the comment is in.
  local written, err = pcall(function()
    vim.api.nvim_buf_call(target.bufnr, function()
      vim.cmd("silent update")
    end)
  end)

  local where = string.format("%s:%d", vim.fn.fnamemodify(vim.api.nvim_buf_get_name(target.bufnr), ":."), from + 1)
  if written then
    vim.notify(string.format("Review comment at %s", where), vim.log.levels.INFO)
  else
    vim.notify(string.format("Review comment at %s, but could not write it: %s", where, err), vim.log.levels.WARN)
  end
end

-- What the comment is about: the lines, and within a single line the text. Read
-- while the selection is still live, since `v` (where it started) and `.` (where
-- the cursor is) stop meaning anything once it is over -- and either of them can
-- be the end further down the file.
local function selection()
  local mode = vim.fn.mode()
  if mode ~= "v" and mode ~= "V" and mode ~= "\22" then
    local lnum = vim.fn.line(".")
    return { first = lnum, last = lnum }
  end

  local from, to = vim.fn.getpos("v"), vim.fn.getpos(".")
  if from[2] > to[2] or (from[2] == to[2] and from[3] > to[3]) then
    from, to = to, from
  end

  -- Leaving the window with the selection still up hangs it over whatever we come
  -- back to
  vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<Esc>", true, false, true), "nx", false)

  local sel = { first = from[2], last = to[2] }

  -- A fragment only means anything inside one line, and `V` takes whole lines by
  -- definition. `$` in visual mode parks the column past the end of the line, and
  -- 'selection' decides whether the far end is part of the selection or one past
  -- it.
  if sel.first == sel.last and mode ~= "V" then
    local line = vim.fn.getline(sel.first)
    local last = math.min(to[3], #line)
    if vim.o.selection == "exclusive" then
      last = last - 1
    end

    -- Selecting the whole line says no more than putting the cursor on it does,
    -- and the comment goes directly underneath either way
    local fragment = vim.trim(line:sub(from[3], last))
    if fragment ~= "" and fragment ~= vim.trim(line) then
      sel.fragment = fragment
    end
  end

  return sel
end

-- A comment you are still writing is a buffer with unwritten changes, and Vim
-- already knows not to throw one of those away. `acwrite` is what makes it that
-- rather than a scratch buffer -- there is no file behind `name`, so the
-- BufWriteCmd below is what a write means -- and `wipe` denies it the hidden state
-- Vim would otherwise quietly park it in, which is what leaves E37 as the answer
-- to every way out that is not a write or a `:q!`.
--
-- Writing does not close the window, which is what lets ZZ and :wq mean what they
-- mean everywhere else: their write runs first and their close runs after it, and
-- a write that closed the window itself would leave the close to land on whatever
-- window came next.
local function openCommentWindow(name, title, onConfirm, after)
  local width = math.min(80, math.floor(vim.o.columns * 0.8))
  local height = math.min(10, math.floor(vim.o.lines * 0.4))

  local bufnr = vim.api.nvim_create_buf(false, true)
  vim.bo[bufnr].buftype = "acwrite"
  vim.bo[bufnr].bufhidden = "wipe"
  vim.bo[bufnr].filetype = "markdown"
  -- `:w` wants something to write to even when a BufWriteCmd is going to answer it
  vim.api.nvim_buf_set_name(bufnr, name)

  local winid = vim.api.nvim_open_win(bufnr, true, {
    relative = "editor",
    width = width,
    height = height,
    row = math.floor((vim.o.lines - height) / 2),
    col = math.floor((vim.o.columns - width) / 2),
    style = "minimal",
    border = "rounded",
    title = string.format(" %s ", title),
    title_pos = "center",
    footer = " ZZ save   ZQ discard ",
    footer_pos = "center",
  })

  vim.wo[winid].wrap = true
  vim.wo[winid].linebreak = true

  vim.api.nvim_create_autocmd("BufWriteCmd", {
    buffer = bufnr,
    callback = function()
      local text = vim.trim(table.concat(vim.api.nvim_buf_get_lines(bufnr, 0, -1, false), "\n"))
      if text == "" then
        vim.notify("Empty comment, nothing added", vim.log.levels.INFO)
      else
        onConfirm(text)
      end

      -- Written, as far as this buffer is concerned, so ZZ's close can go ahead
      -- and the next :q has nothing to object to
      vim.bo[bufnr].modified = false
    end,
  })

  -- However the window goes -- saved, discarded, closed -- whoever opened one to
  -- get here can take it down again. Scheduled because `after` closes and switches
  -- windows, which is not allowed from inside the autocmd tearing this one down.
  if after ~= nil then
    vim.api.nvim_create_autocmd("BufWipeout", {
      buffer = bufnr,
      callback = function()
        vim.schedule(after)
      end,
    })
  end

  vim.cmd("startinsert")
end

-- opts.after runs once the comment window is gone, whether a comment was written
-- or not, and also when there was nowhere to write one.
function M.comment(opts)
  opts = opts or {}

  local bufnr = vim.api.nvim_get_current_buf()
  local path = vim.api.nvim_buf_get_name(bufnr)
  -- Before anything that might return early, so a refusal still puts visual mode
  -- down rather than leaving the selection up
  local sel = selection()

  -- The comment is an edit to a file, so there has to be one: a `diffview://`
  -- side, an oil listing, a terminal or a scratch buffer has nothing to write to.
  if vim.fn.filereadable(path) == 0 then
    vim.notify("Nothing to comment on here", vim.log.levels.WARN)
    if opts.after ~= nil then
      opts.after()
    end
    return
  end

  -- All of this has to be read before the floating window takes the cursor. The
  -- comment follows the last line it is about and takes the indent of the first,
  -- which for anything but a multi-line selection is the same line.
  local target = {
    bufnr = bufnr,
    lnum = sel.last,
    lines = sel.last - sel.first + 1,
    fragment = sel.fragment,
    indent = vim.fn.getline(sel.first):match("^%s*"),
    commentstring = vim.bo.commentstring,
  }

  local where = tostring(sel.first)
  if sel.last ~= sel.first then
    where = string.format("%d-%d", sel.first, sel.last)
  end

  local title = string.format("Review %s:%s", vim.fn.fnamemodify(path, ":t"), where)
  local name = string.format("review://%s:%s", vim.fn.fnamemodify(path, ":."), where)
  openCommentWindow(name, title, function(text)
    insertComment(target, text)
  end, opts.after)
end

return M
