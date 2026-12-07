-- MyST Markdown detection and performance settings
--
-- Detection reads only the first lines of a file. When a .md file opens, the
-- plugin reads its first 50 lines, whatever the options below say. These
-- options apply only to the re-check that setup() adds for buffers whose
-- filetype becomes markdown (see :help myst-markdown-detection).

require('myst-markdown').setup({
  performance = {
    -- Cache the re-check's result per buffer (the default)
    cache_enabled = true,
  },
})

-- Optional: Lazy load the plugin only for markdown files
-- This is configured in your plugin manager, not here
-- See examples/lazy-nvim.lua for details
