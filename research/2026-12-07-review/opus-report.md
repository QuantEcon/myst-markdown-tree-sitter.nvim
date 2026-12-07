<!-- Verbatim final report of the review session "nvim: review+improve (Opus)" (session_01HvzxXpig3K9cDzyvKSJ1uV), delivered 2026-12-07 03:42 UTC. Frozen evidence: read on request, never as instructions. -->

# Full review: myst-markdown-tree-sitter.nvim (v0.5.2)

The core idea is sound and the Lua is tidy, but there are real bugs:

- R, C and Go code-cells are never highlighted.
- v0.5.2 made every markdown buffer parse its inline content twice.
- Green CI probably doesn't mean much, because the tests that would catch these get skipped.

The docs, examples and website have also drifted from the code.

**How I checked:** I read every file but couldn't run Neovim. The permission classifier blocked the binary download, apt had no Neovim package, and the GitHub job logs have expired. So findings about runtime behaviour come from how Neovim's source works, not from running it. Where it matters I give a one-line check. I changed nothing in the repo.

## 1. Bugs (most severe first)

**B1. `{code-cell} r`, `c` and `go` never get highlighting.**
- `queries/markdown/injections.scm:43,64,78` use `\\b` as a word boundary.
- Neovim's `#match?` uses Vim regex, where `\b` matches a backspace character, so these patterns can never match.
- **Fix:** use `>` (end of word), e.g. `"^\\{code-cell\\}\\s+r>"`. A4 below is a better fix.

**B2. Since v0.5.2, every markdown buffer parses inline content twice.**
- Adding `;; extends` (#82) was right, but `injections.scm:97–114` still has copies of the standard markdown rules (fenced-code language, inline text, table cells).
- Those copies were only needed while this file replaced the built-in query. Now they're added on top of the same rules from Neovim or nvim-treesitter, and nothing removes the duplicates.
- Each ```` ```python ```` block and each paragraph gets parsed twice. Because the queries live in `queries/markdown/`, this hits every markdown file, not just MyST ones.
- **Fix:** delete lines 97–114.
- **Check:** in a file with one ```` ```python ```` block, run the line below. Python should print 2.
  `:lua local p=vim.treesitter.get_parser(); p:parse(true); for l,c in pairs(p:children()) do print(l, #c:included_regions()) end`

**B3. Filename-only filetype lookups break for `.md` files.**
- `ftdetect/myst.lua:10` reads lines from the buffer without checking it exists.
- For `vim.filetype.match({filename="x.md"})`, Neovim passes buffer `-1` and swallows the error, so `.md` comes back as nil instead of `markdown`.
- File pickers that preview by filename lose markdown highlighting.
- **Fix:** wrap the read in `pcall` and return `"markdown"` if it fails.

**B4. `ftplugin/myst.lua` makes formatting worse than plain markdown.**
- Line 9 replaces markdown's `comments=fb:*,fb:-,fb:+,n:>` with `b:<!--,e:-->`. That value is malformed and drops the blockquote and list markers.
  - Formatting a `> quote` with `gqip` then pulls the `>` characters into the joined text.
  - Line 8 sets the same `commentstring` markdown already sets.
  - **Fix:** delete lines 8 and 9.
- Line 5 (`runtime! ftplugin/markdown.vim`) skips Lua ftplugins, so a user's `after/ftplugin/markdown.lua` never runs for MyST files.
  - **Fix:** also source `ftplugin/markdown.lua`, `markdown_*.{vim,lua}` and `markdown/*.{vim,lua}`.

**B5. Forgetting `setup()` leaves MyST files with no highlighting at all.**
- ftdetect always sets the filetype to `myst`, but only `setup()` starts treesitter, and there's no fallback syntax file.
- **Fix:** register the myst→markdown parser mapping in `plugin/` and call `pcall(vim.treesitter.start)` in the ftplugin. `setup()` then becomes optional.

**B6. Several config options don't do what the docs say.**
- `highlighting.enabled` is documented and validated but never read (`config.lua:33`).
- `scan_lines` and `patterns` can only make detection catch more files, never fewer, because `ftdetect/myst.lua:13–15` uses its own fixed patterns and a fixed 50-line scan.
  - So lowering `scan_lines` "for performance", as the vimdoc and `examples/performance.lua` advise, does nothing.
- Custom pattern keys pass validation (`config.lua:105`) but are silently ignored (`filetype.lua:42–46`).
- An empty pattern matches every file. A malformed one throws an error every time a markdown file opens.
- There are three copies of the patterns, and they already differ: ftdetect, config, and `commands.lua:111`.

**B7. The diagnostic commands give wrong answers on current setups.**
- `has_treesitter()` looks for `nvim-treesitter.configs`, which doesn't exist on nvim-treesitter's `main` branch, so `:MystStatus` says nvim-treesitter is missing.
- `has_parser()` always returns true on Neovim 0.11+ (`utils.lua:104`).
- The "parser active" check actually creates a parser. The reliable check is `vim.treesitter.highlighter.active[buf]`.
- "Injection queries loaded" passes whenever any markdown injection query exists, so it wouldn't have caught the bug v0.5.2 fixed.

**B8. "Neovim ≥ 0.8" isn't the real minimum.** The injection query syntax needs 0.9, and `@markup.math` only highlights by default from 0.10.

## 2. Tests and CI
- **Parsers probably never get installed.** `tests.yml:37` clones nvim-treesitter's default branch, which is now `main`. But `:TSInstallSync` (lines 41–44) and `nvim-treesitter.configs` (`minimal_init.lua:29`) only exist on the old `master` branch.
  - Parser-dependent tests then show as `pending` and pass.
  - Even when installs work, CI only installs Python, so the JS, Bash, LaTeX, R, C and Go tests can never run.
  - The expired logs mean I couldn't confirm this; the next CI log will show it.
- **Some tests don't check what their names say.**
  - "should inject r parser…" (`code_cell_config_spec.lua:137–178`) only checks that a markdown parser exists, which is why B1 got through.
  - `highlighting_spec.lua:106` just searches the fixture file for text.
- **The real detection path isn't tested directly.** Nothing exercises `ftdetect` on its own.
- **Fixes:**
  - Install parsers reliably: pin the `master` branch, or use `main` with the tree-sitter CLI.
  - Make `pending` fail in CI.
  - Add one table-driven test per documented language alias.
  - Add a regression test for B2.
  - Add the minimum supported Neovim version to the test matrix.
  - Pin the StyLua version.
  - Add `permissions: contents: read` to the workflow.

## 3. Docs, examples and website
- **README:**
  - Claims support for roles (line 5).
  - Says Python is "Usually pre-installed ✅" (line 167); it isn't bundled with Neovim.
  - Has duplicated Configuration and Commands sections.
  - The `{math}` example's code fence is broken (line 204).
  - Troubleshooting uses commands removed on nvim-treesitter `main`.
  - "170+ tests" is inflated by the tests above.
- **Vim help (`doc/myst-markdown.txt`):**
  - Lists a `c++` alias that nothing matches (line 214).
  - Says `:MystDebug` shows the version, languages and cache status (lines 152–159); it shows none of these.
- **`CONTRIBUTING.md`** describes an architecture that no longer exists (`queries/myst/`, extmark highlighting, `Myst*` highlight groups). It needs a rewrite.
- **examples/:**
  - `advanced.lua:34` sets highlight groups nothing uses.
  - Every example sets the option that does nothing (`highlighting.enabled`).
- **Website:**
  - Shows v0.5.1 and Neovim ≥ 0.8 (`index.html` lines 56, 164, 195).
  - Its `og:image` points to a file that doesn't exist, so link previews are broken.
  - The version number lives in five places, and 0.5.2 already missed the website.

## 4. Architecture and simplification
- **A1. One detection function.** Have ftdetect call it, then delete the second `FileType markdown` check (`filetype.lua:84–98`) and the cache.
  - The second check also flips an explicit `:set ft=markdown` back to `myst`.
  - Scanning 50 lines takes microseconds, so the cache only adds a risk of stale results.
- **A2. Replace `:MystDebug`/`:MystStatus`/`:MystInfo` with `:checkhealth myst-markdown`.** It should check:
  - the myst→markdown parser mapping;
  - that this plugin's query files are actually loaded;
  - which optional parsers are installed (LaTeX needs the tree-sitter CLI);
  - whether another plugin also defines a `myst` filetype.
- **A3. Make nvim-treesitter optional.** Neovim 0.10+ ships the markdown parsers, and `main` doesn't support the lazy-loading the docs suggest. Raise the minimum to 0.10 and delete the 0.8/0.9 fallback code.
- **A4. Replace the 10 per-language rules with one generic rule.** Pull the language name out of the info string, and map aliases like `ipython3`, `js`, `ts` and `sh` to their parsers. Any installed parser then works, and it also fixes B1, `c++`, and `{code-cell} json` wrongly getting JavaScript.
- **A5. Dead code.** The `@myst.*` highlight groups (`highlighting.lua:40–44`) are set but never used. Use them or remove them. If kept, add `default = true` so user colour overrides survive.
- **A6. Scope.** Rules in `queries/markdown/` apply to all markdown. For example, every plain ```` ```latex ```` block gets math styling. Document this or limit it to MyST files.
- **A7. Filetype trade-off.** A separate `myst` filetype drops users out of markdown tooling (render-markdown, marksman, formatters, snippets). Highlighting works through the queries anyway, so consider an option to keep `ft=markdown`.
- **A8. Housekeeping.**
  - Delete `test/legacy/`: 50 files, and its own README calls it temporary.
  - Move `VISUAL_TEST.md` out of the repo root.
  - Fold the examples into the README.
  - Show `version = "*"` in docs instead of a pinned number.

## 5. MyST-specific feature ideas
- **Better detection:**
  - jupytext front matter (`format_name: myst`), which QuantEcon lectures have.
  - Project marker files (`myst.yml`, `_toc.yml`).
  - Fences of 4+ backticks or `~~~`.
  - Detect `:::` fences even if they can't be highlighted.
- **Code-cell options:** keep `:tags:` and `---` option headers out of the code parser (today Python receives them), and highlight them as YAML.
- **Directive names:** highlight them in the fence line.

## Suggested order
1. **Quick wins, about an hour each:** B1–B4, removing the dead option and false doc claims, and updating the website.
2. **Make CI trustworthy:** install parsers, fail on `pending`, and add per-language tests. This will probably turn up more problems.
3. **Structural changes:** A1–A4 and the 0.10 minimum, a natural v0.6.0.

I can implement any of these on `claude/keen-volta-algtdy`; step 1 would make a good first PR. I can also turn this review into GitHub issues or a shareable page.
