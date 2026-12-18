vim.pack.add({
  -- This plugin adds a Lightweight yet powerful formatter to Neovim.
  'https://github.com/stevearc/conform.nvim',
})

require('conform').setup({
  formatters_by_ft = {
    css = { 'oxfmt' },
    html = { 'oxfmt' },
    javascript = { 'oxfmt' },
    json = { 'oxfmt' },
    jsonc = { 'oxfmt' },
    lua = { 'stylua' },
    markdown = { 'oxfmt', 'markdownlint-cli2' },
    sh = { 'shfmt' },
    typescript = { 'oxfmt' },
    vue = { 'oxfmt' },
    yaml = { 'oxfmt' },
    zsh = { 'shfmt' },
    go = { 'gofmt' },
    -- filetypes that don't have other formatters
    ['_'] = { 'trim_whitespace', 'trim_newlines', lsp_format = 'last' },
    -- ['_'] = { 'trim_whitespace', 'trim_newlines', 'my_auto_indent' },
    -- all filetypes
    -- ['*'] = { '' },
  },
  default_format_opts = {
    lsp_format = 'fallback',
  },
  format_on_save = function()
    if vim.g.conform_disable_format_on_save then return end
    return {
      async = false,
      timeout_ms = 5000,
    }
  end,
  formatters = {
    -- Custom formatter to auto indent buffer.
    -- - Indents with neovim's builtin indentation `=`.
    -- - Saves and restores cursor position in ` mark.
    my_auto_indent = {
      format = function(_, ctx, _, callback)
        -- no range, use whole buffer otherwise use selection
        local cmd = ctx.range == nil and 'gg=G' or '='
        vim.cmd.normal({ 'm`' .. cmd .. '``', bang = true })
        callback()
      end,
    },
  },
})

vim.keymap.set({ 'n', 'x' }, '<Leader>cf', function()
  require('conform').format({
    async = true,
    -- lsp_format = 'fallback',
    timeout_ms = 5000,
  })
  vim.notify(
    'Formatted ' .. (vim.api.nvim_get_mode().mode == 'n' and 'buffer' or 'selection'),
    vim.log.levels.INFO,
    { id = 'toggle_conform', title = 'Conform' }
  )
end, { desc = 'Format buffer or selection' })

vim.keymap.set('n', '<Leader>tf', function()
  vim.g.conform_disable_format_on_save = not vim.g.conform_disable_format_on_save
  vim.notify(
    'Format on save: ' .. (vim.g.conform_disable_format_on_save and 'OFF' or 'ON'),
    vim.log.levels.INFO,
    { id = 'toggle_conform', title = 'Conform' }
  )
end, { desc = 'Toggle format on save' })
