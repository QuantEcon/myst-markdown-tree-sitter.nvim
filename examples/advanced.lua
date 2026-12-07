-- Advanced MyST Markdown Configuration
-- Configuration with every documented option set to its default

require('myst-markdown').setup({
  -- Show verbose debug messages
  debug = false,  -- Default: false

  -- The filetype MyST files get: "myst", or "markdown" to keep markdown's for
  -- tools that only know markdown (vim.b.myst marks MyST buffers either way)
  filetype = "myst",  -- Default: "myst"

  -- Filetype detection settings, read each time a markdown file opens
  detection = {
    -- Number of lines, from the top of the file, to scan for MyST patterns
    -- Increase if MyST directives appear later in your files
    -- Decrease to treat fewer files as MyST
    scan_lines = 50,  -- Default: 50

    -- Lua patterns matched against each scanned line; a match under any key
    -- makes the file MyST. A key set here replaces that default pattern, a
    -- key set to false turns it off, and a key of your own adds one. A
    -- pattern that is empty, malformed, or matches an empty line is an error.
    patterns = {
      code_cell = "^ ? ? ?```+{code%-cell}",            -- Default
      myst_directive = "^ ? ? ?```+{[%w%-_:]+}",        -- Default
      tilde_directive = "^ ? ? ?~~~+{[%w%-_:]+}",       -- Default
      colon_directive = "^ ? ? ?:::+{[%w%-_:]+}",       -- Default
      standalone_directive = "^{[%w%-_:]+}`",           -- Default
      jupytext = "^%s*format_name:%s*myst%s*$",         -- Default
    },
  },
})

-- Optional: Add a keymap for the health check
vim.keymap.set('n', '<leader>mh', ':checkhealth myst-markdown<CR>', { desc = 'MyST: Health check' })

-- Optional: Restyle math. {math}, $$ and ```latex blocks share @markup.math,
-- so one highlight group changes all three
vim.api.nvim_set_hl(0, '@markup.math', { link = 'Special' })
