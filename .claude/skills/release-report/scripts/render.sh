#!/usr/bin/env bash
# Render FILE with one checkout of the plugin to OUT.html, through Neovim's own
# tohtml, and print a status line (see render.lua).
#
#   render.sh --plugin DIR --data DIR [--ts DIR] [--setup] [--cmd EX] [--scheme NAME] FILE OUT.html
#
#   --plugin DIR   the plugin checkout to load: a worktree of the old or the new ref
#   --data DIR     the XDG_DATA_HOME whose nvim/site holds the parsers; give every ref the same one
#   --ts DIR       an nvim-treesitter checkout to put on 'runtimepath'; leave out to render without it
#   --setup        call require("myst-markdown").setup()
#   --cmd EX       an Ex command to run after opening FILE, e.g. "checkhealth myst-markdown"
#   --scheme NAME  the colour scheme (default retrobox)
#
# Neovim comes from $NVIM_BIN, else PATH. ($NVIM is not used: Neovim's terminal sets it.)
set -euo pipefail
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
usage() {
  sed -n '2,15p' "$0" | sed 's/^# \{0,1\}//' >&2
  exit 2
}
abs() { (cd "$1" && pwd); }

plugin="" data="" ts="" setup=0 cmd="" scheme=retrobox
while [ $# -gt 0 ]; do
  case $1 in
    --plugin) plugin=$2; shift 2 ;;
    --data) data=$2; shift 2 ;;
    --ts) ts=$2; shift 2 ;;
    --setup) setup=1; shift ;;
    --cmd) cmd=$2; shift 2 ;;
    --scheme) scheme=$2; shift 2 ;;
    -h | --help) usage ;;
    -*) echo "render.sh: unknown option $1" >&2; usage ;;
    *) break ;;
  esac
done
[ $# -eq 2 ] && [ -n "$plugin" ] && [ -n "$data" ] || usage
[ -f "$1" ] || { echo "render.sh: no file $1" >&2; exit 2; }
[ -d "$data/nvim/site/parser" ] || { echo "render.sh: no parsers in $data/nvim/site/parser" >&2; exit 2; }
mkdir -p "$(dirname "$2")"
file="$(abs "$(dirname "$1")")/$(basename "$1")"
out="$(abs "$(dirname "$2")")/$(basename "$2")"
rm -f "$out"

# A throwaway config and state directory, so no user config, shada or swap file
# changes what the render shows.
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
limit=()
if command -v timeout > /dev/null; then limit=(timeout 60); fi

# Headless Neovim does not quit when a -c command fails, so render.lua runs in a
# pcall, and a failure quits with an error code.
XDG_DATA_HOME="$(abs "$data")" XDG_CONFIG_HOME="$tmp/config" XDG_STATE_HOME="$tmp/state" \
  XDG_CACHE_HOME="$tmp/cache" MYST_PLUGIN="$(abs "$plugin")" NVIM_TS="${ts:+$(abs "$ts")}" \
  SETUP="$setup" SCHEME="$scheme" FILE="$file" OUT="$out" CMD="$cmd" \
  ${limit[@]+"${limit[@]}"} "${NVIM_BIN:-nvim}" --headless -u "$here/init.lua" \
  -c "lua local ok, err = pcall(dofile, '$here/render.lua'); if not ok then io.stderr:write('render failed: ' .. tostring(err) .. '\n'); vim.cmd('cquit 1') end; vim.cmd('qa!')"
[ -s "$out" ] || { echo "render.sh: no output written to $out" >&2; exit 1; }
