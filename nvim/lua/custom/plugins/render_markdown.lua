-- Markdown rendering / preview inside Neovim (render-markdown.nvim)
-- Requires the `markdown` and `markdown_inline` treesitter parsers (installed in init.lua)

vim.pack.add {
  'https://github.com/MeanderingProgrammer/render-markdown.nvim',
}

require('render-markdown').setup {
  -- Render markdown buffers by default.
  enabled = true,
  -- Keep raw markdown in insert mode for editing; render in the remaining modes.
  render_modes = { 'n', 'v', 'c', 't' },
}

-- Toggle the rendered preview in the current buffer.
vim.keymap.set('n', '<leader>mp', function() require('render-markdown').toggle() end, { desc = 'Markdown: Toggle preview' })

-- Show a read-only rendered preview in a split to the side.
vim.keymap.set('n', '<leader>mP', function() require('render-markdown').preview() end, { desc = 'Markdown: Preview in split' })
