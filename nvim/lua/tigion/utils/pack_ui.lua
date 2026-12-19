local M = {}

local ns = vim.api.nvim_create_namespace('plugin_preview')

---Returns a list of plugin items for the Snacks picker.
local function plugin_items()
  local items = {}
  local max_name_len = 0
  for _, p in ipairs(vim.pack.get()) do
    items[#items + 1] = {
      text = p.spec.name .. p.spec.src, -- searchable text
      name = p.spec.name,
      src = p.spec.src,
      active = p.active,
      rev = p.rev,
      rev_to = p.rev_to,
      has_update = p.rev_to ~= nil and p.rev ~= p.rev_to,
      dir = p.path,
    }
    if #p.spec.name > max_name_len then max_name_len = #p.spec.name end
  end
  table.sort(items, function(a, b)
    if a.has_update ~= b.has_update then return a.has_update end
    return a.name < b.name
  end)
  return items, max_name_len
end

-- Renders a preview buffer with the given rows of text and highlights.
local function render(ctx, rows)
  local lines, marks = {}, {}
  for i, chunks in ipairs(rows) do
    local text, col = '', 0
    for _, chunk in ipairs(chunks) do
      local s, group
      if type(chunk) == 'string' then
        s = chunk
      else
        s, group = chunk[1], chunk[2]
      end
      if group and s ~= '' then marks[#marks + 1] = { i - 1, col, col + #s, group } end
      text = text .. s
      col = col + #s
    end
    lines[i] = text
  end

  ctx.preview:reset()
  ctx.preview:set_lines(lines)
  vim.api.nvim_buf_clear_namespace(ctx.buf, ns, 0, -1)
  for _, m in ipairs(marks) do
    vim.api.nvim_buf_set_extmark(ctx.buf, ns, m[1], m[2], { end_col = m[3], hl_group = m[4] })
  end
end

---Runs a git command in the given working directory and calls `on_exit` with the result.
--- @param cmd string[]
--- @param cwd string
--- @param on_exit fun(out: vim.SystemCompleted)
local function git_cmd(cmd, cwd, on_exit)
  cmd = vim.list_extend({ 'git', '-c', 'gc.auto=0' }, cmd)
  local env = vim.fn.environ() --- @type table<string,string>
  env.GIT_DIR, env.GIT_WORK_TREE, env.GIT_INDEX_FILE = nil, nil, nil
  local sys_opts = { cwd = cwd, text = true, env = env, clear_env = true }
  vim.system(cmd, sys_opts, vim.schedule_wrap(on_exit))
end

---Renders a preview similar to the confirmation buffer of `vim.pack.update()`.
local function preview_plugin(ctx)
  local item = ctx.item
  if not item then return end

  local rev, rev_to = item.rev, item.rev_to
  local has_update = item.has_update and rev_to ~= nil and rev ~= nil
  local src, path = item.src, item.dir

  local rows = {
    { { '## ' .. item.name, (has_update and 'DiagnosticWarn' or 'DiagnosticHint') } },
    { 'Path:     ' .. (has_update and '       ' or ''), { path or '?', 'DiagnosticInfo' } },
    { 'Source:   ' .. (has_update and '       ' or ''), { src or '?', 'DiagnosticInfo' } },
    { 'Revision' .. (has_update and ' before' or '') .. ': ', { rev or '?', 'DiagnosticInfo' } },
  }
  if has_update then rows[#rows + 1] = { 'Revision after:  ', { rev_to, 'DiagnosticInfo' } } end
  rows[#rows + 1] = {}
  rows[#rows + 1] = has_update and { 'Pending updates:' } or { 'No pending updates.' }

  render(ctx, rows)

  if not has_update then return end

  local on_exit = function(out)
    if ctx.item ~= item or not vim.api.nvim_buf_is_valid(ctx.buf) then return end

    local all = vim.list_extend({}, rows)
    local git_log = out.code == 0 and vim.trim(out.stdout) or ''
    if git_log == '' then
      all[#all + 1] = { { '(could not read git log)', 'DiagnosticUnnecessary' } }
    else
      for _, l in ipairs(vim.split(git_log, '\n')) do
        -- match: <mark> <hash> <ref_name> <msg>
        local mark, hash, ref_name, msg = l:match('^(.-)\t(%x+)\t(.-)\t(.*)$')

        local is_breaking = msg:match('^%a+%b()!:') ~= nil or msg:match('^%a+!:') ~= nil
        local git_log_hi = is_breaking and 'DiagnosticWarn' or 'Added'
        if mark == '<' then git_log_hi = 'Removed' end
        local mark_symbol = ({ ['>'] = '󰁔', ['<'] = '󰅖', ['-'] = '-' })[mark] or ' '

        all[#all + 1] = {
          { mark_symbol .. ' ', git_log_hi },
          { hash, 'Added' },
          { is_breaking and '  ' or '   ', git_log_hi },
          { msg, git_log_hi },
          { ref_name or '', 'DiagnosticUnnecessary' },
        }
      end
    end
    render(ctx, all)
  end

  -- Log format: <mark> <hash> <ref_name> <msg>
  git_cmd({ 'log', '--format=%m\t%h\t%d\t%s', rev .. '..' .. rev_to }, path, on_exit)
end

---Shows a UI to list all plugins and their status.
---On enter, opens the plugin's source URL in the default browser.
function M.show_installed_plugins()
  local align = Snacks.picker.util.align
  local truncate = Snacks.picker.util.truncate

  ---Reload the picker items after an action changed the plugin state.
  local function refresh(picker)
    picker.opts.items = plugin_items()
    picker:find()
  end

  local items, max_name_len = plugin_items()
  if #items == 0 then
    vim.notify('No plugins installed', vim.log.levels.INFO)
    return
  end
  if max_name_len > 30 then max_name_len = 30 end

  Snacks.picker({
    title = 'Plugins',
    items = items,
    format = function(item)
      return {
        { item.active and '●' or '○', item.has_update and 'DiagnosticWarn' or 'DiagnosticHint' },
        { ' ' },
        { align(truncate(item.name, max_name_len), max_name_len), 'SnacksPickerLabel' },
        { '  ' },
        { item.has_update and '' or '', item.has_update and 'DiagnosticWarn' or 'DiagnosticHint' },
        { '  ' },
        { item.src, 'Comment' },
      }
    end,
    preview = preview_plugin, -- 'none',
    layout = { preset = 'my_telescope_vertical' },
    confirm = function(picker, item)
      picker:close()
      if item and item.src then vim.ui.open(item.src) end
    end,

    actions = {
      info_all = function(picker, item)
        if not item then return end
        picker:close()
        vim.pack.update()
      end,

      update = function(picker, item)
        if not item or not item.has_update then return end
        vim.pack.update({ item.name }, { force = true })
        refresh(picker)
      end,

      update_all = function(picker)
        vim.pack.update(nil, { force = true })
        refresh(picker)
      end,

      delete = function(picker, item)
        if not item then return end
        local ok, err = pcall(vim.pack.del, { item.name }, { force = item.active })
        if not ok then
          vim.notify(tostring(err), vim.log.levels.ERROR)
          return
        end
        refresh(picker)
      end,
    },

    win = {
      input = {
        keys = {
          ['<Tab>'] = { '', mode = { 'i', 'n' } },
          ['<c-p>'] = { 'info_all', mode = { 'n', 'i' }, desc = 'Info' },
          ['<c-u>'] = { 'update', mode = { 'n', 'i' }, desc = 'Update' },
          ['<c-a>'] = { 'update_all', mode = { 'n', 'i' }, desc = 'Update all' },
          ['<c-x>'] = { 'delete', mode = { 'n', 'i' }, desc = 'Delete' },
        },
        footer = ' 󰌑 url · ^p packupdate · ^u update · ^a all · ^x del ',
        footer_pos = 'center',
      },
    },
  })
end

return M
