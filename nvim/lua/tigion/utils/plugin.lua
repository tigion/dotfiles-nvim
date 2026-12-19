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

return M
