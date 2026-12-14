---Returns the runtime `lua/` directories without the own config
---(avoids duplicate definitions via symlink).
---@return string[]
local function get_library_paths()
  local config_dir = vim.fn.stdpath('config')
  local config = vim.uv.fs_realpath(config_dir) or config_dir

  local function is_not_in_config(path)
    local realpath = vim.uv.fs_realpath(path)
    return realpath ~= nil and vim.fs.relpath(config, realpath) == nil
  end

  return vim.tbl_filter(is_not_in_config, vim.api.nvim_get_runtime_file('lua', true))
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
