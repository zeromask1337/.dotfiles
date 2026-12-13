local M = {}

M.parsers = {
  'bash', 'c', 'diff', 'html', 'javascript', 'jsdoc', 'json', 'lua', 'luadoc',
  'markdown', 'markdown_inline', 'python', 'query', 'svelte', 'tsx', 'typescript',
  'vim', 'vimdoc', 'vue',
}

-- Keep installation explicit. Opening a buffer never needs to download a tool.
function M.install()
  local packages = {
    'basedpyright', 'bash-language-server', 'css-lsp', 'docker-compose-language-service',
    'eslint-lsp', 'eslint_d', 'html-lsp', 'json-lsp', 'lua-language-server', 'markdownlint',
    'oxfmt', 'oxlint', 'ruff', 'stylelint', 'stylua', 'svelte-language-server',
    'vtsls', 'vue-language-server',
  }
  local registry = require 'mason-registry'
  local missing = vim.tbl_filter(function(name)
    return not registry.is_installed(name)
  end, packages)
  if #missing > 0 then
    -- Mason reports real failures via :cquit. Avoid treating npm warnings
    -- forwarded to Neovim's error stream as a failed command.
    vim.cmd('MasonInstall --quiet ' .. table.concat(missing, ' '))
  end
  assert(require('nvim-treesitter').install(M.parsers):wait(300000), 'Tree-sitter installation failed')
end

return M
