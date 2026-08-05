require("review").setup({
  keymaps = {
    -- Leader and localleader are both `\`, so review.nvim's default
    -- <localleader>c* family collides with <Leader>c ('"+y'): \ciw would be
    -- shadowed by "add issue", and every other \c<motion> would have to wait out
    -- timeoutlen. The readonly mode single keys cover the same ground -- i/d/e/F
    -- to add/delete/edit/file-comment, then <Tab> in the popup to pick a type.
    add_comment = false,
    add_note = false,
    add_suggestion = false,
    add_issue = false,
    add_praise = false,
    add_file_comment = false,
    delete_comment = false,
    edit_comment = false,
    -- sidekick.nvim is not installed; codecompanion is the LLM front end here
    send_sidekick = false,
  },
})
