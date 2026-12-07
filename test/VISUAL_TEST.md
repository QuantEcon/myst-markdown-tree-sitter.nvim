# Visual check: what the snapshot tests can't show

The highlight snapshot tests (`test/integration/highlight_snapshot_spec.lua`) open
`test/fixtures/highlight/myst.md` and `markdown.md`, and record which highlight groups
every byte gets. They run on every Neovim version CI tests. They cover every documented
code-cell alias, `{code-block}`, `{code}` and `{sourcecode}`, option lines, `{math}` with
and without options, `$$`, ```` ```latex ```` and plain markdown. They fail when any of
that changes (see "Highlight snapshots" in CONTRIBUTING.md).

What they record is group names, in the test environment. Check these by hand, by
opening `test/fixtures/highlight/myst.md` in Neovim, when a change could affect them:

- **Colours in a colorscheme.** The snapshots name groups, not colours. Whether two
  groups look different depends on the colorscheme: Neovim's default draws
  `@markup.math`, `@markup.raw.block` and `@markup.raw` in the same colour, so the math
  styling on `{math}` and ```` ```latex ```` blocks is invisible with it. Check with the
  colorschemes you care about, or set `:highlight @markup.math guifg=Orange` to see
  where it applies.
- **Concealment.** `@conceal` captures are recorded, but what is hidden depends on
  `'conceallevel'` and on the Neovim version (recent versions hide whole fence lines).
  Check with `:set conceallevel=2`.
- **Your own setup.** The tests run with `test/minimal_init.lua`: this plugin,
  nvim-treesitter's parsers and `setup()`, nothing else. Lazy loading, other plugins
  that change markdown buffers (for example render-markdown.nvim), or another
  nvim-treesitter version can change what you see. Check with your normal config, run
  `:checkhealth myst-markdown`, and use `:Inspect` on a line to see its groups.
- **How a terminal or GUI draws it.** True colour or 256 colours, fonts, bold and
  italic depend on the terminal or GUI, not on the plugin.
