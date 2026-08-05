-- Review comments that never touch the file being reviewed: postilla puts each
-- one in a floating markdown buffer, marks where it landed with virtual text,
-- and dumps them all as markdown at the end. See after_plugins/fugitive.lua for
-- adding one from a diff.
--
-- Two gaps filled here:
--
--   * postilla anchors an exported comment as `path:line`. That works for files
--     in the repository, but a Claude Code plan opened with Ctrl+G is a throwaway
--     temp file whose lines the model has never seen, so the anchor is noise.
--     Quote the annotated line instead, which is something the model can find in
--     what it just wrote -- and for real files it survives the line moving
--     underneath a long review.
--   * postilla only exports to the clipboard, which is what you want for pasting
--     into Claude Code's feedback prompt. With Ctrl+G the buffer *is* the
--     message, so :ReviewInsert appends the comments to it directly instead.
--
-- Both walk `postilla.state` rather than calling postilla, which exposes no API
-- for either. The fields used -- file, line, target, comment -- are the ones
-- postilla itself writes to its session file, so they are the most stable
-- internals on offer.

require("postilla").setup()

-- Comments in reading order. postilla stores them in the order they were added,
-- which for a file skimmed out of order is not the order they should be read in.
local function sortedComments()
  local entries = {}

  for index, comment in ipairs(require("postilla.state").comments) do
    table.insert(entries, { comment = comment, index = index })
  end

  table.sort(entries, function(left, right)
    if left.comment.file ~= right.comment.file then
      return left.comment.file < right.comment.file
    end

    local leftLine = left.comment.start_line or left.comment.line
    local rightLine = right.comment.start_line or right.comment.line
    if leftLine ~= rightLine then
      return leftLine < rightLine
    end

    -- table.sort is not stable, so two comments on one line need a tiebreak
    return left.index < right.index
  end)

  local comments = {}
  for _, entry in ipairs(entries) do
    table.insert(comments, entry.comment)
  end

  return comments
end

-- postilla records a path relative to the repository root, or an absolute one for
-- anything outside it. A plan handed over by Ctrl+G lives in a temp directory, so
-- all its path says is which temp directory; the basename is enough to tell two
-- annotated buffers apart.
local function displayPath(file)
  if vim.startswith(file, "/") then
    return vim.fs.basename(file)
  end

  return file
end

local function build()
  local blocks = {}

  for _, comment in ipairs(sortedComments()) do
    local lines = {
      string.format("## %s:%d", displayPath(comment.file), comment.start_line or comment.line),
    }

    local target = vim.trim(comment.target or "")
    if target ~= "" then
      table.insert(lines, "> " .. target)
      table.insert(lines, "")
    end

    for _, line in ipairs(vim.split(comment.comment, "\n", { plain = true })) do
      -- a comment of its own that starts with `##` would read as the header of
      -- the next block, so push it out of column one
      if vim.startswith(vim.trim(line), "## ") then
        line = " " .. line
      end
      table.insert(lines, line)
    end

    table.insert(blocks, table.concat(lines, "\n"))
  end

  if #blocks == 0 then
    vim.notify("No review comments", vim.log.levels.INFO)
    return nil
  end

  return table.concat(blocks, "\n\n"), #blocks
end

-- Drops the virtual text and the session file. postilla has no "exported it
-- myself" path, so this is `done` minus the export it would have written.
local function clear()
  require("postilla").abort()
end

local function copy()
  local output, count = build()
  if output == nil then
    return
  end

  vim.fn.setreg("+", output)
  clear()
  vim.notify(string.format("Copied %d review comment(s)", count), vim.log.levels.INFO)
end

local function insert()
  local output, count = build()
  if output == nil then
    return
  end

  local lines = { "", "---", "", "Review comments, each quoting the line it applies to:", "" }
  vim.list_extend(lines, vim.split(output, "\n", { plain = true }))
  vim.api.nvim_buf_set_lines(0, -1, -1, false, lines)

  clear()
  vim.notify(string.format("Appended %d review comment(s)", count), vim.log.levels.INFO)
end

-- postilla anchors a comment to the path of the buffer the cursor is in, so a
-- buffer that is not a file -- a `diffview://` side, oil, a terminal -- would be
-- recorded as a path nothing downstream can act on. after_plugins/fugitive.lua
-- goes through here for the same reason.
local function comment()
  if vim.fn.filereadable(vim.api.nvim_buf_get_name(0)) == 0 then
    vim.notify("Nothing to comment on here", vim.log.levels.WARN)
    return
  end

  require("postilla").comment()
end

vim.api.nvim_create_user_command("ReviewComment", comment, {
  desc = "Comment on the line under the cursor",
})

vim.api.nvim_create_user_command("ReviewCopy", copy, {
  desc = "Copy review comments to the clipboard and clear them",
})

vim.api.nvim_create_user_command("ReviewInsert", insert, {
  desc = "Append review comments to this buffer and clear them",
})
