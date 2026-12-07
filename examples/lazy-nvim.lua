-- Complete lazy.nvim Plugin Specification
-- Copy this to your lazy.nvim plugin configuration

return {
  'QuantEcon/myst-markdown-tree-sitter.nvim',

  -- Install the latest release
  version = "*",

  -- Optional on Neovim 0.10+, which ships the markdown parsers; installs
  -- the parsers code cells use, such as python (:TSInstall python)
  dependencies = {
    'nvim-treesitter/nvim-treesitter',
  },
  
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
--     dependencies = { 'nvim-treesitter/nvim-treesitter' }, -- optional on Neovim 0.10+
--     ft = { "markdown", "myst" },
--     config = function()
--       require('myst-markdown').setup()
--     end,
--   },
--   -- ... other plugins ...
-- })
