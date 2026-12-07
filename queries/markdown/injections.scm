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

;; MyST code cells: ```{code-cell} <language>
;; The word after {code-cell} names the injected language. Neovim resolves it
;; as a parser name, then as a filetype (vim.treesitter.language.register), then
;; as a file extension: `js` and `ts` resolve by extension, `sh` by filetype,
;; and `python3`, `ipython` and `ipython3` by the registration in
;; plugin/myst-markdown.lua. A word that resolves to no installed parser gets no
;; injection, so `json` never gets JavaScript and `tsx` never gets TypeScript.
;; Option lines (`:tags:`, `---` blocks) stay part of the injected content.
((fenced_code_block
  (info_string) @injection.language
  (code_fence_content) @injection.content)
  (#lua-match? @injection.language "^{code%-cell}%s+%S")
  (#gsub! @injection.language "^{code%-cell}%s+(%S+).*$" "%1"))

;; MyST math directive: ```{math}
;; Inject LaTeX, as the markdown parser does for $$ blocks.
((fenced_code_block
  (info_string) @_lang
  (code_fence_content) @injection.content)
  (#match? @_lang "^\\{math\\}")
  (#set! injection.language "latex"))
