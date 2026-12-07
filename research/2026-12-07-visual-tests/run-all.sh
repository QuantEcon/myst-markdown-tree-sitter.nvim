#!/bin/bash
# Run the three prototypes on fixture.md against the snapshots in snapshots/,
# with the plugin's queries intact and with one rule removed on purpose.
# Logs and a summary go to logs/.
#
#   NVIMS="stable=/path/to/nvim nightly=/path/to/nvim" MINI=<mini.nvim> \
#   TTYD=<ttyd> PW=<dir with node_modules/@playwright/test> ./run-all.sh [--update]
#
# --update first regenerates every snapshot with the first Neovim in NVIMS and
# the queries intact.
set -uo pipefail
here=$(cd "$(dirname "$0")" && pwd)
repo=$(cd "$here/../.." && pwd)
logs=$here/logs
mkdir -p "$logs" "$here/snapshots"

inj=$repo/queries/markdown/injections.scm
hl=$repo/queries/markdown/highlights.scm

restore() { git -C "$repo" checkout -- "$inj" "$hl"; }
trap restore EXIT

# Each breakage deletes one rule from the plugin's queries.
break_queries() {
  restore
  case $1 in
    intact) ;;
    no-code-cell-rule) # the {code-cell}/{code-block}/{code}/{sourcecode} injection rule
      sed -i '/^((fenced_code_block$/{N;N;N;/(language) @_directive/{N;N;N;d}}' "$inj"
      if grep -q '@_directive' "$inj"; then echo "could not remove the code-cell rule"; exit 2; fi ;;
    no-latex-math-rule) # @markup.math on ```latex blocks
      sed -i '/^;; Standard ```latex code blocks/,$d' "$hl"
      if grep -q '"latex"' "$hl"; then echo "could not remove the latex rule"; exit 2; fi ;;
  esac
}

run() { # log name, nvim, mode, [--update]
  local nvim=$2 mode=$3 flag=${4:-}
  case $mode in
    screen|groups)
      MINI=$MINI "$nvim" --headless -l "$here/proto.lua" "$mode" "$here/snapshots/$mode.txt" $flag ;;
    pixel)
      local pwflag=
      if [ "$flag" = --update ]; then pwflag=--update-snapshots; fi
      (cd "$PW" && NVIM_BIN=$nvim TTYD=$TTYD NODE_PATH=$PW/node_modules \
        PW_OUTPUT_DIR=$logs/pw-$1 npx playwright test -c "$here/pixel/playwright.config.js" $pwflag 2>&1 \
        | { grep -v -e '^\[WebServer\]' -e '^$' || true; }) ;;
  esac
}

read -r -a nvims <<< "$NVIMS"

if [ "${1:-}" = --update ]; then
  break_queries intact
  for mode in screen groups pixel; do run update "${nvims[0]#*=}" $mode --update; done
fi

summary=$logs/summary.txt
: > "$summary"
for breakage in intact no-code-cell-rule no-latex-math-rule; do
  break_queries $breakage
  for entry in "${nvims[@]}"; do
    version=${entry%%=*} nvim=${entry#*=}
    for mode in screen groups pixel; do
      name=$mode-$version-$breakage
      run "$name" "$nvim" $mode > "$logs/$name.log" 2>&1
      code=$?
      result=pass
      if [ $code -ne 0 ]; then result=FAIL; fi
      printf '%-7s %-8s %-19s %s (exit %d)\n' $mode $version $breakage $result $code | tee -a "$summary"
    done
  done
done
echo >> "$summary"
for entry in "${nvims[@]}"; do
  echo "${entry%%=*}: $("${entry#*=}" --version | head -1)" >> "$summary"
done
