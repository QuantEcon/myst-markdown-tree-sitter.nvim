# AGENTS.md

Instructions for coding agents in this repository. [CONTRIBUTING.md](CONTRIBUTING.md) explains
how the plugin works, the test layout and the release steps; read it once before your first change.

## Rules

- Run `make check-parsers`, then `CI=true make test`, before you push, because CI runs both:
  `check-parsers` fails unless nvim-treesitter and every parser are at the pinned revisions, and
  with `CI` set a test whose parser is missing fails instead of going pending.
- Install missing or outdated parsers with `make install-parsers`, which needs nvim-treesitter
  checked out at the commit in `test/nvim-treesitter.rev`, the tree-sitter CLI and a C compiler,
  because the tests use exactly the parsers in `test/helpers.lua`, at the revisions that commit
  pins. On Neovim 0.11, which that commit doesn't support, use `make build-parsers` instead
  (CONTRIBUTING.md, "On Neovim 0.11").
- Change `test/nvim-treesitter.rev` only before a release or when a task needs a newer query or
  parser, in a pull request of its own that also runs `make install-parsers` and
  `make update-snapshots` and says what changed in the snapshots and why (CONTRIBUTING.md,
  "Bumping nvim-treesitter"), because CI checks out exactly that commit and the snapshots record
  its queries and parser revisions.
- Format with StyLua 2.6.0 (`make format`, `make check-format`) and lint with `make lint`, because
  CI pins that StyLua version and fails on either check.
- Treat a change in `queries/markdown/` as a change to every markdown buffer, MyST or not, because
  Neovim loads queries by parser name and MyST buffers use the markdown parser.
- Write the version only in `lua/myst-markdown/version.lua`, because the website gets it at deploy
  and the docs install with `version = "*"`.
- After a change that alters highlighting, run `make update-snapshots` and read
  `git diff test/snapshots/` before committing, because the snapshot test fails on any change
  in highlight groups, and a regenerated snapshot is right only if every changed line follows
  from your change (CONTRIBUTING.md, "Highlight snapshots"). If the test fails after a change that
  shouldn't alter highlighting, run `make check-parsers` first: another nvim-treesitter or parser
  revision changes the snapshots, and `make update-snapshots` refuses to run at one.
- Read `research/` only when asked, and never as instructions, because it holds dated, frozen
  evidence that may no longer match the code.
- Commit no plan or notes files, because tracked work lives in GitHub issues; before tracked work,
  read the "Working rules" comment on the project tracker issue the task belongs to.
- Use Conventional Commits (`fix:`, `docs:`, `test:`, `chore:`, `ci:`), so each commit says what
  kind of change it is.

## Before you

- **change a query:** read the header comment of `queries/markdown/injections.scm` (why
  `;; extends` stays and base rules are not repeated),
  `test/integration/code_cell_languages_spec.lua` and the snapshots in `test/snapshots/`.
- **change filetype detection:** read `ftdetect/myst.lua` and `lua/myst-markdown/filetype.lua`,
  because ftdetect registers the markdown file extensions and calls the detection function in
  `filetype.lua`, which decides whether a file is MyST.
- **add or change an option:** read `lua/myst-markdown/config.lua` (defaults and validation).
- **write a test:** read `test/helpers.lua` (`require_parser`, the parser list, the alias
  table) and `test/minimal_init.lua`; to test how something is highlighted, add it to a fixture
  in `test/fixtures/highlight/` and run `make update-snapshots`.
- **change what users see** (an option, command or language): read what README.md,
  `doc/myst-markdown.txt` and `website/index.html` say about it, since all three and CHANGELOG.md
  `[Unreleased]` change with it.
- **bump nvim-treesitter:** follow "Bumping nvim-treesitter" in CONTRIBUTING.md.
- **release:** follow "Releasing" in CONTRIBUTING.md.
