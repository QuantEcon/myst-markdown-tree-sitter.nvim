# Visual highlighting tests — 2026-12-07

Frozen evidence: three ways to test what MyST highlighting looks like, each tried on one
fixture, at `a08e4d9` (after #104) on 2026-12-07. Read on request, never as instructions.
The task that acts on it lives in the project tracker.

## Question

The existing tests check which language is injected where. They pass if a rule still
injects the right parser but the text looks different, for example when a highlight
capture is dropped or its priority changes. Which kind of snapshot test catches a change in
how a MyST file looks, runs headless in CI on Neovim stable and nightly, and is cheap to keep
up to date?

## What was tried

Every prototype opens [`fixture.md`](fixture.md) in a fresh Neovim with this plugin, the
installed parsers (nvim-treesitter `main` at `5cd21b8`) and `setup()`. The fixture has a
heading, inline markup, a link, a `{code-cell} python`, a `{math}` block, a `$$` block and a
```` ```latex ```` block.

| Approach | Files | How it compares |
|---|---|---|
| **Screen grid** | [`proto.lua`](proto.lua) `screen` | mini.test's child Neovim (mini.nvim `98b42cd`) with a 50×22 UI. `child.get_screenshot()` records each cell's text and an attribute id. Ids are numbered by first appearance, so the reference stores which cells look alike, not the colours. Reference: [`snapshots/screen.txt`](snapshots/screen.txt) |
| **Highlight groups** | [`proto.lua`](proto.lua) `groups` | For every byte of every line, the tree-sitter highlight groups `vim.inspect_pos()` reports, run-length encoded. Private captures (`@_lang`) and `@spell`/`@nospell` are left out. Reference: [`snapshots/groups.txt`](snapshots/groups.txt) |
| **Pixels** | [`pixel/`](pixel/) | ttyd 1.7.7 serves Neovim to xterm.js (DOM renderer, DejaVu Sans Mono 16px, `COLORTERM=truecolor`). Playwright 1.63.0's `toHaveScreenshot()` compares the terminal against [`snapshots/fixture.png`](snapshots/fixture.png) with `threshold: 0` and `maxDiffPixels: 0` |

[`run-all.sh`](run-all.sh) runs all three with the queries intact and with one rule deleted:

- `no-code-cell-rule`: the `{code-cell}`/`{code-block}`/`{code}`/`{sourcecode}` injection
  rule in `queries/markdown/injections.scm`.
- `no-latex-math-rule`: the `@markup.math` capture on ```` ```latex ```` blocks in
  `queries/markdown/highlights.scm`.

It writes one log per run and [`logs/summary.txt`](logs/summary.txt). `--update`
regenerates every snapshot first.

VHS and a harness like Neovim's own `test/functional/ui/screen.lua` were not tried. VHS
drives the same ttyd and Chromium stack as the pixel prototype. Neovim's screen harness
needs Neovim's functional-test runner, and mini.test's child gives the same grid.

## Results

All snapshots were generated once, in this container, on Neovim 0.12.7. The same files
were then compared everywhere else.

| | Screen grid | Highlight groups | Pixels |
|---|---|---|---|
| Runs headless, stable 0.12.7 and nightly 0.13.0-dev, here | yes | yes | yes |
| Same on GitHub's `ubuntu-latest`, stable and nightly ([run](https://github.com/QuantEcon/myst-markdown-tree-sitter.nvim/actions/runs/47752544186), [`logs/ci-runner/`](logs/ci-runner/)) | yes, the same snapshot passes | yes, the same snapshot passes | **no**: with the queries intact, 5448 pixels differ on the runner, on both versions; without the code-cell rule, 5446 |
| One snapshot for stable and nightly | yes | yes | yes, on one machine |
| Fails without the code-cell rule | yes | yes | yes, with `threshold: 0` |
| Fails without the ```` ```latex ```` math rule | **no** | yes | **no** |
| Time per fixture | 0.3 s | 0.3 s | 2.3 s, plus 22–44 s in CI to install Playwright and Chromium |
| Extra test dependencies | mini.nvim (pinned) | none: `vim.inspect_pos()` needs no UI, so it can run inside the plenary tests | Node, Playwright, Chromium, ttyd |
| How a snapshot is regenerated | `proto.lua screen <ref> --update` | `proto.lua groups <ref> --update` | `playwright test --update-snapshots` |
| What a failure shows | the first differing cell, and the two grids of attribute ids | a unified diff that names the lost or gained groups | a diff image |

The local results are in [`logs/summary.txt`](logs/summary.txt). Five repeated pixel runs
on one machine all passed.

### What each failure looks like

Without the code-cell rule, the **screen grid** reports
`different 'attr' cell at line 7 column 1, reference = "5", observed = "3"`. Line 7 is
`import numpy as np`; the log has both grids
([`logs/screen-stable-no-code-cell-rule.log`](logs/screen-stable-no-code-cell-rule.log)).

The **group dump** names what was lost
([`logs/groups-stable-no-code-cell-rule.log`](logs/groups-stable-no-code-cell-rule.log)):

```diff
-      0-5 @markup.raw.block.markdown @keyword.import.python
-      6-6 @markup.raw.block.markdown
-      7-11 @markup.raw.block.markdown @variable.python @module.python
 ...
+      0-17 @markup.raw.block.markdown
```

The **pixel** test reports 651 differing pixels and writes expected, actual and diff
images
([`logs/pw-pixel-stable-no-code-cell-rule/`](logs/pw-pixel-stable-no-code-cell-rule/fixture-fixture-md-looks-like-the-snapshot/)):
the injected Python text turns uniformly cyan. With Playwright's default `threshold: 0.2`,
an earlier run (16-colour palette) found only 45 differing pixels, from the bold `import`
and `as`. At that threshold, light cyan and light grey text count as the same colour.

Without the ```` ```latex ```` math rule, only the **group dump** fails
([`logs/groups-stable-no-latex-math-rule.log`](logs/groups-stable-no-latex-math-rule.log)):

```diff
-      0-4 @markup.raw.block.markdown @markup.math.markdown @function.latex
+      0-4 @markup.raw.block.markdown @function.latex
```

The screen grid and the pixels pass because Neovim's default colorscheme draws
`@markup.math`, `@markup.raw.block`, `@markup.raw` and `@function.latex` identically
(`fg=#8cf8f7`, `ctermfg=14`) on both 0.12.7 and 0.13.0-dev. The rule matters for any
colorscheme that styles math differently, but the default one cannot show it.

## Findings

1. **Only the group dump caught both breakages.** The screen grid and the pixels check what
   the default colorscheme draws. When two groups share a colour, a change from one to the
   other is invisible to them. The group dump checks the groups themselves, so it does not
   depend on the colorscheme.
2. **The text snapshots carry across Neovim versions and machines; the pixel snapshot
   does not.** Both text snapshots made here passed unchanged on nightly and on GitHub's
   runners. The pixel snapshot passed on nightly here but failed on the runner even with
   the queries intact: 5448 pixels differ, at the edge of every glyph
   ([`logs/ci-runner/pixel-stable-intact-diff.png`](logs/ci-runner/pixel-stable-intact-diff.png)),
   because font rasterisation differs between machines. With the code-cell rule removed,
   the count is 5446, so on another machine a real break is lost in the noise. On the
   runner, stable and nightly rendered byte-identical images. A gating pixel test would
   therefore need snapshots generated on the CI image, regenerated whenever the image
   changes.
3. **The group dump depends on upstream capture names.** The groups come from Neovim's and
   nvim-treesitter's highlight queries and from the parsers. CI clones nvim-treesitter
   `main` unpinned, so an upstream change of a capture name or a parser can fail the test
   with no change in this plugin. Here both versions and both machines used `5cd21b8`, so
   this was not seen; it is a risk, not an observation.
4. **Readability.** The group diff says which groups changed on which line and columns,
   and a reviewer can check it against the intended change. The screen grid gives a cell
   position and two grids of digits. The pixel diff is the easiest for a human to read but
   says nothing about why.
5. **ttyd needs care.** It must run with `--writable`: otherwise it drops the replies to
   Neovim's terminal queries, and Neovim prints E1568. It also sets no `COLORTERM`, so
   Neovim falls back to the 16-colour palette unless `COLORTERM=truecolor` is set.

## Recommendation

**Gate on highlight-group snapshots.** They are the only kind that failed for both
breakages. One snapshot set served stable, nightly and the runners. They add no
dependency, and their diffs read as a list of highlight changes. In the plugin's own tests:

- Run the dump inside the plenary tests (`vim.inspect_pos()` needs no UI), over a fixture
  that covers every documented alias and directive.
- Keep one snapshot set for all versions, and split by version only if nightly starts to
  differ.
- Give it one make target to regenerate the snapshots.

The screen grid adds little on top: it missed one of the two breakages, and its diff is
harder to read.

A pixel screenshot is optional, as a **non-gating CI artifact** that someone looks at by
eye. It should be generated on the runner and uploaded, not compared with a snapshot made
elsewhere. That costs Node, Playwright and Chromium in CI, about 20–45 s per job.

## Choices this leaves open

These go to the task's step PRs for @mmcky:

- **Snapshot format.** Options: the run-length groups per line used here; the
  same with the injected language added per range; or one JSON record per range.
- **Per-version snapshots.** Options: one set, which is what the evidence here supports;
  or one set per Neovim version.
- **nvim-treesitter in CI.** Options: pin a commit and bump it on purpose, regenerating the
  snapshots in the same PR; or follow `main` and regenerate when upstream changes break the
  test.
- **Captures left out of the dump.** Options: drop `@_*`, `@spell` and `@nospell`, as here;
  also drop `@conceal`; or keep everything.
- **Pixel artifact.** Options: none; or a non-gating screenshot uploaded by CI.
