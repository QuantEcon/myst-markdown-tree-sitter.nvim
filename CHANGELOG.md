# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [0.7.0] - 2026-12-07

### Breaking changes
- **Neovim 0.11 or later is required.** On older versions `setup()` stops with an
  error naming 0.11, and the plugin's ftdetect, ftplugin and plugin scripts do nothing, so `.md`
  files stay `markdown`. `:checkhealth myst-markdown` reports an error below 0.11 (before, an
  error below 0.9 and a warning on 0.9) and skips its other checks there (#90).
- **`:MystDebug`, `:MystStatus` and `:MystInfo`** — deprecated in v0.6.0; use
  `:checkhealth myst-markdown`. The report functions they called (`debug_myst()`, `status_myst()`
  and `info()`) go with them, and so does their module: `require("myst-markdown.commands")` and
  `require("myst-markdown").commands` (#98).
- **`performance.cache_enabled` and the detection cache** — detection reads a few lines when a
  file opens, so there is nothing worth caching; `setup()` warns once if the option is set.
  `filetype.clear_cache()`, `filetype.clear_all_caches()` and `filetype.setup()` (in
  `require("myst-markdown.filetype")`) are removed (#91).
- **`highlighting.enabled`** — it never turned highlighting off: MyST buffers are highlighted
  whatever its value. `setup()` warns once if it is set and applies the other options; before, a
  value that wasn't a boolean was an error (#90).
- **A filetype set after a file opens stays** — `:set filetype=markdown`, a modeline or another
  plugin setting `markdown` on a MyST buffer is no longer switched back to `myst`: the
  `FileType markdown` autocmd that re-checked every markdown buffer is gone (#91).

### Added
- **A `detection.patterns` key set to `false` turns that default pattern off**, for example
  `colon_directive = false`. `true` or another value that isn't a string is still an error
  (#91).
- **`filetype` option: `"markdown"` keeps the markdown filetype on MyST files**, for LSP servers,
  linters and other tools that only know markdown; the default, `"myst"`, gives them the `myst`
  filetype as before. With either value, detection sets `vim.b.myst = true` on a MyST buffer and
  removes it when the buffer is detected again and isn't MyST. `:checkhealth myst-markdown` says
  which filetype MyST files get (#91).
- **A markdown file that isn't MyST gets `g:filetype_md` when it is set**, as in Neovim's own
  detection, for every markdown extension (#91).
- **A `release-report` skill for Claude Code** in `.claude/skills/release-report/`. It makes
  the team's page for a release, with before/after screenshots of each change in how a MyST
  file is highlighted, rendered by Neovim at both versions.

### Changed
- **nvim-treesitter is optional.** Nothing in the plugin requires it: Neovim 0.11 ships the
  markdown, markdown_inline and C parsers, and nvim-treesitter only installs parsers for other
  code-cell languages and LaTeX. `:checkhealth myst-markdown` finds it from its files instead of
  loading it, and says `not found (optional)` without it. The install snippets in the README,
  help, website and `examples/lazy-nvim.lua` no longer list it as a dependency, and a note next to
  them says when you need it (#90).
- **CI also tests Neovim 0.11, without nvim-treesitter.** `make build-parsers` builds the test
  parsers there, at the revisions the pinned nvim-treesitter commit gives (#90).
- **One detection path decides which files are MyST** — `ftdetect/myst.lua` calls
  `lua/myst-markdown/filetype.lua`, which reads `detection.scan_lines` and every key of
  `detection.patterns` each time a markdown file opens. Lowering `scan_lines` or narrowing a
  pattern now makes fewer files MyST (before, ftdetect's own 50-line scan and patterns still
  applied), a pattern under a key of your own is used, and the options apply whether or not
  `setup()` has run. Detection covers every extension Neovim gives the markdown filetype (`.md`,
  `.markdown`, `.mdown`, `.mdwn`, `.mkd`, `.mkdn`) (#91).
- **`setup()` rejects empty and malformed detection patterns, patterns that match an empty
  line, and `false` for `detection`, `detection.scan_lines` or `detection.patterns`** — it
  reports an error naming the pattern or option and applies none of the options. Before, an
  empty pattern, or one such as `"^"` or `".*"`, made nearly every markdown file MyST, a
  malformed one raised an error each time a markdown file opened, and `false` was skipped (#91).
- **Wider MyST detection** — a directive in a fence of four or more backticks, in a `~~~` or
  `:::` fence, or in a fence indented by up to three spaces now makes a file MyST, and so does
  jupytext's `format_name: myst` in the front matter. The new defaults are `tilde_directive`,
  `colon_directive` and `jupytext` under `detection.patterns`. A role at the start of a line
  counts only when a backtick follows it (`` {math}`x^2` ``), so a line such as `{foo} bar` no
  longer makes a file MyST (#91).

### Fixed
- **On Neovim 0.11, changing a MyST buffer's filetype stops its tree-sitter highlighting**, as
  markdown's ftplugin does from 0.12. Before, the highlighter `ftplugin/myst.lua` started stayed
  (#90).

### Removed
- **The `@myst.code_cell.directive` and `@myst.directive` highlight groups** — no query captures
  them, so they never coloured anything. `require("myst-markdown.highlighting")` no longer has
  `setup_highlight_groups()` (#90).
- **The `g:loaded_myst_markdown` guard in `plugin/myst-markdown.lua`** — what that file does can
  run again without harm, and setting the variable never turned the plugin off: ftdetect,
  ftplugin and `setup()` still ran (#90).
- **The fallbacks for Neovim 0.8–0.10**: the parser registration through nvim-treesitter's
  `filetype_to_parsername`, the `syntax` highlighting fallback, the health check's
  `vim.health.report_*` and `get_query_files` fallbacks, and `utils.ts_get_query()` and
  `utils.ts_lang_for_filetype()` (use `vim.treesitter.query.get()` and
  `vim.treesitter.language.get_lang()`) (#90).

## [0.6.0] - 2026-12-07

### Added
- **`{code-block}`, `{code}` and `{sourcecode}` blocks highlight like `{code-cell}`** — the word
  after the directive picks the injected language, with the same aliases (#93).
- **A code cell is injected with any installed parser its language names** — for example
  `{code-cell} haskell` when the haskell parser is installed. One injection rule now takes the
  word after the directive as the language, instead of one rule per documented language (#86).
- **`:checkhealth myst-markdown`** — reports the Neovim version, the markdown and
  markdown_inline parsers, the `myst` → `markdown` parser mapping, whether this plugin's
  `injections.scm` and `highlights.scm` are among the query files Neovim combines, which
  code-cell languages have parsers (LaTeX needs the tree-sitter CLI), and other plugins' runtime
  files for the `myst` filetype (#92).

### Fixed
- **`{code-cell} r`, `c` and `go` are highlighted** — the old per-language rules used a Vim regex
  `\b`, which matched a backspace rather than a word boundary, so these three never injected (#86).
- **`json` and `tsx` cells are no longer highlighted as JavaScript and TypeScript** — the old
  rules were not anchored (#86).
- **Each paragraph and fenced code block is injected once** — the query repeated the base
  markdown injection rules that `;; extends` already merges in, so every region was injected
  twice (#86).
- **`python3`, `ipython`, `ipython3`, `js`, `ts` and `sh` cells resolve without
  nvim-treesitter** — the plugin registers these aliases with
  `vim.treesitter.language.register()` at startup (#86).
- **MyST buffers are highlighted without calling `setup()`** — `plugin/myst-markdown.lua`
  registers the `myst` filetype with the markdown parser at startup, and `ftplugin/myst.lua`
  starts tree-sitter when markdown's ftplugin has not (#87).
- **MyST buffers edit like markdown** — `ftplugin/myst.lua` runs markdown's filetype plugins
  (`comments`, `formatoptions`, `gO`, `]]`/`[[`, and users' `after/ftplugin/markdown.lua`)
  instead of setting its own `comments` and `commentstring` (#87).
- **`vim.filetype.match({ filename = "x.md" })` returns `markdown` again** — the detection
  function no longer throws when there is no buffer (#87).

### Changed
- **Docs, examples and website describe the plugin as it is** — they no longer document the
  unused `highlighting.enabled` option or the `MystDirective`/`MystCodeCell` highlight groups,
  claim role support or a pre-installed Python parser, or suggest nvim-treesitter commands that
  its `main` branch lacks (`:TSInstallInfo`). The README has one Configuration and one Commands
  section, a working `{math}` example, `version = "*"` in its install snippet, and a note that the
  queries apply to every markdown buffer.
- **The docs state the Neovim version and requirements the code has** — Neovim 0.9 or later
  (0.10 recommended), nvim-treesitter optional on 0.10 and later, what `scan_lines` and the
  detection cache change, all four code directives, and that a code cell uses any installed
  parser its language names (#115).
- **The website shows the version from `lua/myst-markdown/version.lua`**, inserted when it is
  deployed, and has no `og:image` tag pointing to a missing file.
- **Agent instructions** live in `AGENTS.md`; `CONTRIBUTING.md` describes the current
  architecture and test layout.
- **CI installs every parser the tests use and fails when a test cannot run**, on Neovim
  stable and nightly, with nvim-treesitter pinned to the commit in `test/nvim-treesitter.rev`
  (#85, #111).
- **Highlight snapshot tests** — CI compares the highlight groups of every position in MyST
  fixtures with committed snapshots, so a change to how a MyST file looks fails a test even when
  the injected language stays the same; `make update-snapshots` regenerates them (#108).

### Deprecated
- **`:MystDebug`, `:MystStatus` and `:MystInfo`** — each now runs `:checkhealth myst-markdown`
  and prints a deprecation note. They will be removed in v0.7.0 (#92, #98).

### Removed
- **`test/legacy/`** — 47 ad-hoc scripts that no test target ran. `VISUAL_TEST.md` moved to
  `test/`.
- **The `c++` code-cell alias from the help file** — no rule matched it; `cpp` is the
  alias (#86).

## [0.5.2] - 2026-06-17

### Changed
- **Removed `priority = 1000` from all lazy.nvim examples** — this setting is a no-op for
  `ft`-based loading and was misleading; removed from README, examples, and help docs.
- **Improved troubleshooting docs** — added guidance for conflicts with standalone `myst-markdown`
  plugins and lazy loading issues.

### Fixed
- **Code-cell language injection no longer lost when nvim-treesitter `main` is installed** —
  `queries/markdown/injections.scm` now starts with a `;; extends` modeline so its rules merge
  with other `markdown/injections.scm` files on the runtimepath instead of participating in
  override-by-priority. Without it, a higher-priority injections query — notably nvim-treesitter's
  `main` branch, which installs queries into `stdpath('data')/site` — fully replaced this file,
  silently dropping the `{code-cell}` and `{math}` injection rules so Python (and other languages)
  stopped highlighting inside code-cell blocks. (`highlights.scm` already carried this modeline;
  both query files now use the same `;; extends` form for consistency.)

## [0.5.1] - 2026-02-17

### Fixed
- **`` ```latex `` blocks now receive `@markup.math` styling** — standard markdown LaTeX fenced
  code blocks were missing the `@markup.math` highlight that `{math}` and `$$` blocks receive,
  causing visual inconsistency across the three LaTeX syntax forms.

## [0.5.0] - 2026-02-17

### Changed
- **`setup()` is no longer called automatically** — `plugin/myst-markdown.lua` now only sets
  the load guard. Users must call `require("myst-markdown").setup()` in their config (lazy.nvim
  `config`, packer `config`, etc.). This prevents double-initialisation and lets users pass
  options before any autocmds are created.
- **`setup()` is now fully idempotent** — all autocmds use named augroups
  (`MystMarkdownFiletype`, `MystMarkdownHighlighting`) so repeated calls safely replace rather
  than duplicate autocmds.
- **Modern Tree-sitter parser registration** — uses `vim.treesitter.language.register()` when
  available (Neovim >= 0.9), falling back to the legacy `filetype_to_parsername` table.
- **`utils.debug()` no longer calls `pcall(require)` on every invocation** — the debug flag is
  propagated once during `setup()`, making hot-path logging zero-cost when disabled.
- **`utils.is_valid_buffer()` now handles `buf == 0`** — the common "current buffer" alias is
  resolved via the new `utils.resolve_buf()` helper instead of being rejected.
- **`ftplugin/myst.lua` no longer forces `spell`, `foldmethod`, or `foldexpr`** — these are
  user preferences and should not be overridden by a syntax plugin.
- **`commands.lua` uses `utils.ts_get_query()` for version-safe query access** — handles the
  rename from `vim.treesitter.query.get_query` (old) to `vim.treesitter.query.get` (Neovim 0.9+).
- **`commands.lua` uses `vim.version()` instead of parsing `:version` output** for the Neovim
  version string shown in `:MystInfo`.
- **Improved config validation** — now validates `debug`, `detection.patterns`,
  `performance.cache_enabled`, and `highlighting.enabled` in addition to the existing checks.

### Removed
- **Unused config options removed:**
  - `languages` — the list was never consumed; injection languages are defined in
    `queries/markdown/injections.scm`.
  - `language_aliases` — same reason.
  - `highlighting.priority` — was commented-out / never applied.
  - `performance.defer_timeout` and `performance.refresh_wait` — were unused.
- **`highlighting.setup()` function removed** — the entry point is
  `highlighting.setup_filetype_autocmd()` which is called from `init.setup()`.

### Added
- **`utils.resolve_buf(buf)`** — resolves `0` → actual buffer number.
- **`utils.ts_get_query(lang, name)`** — version-safe wrapper for tree-sitter query loading.
- **`M.is_setup()`** on the main module — returns whether `setup()` has been called.
- **New unit tests:**
  - `test/unit/config_spec.lua` — tests `merge`, `get`, `get_value`, `validate`.
  - `test/unit/utils_spec.lua` — tests `resolve_buf`, `is_valid_buffer`, `get_buf_lines`,
    `matches_any`, `check_version`, `ts_get_query`, and logging functions.
- **All existing unit tests rewritten** to exercise the real module functions instead of
  redefining detection logic inline.
- **`test/integration/highlight_positions_spec.lua`** — programmatic visual-highlighting tests
  that use `vim.treesitter.get_captures_at_pos()` to verify tree-sitter injection places the
  correct language captures (Python, JavaScript, Bash, LaTeX) at specific buffer positions
  inside code-cell blocks, and confirms prose/headings are free of spurious injection. Also
  validates parser tree children and works with YAML-config code-cells.

### Fixed
- **Autocmd duplication on repeated `setup()` calls** — all autocmds now use unique augroups
  with `clear = true`.
- **`buf == 0` rejected by `is_valid_buffer()`** — 0 is a valid Neovim alias for the current
  buffer.
- **Edge case test contained `assert.truthy(result or not result)`** which always passed — replaced
  with a meaningful assertion.
- **`config.get()` returned empty table before `setup()`** — now falls back to `defaults`.
- **`{math}` directive highlighting now matches `$$` display math** — added
  `queries/markdown/highlights.scm` that applies `@markup.math` to `{math}` block content,
  giving it the same base math styling that `$$` blocks receive from the `markdown_inline`
  parser. Previously `{math}` content only had `@markup.raw.block` (code block styling).
- **Documentation updated** — removed references to defunct `performance.defer_timeout`,
  `performance.refresh_wait`, and `highlighting.priority` options from README, Vim help docs,
  and all example files. Updated test counts and version references.
- **CI fix** — `TSInstallSync` with multiple parsers was hanging; split into individual
  invocations with `timeout-minutes: 5` safety net.

## [0.4.4] - 2025-12-04

### Changed
- **Suppressed verbose debug logging by default** - Plugin no longer shows initialization messages on startup
  - Added `debug = false` configuration option to control debug logging
  - Set `debug = true` in setup() to see verbose messages for troubleshooting

## [0.4.3] - 2025-12-04

### Fixed
- **Fixed `:MystDebug` parser detection for myst filetype** - Parser check now correctly requests the `markdown` parser for `myst` buffers instead of looking for a non-existent `myst` parser

## [0.4.2] - 2025-12-04

### Changed
- **Improved `:MystDebug` and `:MystStatus` output** - Fixed misleading "Tree-sitter highlighter: not active" message
  - Now uses more reliable parser detection methods
  - Shows clear status indicators (✓, ✗, ⚠) for highlighting state
  - Explains that nvim-treesitter internal state can show false negatives
  - Primary success indicator is now parser + injection queries loaded

## [0.4.1] - 2025-12-04

### Added
- **`python3` language support** - Added `python3` as a recognized language alias for `{code-cell}` directives
  - Now supports: `python`, `python3`, `ipython`, `ipython3`

## [0.4.0] - 2025-12-03

### Added
- **Single source of truth for version management** - Version now defined in `lua/myst-markdown/version.lua`
  - Prevents version drift between modules
  - Both `init.lua` and `commands.lua` now reference this single source
- **Comprehensive integration tests** - Added 4 new integration test files (33 new tests):
  - `test/integration/version_spec.lua` - Version consistency tests
  - `test/integration/commands_spec.lua` - User command tests
  - `test/integration/highlighting_spec.lua` - Tree-sitter highlighting tests
  - `test/integration/setup_spec.lua` - Plugin setup and module loading tests
- Total test count increased from 77 to 110 tests

### Changed
- **Simplified filetype detection** - Consolidated to use `vim.filetype.add()` API in ftdetect
- **Reduced logging verbosity** - Changed startup logging from INFO to DEBUG level
- **Cleaned up test directory** - Moved 47 legacy test files to `test/legacy/` with explanatory README
- Moved `VISUAL_TEST.md` back to root level for easy manual testing access

### Removed
- **Dead code cleanup**:
  - Removed unused `refresh_highlighting()` call from ftdetect/myst.lua
  - Removed unused functions from utils.lua: `cache_*`, `defer`, `wait`, `get_parser`
  - Removed duplicate filetype detection autocmd (now uses single `vim.filetype.add()`)
- Deleted `REFACTORING_SUMMARY.md` (per project guidelines)
- Removed `test_latex_highlighting.tex` from root (moved to legacy)

### Fixed
- **Version consistency** - commands.lua now references `version.lua` instead of hardcoded value
- **CHANGELOG links** - Updated version comparison links to be accurate

## [0.3.2] - 2025-11-07

### Fixed
- **Correct LaTeX highlighting for `{math}` directives**: Now uses `latex` parser to match `$$` block behavior
  - v0.3.1 incorrectly used `markdown_inline` parser which didn't provide LaTeX highlighting
  - `$$` blocks in markdown automatically get `latex` parser injection from nvim-treesitter
  - `{math}` directives now use the same `latex` parser for consistent green highlighting
  - Both formats now show identical LaTeX command highlighting (e.g., `\mathbf`, `\begin`, `\end` in green)

### Technical Details
- Investigation revealed `$$` blocks use `language: latex` with `@function.latex` → Green
- `{math}` with `markdown_inline` was using `language: markdown` with `@markup.raw.block` → String
- Solution: Changed `{math}` injection from `markdown_inline` back to `latex` parser
- This matches the automatic behavior of `$$` blocks in standard markdown

## [0.3.1] - 2025-11-07 [YANKED - Incorrect Fix]

### Note
This version attempted to use `markdown_inline` parser but investigation showed this was incorrect.
Use v0.3.2 instead which properly uses the `latex` parser.

## [0.3.0] - 2025-11-07

### Added
- **LaTeX syntax highlighting for `{math}` directives** - Major new feature
- Support for `{math}` directives with YAML configuration (`:label:`, `:nowrap:`, etc.)
- Test suite for math directive support (6 new tests, total: 82 tests)
- Test fixture `test/fixtures/math_directive.md` demonstrating various math formats
- Test fixture `test/fixtures/yaml_syntax_formats.md` showing both MyST config formats
- Documentation for both concise and YAML block configuration formats
- Comprehensive examples in `VISUAL_TEST.md` for both config formats

### Changed
- Reorganized `VISUAL_TEST.md` to clearly demonstrate both MyST configuration syntaxes
  - Concise format: `:tags: [value]`, `:linenos:` (with colons)
  - YAML block format: `tags: [value]`, `linenos: true` (without leading colons, in `---` blocks)
- Updated README.md with math directive documentation and examples
- Improved documentation clarity around MyST YAML syntax formats

### Fixed
- Corrected YAML block syntax examples to use proper MyST format
- Fixed inconsistencies between test titles and actual syntax used

## [0.2.1] - 2025-11-07

### Fixed
- Tree-sitter injection queries now support code-cell directives with YAML configuration blocks
- Code cells with `:tags:`, `:linenos:`, or other MyST options now correctly receive syntax highlighting
- Changed from exact string matching (`#eq?`) to regex matching (`#match?`) to handle config blocks

### Added
- Test suite for code-cell directives with configuration (21 new tests)
- Test fixture `test/fixtures/code_cell_with_config.md` demonstrating various config formats
- `VISUAL_TEST.md` for manual verification of the fix

## [0.2.0] - 2025-11-07

### Major Refactoring Release

This release represents a complete overhaul of the plugin architecture, testing infrastructure, and documentation.

### Added
- LICENSE file (MIT)
- .gitignore for Neovim projects
- .stylua.toml for consistent code formatting
- .editorconfig for editor consistency
- .luacheckrc for Lua linting configuration
- CHANGELOG.md for version tracking
- Comprehensive testing framework with plenary.nvim
- Test fixtures for unit and integration testing
- Edge case tests for malformed syntax, unicode, and boundary conditions
- Performance tests for large files and memory efficiency
- Makefile for easy test running, code formatting, and linting
- `make install-dev-tools` target for installing development dependencies
- GitHub Actions CI/CD for automated testing and linting
- `:MystInfo` command to show plugin information
- Modular architecture with separate files for config, filetype, highlighting, commands, and utils
- Configuration options for scan_lines, timeouts, and caching
- Detection caching for improved performance
- LuaDoc annotations for better documentation
- Comprehensive error handling with vim.notify
- Guard clauses for safety and robustness
- **doc/myst-markdown.txt** - Vim help documentation for `:help myst-markdown`
- **examples/** directory with sample configurations:
  - basic.lua - Minimal setup
  - advanced.lua - Full configuration with all options
  - performance.lua - Optimized for large files
  - jupyter.lua - Jupyter notebook integration
  - lazy-nvim.lua - Complete lazy.nvim plugin spec
  - with-lsp.lua - Integration with LSP and development tools
- **test/fixtures/** - Comprehensive edge case test files
  - edge_cases_comprehensive.md - Various edge cases
  - large_file.md - Performance testing with 100+ code cells
- **50 unit tests** covering pattern detection, edge cases, and performance
- **5 integration tests** for complete workflow validation

### Changed
- Refactored monolithic init.lua into modular structure:
  - `config.lua` - Configuration management
  - `filetype.lua` - Filetype detection logic
  - `highlighting.lua` - Highlighting setup
  - `commands.lua` - User commands
  - `utils.lua` - Shared utilities
- Improved error handling with consistent vim.notify usage
- Made configuration values configurable (no more magic numbers)
- Enhanced code readability and maintainability
- Updated README with configuration examples and better documentation
- Improved CONTRIBUTING.md with clearer architecture explanation
- Consolidated testing documentation into README (removed separate docs/ directory)

### Removed
- Duplicate `queries/myst/` directory (was not being used, only `queries/markdown/` is loaded)
- Empty `setup_injection_queries()` function that did nothing
- Redundant code and silent failures
- **docs/** directory - documentation consolidated into README.md, CHANGELOG.md, and doc/ (for Vim help)

### Fixed
- Consistent error handling throughout codebase
- Buffer validation checks to prevent crashes
- Cache invalidation on buffer changes

## [0.1.0] - 2025-08-20

### Added
- Initial release
- MyST Markdown filetype detection
- Tree-sitter integration for syntax highlighting
- Code-cell directive support for multiple languages (Python, JavaScript, Bash, R, Julia, etc.)
- Manual commands: `:MystDebug` and `:MystStatus`
- Support for lazy.nvim and packer.nvim

### Fixed
- Priority parameter compatibility issues (Issue #44)
- MystRefresh activation enhancement (Issue #54)
- Various highlighting and injection query fixes

[Unreleased]: https://github.com/QuantEcon/myst-markdown-tree-sitter.nvim/compare/v0.7.0...HEAD
[0.7.0]: https://github.com/QuantEcon/myst-markdown-tree-sitter.nvim/compare/v0.6.0...v0.7.0
[0.6.0]: https://github.com/QuantEcon/myst-markdown-tree-sitter.nvim/compare/v0.5.2...v0.6.0
[0.5.2]: https://github.com/QuantEcon/myst-markdown-tree-sitter.nvim/compare/v0.5.1...v0.5.2
[0.5.1]: https://github.com/QuantEcon/myst-markdown-tree-sitter.nvim/compare/v0.5.0...v0.5.1
[0.5.0]: https://github.com/QuantEcon/myst-markdown-tree-sitter.nvim/compare/v0.4.4...v0.5.0
[0.4.4]: https://github.com/QuantEcon/myst-markdown-tree-sitter.nvim/compare/v0.4.3...v0.4.4
[0.4.3]: https://github.com/QuantEcon/myst-markdown-tree-sitter.nvim/compare/v0.4.2...v0.4.3
[0.4.2]: https://github.com/QuantEcon/myst-markdown-tree-sitter.nvim/compare/v0.4.1...v0.4.2
[0.4.1]: https://github.com/QuantEcon/myst-markdown-tree-sitter.nvim/compare/v0.4.0...v0.4.1
[0.4.0]: https://github.com/QuantEcon/myst-markdown-tree-sitter.nvim/compare/v0.3.2...v0.4.0
[0.3.2]: https://github.com/QuantEcon/myst-markdown-tree-sitter.nvim/compare/v0.3.1...v0.3.2
[0.3.1]: https://github.com/QuantEcon/myst-markdown-tree-sitter.nvim/compare/v0.3.0...v0.3.1
[0.3.0]: https://github.com/QuantEcon/myst-markdown-tree-sitter.nvim/compare/v0.2.1...v0.3.0
[0.2.1]: https://github.com/QuantEcon/myst-markdown-tree-sitter.nvim/compare/v0.2.0...v0.2.1
[0.2.0]: https://github.com/QuantEcon/myst-markdown-tree-sitter.nvim/compare/v0.1.0...v0.2.0
[0.1.0]: https://github.com/QuantEcon/myst-markdown-tree-sitter.nvim/releases/tag/v0.1.0
