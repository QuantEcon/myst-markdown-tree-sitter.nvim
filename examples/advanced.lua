-- Advanced MyST Markdown Configuration
-- Configuration with every documented option set to its default

require('myst-markdown').setup({
  -- Show verbose debug messages
  debug = false,  -- Default: false

  -- Filetype detection settings
  detection = {
    -- Number of lines from the beginning of file to scan for MyST patterns
    -- Increase if MyST directives appear later in your files
    -- Decrease for faster detection on large files
    scan_lines = 50,  -- Default: 50
  },

  -- Performance tuning
  performance = {
    -- Enable caching of filetype detection results
    -- Prevents re-scanning files unnecessarily
    cache_enabled = true,  -- Default: true
  },
})

-- Optional: Add a keymap for the health check
vim.keymap.set('n', '<leader>mh', ':checkhealth myst-markdown<CR>', { desc = 'MyST: Health check' })

-- Optional: Restyle math. {math}, $$ and ```latex blocks share @markup.math,
-- so one highlight group changes all three
vim.api.nvim_set_hl(0, '@markup.math', { link = 'Special' })
