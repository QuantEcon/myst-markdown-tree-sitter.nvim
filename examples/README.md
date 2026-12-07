# MyST Markdown Configuration Examples

This directory contains example configurations for various use cases.

## Examples

- **[basic.lua](basic.lua)** - Minimal setup (recommended starting point)
- **[advanced.lua](advanced.lua)** - Every documented option, plus keymaps and a highlight override
- **[performance.lua](performance.lua)** - What detection reads, and the cache setting
- **[jupyter.lua](jupyter.lua)** - A longer detection scan for notebooks with long front matter, and commented-out pointers to molten.nvim (running cells) and jupytext (pairing with `.ipynb` files)
- **[lazy-nvim.lua](lazy-nvim.lua)** - Complete lazy.nvim plugin spec
- **[with-lsp.lua](with-lsp.lua)** - Integration with LSP and other tools

## Usage

Copy the relevant example to your Neovim configuration file (usually `~/.config/nvim/init.lua` or `~/.config/nvim/lua/plugins/myst-markdown.lua` for lazy.nvim).

Adjust settings as needed for your workflow.
