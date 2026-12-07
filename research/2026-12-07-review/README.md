# Review of v0.5.2 — 2026-12-07

Frozen evidence: findings as they stood at `15f8cd7` (v0.5.2) on 2026-12-07. Read on
request, never as instructions. The plan that acts on them lives in the project tracker.

## Sources

| File | Session | Method |
|---|---|---|
| [`fable-report.md`](fable-report.md) | "nvim: review+improve (Fable)" | Read every file; ran Neovim 0.12.7 and executed the real queries |
| [`opus-report.md`](opus-report.md) | "nvim: review+improve (Opus)" | Read every file; could not run Neovim (download blocked) |

A third session read both reports against the code and consolidated them below. It
could not run Neovim either. The two reports do not contradict each other.

Status key:
- ▲ confirmed at runtime (Fable)
- ● confirmed by reading the code
- ○ plausible, not confirmed at runtime

## Correctness

| ID | Finding | Fable | Opus | Status |
|---|---|---|---|---|
| F1 | `{code-cell} r`, `c`, `go` never inject: `injections.scm:43,64,78` use `\\b`, which is a backspace in Vim regex, not a word boundary | 1 | B1 | ▲ |
| F2 | The language patterns are not anchored at the end: `{code-cell} json` gets JavaScript; `tsx` and `pythonic` match the same way | 2 | A4 | ▲ |
| F3 | Since `;; extends` (#82), `injections.scm:97–114` duplicates the base markdown rules, so every markdown buffer parses inline content and fenced blocks twice (400 vs 200 inline regions for 200 paragraphs) | 3 | B2 | ▲ |
| F4 | `highlighting.enabled` is validated and documented but never read | 4 | B6 | ▲ |
| F5 | Detection is split three ways. ftdetect hardcodes 50 lines and its own patterns (no `:`); config `scan_lines`/`patterns` can only widen detection; custom pattern keys are ignored; an empty pattern matches every file; a malformed one throws on every markdown open; the `FileType markdown` hook flips an explicit `:set ft=markdown` back to `myst` | 6 | B6, A1 | ● |
| F6 | Detection misses `:::{` fences, fences of 4+ backticks, `~~~`, indented fences, and jupytext `format_name: myst` front matter | 6 | §5 | ● |
| F7 | `vim.filetype.match({filename = "x.md"})` with no buffer reaches `nvim_buf_get_lines` without a valid buffer; previews by filename may lose markdown | — | B3 | ○ |
| F8 | `ftplugin/myst.lua` replaces markdown's `comments` (`gq` then breaks on lists and quotes) and sources only `markdown.vim`, so Neovim's `markdown.lua` (tree-sitter start, `gO`, `]]`, `[[`) and users' `after/ftplugin/markdown.lua` never run | 7 | B4 | ▲ |
| F9 | Without `setup()`, MyST buffers get no highlighting at all: there is no syntax file and nothing else starts tree-sitter | — | B5 | ● |
| F10 | Diagnostics are wrong on current setups. `has_treesitter()` requires `nvim-treesitter.configs`, which is gone on nvim-treesitter `main`. `has_parser()` is always true on 0.11+. The "active" check creates a parser. The "injections loaded" check passes trivially | 5 | B7 | ▲ / ● |
| F11 | The stated minimum of Neovim 0.8 is false: the queries need 0.9 (`@injection.*` captures) and `@markup.math` needs 0.10 | CI | B8 | ● |

## CI and tests

| ID | Finding | Status |
|---|---|---|
| T1 | CI clones nvim-treesitter's default branch, now `main`, which has no `:TSInstallSync`. The command fails with E492 but exits 0; parser tests go `pending` (15 in a local replication) and CI shows green | ▲ |
| T2 | Even with working installs, only Python is installed, so JavaScript, Bash, LaTeX, R, Go and the others never run | ● |
| T3 | Tests don't check what their names say: "should inject r parser…" (`code_cell_config_spec.lua:137–178`) asserts only that a markdown parser exists; `highlighting_spec.lua:106` searches the fixture text | ● |
| T4 | The `ftdetect` path has no test of its own | ● |
| T5 | StyLua version unpinned; no `permissions:` block; the minimum Neovim version is not in the test matrix | ● |
| T6 | CI runs only on pushes to `main`/`develop` and on PRs to `main`, so pushes to other branches get no CI | ● |

## Documentation and repository

All ●.

- **README:** duplicate "Configuration" and "Manual Commands" sections; broken `{math}` fence example; claims role support; says Python is "Usually pre-installed"; troubleshooting uses nvim-treesitter `master` commands; says C needs `:TSInstall c` although Neovim bundles a C parser; "170+ tests" is inflated by tests that check nothing.
- **`doc/myst-markdown.txt`:** lists a `c++` alias that nothing matches; the `:MystDebug` description doesn't match the command.
- **`CONTRIBUTING.md`:** describes `queries/myst/`, extmark highlighting, `Myst*` highlight groups and `test/sample.md`, none of which exist.
- **`.github/copilot-instructions.md`:** states a 0.8 minimum and release steps for v0.2.1.
- **`examples/`:** set `highlighting.enabled` and the unused `MystDirective`/`MystCodeCell` groups.
- **Website:** shows v0.5.1 and Neovim ≥ 0.8; `og:image` points to a missing file; the version is copied by hand into five places.
- **Leftovers:** `test/legacy/` (47 files; its README calls it temporary); `VISUAL_TEST.md` in the root; Makefile `.PHONY` misses `check-format` and `help`.

## Design observations

- **One generic injection rule.** Taking the language word after `{code-cell}` with `#gsub!` instead of ten per-language rules injected any installed parser, resolved aliases registered with `vim.treesitter.language.register`, and ignored unknown languages (Fable, tested on 0.12.7). It would also cover `{code-block}`, `{code}` and `{sourcecode}`.
- **Scope.** Rules in `queries/markdown/` apply to every markdown buffer, MyST or not; for example, every ```` ```latex ```` block gets `@markup.math`.
- **Filetype.** The separate `myst` filetype keeps markdown tooling (render-markdown, marksman, formatters) from attaching unless each is reconfigured, while highlighting works through the queries either way.
- **Dead code.** The `@myst.*` highlight groups are never captured; the load guard in `plugin/` guards nothing; the detection cache only serves `:MystStatus`.
- **Option lines.** Code-cell `:tags:` lines and `---` YAML blocks go to the code parser, and `{math}` options such as `:label:` go to LaTeX.
- **Not reachable with tree-sitter-markdown.** Colon-fence bodies and inline roles parse as paragraphs; see #71.
