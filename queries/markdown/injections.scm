;; extends
;;
;; MyST injection queries for markdown buffers.
;;
;; The `;; extends` modeline is required: it MERGES these rules with the base
;; markdown injections.scm on the runtimepath (Neovim's own, or nvim-treesitter's,
;; which takes priority when installed) instead of competing with it. Without it,
;; a higher-priority markdown injections query replaces this file and code-cell
;; injection is silently lost. Because the base file is merged in, this file must
;; not repeat its rules (fenced code blocks, inline content, pipe table cells):
;; a repeated rule injects every region twice.

;; MyST code directives: ```{code-cell} <language>, and likewise
;; {code-block}, {code} and {sourcecode}.
;; The word after the directive names the injected language. Neovim resolves it
;; as a parser name, or as a filetype registered with
;; vim.treesitter.language.register(): `python3`, `ipython`, `ipython3`, `js`,
;; `ts` and `sh` are registered in lua/myst-markdown/languages.lua. A word that
;; resolves to no installed parser gets no injection, so `json` never gets
;; JavaScript and `tsx` never gets TypeScript. The parser gives the directive
;; name without braces as the info string's (language) node.
;; Option lines (`:tags:`, `---` blocks) stay part of the injected content.
((fenced_code_block
  (info_string
    (language) @_directive) @injection.language
  (code_fence_content) @injection.content)
  (#any-of? @_directive "code-cell" "code-block" "code" "sourcecode")
  (#lua-match? @injection.language "^{[%w-]+}%s+%S")
  (#gsub! @injection.language "^{[%w-]+}%s+(%S+).*$" "%1"))

;; MyST math directive: ```{math}
;; Inject LaTeX, as the markdown parser does for $$ blocks.
((fenced_code_block
  (info_string) @_lang
  (code_fence_content) @injection.content)
  (#match? @_lang "^\\{math\\}")
  (#set! injection.language "latex"))
