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

- **Neovim 0.11 or later.** On older versions `ftdetect/`, `ftplugin/` and `plugin/`
  return at once and `setup()` only reports the error, so the code below them needs no
  fallbacks for older APIs. Nothing under `lua/` requires an nvim-treesitter module
  (`setup_spec.lua` checks): `utils.treesitter_branch()` finds it from its files.
- **One detection path.** `ftdetect/myst.lua` registers a function for Neovim's markdown
  file extensions that calls `filetype.lua`'s `match()` when a file opens. `match()`
  reads `detection.scan_lines` and every key of `detection.patterns` at that moment, so
  the options apply whether or not `setup()` has run, and it reads the buffer's lines
  each time (there is no cache). Nothing re-checks a buffer afterwards: a filetype set
  with `:set filetype=markdown`, a modeline or another plugin stays. `ftdetect/myst.lua`
  requires the module only inside that function, so sourcing it at startup loads nothing.
  `config.lua` checks each pattern in turn: that it is not empty; that it is well
  formed, walking the whole pattern the way Lua's matcher reads it (`pattern_error()`),
  because Lua raises an error for a malformed pattern only when matching reaches the bad
  part; and that it does not match an empty line. That last check matches the pattern,
  so it runs only once the pattern is known to be well formed.
- **Highlighting.** `plugin/myst-markdown.lua` maps the `myst` filetype to the markdown
  parser at startup, and `ftplugin/myst.lua` runs markdown's ftplugins, which start
  tree-sitter from Neovim 0.12; on 0.11 it starts it itself, and stops it when the filetype
  changes, as markdown's ftplugin does from 0.12. So a MyST buffer is highlighted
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

You need Neovim 0.12 or later (for 0.11, see "On Neovim 0.11" below),
[plenary.nvim](https://github.com/nvim-lua/plenary.nvim) and
[nvim-treesitter](https://github.com/nvim-treesitter/nvim-treesitter) at the commit in
`test/nvim-treesitter.rev` (on its `main` branch). The tests pin that commit because the
highlight snapshots record its highlight queries and the parser revisions it pins; CI checks
out exactly that commit.

`test/minimal_init.lua` looks for plenary.nvim and nvim-treesitter in
`~/.local/share/nvim/lazy/` (lazy.nvim) and `~/.local/share/nvim/site/pack/packer/{start,opt}/`.
CI puts both in the packer `start` directory. From the repository root:

```bash
start=~/.local/share/nvim/site/pack/packer/start
mkdir -p "$start"
git clone --depth=1 https://github.com/nvim-lua/plenary.nvim.git "$start/plenary.nvim"
git clone https://github.com/nvim-treesitter/nvim-treesitter.git "$start/nvim-treesitter"
git -C "$start/nvim-treesitter" checkout "$(cat test/nvim-treesitter.rev)"
```

Then install the parsers the tests need and check them:

```bash
make install-parsers   # installs missing parsers, updates any not at the pinned revision;
                       # needs the tree-sitter CLI (0.26.1 or later) and a C compiler
make check-parsers     # fails unless every parser in test/helpers.lua loads, and
                       # nvim-treesitter and the parsers are at the pinned revisions
```

If lazy.nvim manages your nvim-treesitter, the tests use that copy: `make check-parsers` says
when it is at another commit than the pin.

### On Neovim 0.11

nvim-treesitter's `main` branch needs Neovim 0.12, so on 0.11, as in CI's 0.11 job, the
tests run without nvim-treesitter: keep it out of the directories `test/minimal_init.lua`
searches, and put a checkout at the pinned commit anywhere else, read as data only.
`make build-parsers` builds the parsers Neovim doesn't ship from it, as `make install-parsers`
would (the same grammar revisions, built with the tree-sitter CLI, and nvim-treesitter's
queries); Neovim's own markdown, markdown_inline and C parsers and queries are used as they
are. `make check-parsers` reads the same checkout:

```bash
git clone https://github.com/nvim-treesitter/nvim-treesitter.git ~/src/nvim-treesitter
git -C ~/src/nvim-treesitter checkout "$(cat test/nvim-treesitter.rev)"
export NVIM_TREESITTER=~/src/nvim-treesitter
make build-parsers     # needs git, the tree-sitter CLI and a C compiler
make check-parsers
```

Nothing in the data directory (`stdpath("data")`, usually `~/.local/share/nvim`) may replace
Neovim's own parsers and queries: the tests load what is there first. `make install-parsers`
puts nvim-treesitter's markdown, markdown_inline and C parsers and queries there, so if you
also run the tests on Neovim 0.12, give 0.11 a data directory of its own;
`make build-parsers` and `make check-parsers` name any file that would replace Neovim's.
`test/minimal_init.lua` still finds plenary.nvim in `~/.local/share/nvim`:

```bash
export XDG_DATA_HOME=~/.local/share/nvim-0.11-tests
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
├── helpers.lua           parser list, require_parser(lang), the code-cell alias and directive table,
│                         pin_mismatches()
├── nvim-treesitter.rev   the nvim-treesitter commit the tests and CI use
├── snapshot.lua          the highlight snapshot dump; make update-snapshots
├── install_parsers.lua   make install-parsers
├── build_parsers.lua     make build-parsers: the same on Neovim 0.11, without nvim-treesitter
├── check_parsers.lua     make check-parsers: parsers load, at the pinned revisions
├── unit/                 functions and queries in isolation (detection, config, utils, injections)
├── integration/          setup, filetype and detection options, health check, version, highlighting, code-cell languages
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

CI (`.github/workflows/tests.yml`) runs the tests on Neovim stable and nightly with
nvim-treesitter, on Neovim 0.11 without it (parsers from `make build-parsers`), and a lint
job. `without_nvim_treesitter_spec.lua` checks, in every job, that a `{code-cell} c` block is
highlighted as C in a Neovim with only this plugin.

### Highlight snapshots

`test/integration/highlight_snapshot_spec.lua` opens each fixture in
`test/fixtures/highlight/` as a user would, and compares the tree-sitter captures at every
byte with `test/snapshots/<fixture>.txt`. A snapshot lists, under each line of the fixture,
byte ranges and their highlight groups (`@<capture>.<lang>`, with the query's priority in
brackets when it sets one). Any change in how a fixture is highlighted fails the test, even
when the injected language stays the same. One snapshot set serves every Neovim version CI
tests. Neovim 0.11 starts no tree-sitter highlighter in a plain markdown buffer, so there the
test starts one in `markdown.md`, as 0.12 does.

Run `make update-snapshots` when a change to how MyST files are highlighted is intended:

- after changing `queries/markdown/`, `ftplugin/myst.lua`, `ftdetect/myst.lua` or the
  language aliases in a way that changes highlighting;
- after adding or editing a fixture (each fixture needs its snapshot; the spec checks
  there is exactly one per fixture);
- after bumping nvim-treesitter (below), when its queries or parsers change capture names or
  parse trees.

It needs every parser in `test/helpers.lua`, with nvim-treesitter and the parsers at the
pinned revisions (it refuses to run otherwise), rewrites every snapshot and deletes snapshots
whose fixture is gone. Then review `git diff test/snapshots/`
before committing: every changed line should follow from your change. For example, a
lost `@keyword.python` means a cell stopped being injected, and a lost
`@markup.math.markdown(95)` means a block lost its math styling. A change on lines your
change shouldn't touch is a regression to fix, not a snapshot to update. Say in the pull
request why the snapshots changed.

`test/VISUAL_TEST.md` lists what the snapshots can't check (colours, concealment, a user's
own setup) and how to check it by hand.

### Bumping nvim-treesitter

`test/nvim-treesitter.rev` holds the full hash of the nvim-treesitter commit the tests and CI
use. Bump it before each release ("Releasing" below), and when a task needs a newer query or
parser. Change it on purpose, in a pull request of its own:

1. Write the new commit's full hash in `test/nvim-treesitter.rev`.
   `git ls-remote https://github.com/nvim-treesitter/nvim-treesitter.git refs/heads/main`
   prints the hash of `main`.
2. Check that commit out in your nvim-treesitter, then run `make install-parsers` (it updates
   every parser whose pinned revision changed) and `make check-parsers`.
3. Run `make update-snapshots` and review `git diff test/snapshots/`. Every change comes from
   upstream queries or parsers; say in the pull request which. A lost injection or a lost
   `@markup.math` is a regression in this plugin to fix or report, not a snapshot to accept.
4. Run `CI=true make test`, and on Neovim 0.11 `make build-parsers`, `make check-parsers` and
   `CI=true make test` (see "On Neovim 0.11"), or let CI's 0.11 job run them.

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

1. Bump nvim-treesitter to its current `main` ("Bumping nvim-treesitter"), in a pull request
   merged before the release one, so the release is tested against the queries and parsers
   users install. Skip this if `test/nvim-treesitter.rev` already holds `main`'s hash.
2. Check the user docs against the code, and fix what differs in a pull request merged
   before the release one. Every change that users see should update the docs with it, but
   changes interact, and a release is when users read the docs. Read README.md,
   `doc/myst-markdown.txt`, `website/index.html` and `examples/`, and compare them with the code:
   - options and their defaults (`lua/myst-markdown/config.lua`);
   - commands and what they do, and whether they need `setup()`;
   - the Neovim versions the docs state, against the version checks in the code and the
     versions CI tests;
   - requirements: which parsers Neovim ships, and when nvim-treesitter or the tree-sitter
     CLI is needed;
   - code-cell languages, aliases and directives (`test/helpers.lua`,
     `queries/markdown/injections.scm`);
   - install snippets and troubleshooting steps that name commands.

   Also check that README, help and website agree with each other, and that the CHANGELOG
   entries for the release describe what the code does.
3. Set the new version in `lua/myst-markdown/version.lua`, the only place it is written.
4. Move the `[Unreleased]` entries in CHANGELOG.md under a heading for the new version.
5. Merge to `main`. The website workflow (`.github/workflows/deploy-website.yml`) deploys
   only when `version.lua` changes, so the release deploys the site, with the `{{VERSION}}`
   placeholder in `website/index.html` replaced by the new version, and website changes
   merged since the last release go live with it. To publish a website fix between
   releases, run the workflow by hand from `main` (Actions, Deploy Website, Run workflow);
   it deploys all of `website/` as `main` has it.
6. Tag the merge commit `vX.Y.Z` and publish a GitHub release. The README's
   `version = "*"` snippets then install it.
7. Optionally, ask Claude Code for a release report: the `release-report` skill
   (`.claude/skills/release-report/`) makes a page for the team of what changed, with
   before/after screenshots of each change in how a MyST file is highlighted.
