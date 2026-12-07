---
name: release-report
description: Make the team-facing report for a release of myst-markdown-tree-sitter.nvim, a published artifact page that says what changed for users, with before/after screenshots of every change in how a MyST file is highlighted, rendered by Neovim itself at the previous and the new version. Use it whenever someone asks for a release report, release notes or a summary of a release for the team, colleagues or users ("what changed in v0.7.0?", "write up the release so I can share it", "show the before and after"), when a release PR merges or a tag is published and someone wants to tell people about it, or when they want screenshots comparing how the plugin highlights a file in two versions, even if they don't say "report" or "artifact".
---

# Release report

The report is one page colleagues can scan in a minute: what a user sees differently, what
they need to do to upgrade, and the evidence for each claim. `assets/example-v0.6.0.html` is
the report for v0.6.0, the reference for layout, tone and depth. Its images aren't bundled, so
its `<img>` tags show nothing locally. Reuse its CSS and structure, but write every word and
take every screenshot from the release in front of you.

The screenshots are the point: a highlighting change claimed in prose is easy to get wrong,
and a pair of images made from the same file, Neovim, parsers and colour scheme, with only the
plugin version different, settles it. The steps below make sure each pair really shows the
change it is captioned with.

## 1. Pin down the two versions

- **New ref:** the release tag (`vX.Y.Z`) if it is published, else the merged release commit
  on `main` or the release branch. Say in the page's footer which one you used, and offer to
  update the page once the tag exists.
- **Old ref:** the previous release tag: `git describe --tags --abbrev=0 <new-ref>^`.
- Fetch tags first (`git fetch origin --tags`), and check both refs exist.

## 2. Collect the changes, and check each against the code

Read the release's CHANGELOG section at the new ref:

```bash
git show <new-ref>:CHANGELOG.md | awk '/^## \[X.Y.Z\]/{p=1;next} /^## \[/{p=0} p'
```

Then `git log --oneline <old>..<new>` and the issues and PRs it names
(`gh api repos/QuantEcon/myst-markdown-tree-sitter.nvim/issues/N`). Treat a CHANGELOG line as
a claim: before you write it on the page, find the code at the new ref that does it
(`git show <new-ref>:<path>`, `git diff <old> <new> -- lua plugin ftdetect ftplugin queries`).
Where the code disagrees with the CHANGELOG, write what the code does and tell the user, since
the CHANGELOG may need a fix. Tie every claim on the page to an issue or PR number, linked.

Sort what you find into the page's sections, leaving out any that are empty:

1. **Visible changes:** anything that changes how a MyST or markdown buffer looks: injected
   languages, highlight groups, filetype detection, what works without `setup()`.
2. **New features:** commands, health checks, options.
3. **Other fixes:** behaviour users notice that isn't about colour.
4. **Upgrading:** config changes needed (or "none"), requirements as the code has them,
   deprecations and removals with their replacements.
5. **Docs:** what the README, `:help myst-markdown` and the website now say differently.
6. **For contributors:** CI, tests, tooling, `AGENTS.md`/`CONTRIBUTING.md`.
7. **Next:** the next milestone, from the project tracker issue, with its open PRs.

## 3. Write one small case file per visible change

For each visible change, write a MyST file in `<work>/cases/<case>.md` that shows that change
and little else: a handful of lines, realistic content (a lecture heading, a short Python
cell), the directive or language the change is about. Small files make small, legible images,
and a file that exercises only one change makes the caption unambiguous. Pick the change most
users will notice as the lead image; for v0.6.0 it was a whole lecture file without `setup()`.

Decide per case what config each side gets, and write it down: you'll put it in the caption
and the pane's status line. Use the same config on both sides unless the change is about the
config. For example, "highlighting without `setup()`" renders both sides without `setup()`;
"r, c and go cells are injected" renders both sides with `setup()`, because without it the old
version highlights nothing and the pair would show a different change.

## 4. Set up both refs with the same parsers

```bash
W=<work dir>  # in your scratchpad, not the repo
TS=<nvim-treesitter checkout at the commit in test/nvim-treesitter.rev>
git worktree add --detach "$W/<old>" <old-ref>
git worktree add --detach "$W/<new>" <new-ref>
mkdir -p "$W/data/nvim/site"
cp -R ~/.local/share/nvim/site/{parser,parser-info,queries} "$W/data/nvim/site/"
```

The data directory becomes `XDG_DATA_HOME` for every render, so both refs load exactly the
same parsers and queries. `make install-parsers` fills `~/.local/share/nvim/site` with the
pinned ones; run `make check-parsers` first. If a case needs a parser the tests don't use
(v0.6.0's `json` cell did), install it into the data directory:

```bash
XDG_DATA_HOME="$W/data" nvim --headless -u NONE --cmd "set rtp^=$TS" \
  -c "lua require('nvim-treesitter').install({ 'json' }):wait(300000)" -c "qa!"
```

If that download is blocked, clone the parser's repository at the revision nvim-treesitter
pins (`require('nvim-treesitter.parsers').json.install_info`), build it with
`tree-sitter build -o "$W/data/nvim/site/parser/json.so"`, and symlink
`$TS/runtime/queries/json` into `$W/data/nvim/site/queries/`.

## 5. Render each case at both refs, and read the status lines

```bash
S=.claude/skills/release-report/scripts   # from the repo root; use absolute paths below
$S/render.sh --plugin "$W/<old>" --data "$W/data" --ts "$TS" --setup "$W/cases/languages.md" "$W/out/languages-<old>.html"
$S/render.sh --plugin "$W/<new>" --data "$W/data" --ts "$TS" --setup "$W/cases/languages.md" "$W/out/languages-<new>.html"
```

Name outputs `<case>-<label>.html`, with the version as the label (no `-` in it), because the
screenshot and diff scripts pair files by that name. Leave out `--setup` or `--ts` to render
without them. `--cmd "checkhealth myst-markdown"` renders a command's output window instead of
the file, for new features such as a health check. Neovim comes from `$NVIM_BIN` or `PATH`;
use the version CI tests.

Each render prints a status line about the file's buffer:

```
languages-v0.5.2.html ft=myst ts=true langs=markdown
languages-v0.6.0.html ft=myst ts=true langs=c,go,markdown,r
```

Check it before you take a screenshot. It should show the difference the case claims: a
language that appears in `langs`, `ts` turning true, a filetype that changes. If it doesn't,
the case or the claim is wrong, and a screenshot would only hide that.

## 6. Screenshot, then diff each pair

```bash
node $S/shoot.js "$W/out" "$W/png"
node $S/pairdiff.js "$W/png" <old-label> <new-label>
```

`shoot.js` screenshots each rendering at 2x, cropped to its text, and gives both images of a
pair the same size so the panes line up. Run it again on its own directory with
`--max-height 400` for a tall rendering such as `:checkhealth`, so the image shows its first
screen rather than the whole report. It needs Node and Playwright. Cloud sessions have both.
Locally, install Playwright in a scratch directory and point `NODE_PATH` at it, since Node
looks for `require('playwright')` next to the script, not in the current directory:

```bash
(cd <scratch> && npm i playwright && npx playwright install chromium)
export NODE_PATH=<scratch>/node_modules
```

`pairdiff.js` reports how many pixels differ in each pair, and where, and writes
`<png>/diff/<case>.png` with the differing pixels in red. It exits 1 if a pair is identical,
or if its two images differ in size, which means they weren't shot together.
Then look at every pair yourself (open the PNGs):

- An identical pair is not a visible change. Drop it, or describe the change in words under
  "Other fixes".
- A subtle change is still a change, but say so, and say where to look. v0.6.0's `json` cell
  only changed the colour of the keys, and its caption says exactly that; the diff image is
  how you find out.
- Write alt text that says what each image shows ("v0.5.2: the R, C and Go cells are plain
  text"), not "screenshot". For a cropped image, such as `:checkhealth` at `--max-height`,
  describe only the lines the crop keeps, and look at where it cuts: v0.6.0's health image
  stopped mid-line while its alt text described the whole report.
- A feature new in this release gets one screenshot and the line "New in vX.Y.Z, so there is
  no before."

## 7. Write the page

Steps 7 and 8 use the `claude-artifacts` MCP server's tools (`guide`, `publish_files`,
`list_files`), which claude.ai and Claude Code cloud sessions have. If your session lacks
them, follow the example's layout, run the check in step 8, and give the user the checked
`<work>/site/` directory instead of a link.

Before you write it, read the artifact guide's `pages` and `design` topics
(`mcp__claude-artifacts__guide`). The page must meet their rules, and the example predates
any change to them.

Build it in `<work>/site/`: `index.html` and the images under `img/`. Follow the example's
structure:

- **Header:** the release as the title, and a one-line verdict under it; a two-sentence lede
  saying what users get and whether configs need changes; a meta line linking the release (or
  release PR), the CHANGELOG and the tracker issue. Beside it, an "at a glance" table of three
  to five rows, old vs new. Give every cell a `data-l` label, which the phone layout shows in
  place of the column headings.
- **Lead split:** the most visible change, full width. Each pane is an image plus a status
  line naming the version, the file and the config ("myst · no setup()"). The caption says
  what is the same on both sides and links the issue.
- **Sticky nav** to the sections.
- **One `.change` per visible change:** a heading that names what the user sees, why it
  changed in a sentence or two, the issue link, and the split.
- **New features, other fixes and upgrading, docs, contributors, next:** in that order, only
  the ones you have.
- **Footer:** how the screenshots were made: the Neovim version, the colour scheme, the
  nvim-treesitter commit, the two refs, and that nothing else differs.

Set each image's `width` and `height` attributes to half its pixel size, since the shots are
at 2x. Write for colleagues: name what they'll see, not the internals, and leave out claims
you couldn't check.

## 8. Check the page, then publish it

```bash
node $S/check-page.js "$W/site/index.html" "$W/check"
```

It loads the page 1280 and 400 px wide and reports content that overflows the viewport,
images that didn't load, and page or console errors. It exits 1 on any of them. Open the four
screenshots it writes and look at them: the splits should stack on the phone, and the editor
panes should scroll sideways inside themselves rather than widen the page.

Publish with `mcp__claude-artifacts__publish_files`: `index.html` and every `img/*.png`,
each with `as` set to its path in the page. Set the title to
"myst-markdown-tree-sitter.nvim vX.Y.Z" and pass a one-word icon. The artifact starts private;
give the user the link, and tell them they share it from claude.ai, since this server can't
change who sees it. To update the page later, call `list_files`, then `publish_files` with
the slug and `base_version` (and `shared_live` once it's shared, plus `artifact_title` once
it's public), naming only the files that changed. Once the page is shared, ask the user before
you change it: everyone with the link sees the change.

## Gotchas

These cost time on v0.6.0; the scripts handle the first five.

- Neovim 0.12 ships `tohtml` as an optional package; `init.lua` runs `packadd nvim.tohtml`.
- Headless Neovim doesn't quit when a `-c` command fails, so a failed render hangs.
  `render.sh` runs the render in `pcall`, quits with an error code, and stops after 60 s.
- The default colour scheme leaves too little colour to see a change; `render.sh` uses
  `retrobox` unless you pass `--scheme`.
- A narrow viewport wraps long lines and the crop clips them; `shoot.js` uses a 1400 px
  viewport and sizes the body to its content.
- JetBrains Mono's ligatures draw `<-` as an arrow; `shoot.js` turns them off.
- An old version may need `setup()` or nvim-treesitter to highlight at all. Say per case what
  each side ran with, or the pair shows a config difference instead of a version difference.
- Paths in a `:checkhealth` screenshot are the machine's that made it; say so in the caption.
