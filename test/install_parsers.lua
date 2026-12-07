-- Install every parser the tests need (test/helpers.lua) with nvim-treesitter,
-- and update any installed at another revision than nvim-treesitter pins.
--
--   nvim --headless -l test/install_parsers.lua    (or: make install-parsers)
--
-- Needs nvim-treesitter at the commit in test/nvim-treesitter.rev in a start
-- package, the tree-sitter CLI and a C compiler. Exits non-zero if any parser
-- fails to install.

package.path = vim.fn.fnamemodify(arg[0], ":p:h") .. "/?.lua;" .. package.path
local parsers = require("helpers").parsers

local ts = require("nvim-treesitter")
local ok = ts.install(parsers, { summary = true }):wait(600000)
  and ts.update(parsers, { summary = true }):wait(600000)
if not ok then
  io.stderr:write("install_parsers: at least one parser failed to install\n")
  os.exit(1)
end
