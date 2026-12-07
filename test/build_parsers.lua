-- Build the parsers the tests need (test/helpers.lua) without nvim-treesitter,
-- for Neovim 0.11, which nvim-treesitter's main branch does not support.
--
--   NVIM_TREESITTER=<checkout> nvim --clean --headless -l test/build_parsers.lua
--   (or: NVIM_TREESITTER=<checkout> make build-parsers)
--
-- <checkout> is nvim-treesitter at the commit in test/nvim-treesitter.rev,
-- read as data and never put on 'runtimepath'. Each grammar is fetched with git
-- at the revision its lua/nvim-treesitter/parsers.lua pins and built with the
-- tree-sitter CLI, as nvim-treesitter's installer does, into
-- stdpath("data")/site/parser/, with the revision in .../site/parser-info/ and
-- the queries linked from runtime/queries/ into .../site/queries/. Parsers
-- Neovim ships (in its lib/nvim/parser/) are left to Neovim, and the script
-- stops if the data directory holds a parser or queries that would replace
-- them, as `make install-parsers` leaves there: --clean hides that directory,
-- the tests don't. Parsers already built at their pinned revision are kept.
--
-- Needs git, the tree-sitter CLI and a C compiler. Exits non-zero on failure.

package.path = vim.fn.fnamemodify(arg[0], ":p:h") .. "/?.lua;" .. package.path
local helpers = require("helpers")

local function say(line)
  io.stdout:write(line, "\n")
end

local function fail(msg)
  io.stderr:write("build_parsers: ", msg, "\n")
  os.exit(1)
end

local ts_dir = helpers.nvim_treesitter_dir()
if not ts_dir then
  fail("set NVIM_TREESITTER to a checkout of nvim-treesitter at test/nvim-treesitter.rev")
end
local mismatch = helpers.checkout_mismatch(ts_dir)
if mismatch then
  fail(mismatch)
end
local specs = dofile(ts_dir .. "/lua/nvim-treesitter/parsers.lua")

local site = vim.fn.stdpath("data") .. "/site"
local work = vim.fn.tempname()

--- Run a command; stop the script if it fails.
---@param cmd string[]
---@param opts table|nil
local function run(cmd, opts)
  local r = vim.system(cmd, vim.tbl_extend("force", { text = true }, opts or {})):wait()
  if r.code ~= 0 then
    fail(("`%s` failed:\n%s%s"):format(table.concat(cmd, " "), r.stdout or "", r.stderr or ""))
  end
end

--- Link site/queries/<name> to nvim-treesitter's runtime/queries/<name>.
---@param name string
local function link_queries(name)
  local from = ts_dir .. "/runtime/queries/" .. name
  if vim.fn.isdirectory(from) == 0 then
    fail("nvim-treesitter has no queries for " .. name)
  end
  local to = site .. "/queries/" .. name
  vim.fn.mkdir(site .. "/queries", "p")
  vim.fn.delete(to, "rf")
  assert(vim.uv.fs_symlink(from, to, { dir = true, junction = true }))
end

--- Fetch the grammar of `lang` at its pinned revision and build it.
---@param lang string
local function build(lang)
  local info = specs[lang].install_info
  local parser = site .. "/parser/" .. lang .. ".so"
  local record = site .. "/parser-info/" .. lang .. ".revision"
  if vim.uv.fs_stat(parser) and vim.fn.filereadable(record) == 1 then
    if vim.trim(vim.fn.readfile(record)[1] or "") == info.revision then
      say(("ok    %s %s (built before)"):format(lang, info.revision))
      return
    end
  end

  say(("build %s %s"):format(lang, info.revision))
  local src = work .. "/" .. lang
  vim.fn.mkdir(src, "p")
  run({ "git", "init", "-q" }, { cwd = src })
  run({ "git", "fetch", "-q", "--depth=1", info.url, info.revision }, { cwd = src })
  run({ "git", "checkout", "-q", "FETCH_HEAD" }, { cwd = src })

  local dir = info.location and (src .. "/" .. info.location) or src
  if info.generate then
    local cmd = { "tree-sitter", "generate", "--abi", tostring(vim.treesitter.language_version) }
    if info.generate_from_json ~= false then
      table.insert(cmd, "src/grammar.json")
    end
    run(cmd, { cwd = dir, env = { TREE_SITTER_JS_RUNTIME = "native" } })
  end
  run({ "tree-sitter", "build", "-o", parser }, { cwd = dir })
  vim.fn.writefile({ info.revision }, record)
end

-- Parsers to build, and the query-only languages their queries inherit from
-- (`requires` without install_info, such as ecma and jsx).
local to_build, query_only, seen, replaced = {}, {}, {}, {}
local function add(lang)
  if seen[lang] then
    return
  end
  seen[lang] = true
  local spec = specs[lang]
  if not spec then
    fail("nvim-treesitter does not know " .. lang)
  end
  local shipped = spec.install_info and helpers.neovim_parser(lang)
  if not spec.install_info then
    table.insert(query_only, lang)
  elseif shipped then
    vim.list_extend(replaced, helpers.shipped_mismatches(lang, shipped))
    say(("ship  %s (Neovim's own, %s)"):format(lang, shipped))
    return
  else
    table.insert(to_build, lang)
  end
  for _, dep in ipairs(spec.requires or {}) do
    add(dep)
  end
end
for _, lang in ipairs(helpers.parsers) do
  add(lang)
end
if #replaced > 0 then
  fail(table.concat(replaced, "\n"))
end

vim.fn.mkdir(site .. "/parser", "p")
vim.fn.mkdir(site .. "/parser-info", "p")
for _, lang in ipairs(to_build) do
  build(lang)
  link_queries(lang)
end
for _, name in ipairs(query_only) do
  link_queries(name)
end
vim.fn.delete(work, "rf")
say(
  ("build_parsers: %d parsers in %s/parser at nvim-treesitter %s: %s"):format(
    #to_build,
    site,
    helpers.nvim_treesitter_rev():sub(1, 7),
    table.concat(to_build, ", ")
  )
)
