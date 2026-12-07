-- Build the parsers the tests need (test/helpers.lua) without nvim-treesitter,
-- for a Neovim that nvim-treesitter's main branch does not support (0.11).
--
--   nvim --clean --headless -l test/build_parsers.lua <nvim-treesitter>
--   (or: make build-parsers NVIM_TREESITTER=<nvim-treesitter>)
--
-- <nvim-treesitter> is a checkout of nvim-treesitter's main branch, read as
-- data only, so these parsers match the ones `make install-parsers` installs:
-- each grammar is fetched with git at the revision that
-- lua/nvim-treesitter/parsers.lua pins and built with the tree-sitter CLI, and
-- its queries are copied from runtime/queries/. Parsers that Neovim ships are
-- skipped, so Neovim's own are used: run with --clean, a parser loads only if
-- Neovim ships it. Writes stdpath("data")/site/parser/ and .../site/queries/.
--
-- Needs git, the tree-sitter CLI and a C compiler. Exits non-zero on failure.

package.path = vim.fn.fnamemodify(arg[0], ":p:h") .. "/?.lua;" .. package.path
local wanted = require("helpers").parsers

local function say(line)
  io.stdout:write(line, "\n")
end

local function fail(msg)
  io.stderr:write("build_parsers: ", msg, "\n")
  os.exit(1)
end

local ts_dir = arg[1]
if not ts_dir or vim.fn.filereadable(ts_dir .. "/lua/nvim-treesitter/parsers.lua") == 0 then
  fail("usage: nvim --clean --headless -l test/build_parsers.lua <nvim-treesitter checkout>")
end
ts_dir = vim.fs.normalize(vim.fn.fnamemodify(ts_dir, ":p"))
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

--- Whether Neovim ships the parser for `lang` (with --clean, only those load).
---@param lang string
---@return boolean
local function shipped(lang)
  return (pcall(vim.treesitter.language.inspect, lang))
end

--- Copy nvim-treesitter's queries for `name` to site/queries/<name>/.
---@param name string
local function copy_queries(name)
  local from = ts_dir .. "/runtime/queries/" .. name
  if vim.fn.isdirectory(from) == 0 then
    fail("nvim-treesitter has no queries for " .. name)
  end
  local to = site .. "/queries/" .. name
  vim.fn.delete(to, "rf")
  vim.fn.mkdir(to, "p")
  for file in vim.fs.dir(from) do
    assert(vim.uv.fs_copyfile(from .. "/" .. file, to .. "/" .. file))
  end
end

--- Fetch the grammar of `lang` at its pinned revision and build it.
---@param lang string
local function build(lang)
  local info = specs[lang] and specs[lang].install_info
  if not info then
    fail("nvim-treesitter has no install_info for " .. lang)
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
  run({ "tree-sitter", "build", "-o", site .. "/parser/" .. lang .. ".so" }, { cwd = dir })
end

-- Parsers to build, and the query-only languages their queries inherit from
-- (`requires` without install_info, such as ecma and jsx).
local to_build, query_only, seen = {}, {}, {}
local function add(lang)
  if seen[lang] then
    return
  end
  seen[lang] = true
  local spec = specs[lang]
  if not spec then
    fail("nvim-treesitter does not know " .. lang)
  end
  if not spec.install_info then
    table.insert(query_only, lang)
  elseif shipped(lang) then
    return
  else
    table.insert(to_build, lang)
  end
  for _, dep in ipairs(spec.requires or {}) do
    add(dep)
  end
end
for _, lang in ipairs(wanted) do
  add(lang)
end

for _, lang in ipairs(wanted) do
  if shipped(lang) then
    say("ship  " .. lang .. " (Neovim's own)")
  end
end
vim.fn.mkdir(site .. "/parser", "p")
for _, lang in ipairs(to_build) do
  build(lang)
  copy_queries(lang)
end
for _, name in ipairs(query_only) do
  copy_queries(name)
end
vim.fn.delete(work, "rf")
say(
  ("build_parsers: built %d parsers in %s/parser: %s"):format(
    #to_build,
    site,
    table.concat(to_build, ", ")
  )
)
