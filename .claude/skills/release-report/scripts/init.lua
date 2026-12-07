-- Minimal config for one render (render.sh sets the environment):
--   MYST_PLUGIN  the plugin checkout to load, first on 'runtimepath'
--   NVIM_TS      an nvim-treesitter checkout to append to 'runtimepath', or empty
--   SETUP        "1" to call require("myst-markdown").setup()
--   SCHEME       the colour scheme
-- Parsers come from the data directory (XDG_DATA_HOME), the same for every ref.
local env = vim.env
vim.opt.rtp:prepend(env.MYST_PLUGIN)
if env.NVIM_TS and env.NVIM_TS ~= "" then
  vim.opt.rtp:append(env.NVIM_TS)
end
-- Neovim 0.12 moved tohtml into an optional package; on 0.11 it is always there.
pcall(vim.cmd.packadd, "nvim.tohtml")
vim.cmd("set termguicolors background=dark number noswapfile shadafile=NONE")
vim.cmd.colorscheme(env.SCHEME)
-- The cursor sits on line 1; keep its number the same colour as the others.
vim.api.nvim_set_hl(0, "CursorLineNr", { link = "LineNr" })
if env.SETUP == "1" then
  require("myst-markdown").setup()
end
