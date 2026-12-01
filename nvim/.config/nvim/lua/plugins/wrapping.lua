-- [[ Wrapping: Soft/Hard Line Wrapping ]]
-- Automatically detects and configures optimal wrapping for text/markdown files
-- Provides toggle commands for switching between soft and hard wrap modes
return {
  'andrewferrier/wrapping.nvim',
  ft = { 'markdown', 'text', 'asciidoc', 'gitcommit', 'latex', 'rst', 'tex', 'mail' },
  opts = {
    -- Customize which filetypes auto-detect wrapping mode
    auto_set_mode_filetype_allowlist = {
      'markdown',
      'text',
      'asciidoc',
      'gitcommit',
      'latex',
      'rst',
      'tex',
      'mail',
    },
    -- Force soft wrap for specific filetypes (paragraphs as single lines)
    softener = {
      markdown = true,    -- Always soft wrap markdown
      text = true,        -- Always soft wrap plain text
      asciidoc = false,   -- Hard wrap asciidoc by default
      gitcommit = false,  -- Hard wrap git commits by default
      rst = false,        -- Hard wrap reStructuredText by default
      mail = false,       -- Hard wrap emails by default
    },
    -- Ensure wrapping breaks only at word boundaries (not mid-word)
    set_nvim_opt_defaults = true,
    -- The plugin uses one notify flag for both auto-detection on file open and
    -- manual toggles, so notifications are re-added below for manual toggles only.
    notify_on_switch = false,
  },
  config = function(_, opts)
    local wrapping = require('wrapping')
    wrapping.setup(opts)

    local function with_notice(switch)
      return function()
        switch()
        vim.notify((wrapping.get_current_mode() == 'soft' and 'Soft' or 'Hard') .. ' wrap mode.')
      end
    end

    local soft = with_notice(wrapping.soft_wrap_mode)
    local hard = with_notice(wrapping.hard_wrap_mode)
    local toggle = with_notice(wrapping.toggle_wrap_mode)

    vim.keymap.set('n', '[ow', soft, { desc = 'Soft wrap mode' })
    vim.keymap.set('n', ']ow', hard, { desc = 'Hard wrap mode' })
    vim.keymap.set('n', 'yow', toggle, { desc = 'Toggle wrap mode' })

    vim.api.nvim_create_user_command('SoftWrapMode', soft, { desc = "Set wrap mode to 'soft'" })
    vim.api.nvim_create_user_command('HardWrapMode', hard, { desc = "Set wrap mode to 'hard'" })
    vim.api.nvim_create_user_command('ToggleWrapMode', toggle, { desc = 'Toggle wrap mode' })
  end,
}
