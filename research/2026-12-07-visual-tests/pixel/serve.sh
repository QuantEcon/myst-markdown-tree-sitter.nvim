#!/bin/sh
# Serve fixture.md in Neovim through ttyd (xterm.js in the browser).
# Every browser connection starts a fresh Neovim with this plugin, the
# installed parsers and setup(), like proto.lua's child.
#   NVIM_BIN  Neovim binary (default: nvim)
#   TTYD      ttyd binary (default: ttyd)
#   PORT      port (default: 7681)
here=$(cd "$(dirname "$0")" && pwd)
repo=$(cd "$here/../../.." && pwd)
nvim=${NVIM_BIN:-nvim}
site=$("$nvim" --headless --clean -l /dev/stdin <<'LUA'
io.stdout:write(vim.fn.stdpath("data") .. "/site")
LUA
)
# ttyd sets TERM=xterm-256color but not COLORTERM, so Neovim would fall back to
# 'notermguicolors' and the terminal's 16-colour palette; most users see the
# true-colour default colorscheme instead.
export COLORTERM=truecolor
# --writable: without it ttyd drops all input from the browser, including
# xterm.js's replies to the terminal queries Neovim sends at startup (E1568).
exec "${TTYD:-ttyd}" --port "${PORT:-7681}" --interface 127.0.0.1 --writable \
  -t fontSize=16 -t "fontFamily=DejaVu Sans Mono" -t cursorBlink=false \
  -t rendererType=dom -t disableLeaveAlert=true -t disableResizeOverlay=true \
  "$nvim" --clean --cmd "set rtp^=$repo" --cmd "set rtp+=$site" \
  -c 'lua require("myst-markdown").setup()' \
  -c 'set laststatus=0 noruler noshowcmd' \
  -c "silent edit $here/../fixture.md"
