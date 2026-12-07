# Plan: incorporating the Fable and Opus reviews

Target: `myst-markdown-tree-sitter.nvim` at v0.5.2 (`15f8cd7`).
Sources: the two review sessions "nvim: review+improve (Fable)" and "nvim: review+improve (Opus)".

## 1. How the two reviews compare

They do not contradict each other. Both found the same three main bugs and both recommend the same structural direction.

| | Fable | Opus |
|---|---|---|
| Method | Ran Neovim 0.12.7 and executed the real queries | Read the code only; downloading Neovim was blocked |
| Strength | Bugs confirmed at runtime; found `json` getting JavaScript; measured the double parse (400 vs 200 regions) | Wider coverage: filename-only filetype lookups, "no `setup()` means no highlighting", config edge cases, weak tests, CI hygiene, website, MyST feature ideas |
| Weakness | Narrower | Some runtime claims are unverified |

I re-read the code against both reports. Every claim that can be checked from the source holds. I could not run Neovim either: the download was blocked here, as it was for Opus.

Status key used below:
- ▲ confirmed at runtime by Fable
- ● confirmed by reading the code (both me and the reviewer)
- ○ plausible but unverified at runtime. The PR that fixes it adds a failing test first.

Items neither review caught:
- **CI skips feature branches.** It runs only on pushes to `main`/`develop` and on PRs to `main`, so implementation branches need a draft PR (or a `workflow_dispatch` trigger) to get CI.
- **`.github/copilot-instructions.md` is stale.** It says the minimum is Neovim 0.8 and gives release steps for v0.2.1, so AI-assisted PRs get wrong context.
- **`{math}` options are parsed as LaTeX.** Option lines such as `:label:` go to the LaTeX parser, the same problem as code-cell `:tags:` going to Python.
- **The README says C needs `:TSInstall c`, but Neovim bundles a C parser.** So C code-cells can be tested in CI without nvim-treesitter.
- **Open issue #71 (a dedicated MyST parser) is the long-term place for colon fences and inline roles.** This plan links to it rather than duplicating it.

## 2. Consolidated findings

### Correctness

| ID | Finding | Fable | Opus | Status |
|---|---|---|---|---|
| F1 | `{code-cell} r`, `c`, `go` never inject. In `injections.scm:43,64,78`, `\\b` is a backspace in Vim regex, not a word boundary | 1 | B1 | ▲ |
| F2 | The patterns are not anchored at the end, so `{code-cell} json` gets JavaScript; `tsx` and `pythonic` match the same way | 2 | A4 | ▲ |
| F3 | Since `;; extends` (#82), `injections.scm:97–114` duplicates the base markdown rules, so every markdown buffer parses its inline content and fenced blocks twice | 3 | B2 | ▲ |
| F4 | `highlighting.enabled` is validated and documented but never read | 4 | B6 | ▲ |
| F5 | Detection is split three ways. ftdetect hardcodes 50 lines and its own patterns (no `:`); config patterns can only widen detection; custom keys are ignored; an empty pattern matches every file; a malformed pattern throws on every markdown open; the `FileType markdown` hook flips an explicit `:set ft=markdown` back to `myst` | 6 | B6, A1 | ● |
| F6 | Detection misses `:::{`, fences of 4+ backticks, `~~~`, indented fences and jupytext `format_name: myst` headers | 6 | §5 | ● |
| F7 | `vim.filetype.match({filename = "x.md"})` with no buffer reaches `nvim_buf_get_lines` without a valid buffer. Pickers that preview by filename (and possibly ```` ```md ```` injections) lose markdown | — | B3 | ○ |
| F8 | `ftplugin/myst.lua` clobbers markdown's `comments` (so `gq` breaks on lists and quotes). It sources only `markdown.vim`, so Neovim's `markdown.lua` (treesitter start, `gO`, `]]`, `[[`) and users' `after/ftplugin/markdown.lua` never run | 7 | B4 | ▲ (Fable read 0.12.7's `markdown.lua`) |
| F9 | Without `setup()`, MyST buffers get no highlighting at all: there is no syntax file and nothing else starts treesitter | — | B5 | ● |
| F10 | The diagnostics are wrong. `has_treesitter()` looks for `nvim-treesitter.configs`, which is gone on `main`. `has_parser()` is always true on 0.11+. The "active" check creates a parser. The "injections loaded" check passes trivially | 5 | B7 | ▲ / ● |
| F11 | The claimed minimum of Neovim 0.8 is false: the queries need 0.9 (`@injection.*` captures) and `@markup.math` needs 0.10 | (CI) | B8 | ● |

### CI and tests

| ID | Finding | Status |
|---|---|---|
| T1 | CI clones nvim-treesitter's default branch (`main`), which has no `:TSInstallSync`. The command fails with E492 but exits 0, parser tests go `pending`, and CI shows green (15 pending) | ▲ (local replication) |
| T2 | Even if installs worked, only Python is installed, so the JS, Bash, LaTeX, R, Go, etc. tests could never run | ● |
| T3 | Tests don't check what their names say. "should inject r parser…" (`code_cell_config_spec.lua:137–178`) only asserts that a markdown parser exists | ● |
| T4 | The real `ftdetect` path has no test | ● |
| T5 | StyLua version is unpinned; there is no `permissions:` block; the minimum Neovim version is not in the matrix | ● |
| T6 | CI doesn't run on feature-branch pushes (see §1) | ● |

### Docs and hygiene (all ●)

- **README:**
  - duplicate "Configuration" and "Manual Commands" sections;
  - broken `{math}` fence example;
  - claims role support;
  - says Python is "Usually pre-installed ✅";
  - troubleshooting uses nvim-treesitter `master` commands;
  - the "170+ tests" count is inflated by tests that don't check anything.
- **`doc/myst-markdown.txt`:** lists a `c++` alias that nothing matches; the `:MystDebug` description is wrong.
- **`CONTRIBUTING.md`:** describes an architecture that no longer exists (`queries/myst/`, extmarks, `Myst*` groups, `test/sample.md`).
- **`examples/`:** set the dead `highlighting.enabled` option and the unused `MystDirective` and `MystCodeCell` groups.
- **Website:** still says v0.5.1 and Neovim ≥ 0.8; `og:image` points to a missing file; the version is hand-copied into five places.
- **Leftovers:** `test/legacy/` (47 files; its own README calls it temporary), `VISUAL_TEST.md` in the repo root, and a Makefile `.PHONY` that is missing `check-format` and `help`.

## 3. Decisions for you

Each comes with my recommendation; the plan below assumes these defaults.

1. **Minimum Neovim for 0.6.0: 0.10.** The queries already need it in practice. It bundles the markdown parsers and the markdown ftplugin that starts treesitter, and it removes every 0.8/0.9 fallback.
2. **Filetype: keep `myst` as the default and add an opt-out, `filetype = "markdown"`, in 0.6.0.** Highlighting comes from `queries/markdown/`, so it works for either filetype. The opt-out lets users keep markdown tooling (render-markdown, marksman, formatters) without reconfiguring each tool. With the opt-out, the plugin sets `vim.b.myst = true` instead. Flip the default later only if users ask for it.
3. **Replace `:MystDebug`, `:MystStatus` and `:MystInfo` with `:checkhealth myst-markdown`.** Keep the three commands as deprecated wrappers through 0.6.x and remove them in 0.7.
4. **Remove `highlighting.enabled` and `performance.cache_enabled`** with a one-time deprecation warning, rather than implementing them. The queries apply to all markdown whatever the option says, and the cache goes away with the single detection path.
5. **Ship the generic injection rule in the 0.5.3 patch** rather than a minimal regex patch. It fixes F1, F2 and `c++` together. Fable tested it on 0.12.7. Two behaviour changes come with it: any installed parser now gets injected, and `{code-cell} json` stops getting JavaScript.

## 4. Release plan

### v0.5.3: correctness, no breaking changes

**PR 1: fix code-cell injection, and make CI prove it.** It must land first, and it carries three commits so the red-then-green evidence is visible:

1. **CI:**
   - Install nvim-treesitter `main` plus the tree-sitter CLI.
   - Install parsers with `require('nvim-treesitter').install({...}):wait()`.
   - Add a verification step, `nvim -l scripts/check-parsers.lua`, that exits non-zero if any required parser fails to load.
   - Cache the parsers, pin StyLua, and add `permissions: contents: read`.
   - Add a `workflow_dispatch` trigger and run on all branch pushes (T6).
2. **Tests:**
   - Under `CI=true`, a missing required parser is an error, not `pending`.
   - Replace T3 with a table-driven test per documented alias. Each case asserts the injected child `LanguageTree`'s language and region.
   - Add regressions:
     - `{code-cell} json` must not give JavaScript;
     - each paragraph and each ```` ```python ```` block must produce exactly one injected region (F3).

   CI goes red at this commit, which is the point.
3. **Query fix:**
   - Replace the ten per-language rules with one rule. It matches `(info_string (language) @_d)` with `#eq? @_d "{code-cell}"`, and uses `#gsub!` to pull the second word into `@injection.language`.
   - Delete lines 97–114 (F3).
   - Keep the `{math}` → `latex` rule.
   - Register `python` for `ipython`, `ipython3` and `python3` in `plugin/` (runs without `setup()`).
   - Neovim should resolve `js`, `ts` and `sh` through filetype matching. If commit 2's alias test shows it doesn't, register those aliases too.

Done when CI is green with zero pending on stable and nightly, and the alias table in the test matches the README list.

**PR 2: editing and startup correctness** (F7, F8, F9, F10 minimal)
- **ftdetect:** if `bufnr` is nil, negative or invalid, return `"markdown"` (F7). Add `:` to the character class to match `config.lua`.
- **`ftplugin/myst.lua`:**
  - Source markdown's full ftplugin chain: `ftplugin/markdown*.{vim,lua}` and `ftplugin/markdown/*.{vim,lua}`.
  - Delete the `comments` and `commentstring` overrides.
  - Start treesitter if `vim.treesitter.highlighter.active[buf]` is unset.
- **`plugin/myst-markdown.lua`:** register `myst` → `markdown` eagerly, so highlighting works without `setup()` (F9). `highlighting.lua`'s `FileType` autocmd skips buffers that are already active.
- **`utils.lua`:**
  - `has_parser()` checks `language.add`'s return value.
  - `has_treesitter()` checks for the `nvim-treesitter` module.
  - The "active" check uses `vim.treesitter.highlighter.active`.
- **Tests:** add ftdetect tests through `vim.filetype.match({buf = …})` and `({filename = …})` (T4).

**PR 3: docs and hygiene** (independent; can land any time)
- **README:**
  - Remove the duplicate sections.
  - Fix the `{math}` fence.
  - Drop the roles claim and the "pre-installed" claim.
  - Use `version = "*"` in examples.
  - Update troubleshooting for nvim-treesitter `main`.
  - Note that C ships with Neovim.
- **Vim help:** drop `c++`; fix the `:MystDebug` text.
- **Rewrite** the `CONTRIBUTING.md` architecture section and `.github/copilot-instructions.md`.
- **Examples:** remove the dead option and the unused highlight groups.
- **Website:**
  - Fix the version and the Neovim requirement.
  - Add an og image or drop the tags.
  - Inject the version from `version.lua` in the deploy workflow so it cannot drift again.
- **Housekeeping:** delete `test/legacy/`, move `VISUAL_TEST.md` under `test/`, fix the Makefile `.PHONY`.
- **Scope:** fix only factual errors here, because 0.6 changes the documented behaviour again.

**Release:** bump `version.lua` and update the CHANGELOG.

### v0.6.0: simplify (breaking: Neovim ≥ 0.10)

**PR 4: platform baseline** (D1, F11)
- **Minimum 0.10:** require Neovim 0.10 and delete the fallbacks: the legacy parser registration, the `syntax` fallback, the `ts_get_query` shim and the `has_parser` fallback.
- **No dependency on nvim-treesitter:** no `require("nvim-treesitter.*")` anywhere. Docs present nvim-treesitter as optional, for extra language parsers.
- **`setup()` becomes optional:** all essential registration lives in `plugin/`, and `setup()` only applies config. Optionally, also read config from `vim.g.myst_markdown`.
- **CI:** add a `v0.10.x` job that runs the detection tests and the tests that need only bundled parsers (markdown, markdown_inline, c).

**PR 5: one detection path** (F5, F6, D2)
- **One `detect(bufnr)` function.** ftdetect calls it through a lazy `require`, and it reads `scan_lines`/`patterns` at call time. It honours every pattern key.
- **Validate patterns.** Reject empty ones and compile-check them with `pcall`.
- **Delete the `FileType markdown` re-flip and the cache.** Deprecate `cache_enabled` (D4).
- **Tighten the "standalone directive" pattern to require a backtick after `{name}`.** That pattern really matches a role at the start of a line; requiring the backtick cuts false positives from templating braces.
- **Detect more:** fences of 4+ backticks, `~~~`, up to three leading spaces, `:::{`, and jupytext `format_name: myst` front matter.
- **Add the `filetype = "myst" | "markdown"` option** (D2).

**PR 6: `:checkhealth myst-markdown`** (A2, D3)
- **Checks:**
  - Neovim version;
  - markdown and markdown_inline parsers;
  - the `myst` → `markdown` mapping;
  - this plugin's files appear in `vim.treesitter.query.get_files("markdown", "injections"/"highlights")`;
  - which code-cell languages have parsers;
  - a note that LaTeX needs the tree-sitter CLI;
  - another plugin claiming the `myst` filetype.
- **The three commands become deprecated wrappers** (removed in 0.7).

**PR 7: config and dead code** (F4, A5)
- **Options:** remove `highlighting.enabled`, with a deprecation warning.
- **Highlight groups:** remove the `@myst.*` groups, which no query captures. If PR 8 uses them, keep them with `default = true` instead.
- **Load guard:** make it meaningful now that `plugin/` does real work.
- **Patterns:** collapse the three pattern copies (ftdetect, config, `commands.lua`) into one.

**PR 8: wider directive coverage** (Fable design, Opus §5)
- **More code directives:** the generic rule also covers `{code-block}`, `{code}` and `{sourcecode}` (via `#any-of?`).
- **Directive names:** highlight the directive name in the fence line.
- **Scope note:** document that `queries/markdown/` applies to every markdown buffer, including the ```` ```latex ```` → `@markup.math` styling from #73. Keep that behaviour.

**PR 9: docs for 0.6**
- **README, vimdoc and website:** update the requirements, an install snippet where `setup()` is optional, checkhealth, and the filetype option.
- **Examples:** fold them into the README.

### v0.7.0 and later: MyST features (pick by appetite)

- **Code-cell and `{math}` option headers.**
  - Keep `:key: value` lines and the `---` YAML block out of the code or LaTeX parser, and inject them as YAML. Use a custom directive registered in `plugin/`.
  - **Constraint:** the query files apply to every markdown buffer, so the handler must be registered before any parse. A missing handler would break markdown injection everywhere, so add a test that guards this.
- **Markdown inside admonitions.** Inject markdown into the bodies of an allowlist of directives: `note`, `warning`, `tip`, `important`, `dropdown`, `admonition`, and similar.
- **Remove the deprecated commands.**
- **Out of scope here (#71):** highlighting colon-fence bodies and inline roles. tree-sitter-markdown parses them as paragraphs, so they need the dedicated parser.

## 5. Not adopted, or adopted with changes

- **Fable: a line-start `{doc}` flips the file to MyST.** I'm keeping that signal, since it is usually right, but tightening it (PR 5) instead of removing it.
- **Opus: limit the ```` ```latex ```` math styling to MyST files.** Not adopted: it was a deliberate choice in #73 and limiting it would need a custom predicate. Documenting the scope instead (PR 8).
- **Opus: a quick `>` regex fix for F1.** Superseded by the generic rule (D5).

## 6. Execution notes

- **Order:**
  - PR 1, then PR 2; PR 3 runs in parallel.
  - Tag v0.5.3.
  - Then PRs 4 to 9, in roughly that order. PR 5 depends on PR 4's `plugin/` registration; PRs 7 and 8 are independent.
- **Testing:**
  - This container cannot download Neovim (blocked for Opus and for me; allowed in Fable's session). Either allow the download of the Neovim release tarball from github.com so tests run locally, or I iterate through CI on draft PRs. After PR 1, CI is a trustworthy oracle.
  - Each PR adds its failing test before its fix, and states which ○ items it confirmed or disproved (F7 especially).
