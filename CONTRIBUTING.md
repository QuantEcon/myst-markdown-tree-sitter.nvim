# Contributing

Thanks for helping. This guide explains how the plugin works, how to run and write the
tests, and the conventions a pull request should follow. User documentation lives in
[README.md](README.md) and [`doc/myst-markdown.txt`](doc/myst-markdown.txt).

## How the plugin works

MyST files get their own `myst` filetype, but they are parsed with the **markdown**
tree-sitter parser. Neovim loads tree-sitter queries by parser name, not by filetype, so
the plugin's queries live in `queries/markdown/` and apply to **every** markdown buffer,
MyST or not.

```
ftdetect/myst.lua                 markdown files (.md, .markdown, ...): myst or markdown, from filetype.lua
ftplugin/myst.lua                 runs markdown's ftplugins; starts tree-sitter if they didn't
plugin/myst-markdown.lua          at startup: maps myst to the markdown parser, registers code-cell aliases
lua/myst-markdown/
├── init.lua                      setup(): validate and merge options, then set up the modules below
├── config.lua                    defaults, validation, get_value("a.b")
├── filetype.lua                  match() and detect_myst(): the detection options against the first lines
├── highlighting.lua              registers the markdown parser for ft=myst; starts tree-sitter
├── languages.lua                 code-cell aliases (python3, ipython, js, sh, ...) -> parser names
├── commands.lua                  deprecated :MystDebug, :MystStatus, :MystInfo -> :checkhealth
├── health.lua                    :checkhealth myst-markdown
├── utils.lua                     logging, buffer helpers, version and parser checks
└── version.lua                   the version string, written nowhere else
queries/markdown/
├── injections.scm                {code-cell}/{code-block}/{code}/{sourcecode} <lang> -> that language; {math} -> LaTeX
└── highlights.scm                @markup.math on {math} and ```latex block content
doc/myst-markdown.txt             :help myst-markdown
examples/                         example configurations
website/                          GitHub Pages site
```

Some details that matter when you change things:

- **One detection path.** `ftdetect/myst.lua` registers a function for Neovim's markdown
  file extensions that calls `filetype.lua`'s `match()` when a file opens. `match()`
  reads `detection.scan_lines` and every key of `detection.patterns` at that moment, so
  the options apply whether or not `setup()` has run, and it reads the buffer's lines
  each time (there is no cache). Nothing re-checks a buffer afterwards: a filetype set
  with `:set filetype=markdown`, a modeline or another plugin stays. `ftdetect/myst.lua`
  requires the module only inside that function, so sourcing it at startup loads nothing.
  `config.lua` rejects an empty pattern, and checks the whole of each pattern the way
  Lua's matcher reads it (`pattern_error()`), because Lua raises an error for a
  malformed pattern only when matching reaches the bad part.
- **Highlighting.** `plugin/myst-markdown.lua` maps the `myst` filetype to the markdown
  parser at startup, and `ftplugin/myst.lua` runs markdown's ftplugins, which start
  tree-sitter; it starts it itself where they don't. So a MyST buffer is highlighted
  without `setup()`. `setup()`'s `FileType myst` autocmd skips a buffer that already has
  a highlighter.
- **Code-cell injection.** `injections.scm` has one rule: the word after `{code-cell}`,
  `{code-block}`, `{code}` or `{sourcecode}` is the injected language. Neovim resolves
  it as a parser name or as a filetype registered with
  `vim.treesitter.language.register()`; `languages.lua` registers the aliases that are
  not parser names. A word that resolves to no installed parser gets no injection.
- **`;; extends`.** Both query files start with `;; extends`, so Neovim merges them with
  the base markdown queries (Neovim's own, or nvim-treesitter's). Without it, a
  higher-priority markdown query replaces the file. Because the base queries are merged
  in, `injections.scm` must not repeat their rules, or every region is injected twice.

## Setting up

You need Neovim, [plenary.nvim](https://github.com/nvim-lua/plenary.nvim) and
[nvim-treesitter](https://github.com/nvim-treesitter/nvim-treesitter) (`main` branch).
`test/minimal_init.lua` looks for plenary.nvim and nvim-treesitter in
`~/.local/share/nvim/lazy/` (lazy.nvim) and `~/.local/share/nvim/site/pack/packer/{start,opt}/`.
CI clones both into the packer `start` directory:

```bash
mkdir -p ~/.local/share/nvim/site/pack/packer/start
cd ~/.local/share/nvim/site/pack/packer/start
git clone --depth=1 https://github.com/nvim-lua/plenary.nvim.git
git clone --depth=1 --branch main https://github.com/nvim-treesitter/nvim-treesitter.git
```

Then install the parsers the tests need and check that they load:

```bash
make install-parsers   # needs the tree-sitter CLI (0.26.1 or later) and a C compiler
make check-parsers     # fails unless every parser in test/helpers.lua loads
```

## Tests

```bash
make test              # unit and integration tests
make test-unit
make test-integration
CI=true make test      # as CI runs them: a test whose parser is missing fails
```

Without `CI` set, a test whose parser is missing is marked pending, so the suite runs
on a machine without every parser. CI sets `CI`, and also fails if any test is pending.

Layout:

```
test/
├── minimal_init.lua      test environment: puts the plugin and dependencies on 'rtp', calls setup()
├── helpers.lua           parser list, require_parser(lang), the code-cell alias and directive table
├── snapshot.lua          the highlight snapshot dump; make update-snapshots
├── install_parsers.lua   make install-parsers
├── check_parsers.lua     make check-parsers
├── unit/                 functions and queries in isolation (detection, config, utils, injections)
├── integration/          setup, filetype and detection options, commands, health check, version, highlighting, code-cell languages
├── fixtures/             markdown files the specs open
│   └── highlight/        the fixtures the highlight snapshots record
├── snapshots/            one highlight snapshot per fixture in fixtures/highlight/
└── VISUAL_TEST.md        what to check by hand: what the snapshots can't show
```

Specs are plenary busted files named `*_spec.lua`. A test that needs a parser starts
with:

```lua
if not helpers.require_parser("python") then
  return
end
```

If a test needs a parser that is not yet in `helpers.parsers`, add it there: CI
installs and checks exactly that list. To test highlighting, assert on
`vim.treesitter.get_captures_at_pos()` or on the injected language trees, as
`test/integration/highlight_positions_spec.lua` and
`test/integration/code_cell_languages_spec.lua` do.

CI (`.github/workflows/tests.yml`) runs the tests on Neovim stable and nightly, and a
lint job.

### Highlight snapshots

`test/integration/highlight_snapshot_spec.lua` opens each fixture in
`test/fixtures/highlight/` as a user would, and compares the tree-sitter captures at every
byte with `test/snapshots/<fixture>.txt`. A snapshot lists, under each line of the fixture,
byte ranges and their highlight groups (`@<capture>.<lang>`, with the query's priority in
brackets when it sets one). Any change in how a fixture is highlighted fails the test, even
when the injected language stays the same. One snapshot set serves every Neovim version CI
tests.

Run `make update-snapshots` when a change to how MyST files are highlighted is intended:

- after changing `queries/markdown/`, `ftplugin/myst.lua`, `ftdetect/myst.lua` or the
  language aliases in a way that changes highlighting;
- after adding or editing a fixture (each fixture needs its snapshot; the spec checks
  there is exactly one per fixture);
- when a new nvim-treesitter or parser version changes capture names or parse trees, which
  fails the test with no change in this plugin.

It needs every parser in `test/helpers.lua` (it refuses to run otherwise), rewrites every
snapshot and deletes snapshots whose fixture is gone. Then review `git diff test/snapshots/`
before committing: every changed line should follow from your change. For example, a
lost `@keyword.python` means a cell stopped being injected, and a lost
`@markup.math.markdown(95)` means a block lost its math styling. A change on lines your
change shouldn't touch is a regression to fix, not a snapshot to update. Say in the pull
request why the snapshots changed.

`test/VISUAL_TEST.md` lists what the snapshots can't check (colours, concealment, a user's
own setup) and how to check it by hand.

## Code style

- Format with [StyLua](https://github.com/JohnnyMorganz/StyLua) 2.6.0, the version CI
  pins (`cargo install stylua --version 2.6.0`); other versions may format differently.
  Settings are in `.stylua.toml` (2 spaces, 100 columns).
- Lint with [Luacheck](https://github.com/lunarmodules/luacheck) (`.luacheckrc`).

```bash
make format         # format lua/ plugin/ ftdetect/ ftplugin/ test/
make check-format   # what CI checks
make lint
```

`make install-dev-tools` installs Luacheck and the latest StyLua.

## Pull requests

- Add or update tests for the behaviour you change.
- If you change something users see (an option, a command, a supported language), update
  README.md, `doc/myst-markdown.txt`, `website/index.html` and the `[Unreleased]` section
  of CHANGELOG.md ([Keep a Changelog](https://keepachangelog.com/en/1.0.0/) format).
- Use [Conventional Commits](https://www.conventionalcommits.org/) (`fix:`, `feat:`,
  `docs:`, `test:`, `chore:`, `ci:`).

## Releasing

1. Set the new version in `lua/myst-markdown/version.lua`, the only place it is written.
2. Move the `[Unreleased]` entries in CHANGELOG.md under a heading for the new version.
3. Merge to `main`. The website workflow (`.github/workflows/deploy-website.yml`) redeploys
   when `version.lua` changes and replaces the `{{VERSION}}` placeholder in
   `website/index.html` with the new version.
4. Tag the merge commit `vX.Y.Z` and publish a GitHub release. The README's
   `version = "*"` snippets then install it.
