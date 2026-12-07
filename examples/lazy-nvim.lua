-- Complete lazy.nvim Plugin Specification
-- Copy this to your lazy.nvim plugin configuration

return {
  'QuantEcon/myst-markdown-tree-sitter.nvim',

  -- Install the latest release
  version = "*",

  -- Dependencies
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
    
    -- Optional: Add keymaps
    vim.keymap.set('n', '<leader>mi', ':MystInfo<CR>', 
      { desc = 'MyST: Show info', silent = true })
    vim.keymap.set('n', '<leader>ms', ':MystStatus<CR>', 
      { desc = 'MyST: Check status', silent = true })
    vim.keymap.set('n', '<leader>md', ':MystDebug<CR>', 
      { desc = 'MyST: Debug info', silent = true })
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
--     dependencies = { 'nvim-treesitter/nvim-treesitter' },
--     ft = { "markdown", "myst" },
--     config = function()
--       require('myst-markdown').setup()
--     end,
--   },
--   -- ... other plugins ...
-- })
