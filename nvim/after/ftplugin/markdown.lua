-- Settings
vim.opt_local.spell = true

-- Keymaps
local keymap = vim.keymap
local opts = { buffer = true, silent = true }

-- Fix incorrect markdown toc entries
-- - Marksman code action don't understand links in headers
-- - change `[[...]](#...)` to `[...](#...)`
opts.desc = 'Fix TOC generated from Marksman'
keymap.set(
  'n',
  '<Leader>A1',
  [[:/^<!--toc:start-->/,/^<!--toc:end-->/s/^\( *- \)\[\[\(.\+\)\]\]\((#.\+)\)/\1\[\2\]\3/<CR>]],
  opts
)

-- Find markdown headers (from level 2)
-- - No recognition of code blocks
opts.desc = 'Find headers'
keymap.set('n', '<Leader>Ah', [[/^##\+ .\+<CR>]], opts)
opts.desc = 'Find headers to location list'
keymap.set('n', '<Leader>AH', [[:lvimgrep /^##\+ .\+/ %<CR>]], opts)

--- Markdown preview ---

---Preview markdown in a right split window using `mdd` command.
---src: https://mddog.dev/docs/neovim
local function preview_markdown()
  local filepath = vim.api.nvim_buf_get_name(0)
  if filepath == '' then return end

  -- Use relative path to working directory.
  filepath = vim.fn.fnamemodify(filepath, ':.')

  local cmd = nil
  local env = vim.env
  if env.TMUX then
    -- local version = vim.fn.system('tmux -V'):match('[%d.]+')
    -- if not version or vim.fn.str2float(version) < 3.9 then
    --   print('PreviewMarkdown: Needs Tmux 3.9+,so press Cmd+D and run `mdd ' .. filepath .. '`')
    --   return
    -- end
    cmd = { 'tmux', 'split-window', '-h', '-d', 'leaf', filepath } -- Needs Tmux 3.9+
    -- cmd = { 'tmux', 'split-window', '-h', '-d', 'mdd', filepath } -- Needs Tmux 3.9+
    -- cmd = { 'tmux', 'split-window', '-h', '-d', 'less', filepath } --  Only for testing
  elseif env.REX_BLOCK then
    cmd = { 'rex', 'split', '-b', env.REX_BLOCK, '--split=right', '--focus=false', '--', 'mdd', filepath }
  end

  if not cmd then
    vim.notify('No supported environment found.', vim.log.levels.ERROR, { title = 'PreviewMarkdown' })
    return
  end

  local result = vim.system(cmd, { text = true }):wait()

  if result.code ~= 0 then
    vim.notify('Failed to preview markdown: ' .. result.stderr, vim.log.levels.ERROR, { title = 'PreviewMarkdown' })
  end
end

vim.api.nvim_create_user_command('PreviewMarkdown', preview_markdown, { desc = 'Preview markdown' })
