# myst-markdown-tree-sitter.nvim

A MyST Markdown plugin for neovim with tree-sitter backend support.

This plugin provides syntax highlighting and filetype detection for [MyST (Markedly Structured Text)](https://mystmd.org/) markdown files in Neovim. It extends the standard markdown highlighting with MyST-specific features like `{code-cell}` and `{math}` directives.

## Features

- **Automatic filetype detection** for MyST markdown files
- **Code directive highlighting** with language-specific syntax highlighting for `{code-cell}`, `{code-block}`, `{code}` and `{sourcecode}` directives
- **Math directive highlighting** with LaTeX syntax highlighting for `{math}` directives
- **Tree-sitter integration** for robust parsing
- **Markdown compatibility** - works alongside existing markdown features
- **Modular architecture** with clean separation of concerns
- **Comprehensive testing** with 170+ tests covering directives, edge cases, and performance
- **Vim help documentation** - Access via `:help myst-markdown`
- **Configuration examples** - See `examples/` directory for common use cases

## Installation

### Using [lazy.nvim](https://github.com/folke/lazy.nvim)

```lua
{
  "QuantEcon/myst-markdown-tree-sitter.nvim",
  version = "*", -- latest release
  dependencies = { "nvim-treesitter/nvim-treesitter" }, -- optional on Neovim 0.10+
  ft = { "markdown", "myst" },
  config = function()
    require("myst-markdown").setup()
  end,
}
```

- `version = "*"` installs the latest release; remove it to follow this repository's `main` branch
- `dependencies` adds nvim-treesitter, which installs parsers with `:TSInstall`; [Requirements](#requirements) says when you need it
- `ft = { "markdown", "myst" }` loads the plugin only when you open a markdown or MyST file
- `config` calls `setup()` when the plugin loads; see [Configuration](#configuration) for its options

### Using [packer.nvim](https://github.com/wbthomason/packer.nvim)

```lua
use {
  'QuantEcon/myst-markdown-tree-sitter.nvim',
  requires = {'nvim-treesitter/nvim-treesitter'}, -- optional on Neovim 0.10+
  config = function()
    require('myst-markdown').setup()
  end
}
```

### Testing from a Specific Branch

To test unreleased changes from a specific branch (useful for testing fixes before they're merged):

#### Using [lazy.nvim](https://github.com/folke/lazy.nvim)

```lua
{
  'QuantEcon/myst-markdown-tree-sitter.nvim',
  branch = 'branch-name',  -- Replace with the actual branch name
  dependencies = {'nvim-treesitter/nvim-treesitter'}, -- optional on Neovim 0.10+
  ft = {"markdown", "myst"},
  config = function()
    -- Your MyST setup here
    -- Ensure this runs after treesitter is loaded
    require('myst-markdown').setup()
  end,
}
```

**Note:** After changing branches or updating the plugin, you may need to:
1. Restart Neovim
2. Run `:PackerSync` (for packer) or `:Lazy sync` (for lazy.nvim)
3. Run `:TSUpdate` to ensure tree-sitter parsers are up to date

## Requirements

- Neovim 0.9 or later; 0.10 or later recommended. On 0.9, code-cell aliases such as `ipython3` and `js` don't resolve to their parsers, and `{math}` blocks get no default math colour.
- The `markdown` and `markdown_inline` tree-sitter parsers. Neovim 0.10 and later ship them.
- [nvim-treesitter](https://github.com/nvim-treesitter/nvim-treesitter), optional on Neovim 0.10 and later. Use it, or another way to install parsers, on 0.9 for the markdown parsers, and on any version for the parsers code cells use, such as `python`.
- **Recommended:** `:TSInstall python latex` (for code-cell and math directive highlighting). The `latex` parser needs the tree-sitter CLI.

## Configuration

`setup()` works without options. These are the options, with their defaults:

```lua
require('myst-markdown').setup({
  -- Show verbose debug messages
  debug = false,

  -- Filetype detection settings
  detection = {
    -- Number of lines, from the top of a markdown file, to scan for MyST patterns
    scan_lines = 50,
    -- Lua patterns matched against each scanned line; a match under any key makes the file MyST
    patterns = {
      code_cell = "^```{code%-cell}",
      myst_directive = "^```{[%w%-_:]+}",
      standalone_directive = "^{[%w%-_:]+}",
    },
  },
})
```

### Filetype detection

When a markdown file opens (`.md`, `.markdown`, `.mdown`, `.mdwn`, `.mkd` or `.mkdn`), the plugin scans its first `detection.scan_lines` lines. If a line matches one of the `detection.patterns`, the file gets the `myst` filetype; otherwise it stays `markdown`. The options are read each time a file opens, so they apply to files opened after `setup()` changes them.

- Lowering `scan_lines` makes fewer files MyST, and raising it makes more.
- `patterns` are [Lua patterns](https://www.lua.org/manual/5.1/manual.html#5.4.1). A key you set replaces that default pattern, so a narrower pattern detects fewer files, and a key of your own adds a pattern:

  ```lua
  require('myst-markdown').setup({
    detection = {
      patterns = {
        -- Of the backtick fences other than {code-cell}, only {math} counts
        myst_directive = "^```{math}",
        -- A `kernelspec:` key in the front matter counts too
        kernelspec = "^kernelspec:",
      },
    },
  })
  ```

- A pattern that is empty, malformed, or matches an empty line (such as `"^"`, `".*"` or `"^%s*$"`, which would make nearly every markdown file MyST) is an error: `setup()` reports it, naming the pattern, and applies none of the options.
- The filetype is decided once, when the file opens. A filetype you set yourself, for example with `:set filetype=markdown`, stays.

`performance.cache_enabled` has been removed, because detection no longer caches its results; `setup()` warns once if it is set.

See `:help myst-markdown-configuration` for details.

## Commands

Run `:checkhealth myst-markdown` to check what MyST highlighting depends on: the Neovim version, the markdown and markdown_inline parsers, the `myst` → `markdown` parser mapping, whether this plugin's `injections.scm` and `highlights.scm` are among the query files Neovim loads, which code-cell languages have parsers (LaTeX needs the tree-sitter CLI), and other plugins' runtime files for the `myst` filetype.

`:MystDebug`, `:MystStatus` and `:MystInfo`, which `setup()` defines, are deprecated and will be removed in v0.7.0: each now runs `:checkhealth myst-markdown` and prints a deprecation note.

See `:help myst-markdown-commands` for details.

## Usage

The plugin automatically detects MyST markdown files based on content patterns and applies appropriate syntax highlighting.

### Code Cells

MyST code-cell directives like this:

````markdown
```{code-cell} python
import pandas as pd
df = pd.DataFrame()
print(df)
```
````

Will be highlighted with language-specific syntax highlighting, similar to standard markdown code blocks. The same goes for the `{code-block}`, `{code}` and `{sourcecode}` directives:

````markdown
```{code-block} python
x = 42
```
````

### Supported Languages

A `{code-cell}`, `{code-block}`, `{code}` or `{sourcecode}` block is highlighted with any installed tree-sitter parser its language names: `{code-cell} haskell` works once the `haskell` parser is installed. These are the documented languages and their aliases:

- Python (`python`, `python3`, `ipython`, `ipython3`)
- JavaScript (`javascript`, `js`)
- TypeScript (`typescript`, `ts`)
- Bash (`bash`, `sh`)
- R (`r`)
- Julia (`julia`)
- C (`c`)
- C++ (`cpp`)
- Rust (`rust`)
- Go (`go`)

`{math}` blocks use the `latex` parser.

**Important:** a block is highlighted only if its parser is installed. Neovim ships the `c` parser (and the markdown parsers from 0.10); install the others, for example with nvim-treesitter's `:TSInstall <language>`. The `latex` parser needs the tree-sitter CLI. `:checkhealth myst-markdown` lists which documented languages have parsers.

**To install multiple parsers at once:**
```vim
:TSInstall python latex javascript bash rust
```

### MyST Code-Cell Directives

The plugin provides syntax highlighting for MyST `{code-cell}`, `{code-block}`, `{code}` and `{sourcecode}` directives with language-specific syntax highlighting support.

### MyST Math Directives

The plugin provides LaTeX syntax highlighting for MyST `{math}` directives:

````markdown
```{math}
:label: eq_name

\begin{aligned}
    y_1 &= a_{11} x_1 + a_{12} x_2 \\
    y_2 &= a_{21} x_1 + a_{22} x_2
\end{aligned}
```
````

The block content gets the same math styling (`@markup.math`) as `$$` blocks, and LaTeX highlighting once the `latex` parser is installed. Option lines such as `:label:` are highlighted as LaTeX too (see [Known Limitations](#known-limitations)).

### Which Buffers Are Affected

The query files live in `queries/markdown/`, so Neovim loads them for every buffer that uses the markdown parser, MyST or not. A `{code-cell}` or `{math}` block in a plain markdown file is highlighted the same way, and every ```` ```latex ```` block gets the same math styling (`@markup.math`) as `{math}` and `$$` blocks.

## Troubleshooting

If MyST highlighting is not working:

1. **Run `:checkhealth myst-markdown`** and follow its advice
2. Ensure the file contains MyST directives like `{code-cell}` or `{math}`, so that `:set filetype?` shows `myst`
3. Run `:checkhealth vim.treesitter` and check that the `markdown` and `markdown_inline` parsers are listed

**Code-cell highlighting not working?**
- Install the language's parser: `:TSInstall <language>`, for example `:TSInstall python`
- `:checkhealth vim.treesitter` lists every parser Neovim can load
- Put the cursor on code in the cell and run `:Inspect`: each capture names the language that highlights it (for example `language: python`)

**Math directive highlighting not working?**
- Install the LaTeX parser: `:TSInstall latex` (it needs the tree-sitter CLI)
- Check that `:checkhealth vim.treesitter` lists `latex`

**`:TSInstall` fails?**
- On nvim-treesitter's `main` branch, check that the `tree-sitter` CLI and a C compiler are on your `PATH`; `:TSLog` shows the installer's messages
- On Neovim older than 0.12, use nvim-treesitter's `master` branch

**Conflicts with other MyST plugins?**
- If you have another MyST plugin installed (e.g. `myst-markdown.nvim` without `tree-sitter` in the name), remove it — it can conflict with `myst-markdown-tree-sitter.nvim`'s filetype detection and query injection. `:checkhealth myst-markdown` lists other plugins' runtime files for the `myst` filetype; `:scriptnames` and `:echo &runtimepath` show what is loaded

## Known Limitations

- **Colon fence notation not supported** - MyST supports both backtick fences (`` ``` ``) and colon fences (`:::`) for directives. This plugin only supports backtick fences because the underlying markdown tree-sitter parser doesn't recognize colon fence syntax. See [#71](https://github.com/QuantEcon/myst-markdown-tree-sitter.nvim/issues/71) for tracking a dedicated MyST parser.

  ````markdown
  <!-- ✅ Supported -->
  ```{code-cell} python
  print("hello")
  ```

  <!-- ❌ Not supported -->
  :::{code-cell} python
  print("hello")
  :::
  ````

- **Inline roles** (e.g., `` {math}`a^2 + b^2` ``) are not currently supported. Only block directives like ` ```{math} ` have syntax highlighting.

- **Option lines are highlighted as code** - option lines at the top of a directive (`:tags:` lines or a `---` YAML block in a code cell, `:label:` in a `{math}` block) go to the block's language parser along with the code.

## Documentation

### Vim Help

Comprehensive documentation is available via Vim's built-in help system:

```vim
:help myst-markdown
:help myst-markdown-commands
:help myst-markdown-configuration
:help myst-markdown-troubleshooting
```

### Configuration Examples

The `examples/` directory contains ready-to-use configurations for common scenarios:

- **[basic.lua](examples/basic.lua)** - Minimal setup (recommended starting point)
- **[advanced.lua](examples/advanced.lua)** - Every documented option, plus keymaps and a highlight override
- **[jupyter.lua](examples/jupyter.lua)** - A longer detection scan for notebooks with long front matter, and commented-out pointers to molten.nvim (running cells) and jupytext (pairing with `.ipynb` files)
- **[lazy-nvim.lua](examples/lazy-nvim.lua)** - Complete lazy.nvim plugin specification
- **[with-lsp.lua](examples/with-lsp.lua)** - Integration with LSP, linters, and formatters

Copy any example to your config and adjust as needed.

## Contributing

Contributions are welcome! [CONTRIBUTING.md](CONTRIBUTING.md) explains how the plugin is put together, how to run the tests (`make test`) and the code style.

## License

This project is licensed under the MIT License.
