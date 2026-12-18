vim.pack.add({
  -- This plugin easily install and manage LSP servers, DAP servers, linters, and formatters.
  'https://github.com/mason-org/mason.nvim',
  -- Extension to mason.nvim that makes it easier to use lspconfig with mason.nvim.
  'https://github.com/mason-org/mason-lspconfig.nvim',
  -- Install or upgrade all of your third-party tools.
  'https://github.com/WhoIsSethDaniel/mason-tool-installer.nvim',
})

vim.api.nvim_create_autocmd('UIEnter', {
  once = true,
  callback = function()
    require('mason').setup()

    local mason_lspconfig = require('mason-lspconfig')
    local mason_tool_installer = require('mason-tool-installer')

    mason_lspconfig.setup({
      ensure_installed = {
        'bashls', -- Bash (LSP, bash-language-server)
        -- 'biome', -- JavaScript, TypeScript (LSP, Linter, Formatter) -- TODO: Needs testing to replace eslint.
        'clangd', -- C, C++ (LSP)
        'cssls', -- CSS, SCSS, LESS (LSP, css-lsp)
        'eslint', -- JavaScript, TypeScript (LSP, eslint_lsp) -- Replaces `eslint_d`
        'html', -- HTML (LSP, html-lsp)
        'intelephense', -- PHP (LSP)
        -- 'jdtls', -- Java (LSP)
        'jsonls', -- JSON (LSP, json-lsp)
        'lua_ls', -- Lua (LSP, lua-language-server)
        'marksman', -- Markdown (LSP)
        'oxlint', -- * (LSP, Linter) -- TODO: Needs testing -- Replaces `eslint`
        'phpactor', -- PHP (LSP)
        'ruff', -- Python (LSP, Linter, Formatter)
        'rust_analyzer', -- Rust (LSP)
        'ty', -- Python (LSP) -- Replaces `basedpyright` <- `pyright`
        'typos_lsp', -- * (LSP, typos-lsp, Code Spell Checker)
        'vimls', -- VimScript (LSP, vim-language-server)
        'vtsls', -- JavaScript, TypeScript, Vue via vue_ls -- Replaces `ts_ls`
        'vue_ls', -- Vue (LSP, vue-language-server)
        'yamlls', -- YAML (LSP, yaml-language-server)
      },
      automatic_installation = true,
    })

    mason_tool_installer.setup({
      ensure_installed = {
        'markdownlint-cli2', -- Markdown (Linter, Formatter)
        'oxfmt', -- * (Formatter) -- Replaces `prettier`
        'shellcheck', -- Bash (Linter)
        'shfmt', -- Bash, Mksh, Shell (Formatter)
        'stylua', -- Lua (Formatter)
      },
    })
  end,
})
