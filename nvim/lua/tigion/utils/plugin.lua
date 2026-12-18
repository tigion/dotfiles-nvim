local M = {}

---@class PluginStats
---@field count integer
---@field active integer
---@field inactive integer
---@field updates integer
---@field last_checked integer

---@type PluginStats
local cached_stats = {
  count = 0,
  active = 0,
  inactive = 0,
  updates = 0,
  last_checked = 0,
}

local CHECK_INTERVAL = 7200 -- seconds
local fetching = false

local state_dir = vim.fn.stdpath('state') .. '/tigion'
local stats_file = state_dir .. '/plugin_stats.json'

local ns = vim.api.nvim_create_namespace('plugin_preview')

---Load cached plugin stats from file.
local function load_stats()
  local file = io.open(stats_file, 'r')
  if not file then return end

  local content = file:read('*a')
  file:close()

  local ok, stats = pcall(vim.json.decode, content)
  if not ok or type(stats) ~= 'table' then return end

  for key, value in pairs(stats) do
    if cached_stats[key] ~= nil and type(value) == 'number' then cached_stats[key] = value end
  end
end

load_stats()

---Save cached plugin stats to file.
local function save_stats()
  vim.fn.mkdir(state_dir, 'p')
  local file = io.open(stats_file, 'w')
  if not file then return end
  file:write(vim.json.encode(cached_stats))
  file:close()
end

---Returns the cached plugin stats.
---@return PluginStats
function M.stats()
  return {
    count = cached_stats.count,
    active = cached_stats.active,
    inactive = cached_stats.inactive,
    updates = cached_stats.updates,
  }
end

---Refreshes the cached plugin stats.
---@param fetch? boolean Fetch remote state (slow). Default: false
function M.refresh_stats(fetch)
  local plugins = vim.pack.get(nil, { info = true, offline = not fetch })
  local count = #plugins

  local active = 0
  local updates = 0
  for _, plugin in ipairs(plugins) do
    if plugin.active then active = active + 1 end
    if plugin.rev_to and plugin.rev ~= plugin.rev_to then updates = updates + 1 end
  end

  local stats = {
    count = count,
    active = active,
    inactive = count - active,
    updates = updates,
  }
  local changed = false
  for key, value in pairs(stats) do
    if cached_stats[key] ~= value then
      cached_stats[key] = value
      changed = true
    end
  end

  if not changed then return end

  save_stats()

  -- Refresh Snacks dashboard if it exist and is open.
  local ok, snacks = pcall(require, 'snacks')
  if not ok then return end
  for _, bufnr in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_get_option_value('filetype', { buf = bufnr }) == 'snacks_dashboard' then
      snacks.dashboard.update()
    end
  end
end

---Returns true if at least one plugin has a pending update.
---@return boolean
function M.has_updates() return cached_stats.updates > 0 end

---Returns a status string like ` 3`, or an empty string without updates.
---@return string
function M.updates()
  local updates = cached_stats.updates
  return updates > 0 and ' ' .. updates or ''
end

---Returns true if we should fetch plugin updates from remote.
local function should_fetch()
  if fetching then return false end
  if not cached_stats.last_checked then return true end
  return os.time() - cached_stats.last_checked > CHECK_INTERVAL
end

---Fetches plugin updates in the background and refreshes the cached stats.
---Uses `vim.system` to run in the background, so it doesn't block the main Neovim process.
function M.fetch_updates()
  if not should_fetch() then return end
  fetching = true
  vim.system(
    { vim.v.progpath, '--clean', '--headless', '+lua vim.pack.get(nil, { offline = false })', '+qa!' },
    { text = true },
    function(out)
      vim.schedule(function()
        fetching = false
        if out.code == 0 then
          cached_stats.last_checked = os.time()
          M.refresh_stats()
        end
      end)
    end
  )
end

function M.create_autocmds()
  local group = vim.api.nvim_create_augroup('TigionAutoCommands', { clear = true })

  -- Refresh plugin stats on PackChanged event, but debounce it to avoid too many refreshes.
  local timer = assert(vim.uv.new_timer())
  vim.api.nvim_create_autocmd('PackChanged', {
    group = group,
    callback = function()
      timer:stop()
      timer:start(
        500,
        0,
        vim.schedule_wrap(function()
          timer:close()
          require('tigion.utils.plugin').refresh_stats()
        end)
      )
    end,
  })
end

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

---Renders a preview similar to the confirmation buffer of `vim.pack.update()`.
local function preview_plugin(ctx)
  local item = ctx.item
  if not item then return end

  local rev, rev_to = item.rev, item.rev_to
  local has_update = item.has_update and rev_to ~= nil and rev ~= nil

  local rows = {
    { { '## ' .. item.name, (has_update and 'DiagnosticWarn' or 'DiagnosticHint') } },
    { 'Path:     ' .. (has_update and '       ' or ''), { item.dir or '?', 'DiagnosticInfo' } },
    { 'Source:   ' .. (has_update and '       ' or ''), { item.src or '?', 'DiagnosticInfo' } },
    { 'Revision' .. (has_update and ' before' or '') .. ': ', { rev or '?', 'DiagnosticInfo' } },
  }
  if has_update then rows[#rows + 1] = { 'Revision after:  ', { rev_to, 'DiagnosticInfo' } } end
  rows[#rows + 1] = {}
  rows[#rows + 1] = has_update and { 'Pending updates:' } or { 'No pending updates.' }

  render(ctx, rows)

  if not has_update then return end

  local cmd = { 'git', '-c', 'gc.auto=0', '-C', item.dir, 'log', '--format=%h\t%s', rev .. '..' .. rev_to }

  vim.system(cmd, { text = true }, function(out)
    vim.schedule(function()
      if ctx.item ~= item or not vim.api.nvim_buf_is_valid(ctx.buf) then return end

      local all = vim.list_extend({}, rows)
      local git_log = out.code == 0 and vim.trim(out.stdout) or ''
      if git_log == '' then
        all[#all + 1] = { { '(could not read git log)', 'DiagnosticUnnecessary' } }
      else
        for _, l in ipairs(vim.split(git_log, '\n')) do
          local hash, msg = l:match('^(%x+)\t(.*)$')
          local is_breaking = msg:match('^%a+%b()!:') ~= nil or msg:match('^%a+!:') ~= nil
          local git_log_hi = is_breaking and 'Removed' or 'Added'
          all[#all + 1] = {
            { '> ', 'DiagnosticUnnecessary' },
            { hash or l, git_log_hi },
            { ' │ ', 'DiagnosticUnnecessary' },
            { msg, git_log_hi },
          }
        end
      end
      render(ctx, all)
    end)
  end)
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
          ['<c-u>'] = { 'update', mode = { 'n', 'i' }, desc = 'Update' },
          ['<c-a>'] = { 'update_all', mode = { 'n', 'i' }, desc = 'Update all' },
          ['<c-x>'] = { 'delete', mode = { 'n', 'i' }, desc = 'Delete' },
        },
        footer = ' 󰌑 url · ^u update · ^a all · ^x del ',
        footer_pos = 'center',
      },
    },
  })
end

-- Add a user command to show the plugin UI.
vim.api.nvim_create_user_command('Pack', function() M.show_installed_plugins() end, { desc = 'Show plugin UI' })

return M
