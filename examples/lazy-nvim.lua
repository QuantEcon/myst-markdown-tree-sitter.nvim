-- Complete lazy.nvim Plugin Specification
-- Copy this to your lazy.nvim plugin configuration
--
-- nvim-treesitter is optional. Neovim 0.11 and later ship the markdown parsers
-- this plugin needs; you need nvim-treesitter, or another way to install
-- parsers, only for code-cell languages Neovim doesn't ship, such as `python`,
-- and for `latex` in `{math}` blocks.

return {
  'QuantEcon/myst-markdown-tree-sitter.nvim',

  -- Install the latest release
  version = "*",

  -- Lazy load only for markdown and myst files
  ft = { "markdown", "myst" },
  
  -- Plugin configuration
  config = function()
    require('myst-markdown').setup({
      detection = {
        scan_lines = 50,
      },
      performance = {
        cache_enabled = true,
      },
    })
    
    -- Optional: Add a keymap for the health check
    vim.keymap.set('n', '<leader>mh', ':checkhealth myst-markdown<CR>',
      { desc = 'MyST: Health check', silent = true })
  end,
  
  -- Optional: Test unreleased changes from a branch (remove `version` above)
  -- branch = 'branch-name',

  -- Optional: Pin to a specific commit (remove `version` above)
  -- commit = 'abc123',
}

-- If you prefer inline plugin specs, add this to your lazy.nvim setup:
--
-- require('lazy').setup({
--   -- ... other plugins ...
--   {
--     'QuantEcon/myst-markdown-tree-sitter.nvim',
--     version = "*",
--     ft = { "markdown", "myst" },
--     config = function()
--       require('myst-markdown').setup()
--     end,
--   },
--   -- ... other plugins ...
-- })
