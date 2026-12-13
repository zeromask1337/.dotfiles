return {
  'NickvanDyke/opencode.nvim',
  -- The tagged 1.x plugin uses the old --port flag and v1 HTTP API.
  branch = 'main',
  dependencies = {
    { 'folke/snacks.nvim', opts = { input = {}, picker = {}, terminal = {} } },
  },
  config = function()
    local opencode_cmd = 'opencode-t3-setup'
    local terminal = require 'snacks.terminal'
    local terminal_opts = { win = { position = 'right', enter = false } }

    vim.g.opencode_opts = {
      server = {
        start = function()
          terminal.open(opencode_cmd, terminal_opts)
        end,
      },
    }

    vim.keymap.set({ 'n', 'x' }, '<leader>oa', function()
      require('opencode').ask('@this: ')
    end, { desc = 'Ask opencode' })
    vim.keymap.set({ 'n', 'x' }, '<leader>ox', function()
      require('opencode').select()
    end, { desc = 'Execute opencode action' })
    vim.keymap.set({ 'n', 't' }, '<leader>o.', function()
      terminal.toggle(opencode_cmd, terminal_opts)
    end, { desc = 'Toggle opencode' })

    vim.keymap.set({ 'n', 'x' }, 'go', function()
      return require('opencode').operator('@this ')
    end, { desc = 'Add range to opencode', expr = true })
    vim.keymap.set('n', 'goo', function()
      return require('opencode').operator('@this ') .. '_'
    end, { desc = 'Add line to opencode', expr = true })

    -- In v2 scrolling is a TUI keybinding (Ctrl-Alt-U/D), not a session command.
    local function scroll(key)
      local term = terminal.get(opencode_cmd, { create = false })
      if term and term:buf_valid() then
        vim.api.nvim_chan_send(vim.bo[term.buf].channel, '\27' .. key)
      end
    end
    vim.keymap.set('n', '<S-C-u>', function() scroll('\21') end, { desc = 'Scroll opencode up' })
    vim.keymap.set('n', '<S-C-d>', function() scroll('\4') end, { desc = 'Scroll opencode down' })
  end,
}
