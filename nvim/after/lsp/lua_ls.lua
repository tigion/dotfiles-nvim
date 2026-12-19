---Returns the runtime `lua/` directories without the own config
---(avoids duplicate definitions via symlink).
---@return string[]
local function get_library_paths()
  local config_dir = vim.fn.stdpath('config')
  local config = vim.uv.fs_realpath(config_dir) or config_dir

  -- local data_dir = vim.fn.stdpath('data')
  -- local data = vim.uv.fs_realpath(data_dir) or data_dir

  local function should_include_library(path)
    local realpath = vim.uv.fs_realpath(path)

    -- Exclude invalif real paths
    if realpath == nil then return false end
    -- Exclude own config directory (~/.config/nvim/) to avoid duplicate definitions via symlink
    if vim.fs.relpath(config, realpath) ~= nil then return false end
    -- Exclude plugin directories (~/.local/share/nvim/site/pack/)
    -- if vim.startswith(realpath, data .. '/site/pack/') then return false end

    return true
  end

  return vim.tbl_filter(should_include_library, vim.api.nvim_get_runtime_file('lua', true))
end

return {
  settings = {
    Lua = {
      runtime = {
        version = 'LuaJIT',
      },
      diagnostics = {
        globals = { 'vim' },
      },
      workspace = {
        library = get_library_paths(),
        -- library = vim.api.nvim_get_runtime_file('lua', true),
      },
      completion = {
        callSnippet = 'Replace',
      },
      hint = {
        enable = true, -- necessary
      },
    },
  },
}
