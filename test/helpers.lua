-- Shared test helpers. test/minimal_init.lua puts test/ on package.path, so a
-- spec loads this file with `require("helpers")`.

local M = {}

--- The parsers the tests need: markdown, every documented code-cell language,
--- and LaTeX for {math} blocks. CI installs and checks exactly this list
--- (test/install_parsers.lua, test/check_parsers.lua).
M.parsers = {
  "markdown",
  "markdown_inline",
  "python",
  "javascript",
  "typescript",
  "bash",
  "r",
  "julia",
  "c",
  "cpp",
  "rust",
  "go",
  "latex",
}

--- Documented code-cell language aliases and the parser each must inject.
--- README.md and doc/myst-markdown.txt list exactly these aliases.
M.code_cell_aliases = {
  { "python", "python" },
  { "python3", "python" },
  { "ipython", "python" },
  { "ipython3", "python" },
  { "javascript", "javascript" },
  { "js", "javascript" },
  { "typescript", "typescript" },
  { "ts", "typescript" },
  { "bash", "bash" },
  { "sh", "bash" },
  { "r", "r" },
  { "julia", "julia" },
  { "c", "c" },
  { "cpp", "cpp" },
  { "rust", "rust" },
  { "go", "go" },
}

--- MyST directives whose argument names the injected language.
M.code_directives = { "code-cell", "code-block", "code", "sourcecode" }

local test_dir = vim.fn.fnamemodify(debug.getinfo(1, "S").source:sub(2), ":p:h")

---@param path string
---@return string?
local function read_line(path)
  if vim.fn.filereadable(path) == 0 then
    return nil
  end
  return vim.trim(vim.fn.readfile(path)[1] or "")
end

--- The nvim-treesitter commit the tests use, from test/nvim-treesitter.rev. CI
--- checks out exactly this commit; the highlight snapshots record its queries
--- and the parser revisions it pins.
---@return string
function M.nvim_treesitter_rev()
  return assert(read_line(test_dir .. "/nvim-treesitter.rev"), "test/nvim-treesitter.rev missing")
end

--- The nvim-treesitter checkout the tests use: the one on 'runtimepath', or
--- else the one $NVIM_TREESITTER names. On Neovim 0.11, which nvim-treesitter's
--- main branch doesn't support, test/build_parsers.lua builds the parsers from
--- that checkout, which stays off 'runtimepath'.
---@return string? dir
---@return boolean on_rtp
function M.nvim_treesitter_dir()
  local init = vim.api.nvim_get_runtime_file("lua/nvim-treesitter/init.lua", false)[1]
  if init then
    return vim.fn.fnamemodify(init, ":h:h:h"), true
  end
  local dir = vim.env.NVIM_TREESITTER
  if dir and dir ~= "" and vim.fn.filereadable(dir .. "/lua/nvim-treesitter/parsers.lua") == 1 then
    return (vim.fs.normalize(vim.fn.fnamemodify(dir, ":p")):gsub("/$", "")), false
  end
  return nil, false
end

--- How the nvim-treesitter checkout at `dir` differs from the pin, or nil.
---@param dir string
---@return string?
function M.checkout_mismatch(dir)
  local pin = M.nvim_treesitter_rev()
  local git = vim.system({ "git", "-C", dir, "rev-parse", "HEAD" }, { text = true }):wait()
  local head = git.code == 0 and vim.trim(git.stdout) or "an unknown commit"
  if head ~= pin then
    return ("nvim-treesitter in %s is at %s, but test/nvim-treesitter.rev pins %s"):format(
      dir,
      head,
      pin
    )
  end
  return nil
end

--- The directories Neovim ships its own parsers in: parser/ under each
--- 'runtimepath' entry <prefix>/lib.../nvim, where <prefix> is the directory
--- above share/nvim/runtime ($VIMRUNTIME) or above bin/ (the nvim binary).
--- Neither the data directory nor a system-wide site directory such as
--- /usr/local/share/nvim/site is one of them, whatever their paths share.
---@return table<string, true>
local function neovim_parser_dirs()
  local runtime = vim.fs.normalize(vim.env.VIMRUNTIME or "")
  local prefixes = {
    vim.fs.dirname(vim.fs.dirname(vim.fs.dirname(runtime))),
    vim.fs.dirname(vim.fs.dirname(vim.fs.normalize(vim.v.progpath))),
  }
  local dirs = {}
  for _, entry in ipairs(vim.api.nvim_list_runtime_paths()) do
    entry = vim.fs.normalize(entry)
    for _, prefix in ipairs(prefixes) do
      if vim.fs.basename(entry) == "nvim" and vim.startswith(entry, prefix .. "/lib") then
        dirs[entry .. "/parser"] = true
      end
    end
  end
  return dirs
end

--- The parser Neovim itself ships for `lang`, or nil if it ships none.
---@param lang string
---@return string?
function M.neovim_parser(lang)
  local dirs = neovim_parser_dirs()
  for _, path in ipairs(vim.api.nvim_get_runtime_file("parser/" .. lang .. ".so", true)) do
    path = vim.fs.normalize(path)
    if dirs[vim.fs.dirname(path)] then
      return path
    end
  end
  return nil
end

--- How the tests would use something other than the parser and queries Neovim
--- ships for `lang` (`shipped`, from M.neovim_parser()): another parser for it
--- found first on 'runtimepath', or a parser or queries for it in the data
--- directory, such as `make install-parsers` leaves there. `nvim --clean`
--- leaves the data directory off 'runtimepath', and the tests don't, so that
--- directory is checked by path. Empty when the tests use Neovim's own.
---@param lang string
---@param shipped string
---@return string[]
function M.shipped_mismatches(lang, shipped)
  local found, seen = {}, {}
  local function add(path, what)
    if not seen[path] then
      seen[path] = true
      local remedy = "on Neovim 0.11, give the tests a data directory of their own"
        .. ' (CONTRIBUTING.md, "On Neovim 0.11")'
      table.insert(
        found,
        ("%s would replace the %s %s Neovim ships: %s"):format(path, lang, what, remedy)
      )
    end
  end
  local loads = vim.api.nvim_get_runtime_file("parser/" .. lang .. ".so", false)[1]
  if loads and vim.fs.normalize(loads) ~= shipped then
    add(vim.fs.normalize(loads), "parser")
  end
  local site = vim.fs.normalize(vim.fn.stdpath("data")) .. "/site"
  if vim.uv.fs_lstat(site .. "/parser/" .. lang .. ".so") then
    add(site .. "/parser/" .. lang .. ".so", "parser")
  end
  if vim.uv.fs_lstat(site .. "/queries/" .. lang) then
    add(site .. "/queries/" .. lang, "queries")
  end
  return found
end

--- How nvim-treesitter (M.nvim_treesitter_dir()) and the installed parsers
--- differ from the pin: a different nvim-treesitter commit, or a parser in
--- M.parsers installed at another revision than that commit pins. Empty when
--- they match. With nvim-treesitter off 'runtimepath' (Neovim 0.11), a parser
--- Neovim ships must be used as it is, with its queries (M.shipped_mismatches()),
--- and the others must be the ones test/build_parsers.lua built.
---@return string[]
function M.pin_mismatches()
  local dir, on_rtp = M.nvim_treesitter_dir()
  if not dir then
    return {
      "nvim-treesitter is not on 'runtimepath', and $NVIM_TREESITTER names no checkout of it",
    }
  end
  local mismatch = M.checkout_mismatch(dir)
  if mismatch then
    return { mismatch }
  end
  local pin = M.nvim_treesitter_rev()

  local mismatches = {}
  local pinned, info_dir
  if on_rtp then
    pinned = require("nvim-treesitter.parsers")
    info_dir = require("nvim-treesitter.config").get_install_dir("parser-info")
  else
    pinned = dofile(dir .. "/lua/nvim-treesitter/parsers.lua")
    info_dir = vim.fn.stdpath("data") .. "/site/parser-info"
  end
  for _, lang in ipairs(M.parsers) do
    local want = vim.tbl_get(pinned, lang, "install_info", "revision")
    local have = read_line(info_dir .. "/" .. lang .. ".revision")
    local shipped = not on_rtp and M.neovim_parser(lang)
    if shipped then
      vim.list_extend(mismatches, M.shipped_mismatches(lang, shipped))
    elseif want and have ~= want then
      table.insert(
        mismatches,
        ("%s parser is at %s, but nvim-treesitter %s pins %s: run `make %s`"):format(
          lang,
          have or "an unrecorded revision",
          pin:sub(1, 7),
          want,
          on_rtp and "install-parsers" or "build-parsers"
        )
      )
    end
  end
  return mismatches
end

--- Return true if the tree-sitter parser for `lang` loads.
---@param lang string
---@return boolean
function M.has_parser(lang)
  return (pcall(vim.treesitter.language.inspect, lang))
end

--- Return true when the CI environment variable is set, as GitHub Actions does.
---@return boolean
function M.in_ci()
  local ci = vim.env.CI
  return ci ~= nil and ci ~= "" and ci ~= "0" and ci ~= "false"
end

--- Return true if the parser for `lang` loads. Otherwise, under CI, fail the
--- running test: CI installs every parser in M.parsers, so a missing one there
--- is a broken install, and skipping would let a green run hide it. Locally,
--- mark the test pending and return false, so the suite runs without every
--- parser; the caller then returns early.
---@param lang string
---@return boolean
function M.require_parser(lang)
  if M.has_parser(lang) then
    return true
  end
  local msg = lang .. " parser not installed"
  if M.in_ci() then
    error(msg .. " (CI installs every parser in test/helpers.lua)", 2)
  end
  pending(msg)
  return false
end

--- Run `fn` with nvim-treesitter's files on the runtime search path as `branch`
--- has them: "main" has lua/nvim-treesitter/install.lua but no configs.lua,
--- "master" has both, nil has neither. Other runtime files are found as usual.
---@param branch string|nil
---@param fn function
function M.with_treesitter_branch(branch, fn)
  local get_runtime_file = vim.api.nvim_get_runtime_file
  local files = {
    main = { "lua/nvim-treesitter/install.lua" },
    master = { "lua/nvim-treesitter/install.lua", "lua/nvim-treesitter/configs.lua" },
  }
  vim.api.nvim_get_runtime_file = function(name, all)
    if vim.startswith(name, "lua/nvim-treesitter") then
      if vim.tbl_contains(files[branch] or {}, name) then
        return { "/nvim-treesitter/" .. name }
      end
      return {}
    end
    return get_runtime_file(name, all)
  end
  local ok, err = pcall(fn)
  vim.api.nvim_get_runtime_file = get_runtime_file
  if not ok then
    error(err, 0)
  end
end

return M
