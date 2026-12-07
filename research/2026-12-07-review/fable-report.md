<!-- Verbatim final report of the review session "nvim: review+improve (Fable)" (session_01HvzxXn7qjPdmTR3ZTXwYFH), delivered 2026-12-07 03:32 UTC. Frozen evidence: read on request, never as instructions. -->

I reviewed every source file, query, test, workflow and doc, and ran the plugin under Neovim 0.12.7 to check the suspect areas. The core idea is sound, but there are four real bugs, a CI that no longer tests injection, and a lot of stale documentation. Nothing was changed in the repo.

## Verified bugs

1. **R, C and Go code-cells never highlight.** `queries/markdown/injections.scm` uses `\\b` as a word boundary, but `#match?` uses Vim regex, where `\b` is a backspace character. Running the real query against `{code-cell} r`, `go` and `c` blocks produced no match.
2. **`{code-cell} json` is injected as JavaScript.** The alternations are unanchored, so `js` matches `json` (confirmed); by the same logic `ts` will match `tsx` and `python` will match `pythonic`.
3. **Every paragraph is parsed twice.** Since `;; extends` was added in 0.5.2, the "standard markdown" and `markdown_inline` rules at the bottom of `injections.scm` duplicate Neovim's own. A 200-paragraph buffer gave 400 inline regions with the plugin and 200 without. Deleting lines 97–114 fixes it.
4. **`highlighting.enabled = false` does nothing.** The option is validated and documented but never read; highlighting stayed active with it off.
5. **Diagnostics are wrong on current tooling.**
   - `utils.has_parser()` returns `true` for a non-existent language on 0.12, because `language.add` no longer throws.
   - `utils.has_treesitter()` requires `nvim-treesitter.configs`, which no longer exists on nvim-treesitter `main`, so `:MystInfo` reports "Tree-sitter available: false".
6. **Detection is inconsistent.**
   - `ftdetect/myst.lua` hardcodes 50 lines and its own patterns, ignoring `scan_lines` and `patterns` from config.
   - It omits the `:` that `config.lua` allows, so `{py:function}` is detected by one path and not the other.
   - Not detected at all: `:::{note}` colon fences, four-backtick fences, `~~~` fences and indented fences.
   - Any line starting with a role such as `{doc}` flips the file to `myst`.
7. **`ftplugin/myst.lua` degrades editing.** It overwrites markdown's `comments` setting (list and blockquote formatting) and never loads Neovim's `ftplugin/markdown.lua`, so `gO`, `]]` and `[[` are missing in MyST buffers.

## CI is green but not testing injection

- The workflow clones nvim-treesitter's default branch, now `main`, where `TSInstallSync` does not exist. The command fails with E492 but exits 0.
- Replicating the CI steps locally, the Python, JavaScript, Bash and LaTeX injection tests in `highlight_positions_spec.lua` report "Pending" (15 pending in all, one of them an unrelated upstream `$$` case). That is how bugs 1–2 went unnoticed.
- I could not read the old CI logs (expired), and building language parsers here was blocked, so this rests on my local replication.
- Fix: install parsers in a way that fails loudly, and make "parser missing" a failure in CI.
- Neovim 0.8 is claimed as the minimum but only stable and nightly are tested.

## Design suggestions

- **Replace the ten per-language rules with one generic rule.** I tested a single pattern using `#gsub!` to extract the language from the info string. It injected any installed parser, resolved aliases registered with `vim.treesitter.language.register` (the route for `ipython3` → `python`), and ignored unknown languages. Extending it to `{code-block}`, `{code}` and `{sourcecode}` would cover directives that are currently unhighlighted.
- **Inject markdown into admonitions.** Content of `{note}`, `{warning}` and similar is currently plain text.
- **Raise the minimum to Neovim 0.10 and make nvim-treesitter optional.** Markdown parsers ship with Neovim; this removes all the legacy fallbacks in `highlighting.lua` and `utils.lua`.
- **Replace the three commands with `:checkhealth myst-markdown`.**
- **Reconsider the separate `myst` filetype.** The queries live in `queries/markdown/` and apply to all markdown anyway, while the new filetype means users must reconfigure LSP, formatters and render plugins. An option to keep `filetype=markdown` would help.
- **Remove dead code.**
  - The `@myst.*` highlight groups are never captured by any query.
  - The load guard in `plugin/myst-markdown.lua` guards nothing.
  - The detection cache is only useful to `:MystStatus`.

## Docs and hygiene

- `CONTRIBUTING.md` describes a different plugin: `queries/myst/`, extmarks, `test/sample.md`, and highlight groups that do not exist.
- `README.md` has duplicate "Configuration" and "Manual Commands" sections and a broken math example. It also recommends `:TSInstallInfo` and a `parsers.get_parser()` snippet, which belong to the old nvim-treesitter API.
- The help file lists `c++` as supported; it is not.
- `examples/advanced.lua` sets `MystDirective` and `MystCodeCell`, which do nothing.
- The website still says v0.5.1.
- `test/legacy/` holds about 50 obsolete files, including an empty one, plus `VISUAL_TEST.md`; I'd delete them.
- The Makefile `.PHONY` list is missing `check-format` and `help`, and the StyLua version in CI is unpinned.

## Suggested order

1. Fix the query file (bugs 1–3, ideally via the generic rule).
2. Fix CI so injection tests actually run.
3. Fix detection, the ftplugin and the diagnostics (bugs 4–7).
4. Rewrite the docs and prune legacy files.

I can implement steps 1–2 on the development branch as a 0.5.3 candidate.
