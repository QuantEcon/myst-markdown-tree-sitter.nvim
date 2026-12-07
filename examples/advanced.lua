-- Advanced MyST Markdown Configuration
-- Configuration with every documented option set to its default

require('myst-markdown').setup({
  -- Show verbose debug messages
  debug = false,  -- Default: false

  -- Filetype detection settings. When a .md file opens, the plugin reads its
  -- first 50 lines whatever these say; they apply to the re-check that setup()
  -- adds for buffers whose filetype becomes markdown.
  detection = {
    -- Number of lines the re-check reads
    -- Increase if MyST directives appear later in your files
    scan_lines = 50,  -- Default: 50
  },

  -- Performance tuning
  performance = {
    -- Cache the re-check's result per buffer
    cache_enabled = true,  -- Default: true
  },
})

-- Optional: Add a keymap for the health check
vim.keymap.set('n', '<leader>mh', ':checkhealth myst-markdown<CR>', { desc = 'MyST: Health check' })

-- Optional: Restyle math. {math}, $$ and ```latex blocks share @markup.math,
-- so one highlight group changes all three
vim.api.nvim_set_hl(0, '@markup.math', { link = 'Special' })
