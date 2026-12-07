-- Minimal init.lua for testing
-- Provides a clean Neovim environment for running tests with plenary.nvim.
-- Works in both CI (packer-style paths) and local dev (lazy.nvim paths).

-- Add the plugin itself to runtimepath
vim.opt.rtp:prepend(".")

-- Try common installation locations for dependencies.
-- The first path that exists wins; duplicates in rtp are harmless.
local dependency_roots = {
  -- lazy.nvim (local dev)
  vim.fn.expand("~/.local/share/nvim/lazy"),
  -- packer start (CI)
  vim.fn.expand("~/.local/share/nvim/site/pack/packer/start"),
  -- packer opt
  vim.fn.expand("~/.local/share/nvim/site/pack/packer/opt"),
}

for _, root in ipairs(dependency_roots) do
  if vim.fn.isdirectory(root .. "/plenary.nvim") == 1 then
    vim.opt.rtp:append(root .. "/plenary.nvim")
  end
  if vim.fn.isdirectory(root .. "/nvim-treesitter") == 1 then
    vim.opt.rtp:append(root .. "/nvim-treesitter")
  end
end

-- Parsers are installed before the tests run (make install-parsers), not here.
-- Test helpers live in test/helpers.lua: require("helpers").
package.path = vim.fn.getcwd() .. "/test/?.lua;" .. package.path

-- Initialise the plugin with default options
require("myst-markdown").setup()

-- Disable distracting Neovim features during tests
vim.opt.swapfile = false
vim.opt.backup = false
vim.opt.writebackup = false

-- Convenience global for fixture paths
vim.g.myst_test_dir = vim.fn.getcwd() .. "/test"
