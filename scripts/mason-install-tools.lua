-- Installs the formatters and linters conform.nvim and nvim-lint call.
-- mason-lspconfig installs only LSP servers, so these were installed by hand
-- and a new machine would not get them. Run headless:
--   nvim --headless '+Lazy! load mason.nvim' '+luafile scripts/mason-install-tools.lua' +qa
-- Skips installed tools: MasonInstall reinstalls them otherwise, and a failed
-- reinstall leaves the tool removed.

local tools = {
  'stylua',
  'prettierd',
  'isort',
  'ruff',
  'shfmt',
  'sql-formatter',
  'clang-format',
  'gitlint',
  'hadolint',
  'mypy',
  'golangci-lint',
}

require('mason').setup()
local registry = require('mason-registry')
registry.refresh()

local pending = {}
for _, name in ipairs(tools) do
  local ok, pkg = pcall(registry.get_package, name)
  if not ok then
    io.stderr:write('mason: unknown package ' .. name .. '\n')
  elseif not pkg:is_installed() then
    table.insert(pending, name)
  end
end

if #pending == 0 then
  io.stdout:write('mason: all tools installed\n')
else
  io.stdout:write('mason: installing ' .. table.concat(pending, ' ') .. '\n')
  -- Blocks until done when Neovim runs headless.
  vim.cmd('MasonInstall ' .. table.concat(pending, ' '))

  -- Neovim exits 0 even when an install failed; exit non-zero so the caller
  -- can report it.
  local missing = {}
  for _, name in ipairs(pending) do
    if not registry.get_package(name):is_installed() then table.insert(missing, name) end
  end
  if #missing > 0 then
    io.stderr:write('mason: failed to install ' .. table.concat(missing, ' ') .. '\n')
    vim.cmd('cquit 1')
  end
end
